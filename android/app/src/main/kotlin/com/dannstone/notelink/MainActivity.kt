package com.dannstone.notelink

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingVoice: MethodChannel.Result? = null
    private var dictation: Dictation? = null
    private var sheetReader: SheetReader? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        WidgetChannel.attachApp(flutterEngine.dartExecutor.binaryMessenger, applicationContext)
        dictation = Dictation(this, flutterEngine.dartExecutor.binaryMessenger)
        sheetReader = SheetReader(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, VOICE_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method != "listen") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            // The system recognizer dialog records the audio itself, so the
            // app needs no RECORD_AUDIO permission.
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
                call.argument<String>("locale")?.let { putExtra(RecognizerIntent.EXTRA_LANGUAGE, it) }
                call.argument<String>("prompt")?.let { putExtra(RecognizerIntent.EXTRA_PROMPT, it) }
            }
            pendingVoice?.success(null)
            pendingVoice = result
            try {
                startActivityForResult(intent, VOICE_REQUEST)
            } catch (e: ActivityNotFoundException) {
                pendingVoice = null
                result.error("unavailable", "No speech recognizer", null)
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        WidgetChannel.detachApp()
        dictation?.dispose()
        dictation = null
        sheetReader?.dispose()
        sheetReader = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (dictation?.onPermissionResult(requestCode, grantResults) == true) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onStop() {
        dictation?.onBackground()
        super.onStop()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == VOICE_REQUEST) {
            val text = if (resultCode == Activity.RESULT_OK) {
                data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
            } else {
                null
            }
            pendingVoice?.success(text)
            pendingVoice = null
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    companion object {
        private const val VOICE_CHANNEL = "notelink/voice"
        private const val VOICE_REQUEST = 4721
    }
}
