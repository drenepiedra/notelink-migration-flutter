// Checks, on a real Windows or Mac, the native parts that `flutter test`
// cannot reach. The "Desktop" workflow builds and runs it:
//   flutter build windows -t tool/native_check.dart
// It overwrites the app's notes with sample ones: never run it on a computer
// with real notes.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:notelink/core/dictation_text.dart';
import 'package:notelink/core/models.dart';
import 'package:notelink/core/sheet_parser.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/services/desktop_bridge.dart';
import 'package:notelink/services/desktop_dictation.dart';
import 'package:notelink/services/notifications.dart';
import 'package:notelink/services/offline_dictation.dart';

import 'voice_sample.dart';

final StringBuffer _log = StringBuffer();
bool _ok = true;

void _report(String name, bool passed, [Object? detail]) {
  _ok = _ok && passed;
  _log.writeln('${passed ? 'OK  ' : 'FAIL'} $name${detail == null ? '' : ' -> $detail'}');
}

Future<void> _check(String name, Future<void> Function() body) async {
  try {
    await body().timeout(const Duration(seconds: 60));
  } catch (e) {
    _report(name, false, e);
  }
}

/// A photo-like receipt: name on the left, amount on the right.
Future<File> _samplePhoto() async {
  const rows = [('Mercado', '45.50'), ('Taxi', '12.00'), ('Farmacia', '18.25')];
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawColor(Colors.white, BlendMode.src);
  void write(String text, double x, double y) {
    TextPainter(
      text: TextSpan(text: text, style: const TextStyle(fontFamily: 'Manrope', fontSize: 48, color: Colors.black)),
      textDirection: TextDirection.ltr,
    )
      ..layout()
      ..paint(canvas, Offset(x, y));
  }

  for (var i = 0; i < rows.length; i++) {
    write(rows[i].$1, 60, 80.0 + i * 110);
    write(rows[i].$2, 640, 80.0 + i * 110);
  }
  final image = await recorder.endRecording().toImage(900, 460);
  // Tells a machine that cannot draw from one that cannot read.
  final pixels = (await image.toByteData())!.buffer.asUint8List();
  var dark = 0;
  for (var i = 0; i < pixels.length; i += 4) {
    if (pixels[i] < 128) dark++;
  }
  _report('sample photo', dark > 1000 && dark < pixels.length ~/ 8, '$dark dark pixels');
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File('${Directory.systemTemp.path}${Platform.pathSeparator}notelink_sample.png');
  return file.writeAsBytes(png!.buffer.asUint8List());
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.shrink());

  await _check('ocr', () async {
    final rows = groupOcrRows(await DesktopBridge.recognizeText((await _samplePhoto()).path));
    final text = rows.join(' | ');
    _report('ocr', text.contains('Mercado') && text.contains('45') && text.contains('18'), text);
  });

  await _check('storage', () async {
    final store = AppStore();
    await store.load();
    store.setLanguage('es');
    store.hasSeenOnboarding = true;
    store.addNote(
      name: 'Diciembre',
      lines: [
        for (final text in ['Diciembre', 'sueldo 2.000', 'almuerzo 12,50', 'taxi 8', 'mercado 45,90', 'Total'])
          NoteLine(id: uid('line'), kind: LineKind.text, text: text),
      ],
    );
    await store.flush();
    final again = AppStore();
    await again.load();
    _report('storage', again.notes.any((n) => n.name == 'Diciembre'), '${again.notes.length} notes');
  });

  // The real download, engine and correction, on a synthetic voice.
  await _check('dictation', () async {
    if (!await OfflineDictation.isSupported()) return _report('dictation', false, 'built without the library');
    await OfflineDictation.download();
    final folder = await DesktopDictation.instance.invoke('modelDir') as String;
    final json = transcribeSamples(
      speech: '$folder/${OfflineDictation.speech.name}',
      silence: '$folder/${OfflineDictation.silence.name}',
      language: 'es',
      pcm: voiceSample(),
    );
    final text = dictationFromPieces(jsonDecode(json!) as List).text;
    _report('dictation', text == 'Taxi 8000', text);
  });

  // These machines have no microphone: it must say so instead of failing. Not
  // on Mac, where it waits for the user to accept a system dialog.
  if (Platform.isWindows) {
    await _check('microphone', () async {
      try {
        await OfflineDictation.start('es');
        await Future<void>.delayed(const Duration(seconds: 1));
        await OfflineDictation.cancel();
        _report('microphone', true, 'opened');
      } on PlatformException catch (e) {
        _report('microphone', e.code == 'microphone', e.code);
      }
    });
  }

  // Mac needs the user to accept a system dialog, so there it only reports.
  await _check('notifications', () async {
    await NotificationService.initialize();
    final allowed = await NotificationService.hasPermission();
    _report('notifications', allowed || Platform.isMacOS, 'allowed: $allowed');
  });

  _log.writeln(_ok ? 'ALL OK' : 'SOME FAILED');
  stdout.write(_log);
  await stdout.flush();
  File('${Directory.systemTemp.path}${Platform.pathSeparator}notelink_check.txt').writeAsStringSync('$_log');
  exit(_ok ? 0 : 1);
}
