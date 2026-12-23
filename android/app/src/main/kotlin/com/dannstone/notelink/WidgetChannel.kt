package com.dannstone.notelink

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Dart side: lib/services/home_widget.dart */
object WidgetChannel {
    private const val NAME = "notelink/widget"

    /** Set while the app is open, so it takes new expenses right away. */
    private var app: MethodChannel? = null

    fun attachApp(messenger: BinaryMessenger, context: Context) {
        app = create(messenger, context) {}
    }

    fun detachApp() {
        app = null
    }

    /** Tells whoever can compute the totals that the inbox has something new. */
    fun inboxChanged(context: Context) {
        val open = app
        if (open != null) open.invokeMethod("inbox", null) else refreshInBackground(context.applicationContext)
    }

    private fun refreshInBackground(context: Context) {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(context)
        loader.ensureInitializationComplete(context, null)
        val engine = FlutterEngine(context)
        val handler = Handler(Looper.getMainLooper())
        var alive = true
        val finish = Runnable {
            if (alive) {
                alive = false
                engine.destroy()
            }
        }
        // Posted, so the answer to "done" leaves before the engine goes away.
        create(engine.dartExecutor.binaryMessenger, context) { handler.post(finish) }
        engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "widgetMain"))
        handler.postDelayed(finish, 30_000)
    }

    private fun create(messenger: BinaryMessenger, context: Context, onDone: () -> Unit): MethodChannel {
        val channel = MethodChannel(messenger, NAME)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    WidgetData(context).save(call.arguments as Map<*, *>)
                    ExpenseWidget.refresh(context)
                    result.success(null)
                }
                "peek" -> result.success(WidgetData(context).peekInbox())
                "ack" -> {
                    WidgetData(context).acknowledge((call.arguments as List<*>).map { it.toString() })
                    result.success(null)
                }
                "pin" -> result.success(pin(context))
                "done" -> {
                    result.success(null)
                    onDone()
                }
                else -> result.notImplemented()
            }
        }
        return channel
    }

    private fun pin(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val manager = AppWidgetManager.getInstance(context) ?: return false
        if (!manager.isRequestPinAppWidgetSupported) return false
        return manager.requestPinAppWidget(ComponentName(context, ExpenseWidget::class.java), null, null)
    }
}
