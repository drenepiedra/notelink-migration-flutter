import 'dart:ffi';

import 'package:ffi/ffi.dart';

// The library of native/tinyasr/desktop. hook/build.dart adds it to the app
// under the name of this file, which is where @Native looks for it.

@Native<Pointer<Void> Function(Pointer<Utf8>, Pointer<Utf8>)>(symbol: 'nl_load')
external Pointer<Void> loadModels(Pointer<Utf8> asr, Pointer<Utf8> vad);

@Native<Void Function(Pointer<Void>)>(symbol: 'nl_free')
external void freeModels(Pointer<Void> models);

@Native<Pointer<Void> Function(Pointer<Void>, Pointer<Utf8>)>(symbol: 'nl_session')
external Pointer<Void> openSession(Pointer<Void> models, Pointer<Utf8> language);

@Native<Pointer<Utf8> Function(Pointer<Void>, Pointer<Float>, Int32)>(symbol: 'nl_push')
external Pointer<Utf8> pushSession(Pointer<Void> session, Pointer<Float> pcm, int count);

@Native<Void Function(Pointer<Void>)>(symbol: 'nl_session_free')
external void freeSession(Pointer<Void> session);

@Native<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Float>, Int32)>(symbol: 'nl_transcribe')
external Pointer<Utf8> transcribe(Pointer<Void> models, Pointer<Utf8> language, Pointer<Float> pcm, int count);

@Native<Void Function(Pointer<Utf8>)>(symbol: 'nl_string_free')
external void freeString(Pointer<Utf8> text);

@Native<Pointer<Void> Function()>(symbol: 'nl_mic_open')
external Pointer<Void> openMicrophone();

@Native<Int32 Function(Pointer<Void>, Pointer<Float>, Int32)>(symbol: 'nl_mic_read')
external int readMicrophone(Pointer<Void> microphone, Pointer<Float> pcm, int max);

@Native<Void Function(Pointer<Void>)>(symbol: 'nl_mic_close')
external void closeMicrophone(Pointer<Void> microphone);

/// False when the app was built without the library.
bool get hasTinyAsr {
  try {
    freeString(nullptr);
    return true;
  } on ArgumentError {
    return false;
  }
}
