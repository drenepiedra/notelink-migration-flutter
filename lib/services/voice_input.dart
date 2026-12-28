import 'package:flutter/services.dart';

/// Dictation through the phone's own speech recognizer (Android's
/// RecognizerIntent). The system dialog records the audio, so the app does
/// not need the microphone permission and never sees the audio.
class VoiceInput {
  static const MethodChannel _channel = MethodChannel('notelink/voice');

  /// Returns the recognized text, null when cancelled. Throws
  /// [VoiceUnavailable] when the phone has no speech recognizer.
  static Future<String?> listen({required String language, String? prompt}) async {
    try {
      final text = await _channel.invokeMethod<String>('listen', {
        'locale': language == 'es' ? 'es-419' : 'en-US',
        'prompt': prompt,
      });
      final trimmed = text?.trim();
      return trimmed == null || trimmed.isEmpty ? null : trimmed;
    } on PlatformException catch (e) {
      if (e.code == 'unavailable') throw const VoiceUnavailable();
      rethrow;
    } on MissingPluginException {
      throw const VoiceUnavailable();
    }
  }
}

class VoiceUnavailable implements Exception {
  const VoiceUnavailable();
}
