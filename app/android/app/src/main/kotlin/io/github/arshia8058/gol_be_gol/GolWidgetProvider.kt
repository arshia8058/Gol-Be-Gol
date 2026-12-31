package io.github.arshia8058.gol_be_gol

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

/**
 * Home-screen widget: up to 3 live/next favorite matches.
 * Data is written from Flutter via the home_widget plugin into the
 * "HomeWidgetPreferences" SharedPreferences file (see widget_sync.dart),
 * refreshed by the foreground app and the WorkManager background check.
 * Tapping the widget opens the app.
 */
class GolWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.gol_widget)
            views.setTextViewText(
                R.id.widget_title,
                prefs.getString("widget_title", "گل‌به‌گل")
            )
            val lineIds = intArrayOf(R.id.widget_line1, R.id.widget_line2, R.id.widget_line3)
            for ((index, viewId) in lineIds.withIndex()) {
                val line = prefs.getString("line${index + 1}", "") ?: ""
                views.setTextViewText(viewId, line)
                views.setViewVisibility(viewId, if (line.isEmpty()) View.GONE else View.VISIBLE)
            }
            val updated = prefs.getString("widget_updated", "") ?: ""
            views.setTextViewText(R.id.widget_updated, updated)
            views.setViewVisibility(
                R.id.widget_updated,
                if (updated.isEmpty()) View.GONE else View.VISIBLE
            )

            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pending = PendingIntent.getActivity(
                context, id, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
