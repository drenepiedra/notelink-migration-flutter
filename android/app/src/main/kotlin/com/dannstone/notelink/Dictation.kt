package com.dannstone.notelink

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.sqrt

/**
 * Offline dictation: records the microphone, shows the words as they come and,
 * at the end, transcribes the whole recording again (more accurate). The audio
 * only lives in memory. The model files are downloaded by the Dart side.
 */
class Dictation(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "notelink/dictation")
    private val main = Handler(Looper.getMainLooper())

    /** The engine lives on this thread, pinned to the fast cores. */
    private val engine = Executors.newSingleThreadExecutor()
    private var models = 0L

    private var pendingPermission: MethodChannel.Result? = null

    /** Changes when a recording ends, so its late work is dropped. */
    private val turn = AtomicInteger()

    @Volatile private var recording: Recording? = null

    /** The models are loading; the microphone opens right after. */
    private var starting = false
    private var disposed = false

    private class Recording(val turn: Int, val lang: String) {
        val pcm = FloatArray(SAMPLE_RATE * MAX_SECONDS)

        @Volatile var size = 0

        @Volatile var running = true
        lateinit var thread: Thread
    }

    private val unload = Runnable {
        engine.execute {
            if (models != 0L && recording == null) {
                TinyAsr.nativeFree(models)
                models = 0L
            }
        }
    }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                // Outside the backups: 40 MB that can be downloaded again.
                "modelDir" -> result.success(
                    if (TinyAsr.isAvailable) File(activity.noBackupFilesDir, "tinyasr").path else null,
                )
                "permission" -> askPermission(result)
                "start" -> start(call.argument("asr")!!, call.argument("vad")!!, call.argument("lang")!!, result)
                "stop" -> stop(result)
                "cancel" -> {
                    cancel()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun askPermission(result: MethodChannel.Result) {
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        pendingPermission?.success(false)
        pendingPermission = result
        activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), PERMISSION_REQUEST)
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != PERMISSION_REQUEST) return false
        pendingPermission?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        pendingPermission = null
        return true
    }

    private fun start(asr: String, vad: String, lang: String, result: MethodChannel.Result) {
        cancel()
        main.removeCallbacks(unload)
        val rec = Recording(turn.incrementAndGet(), lang)
        starting = true
        engine.execute {
            try {
                if (models == 0L) models = TinyAsr.nativeLoad(asr, vad)
            } catch (e: IllegalStateException) {
                main.post {
                    if (turn.get() == rec.turn) starting = false
                    result.error("model", e.message, null)
                }
                return@execute
            }
            main.post {
                if (turn.get() != rec.turn) {
                    scheduleUnload()
                    result.error("cancelled", null, null)
                } else {
                    starting = false
                    try {
                        record(rec)
                        result.success(null)
                    } catch (e: RuntimeException) {
                        scheduleUnload()
                        result.error("microphone", e.message, null)
                    }
                }
            }
        }
    }

    @SuppressLint("MissingPermission") // Dart asks for it right before.
    private fun record(rec: Recording) {
        val min = AudioRecord.getMinBufferSize(SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val mic = AudioRecord(
            MediaRecorder.AudioSource.VOICE_RECOGNITION,
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            maxOf(min, SAMPLE_RATE * 2),
        )
        if (mic.state != AudioRecord.STATE_INITIALIZED) {
            mic.release()
            throw IllegalStateException("The microphone is not available")
        }
        try {
            mic.startRecording()
            engine.execute { openSession(rec) }
            rec.thread = Thread({ listen(rec, mic) }, "dictation")
        } catch (e: RuntimeException) {
            mic.release()
            throw e
        }
        recording = rec
        rec.thread.start()
    }

    private fun listen(rec: Recording, mic: AudioRecord) {
        val chunk = ShortArray(SAMPLE_RATE / 10)
        try {
            while (rec.running && rec.size + chunk.size <= rec.pcm.size) {
                val n = mic.read(chunk, 0, chunk.size)
                if (n < 0) {
                    send(rec, "failed", null)
                    return
                }
                var energy = 0.0
                for (i in 0 until n) {
                    val v = chunk[i] / 32768f
                    rec.pcm[rec.size + i] = v
                    energy += v * v
                }
                rec.size += n
                if (n > 0) send(rec, "level", sqrt(energy / n))
                // Refused if the app closed in the meantime.
                runCatching { engine.execute { pushSession(rec) } }
            }
        } finally {
            runCatching { mic.stop() }
            mic.release()
        }
        if (rec.running) send(rec, "full", null)
    }

    // Live words, on the engine thread. A phone that can't keep up skips to
    // the final pass, which hears the whole recording anyway.
    private var session = 0L
    private var sessionTurn = 0
    private var pushed = 0

    private fun openSession(rec: Recording) {
        closeSession()
        if (!rec.running || models == 0L) return
        session = runCatching { TinyAsr.nativeSession(models, rec.lang) }.getOrDefault(0L)
        sessionTurn = rec.turn
        pushed = 0
    }

    private fun pushSession(rec: Recording) {
        // In short steps, so "Done" never waits for a long backlog.
        while (rec.running && session != 0L && sessionTurn == rec.turn && pushed < rec.size) {
            val end = minOf(rec.size, pushed + SAMPLE_RATE / 5)
            val pcm = rec.pcm.copyOfRange(pushed, end)
            pushed = end
            val events = TinyAsr.nativePush(session, pcm, pcm.size)?.decodeToString() ?: return
            if (events != "[]") send(rec, "words", events)
        }
    }

    private fun closeSession() {
        if (session != 0L) TinyAsr.nativeSessionFree(session)
        session = 0L
    }

    private fun send(rec: Recording, method: String, value: Any?) {
        main.post { if (turn.get() == rec.turn && recording === rec) channel.invokeMethod(method, value) }
    }

    private fun end(): Recording? {
        // Also stops a start that is still loading the models.
        starting = false
        turn.incrementAndGet()
        val rec = recording ?: return null
        rec.running = false
        recording = null
        engine.execute { closeSession() }
        return rec
    }

    private fun stop(result: MethodChannel.Result) {
        val rec = end()
        if (rec == null) {
            result.success(null)
            return
        }
        engine.execute {
            rec.thread.join(1000)
            // Half a second of silence, so the last word is not cut short.
            val n = minOf(rec.size + SAMPLE_RATE / 2, rec.pcm.size)
            val json = runCatching { TinyAsr.nativeTranscribe(models, rec.lang, rec.pcm, n)?.decodeToString() }
            main.post {
                scheduleUnload()
                json.fold({ result.success(it) }, { result.error("engine", it.message, null) })
            }
        }
    }

    private fun cancel() {
        if (end() != null) scheduleUnload()
    }

    /** The app went to the background: never keep listening from there. */
    fun onBackground() {
        if (recording == null && !starting) return
        cancel()
        channel.invokeMethod("cancelled", null)
    }

    /** The model takes about 100 MB: free it when nobody dictates for a while. */
    private fun scheduleUnload() {
        if (disposed) return
        main.removeCallbacks(unload)
        main.postDelayed(unload, 60_000)
    }

    fun dispose() {
        disposed = true
        channel.setMethodCallHandler(null)
        end()
        main.removeCallbacks(unload)
        engine.execute {
            closeSession()
            if (models != 0L) TinyAsr.nativeFree(models)
            models = 0L
        }
        engine.shutdown()
    }

    companion object {
        private const val SAMPLE_RATE = 16000
        private const val MAX_SECONDS = 60
        private const val PERMISSION_REQUEST = 4722
    }
}
