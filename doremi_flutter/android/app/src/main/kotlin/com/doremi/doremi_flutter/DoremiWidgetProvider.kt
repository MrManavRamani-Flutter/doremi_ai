package com.doremi.doremi_flutter

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class DoremiWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.doremi_widget)

            views.setOnClickPendingIntent(
                R.id.btn_speak,
                createActionIntent(context, "speak", 101)
            )
            views.setOnClickPendingIntent(
                R.id.btn_battery,
                createActionIntent(context, "battery", 102)
            )
            views.setOnClickPendingIntent(
                R.id.btn_check,
                createActionIntent(context, "check", 103)
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    private fun createActionIntent(
        context: Context,
        action: String,
        requestCode: Int
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("widget_action", action)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}

