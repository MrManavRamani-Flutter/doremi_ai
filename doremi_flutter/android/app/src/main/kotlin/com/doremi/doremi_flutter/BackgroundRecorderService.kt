package com.doremi.doremi_flutter

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.MediaRecorder
import android.os.Build
import android.os.Environment
import android.os.IBinder
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class BackgroundRecorderService : Service() {

    companion object {
        const val CHANNEL_ID = "royalpixel_bg_recorder"
        const val NOTIF_ID = 3601
        const val ACTION_START = "com.doremi.doremi_flutter.REC_START"
        const val ACTION_STOP = "com.doremi.doremi_flutter.REC_STOP"
        const val ACTION_PAUSE_RESUME = "com.doremi.doremi_flutter.REC_PAUSE_RESUME"
        const val EXTRA_TAG = "rec_tag"

        @Volatile var isRecording: Boolean = false
        @Volatile var isPaused: Boolean = false
        @Volatile var currentFilePath: String? = null
        @Volatile var startTimeMs: Long = 0L
        @Volatile var currentTag: String = "Manual"
        @Volatile var lastSavedPath: String? = null
        @Volatile var lastError: String? = null
    }

    private var recorder: MediaRecorder? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopRecordingInternal()
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_PAUSE_RESUME -> {
                togglePauseResume()
                updateNotification()
                return START_STICKY
            }
            else -> {
                val tag = intent?.getStringExtra(EXTRA_TAG) ?: "Call_Voice"
                if (!isRecording) {
                    startRecordingInternal(tag)
                }
                return START_STICKY
            }
        }
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Intentionally do NOT stopSelf(): keeps foreground recording alive when app UI is closed
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        stopRecordingInternal()
        super.onDestroy()
    }

    private fun resolveOutputFile(tag: String): File {
        val safeTag = tag.replace(Regex("[^a-zA-Z0-9_+-]"), "_").take(28).ifEmpty { "Rec" }
        val stamp = SimpleDateFormat("yyyyMMdd_HHmmss", Locale.getDefault()).format(Date())
        val fileName = "RP36_${stamp}_${safeTag}.m4a"

        val publicBase = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_RECORDINGS), "RoyalPixel36_Calls")
        if (publicBase.exists() || publicBase.mkdirs()) {
            if (publicBase.canWrite()) {
                return File(publicBase, fileName)
            }
        }
        val appDir = File(getExternalFilesDir(Environment.DIRECTORY_RECORDINGS) ?: filesDir, "RoyalPixel36_Calls")
        if (!appDir.exists()) appDir.mkdirs()
        return File(appDir, fileName)
    }

    private fun startRecordingInternal(tag: String) {
        lastError = null
        val outFile = resolveOutputFile(tag)
        val notif = buildNotification("Recording Audio: $tag", false)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
            } else {
                startForeground(NOTIF_ID, notif)
            }
        } catch (e: Exception) {
            lastError = "Foreground service start blocked: ${e.message}"
            stopSelf()
            return
        }

        val mr = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            MediaRecorder(this)
        } else {
            @Suppress("DEPRECATION")
            MediaRecorder()
        }

        val sourcesToTry = listOf(
            MediaRecorder.AudioSource.VOICE_COMMUNICATION,
            MediaRecorder.AudioSource.MIC
        )

        var started = false
        for (src in sourcesToTry) {
            try {
                mr.reset()
                mr.setAudioSource(src)
                mr.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                mr.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                mr.setAudioEncodingBitRate(128000)
                mr.setAudioSamplingRate(44100)
                mr.setOutputFile(outFile.absolutePath)
                mr.prepare()
                mr.start()
                started = true
                break
            } catch (e: Exception) {
                lastError = e.message
            }
        }

        if (started) {
            recorder = mr
            isRecording = true
            isPaused = false
            currentTag = tag
            currentFilePath = outFile.absolutePath
            startTimeMs = System.currentTimeMillis()
            updateNotification()
        } else {
            try { mr.release() } catch (_: Exception) {}
            isRecording = false
            isPaused = false
            currentFilePath = null
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }
    }

    private fun togglePauseResume() {
        val mr = recorder ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return
        try {
            if (isPaused) {
                mr.resume()
                isPaused = false
            } else {
                mr.pause()
                isPaused = true
            }
        } catch (_: Exception) {}
    }

    private fun stopRecordingInternal() {
        try {
            recorder?.apply {
                try { stop() } catch (_: Exception) {}
                try { reset() } catch (_: Exception) {}
                try { release() } catch (_: Exception) {}
            }
        } catch (_: Exception) {}
        recorder = null
        if (currentFilePath != null && File(currentFilePath!!).exists()) {
            lastSavedPath = currentFilePath
        }
        isRecording = false
        isPaused = false
        currentFilePath = null
        startTimeMs = 0L
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (_: Exception) {}
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val ch = NotificationChannel(
                CHANNEL_ID,
                "Background Call & Audio Recorder",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Keeps RoyalPixel 36 audio recording active when the app closes"
            }
            mgr.createNotificationChannel(ch)
        }
    }

    private fun updateNotification() {
        val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val title = if (isPaused) "Recording Paused ($currentTag)" else "Recording Active ($currentTag)"
        mgr.notify(NOTIF_ID, buildNotification(title, isPaused))
    }

    private fun buildNotification(title: String, paused: Boolean): Notification {
        val openIntent = PendingIntent.getActivity(
            this,
            301,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val pauseIntent = PendingIntent.getService(
            this,
            302,
            Intent(this, BackgroundRecorderService::class.java).apply {
                action = ACTION_PAUSE_RESUME
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val stopIntent = PendingIntent.getService(
            this,
            303,
            Intent(this, BackgroundRecorderService::class.java).apply {
                action = ACTION_STOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        return builder
            .setContentTitle(title)
            .setContentText("Recording continues even if RoyalPixel 36 is closed")
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setOngoing(true)
            .setContentIntent(openIntent)
            .addAction(
                Notification.Action.Builder(
                    null,
                    if (paused) "Resume" else "Pause",
                    pauseIntent
                ).build()
            )
            .addAction(
                Notification.Action.Builder(
                    null,
                    "Stop & Save",
                    stopIntent
                ).build()
            )
            .build()
    }
}

