import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../core/dictation_text.dart';
import '../core/platform.dart';
import 'desktop_dictation.dart';

/// One downloadable file of the speech model: compressed at [url], stored
/// uncompressed as [name].
class ModelFile {
  final String name;
  final String url;

  /// Size and SHA-256 of the compressed file.
  final int bytes;
  final String sha256;

  const ModelFile({required this.name, required this.url, required this.bytes, required this.sha256});
}

/// Dictation with TinyASR: the voice is transcribed on the device.
/// The model (Spanish and English) is downloaded once, on the first use.
class OfflineDictation {
  static const MethodChannel channel = MethodChannel('notelink/dictation');

  static Future<T?> _invoke<T>(String method, [Map<String, String>? args]) async => isDesktop
      ? await DesktopDictation.instance.invoke(method, args) as T?
      : await channel.invokeMethod<T>(method, args);

  /// What happens while recording: level, words, full, failed and cancelled.
  static void listen(Future<void> Function(MethodCall call)? onEvent) {
    if (isDesktop) {
      DesktopDictation.instance.onEvent = onEvent;
    } else {
      channel.setMethodCallHandler(onEvent);
    }
  }

  // A fixed commit, so the files always match the engine in the app.
  static const String _base =
      'https://raw.githubusercontent.com/dkaraush/tinyasr/c2e03f26442ab2e4b9e14c3919a85eede2f86d84/models';

  static const ModelFile speech = ModelFile(
    name: 'en-es-it-pt.tzf',
    url: '$_base/en-es-it-pt.tzf.gz',
    bytes: 32201841,
    sha256: '7f2dcfcf16abd076769291aff538afa48ae08697c1ec69b90c7b9896f28b2e20',
  );
  static const ModelFile silence = ModelFile(
    name: 'silero_vad.onnx',
    url: '$_base/silero_vad.onnx.gz',
    bytes: 1936861,
    sha256: '4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13',
  );

  static Future<String?> _modelDir() async {
    try {
      return await _invoke<String>('modelDir');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<bool> isSupported() async =>
      (isDesktop || defaultTargetPlatform == TargetPlatform.android) && await _modelDir() != null;

  static Future<bool> isReady() async {
    final dir = await _modelDir();
    return dir != null && File('$dir/${speech.name}').existsSync() && File('$dir/${silence.name}').existsSync();
  }

  /// Progress of the download, from 0 to 1.
  static final ValueNotifier<double> progress = ValueNotifier(0);
  static Future<void>? _download;

  /// Downloads what is missing. It goes on if the sheet is closed, and opening
  /// it again joins the same download.
  static Future<void> download({http.Client? client}) => _download ??= () async {
        try {
          progress.value = 0;
          final dir = await _modelDir();
          if (dir == null) throw const FileSystemException('No folder for the model');
          await downloadModel(Directory(dir), const [silence, speech],
              onProgress: (value) => progress.value = value, client: client);
        } finally {
          _download = null;
        }
      }();

  static bool get isDownloading => _download != null;

  static Future<bool> askPermission() async => await _invoke<bool>('permission') ?? false;

  static Future<void> start(String language) async {
    final dir = await _modelDir();
    await _invoke<void>('start', {
      'asr': '$dir/${speech.name}',
      'vad': '$dir/${silence.name}',
      'lang': language == 'es' ? 'es' : 'en',
    });
  }

  /// Ends the recording and returns its text, null when nothing was heard.
  /// [live] is what the screen showed: some very short phrases only come out
  /// while speaking, so it is used when the final pass is empty.
  static Future<DictationResult?> stop({String live = ''}) async {
    final json = await _invoke<String>('stop');
    final result = json == null ? const DictationResult('') : dictationFromPieces(jsonDecode(json) as List);
    if (result.text.isNotEmpty) return result;
    final shown = tidyDictation(live);
    return shown.isEmpty ? null : DictationResult(shown);
  }

  static Future<void> cancel() => _invoke<void>('cancel');
}

/// Downloads and unpacks [files] into [dir]. A file only gets its final name
/// once it is complete and checked, so a cut download starts over.
Future<void> downloadModel(
  Directory dir,
  List<ModelFile> files, {
  required void Function(double) onProgress,
  http.Client? client,
}) async {
  await dir.create(recursive: true);
  final own = client ?? http.Client();
  final total = files.fold(0, (sum, f) => sum + f.bytes);
  var done = 0;
  try {
    for (final file in files) {
      final target = File('${dir.path}/${file.name}');
      if (!target.existsSync()) {
        final packed = File('${target.path}.gz.part');
        final unpacked = File('${target.path}.part');
        try {
          final response = await own.send(http.Request('GET', Uri.parse(file.url))).timeout(const Duration(seconds: 30));
          if (response.statusCode != 200) throw HttpException('HTTP ${response.statusCode}');
          var received = 0;
          final sink = packed.openWrite();
          try {
            await sink.addStream(response.stream.timeout(const Duration(seconds: 30)).map((chunk) {
              received += chunk.length;
              onProgress(((done + received) / total).clamp(0, 1).toDouble());
              return chunk;
            }));
          } finally {
            await sink.close();
          }
          final digest = await sha256.bind(packed.openRead()).first;
          if (digest.toString() != file.sha256) throw const FormatException('Incomplete download');
          await packed.openRead().transform(gzip.decoder).pipe(unpacked.openWrite());
          await unpacked.rename(target.path);
        } finally {
          for (final leftover in [packed, unpacked]) {
            if (leftover.existsSync()) await leftover.delete();
          }
        }
      }
      done += file.bytes;
      onProgress((done / total).clamp(0, 1).toDouble());
    }
  } finally {
    if (client == null) own.close();
  }
}
