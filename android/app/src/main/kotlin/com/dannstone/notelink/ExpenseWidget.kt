package com.dannstone.notelink

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/** Home screen widget: what was spent today and a button to add an expense. */
class ExpenseWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { manager.updateAppWidget(it, views(context)) }
    }

    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            manager.updateAppWidget(ComponentName(context, ExpenseWidget::class.java), views(context))
        }

        private fun views(context: Context): RemoteViews {
            val data = WidgetData(context)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            val open = Intent(context, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val add = Intent(context, QuickAddActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
            return RemoteViews(context.packageName, R.layout.widget_expense).apply {
                setInt(R.id.widget_background, "setColorFilter", data.bg)
                setInt(R.id.widget_add_background, "setColorFilter", data.accent)
                setInt(R.id.widget_add_icon, "setColorFilter", data.onAccent)
                setTextViewText(R.id.widget_label, data.spentToday)
                setTextViewText(R.id.widget_amount, data.today)
                setTextViewText(R.id.widget_month, data.month)
                setTextColor(R.id.widget_label, data.secondary)
                setTextColor(R.id.widget_amount, data.textColor)
                setTextColor(R.id.widget_month, data.secondary)
                setContentDescription(R.id.widget_add, data.add)
                setOnClickPendingIntent(R.id.widget_root, PendingIntent.getActivity(context, 1, open, flags))
                setOnClickPendingIntent(R.id.widget_add, PendingIntent.getActivity(context, 2, add, flags))
            }
        }
    }
}
