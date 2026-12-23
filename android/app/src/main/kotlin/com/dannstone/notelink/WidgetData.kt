package com.dannstone.notelink

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

/**
 * What the home screen widget shows (texts and colors sent by the app) and the
 * inbox of expenses written on it that the app has not taken yet.
 */
class WidgetData(private val context: Context) {
    private val prefs = context.getSharedPreferences("notelink_widget", Context.MODE_PRIVATE)
    private val state: JSONObject = prefs.getString(STATE, null)?.let { runCatching { JSONObject(it) }.getOrNull() } ?: JSONObject()

    fun save(values: Map<*, *>) {
        prefs.edit().putString(STATE, JSONObject(values).toString()).apply()
    }

    private fun text(key: String, fallback: Int): String =
        state.optString(key).ifEmpty { context.getString(fallback) }

    private fun color(key: String, fallback: Long): Int = state.optLong(key, fallback).toInt()

    private fun amount(group: String, pattern: String): String {
        val key = SimpleDateFormat(pattern, Locale.US).format(Date())
        return state.optJSONObject(group)?.optString(key)?.ifEmpty { null } ?: state.optString("zero", "0")
    }

    val spentToday get() = text("spentToday", R.string.widget_spent_today)
    val today get() = amount("days", "yyyy-MM-dd")
    val month: String
        get() {
            val locale = Locale.forLanguageTag(state.optString("language").ifEmpty { Locale.getDefault().language })
            val name = SimpleDateFormat("LLLL", locale).format(Date()).replaceFirstChar { it.titlecase(locale) }
            return "$name · ${amount("months", "yyyy-MM")}"
        }

    val add get() = text("add", R.string.widget_add)
    val hint get() = text("hint", R.string.widget_hint)
    val save get() = text("save", R.string.widget_save)
    val cancel get() = text("cancel", R.string.widget_cancel)
    val target get() = state.optString("target")
    val saved get() = text("saved", R.string.widget_saved)

    val bg get() = color("bg", 0xFFEFF1F5)
    val field get() = color("field", 0xFFE6E9EF)
    val textColor get() = color("text", 0xFF4C4F69)
    val secondary get() = color("secondary", 0xFF6C6F85)
    val accent get() = color("accent", 0xFF8839EF)
    val onAccent get() = color("onAccent", 0xFFFFFFFF)

    fun addToInbox(text: String) = synchronized(LOCK) {
        val item = JSONObject()
            .put("id", "widget_${UUID.randomUUID()}")
            .put("text", text)
            .put("at", System.currentTimeMillis())
        // commit(): the app or the widget may read it right after this.
        prefs.edit().putString(INBOX, inbox().put(item).toString()).commit()
    }

    fun peekInbox(): List<Map<String, Any>> = synchronized(LOCK) {
        val items = inbox()
        (0 until items.length()).map {
            val item = items.getJSONObject(it)
            mapOf("id" to item.getString("id"), "text" to item.getString("text"), "at" to item.getLong("at"))
        }
    }

    /** Removes the expenses the app already saved in the notes. */
    fun acknowledge(ids: List<String>) = synchronized(LOCK) {
        val items = inbox()
        val left = JSONArray()
        for (i in 0 until items.length()) {
            val item = items.getJSONObject(i)
            if (item.getString("id") !in ids) left.put(item)
        }
        prefs.edit().putString(INBOX, left.toString()).commit()
    }

    private fun inbox(): JSONArray =
        prefs.getString(INBOX, null)?.let { runCatching { JSONArray(it) }.getOrNull() } ?: JSONArray()

    companion object {
        private const val STATE = "state"
        private const val INBOX = "inbox"
        private val LOCK = Any()
    }
}
