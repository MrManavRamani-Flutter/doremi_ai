package com.doremi.doremi_flutter

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.BatteryManager
import android.os.Environment
import android.os.StatFs
import android.speech.tts.TextToSpeech
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class DoremiWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_BATTERY = "com.doremi.doremi_flutter.WIDGET_BATTERY"
        const val ACTION_CHECK = "com.doremi.doremi_flutter.WIDGET_CHECK"
        const val ACTION_STOP = "com.doremi.doremi_flutter.WIDGET_STOP"
        const val ACTION_REFRESH = "com.doremi.doremi_flutter.WIDGET_REFRESH"
        private var tts: TextToSpeech? = null

        fun refreshAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, DoremiWidgetProvider::class.java))
            if (ids.isEmpty()) return
            val bm = context.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
            val pct = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
            val charging = bm.isCharging
            val time = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date())
            val statusText = "Bat: $pct%${if (charging) " ⚡" else ""} • $time"
            for (id in ids) {
                updateWidgetView(context, manager, id, statusText)
            }
        }

        private fun updateWidgetView(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            statusText: String
        ) {
            val prefs = context.getSharedPreferences("widget_prefs", Context.MODE_PRIVATE)
            val bgColor = prefs.getInt("bg_color", 0xFF181826.toInt())
            val accentColor = prefs.getInt("accent_color", 0xFF10B981.toInt())
            val customTitle = prefs.getString("title", "RoyalPixel 36") ?: "RoyalPixel 36"

            val views = RemoteViews(context.packageName, R.layout.doremi_widget)
            views.setInt(R.id.widget_root, "setBackgroundColor", bgColor)
            views.setTextViewText(R.id.widget_title, customTitle)
            views.setTextViewText(R.id.widget_status, statusText)
            views.setTextColor(R.id.widget_status, accentColor)

            views.setOnClickPendingIntent(R.id.btn_speak, createActivityIntent(context, "speak", 101))
            views.setOnClickPendingIntent(R.id.btn_battery, createBroadcastIntent(context, ACTION_BATTERY, 102))
            views.setOnClickPendingIntent(R.id.btn_check, createBroadcastIntent(context, ACTION_CHECK, 103))
            views.setOnClickPendingIntent(R.id.btn_stop, createBroadcastIntent(context, ACTION_STOP, 104))

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun createActivityIntent(context: Context, action: String, requestCode: Int): PendingIntent {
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

        private fun createBroadcastIntent(context: Context, action: String, requestCode: Int): PendingIntent {
            val intent = Intent(context, DoremiWidgetProvider::class.java).apply {
                this.action = action
            }
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        refreshAllWidgets(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action ?: return
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, DoremiWidgetProvider::class.java))

        when (action) {
            ACTION_REFRESH, Intent.ACTION_POWER_CONNECTED, Intent.ACTION_POWER_DISCONNECTED -> {
                refreshAllWidgets(context)
            }
            ACTION_BATTERY -> {
                val bm = context.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                val pct = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                val charging = bm.isCharging
                val msg = if (charging) "Battery $pct% ⚡ Charging" else "Battery $pct%"
                for (id in ids) updateWidgetView(context, manager, id, msg)
                speakInBackground(context, "Your battery is at $pct percent${if (charging) ", and charging" else ""}.")
            }
            ACTION_CHECK -> {
                val bm = context.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                val pct = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                val netOk = isNetworkAvailable(context)
                val freeGb = getFreeStorageGb()
                val msg = "Bat $pct% | ${if (netOk) "Net OK" else "Offline"} | ${freeGb}GB"
                for (id in ids) updateWidgetView(context, manager, id, msg)
                speakInBackground(context, "Device check complete. Battery $pct percent, network is ${if (netOk) "connected" else "offline"}, and $freeGb gigabytes storage free.")
            }
            ACTION_STOP -> {
                tts?.stop()
                refreshAllWidgets(context)
            }
        }
    }

    private fun isNetworkAvailable(context: Context): Boolean {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val net = cm.activeNetwork ?: return false
        val caps = cm.getNetworkCapabilities(net) ?: return false
        return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
    }

    private fun getFreeStorageGb(): Long {
        val stat = StatFs(Environment.getDataDirectory().path)
        return (stat.availableBlocksLong * stat.blockSizeLong) / (1024 * 1024 * 1024)
    }

    private fun speakInBackground(context: Context, text: String) {
        if (tts == null) {
            tts = TextToSpeech(context.applicationContext) { status ->
                if (status == TextToSpeech.SUCCESS) {
                    tts?.language = Locale.Builder().setLanguage("en").setRegion("IN").build()
                    tts?.setPitch(1.06f)
                    tts?.setSpeechRate(0.95f)
                    tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "widget_tts")
                }
            }
        } else {
            tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "widget_tts")
        }
    }
}
