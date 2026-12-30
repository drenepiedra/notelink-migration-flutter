import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

import 'desktop_bridge.dart';
import 'tinyasr_library.dart' as asr;

const int _rate = 16000;
const int _maxSamples = _rate * 60;

/// Offline dictation of the Windows and Mac apps. It answers the same methods
/// and sends the same events as Dictation.kt on Android. The engine and the
/// microphone work in their own isolate; the audio only lives in memory.
class DesktopDictation {
  DesktopDictation._();
  static final DesktopDictation instance = DesktopDictation._();

  Future<void> Function(MethodCall call)? onEvent;

  Future<SendPort>? _worker;
  final Map<int, Completer<Object?>> _pending = {};
  int _nextId = 0;

  /// Changes when a recording ends, so its late events are dropped.
  int _turn = 0;

  Future<Object?> invoke(String method, [Map<String, String>? args]) async {
    switch (method) {
      case 'modelDir':
        return asr.hasTinyAsr ? await _modelDir() : null;
      case 'permission':
        return !Platform.isMacOS || await DesktopBridge.askMicrophone();
      case 'start':
        final turn = ++_turn;
        await _ask('start', {...?args, 'turn': turn});
        if (turn != _turn) throw PlatformException(code: 'cancelled');
        return null;
      case 'stop':
      case 'cancel':
        _turn++;
        return _worker == null ? null : _ask(method);
      default:
        throw MissingPluginException(method);
    }
  }

  static Future<String?> _modelDir() async {
    final base = Platform.isMacOS
        ? await DesktopBridge.supportFolder()
        : Platform.environment[Platform.isWindows ? 'LOCALAPPDATA' : 'TMPDIR'];
    if (base == null) return null;
    return [base, 'NoteLink', 'tinyasr'].join(Platform.pathSeparator);
  }

  Future<Object?> _ask(String method, [Map<String, Object>? args]) async {
    final worker = await (_worker ??= _spawn());
    final id = _nextId++;
    final reply = _pending[id] = Completer();
    worker.send((id, method, args));
    return reply.future;
  }

  Future<SendPort> _spawn() async {
    final ready = Completer<SendPort>();
    final port = ReceivePort();
    port.listen((message) {
      switch (message) {
        case SendPort worker:
          ready.complete(worker);
        case (int id, String? errorCode, Object? value):
          final reply = _pending.remove(id);
          errorCode == null ? reply?.complete(value) : reply?.completeError(PlatformException(code: errorCode));
        case (String event, int turn, Object? value):
          if (turn == _turn) unawaited(onEvent?.call(MethodCall(event, value)));
      }
    });
    await Isolate.spawn(_run, port.sendPort, debugName: 'dictation');
    return ready.future;
  }

  static void _run(SendPort app) => _Worker(app).listen();
}

class _Worker {
  final SendPort _app;
  _Worker(this._app);

  Pointer<Void> _models = nullptr;
  Pointer<Void> _microphone = nullptr;
  Pointer<Void> _session = nullptr;
  Pointer<Float> _pcm = nullptr;
  int _size = 0;
  int _pushed = 0;
  int _turn = 0;
  String _language = 'es';
  Timer? _clock;
  Timer? _unload;

  void listen() {
    final port = ReceivePort();
    _app.send(port.sendPort);
    port.listen((message) {
      final (int id, String method, Map<String, Object>? args) = message;
      String? error;
      Object? value;
      try {
        switch (method) {
          case 'start':
            error = _start(args!);
          case 'stop':
            value = _stop();
          case 'cancel':
            _end();
        }
      } catch (_) {
        _end();
        error = 'engine';
      }
      _app.send((id, error, value));
    });
  }

  String? _start(Map<String, Object> args) {
    _end();
    _unload?.cancel();
    if (_models == nullptr) {
      _models = using((arena) => asr.loadModels(
            (args['asr'] as String).toNativeUtf8(allocator: arena),
            (args['vad'] as String).toNativeUtf8(allocator: arena),
          ));
      if (_models == nullptr) return 'model';
    }
    _language = args['lang'] as String;
    _turn = args['turn'] as int;
    _microphone = asr.openMicrophone();
    if (_microphone == nullptr) {
      _scheduleUnload();
      return 'microphone';
    }
    _pcm = malloc<Float>(_maxSamples);
    _size = 0;
    _pushed = 0;
    _session = using((arena) => asr.openSession(_models, _language.toNativeUtf8(allocator: arena)));
    _clock = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
    return null;
  }

  void _tick() {
    final read = _read();
    if (read < 0) {
      _clock?.cancel();
      _send('failed');
      return;
    }
    // Live words. A computer that can't keep up skips to the final pass, which
    // hears the whole recording anyway; "Done" never waits for a backlog.
    final spent = Stopwatch()..start();
    while (_session != nullptr && _pushed < _size && spent.elapsedMilliseconds < 80) {
      final count = min(_size - _pushed, _rate ~/ 5);
      final words = _take(asr.pushSession(_session, _pcm + _pushed, count));
      _pushed += count;
      if (words != null && words != '[]') _send('words', words);
    }
    if (_size >= _maxSamples) {
      _clock?.cancel();
      _send('full');
    }
  }

  /// Takes what the microphone has; -1 when it went away.
  int _read() {
    final count = asr.readMicrophone(_microphone, _pcm + _size, _maxSamples - _size);
    if (count <= 0) return count;
    var energy = 0.0;
    for (var i = _size; i < _size + count; i++) {
      energy += _pcm[i] * _pcm[i];
    }
    _size += count;
    _send('level', sqrt(energy / count));
    return count;
  }

  String? _stop() {
    if (_microphone == nullptr) return null;
    if (_size < _maxSamples) _read();
    // Half a second of silence, so the last word is not cut short.
    final count = min(_size + _rate ~/ 2, _maxSamples);
    for (var i = _size; i < count; i++) {
      _pcm[i] = 0;
    }
    _closeMicrophone();
    final text = using((arena) =>
        _take(asr.transcribe(_models, _language.toNativeUtf8(allocator: arena), _pcm, count)));
    _end();
    if (text == null) throw StateError('No transcription');
    return text;
  }

  void _closeMicrophone() {
    _clock?.cancel();
    if (_microphone != nullptr) asr.closeMicrophone(_microphone);
    _microphone = nullptr;
    if (_session != nullptr) asr.freeSession(_session);
    _session = nullptr;
  }

  void _end() {
    _closeMicrophone();
    if (_pcm != nullptr) malloc.free(_pcm);
    _pcm = nullptr;
    _scheduleUnload();
  }

  /// The model takes about 100 MB: free it when nobody dictates for a while.
  void _scheduleUnload() {
    _unload?.cancel();
    _unload = Timer(const Duration(minutes: 1), () {
      if (_models != nullptr) asr.freeModels(_models);
      _models = nullptr;
    });
  }

  void _send(String event, [Object? value]) => _app.send((event, _turn, value));

  String? _take(Pointer<Utf8> text) {
    if (text == nullptr) return null;
    try {
      return text.toDartString();
    } finally {
      asr.freeString(text);
    }
  }
}

/// The final pass over 16 kHz samples, for tool/native_check.dart and the tests.
String? transcribeSamples({required String speech, required String silence, required String language, required Float32List pcm}) =>
    using((arena) {
      final models = asr.loadModels(speech.toNativeUtf8(allocator: arena), silence.toNativeUtf8(allocator: arena));
      if (models == nullptr) return null;
      final samples = arena<Float>(pcm.length)..asTypedList(pcm.length).setAll(0, pcm);
      final text = asr.transcribe(models, language.toNativeUtf8(allocator: arena), samples, pcm.length);
      asr.freeModels(models);
      if (text == nullptr) return null;
      try {
        return text.toDartString();
      } finally {
        asr.freeString(text);
      }
    });
