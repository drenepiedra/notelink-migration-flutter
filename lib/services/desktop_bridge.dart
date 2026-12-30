import 'package:flutter/services.dart';

import '../core/sheet_parser.dart';

/// Native helpers of the Windows and Mac apps (windows/runner and
/// macos/Runner). Everything runs on the computer, nothing is uploaded.
class DesktopBridge {
  static const MethodChannel _channel = MethodChannel('notelink/desktop');

  /// Reads the text of a photo with the system's own OCR: Windows.Media.Ocr
  /// on Windows and Vision on Mac.
  static Future<List<OcrLine>> recognizeText(String path) async {
    final raw = await _channel.invokeListMethod<Object?>('recognizeText', {'path': path});
    return [
      for (final item in (raw ?? const []).whereType<Map>())
        OcrLine(
          item['text'] as String,
          (item['left'] as num).toDouble(),
          (item['top'] as num).toDouble(),
          (item['right'] as num).toDouble(),
          (item['bottom'] as num).toDouble(),
        ),
    ];
  }

  /// Mac: asks for the microphone; the system only shows its dialog once.
  static Future<bool> askMicrophone() async => await _channel.invokeMethod<bool>('askMicrophone') ?? false;

  /// Mac: the folder for the app's own files.
  static Future<String?> supportFolder() => _channel.invokeMethod<String>('supportFolder');

  /// Opens the system dictation (Win + H on Windows, Dictation on Mac), which
  /// types into the focused line. Returns false when it could not be opened.
  static Future<bool> startDictation() async {
    try {
      return await _channel.invokeMethod<bool>('startDictation') ?? false;
    } catch (_) {
      return false;
    }
  }
}
