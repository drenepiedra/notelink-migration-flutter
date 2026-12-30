package com.dannstone.notelink

/** The TinyASR speech recognizer (native/tinyasr). Call it from one thread. */
object TinyAsr {
    private val loaded = runCatching { System.loadLibrary("notelink_asr") }.isSuccess

    /** False on a processor the library was not built for. */
    val isAvailable: Boolean get() = loaded

    external fun nativeLoad(asr: String, vad: String): Long
    external fun nativeFree(models: Long)
    external fun nativeSession(models: Long, lang: String): Long
    external fun nativePush(session: Long, pcm: FloatArray, n: Int): ByteArray?
    external fun nativeSessionFree(session: Long)
    external fun nativeTranscribe(models: Long, lang: String, pcm: FloatArray, n: Int): ByteArray?
}
