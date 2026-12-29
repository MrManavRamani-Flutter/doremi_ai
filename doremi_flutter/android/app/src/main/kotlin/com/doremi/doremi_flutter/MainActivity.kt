package com.doremi.doremi_flutter

import android.app.ActivityManager
import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.appwidget.AppWidgetManager
import android.bluetooth.BluetoothManager
import android.content.ComponentName
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.hardware.Sensor
import android.hardware.SensorManager
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.MediaMetadataRetriever
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.os.Process
import android.os.StatFs
import android.os.StrictMode
import android.os.Vibrator
import android.provider.CalendarContract
import android.provider.CallLog
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.security.MessageDigest
import java.util.Calendar
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val widgetChannelName = "com.doremi.doremi_flutter/widget"
    private val deviceChannelName = "com.doremi.doremi_flutter/device"
    private val whatsappChannelName = "com.doremi.doremi_flutter/whatsapp_vault"
    private val socialChannelName = "com.doremi.doremi_flutter/social_vault"
    private val thumbExecutor = Executors.newFixedThreadPool(2)
    private lateinit var whatsappVault: WhatsAppVaultManager
    private lateinit var socialVault: SocialVaultManager
    private var pendingAction: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingAction = intent?.getStringExtra("widget_action")
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = intent.getStringExtra("widget_action")
        if (action != null) {
            pendingAction = action
            flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
                MethodChannel(messenger, widgetChannelName).invokeMethod("onWidgetAction", action)
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        whatsappVault = WhatsAppVaultManager(this)
        socialVault = SocialVaultManager(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, socialChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "detectSourcePaths" -> {
                        Thread {
                            val data = socialVault.detectSourcePaths()
                            runOnUiThread { result.success(data) }
                        }.start()
                    }
                    "getVaultStatus" -> {
                        Thread {
                            val data = socialVault.getVaultStatus()
                            runOnUiThread { result.success(data) }
                        }.start()
                    }
                    "listVaultItems" -> {
                        Thread {
                            val data = socialVault.listVaultItems()
                            runOnUiThread { result.success(data) }
                        }.start()
                    }
                    "startSync" -> {
                        result.success(socialVault.startSync())
                    }
                    "cancelSync" -> {
                        result.success(socialVault.cancelSync())
                    }
                    "deleteVaultItems" -> {
                        val ids = call.argument<List<String>>("ids") ?: emptyList()
                        Thread {
                            val data = socialVault.deleteVaultItems(ids)
                            runOnUiThread { result.success(data) }
                        }.start()
                    }
                    "clearTombstones" -> {
                        Thread {
                            val count = socialVault.clearTombstones()
                            runOnUiThread { result.success(count) }
                        }.start()
                    }
                    "getVaultRootPath" -> {
                        result.success(socialVault.getVaultRootPath())
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, whatsappChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "detectSourcePaths" -> {
                        Thread {
                            val data = whatsappVault.detectSourcePaths()
                            runOnUiThread { result.success(data) }
                        }.start()
                    }
                    "getVaultStatus" -> {
                        Thread {
                            val data = whatsappVault.getVaultStatus()
                            runOnUiThread { result.success(data) }
                        }.start()
                    }
                    "listVaultItems" -> {
                        Thread {
                            val data = whatsappVault.listVaultItems()
                            runOnUiThread { result.success(data) }
                        }.start()
                    }
                    "startSync" -> {
                        val rawSources = call.argument<List<Map<String, Any>>>("sources") ?: emptyList()
                        val sources = rawSources.map { m ->
                            mapOf(
                                "path" to (m["path"]?.toString() ?: ""),
                                "prefix" to (m["prefix"]?.toString() ?: ""),
                                "label" to (m["label"]?.toString() ?: "WhatsApp")
                            )
                        }
                        result.success(whatsappVault.startSync(sources))
                    }
                    "cancelSync" -> {
                        result.success(whatsappVault.cancelSync())
                    }
                    "deleteVaultItems" -> {
                        val ids = call.argument<List<String>>("ids") ?: emptyList()
                        Thread {
                            val data = whatsappVault.deleteVaultItems(ids)
                            runOnUiThread { result.success(data) }
                        }.start()
                    }
                    "clearTombstones" -> {
                        Thread {
                            val count = whatsappVault.clearTombstones()
                            runOnUiThread { result.success(count) }
                        }.start()
                    }
                    "getVaultRootPath" -> {
                        result.success(whatsappVault.getVaultRootPath())
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, widgetChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialAction" -> {
                        result.success(pendingAction)
                        pendingAction = null
                    }
                    "refreshWidget" -> {
                        DoremiWidgetProvider.refreshAllWidgets(this)
                        result.success(true)
                    }
                    "pinWidget" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val appWidgetManager = AppWidgetManager.getInstance(this)
                            val provider = ComponentName(this, DoremiWidgetProvider::class.java)
                            if (appWidgetManager.isRequestPinAppWidgetSupported) {
                                appWidgetManager.requestPinAppWidget(provider, null, null)
                                result.success(true)
                            } else {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    }
                    "scheduleNativeAlarm" -> {
                        val id = call.argument<String>("id") ?: ""
                        val hour = call.argument<Int>("hour") ?: 7
                        val minute = call.argument<Int>("minute") ?: 0
                        val label = call.argument<String>("label") ?: "Wake up!"
                        val alarmId = id.hashCode()
                        val alarmManager = getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
                        val intent = Intent(this, AlarmReceiver::class.java).apply {
                            putExtra("alarmId", alarmId)
                            putExtra("label", label)
                        }
                        val pending = android.app.PendingIntent.getBroadcast(
                            this,
                            alarmId,
                            intent,
                            android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE
                        )
                        val cal = java.util.Calendar.getInstance().apply {
                            set(java.util.Calendar.HOUR_OF_DAY, hour)
                            set(java.util.Calendar.MINUTE, minute)
                            set(java.util.Calendar.SECOND, 0)
                            set(java.util.Calendar.MILLISECOND, 0)
                            if (timeInMillis <= System.currentTimeMillis()) {
                                add(java.util.Calendar.DAY_OF_YEAR, 1)
                            }
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            alarmManager.setExactAndAllowWhileIdle(
                                android.app.AlarmManager.RTC_WAKEUP,
                                cal.timeInMillis,
                                pending
                            )
                        } else {
                            alarmManager.setExact(
                                android.app.AlarmManager.RTC_WAKEUP,
                                cal.timeInMillis,
                                pending
                            )
                        }
                        result.success(true)
                    }
                    "cancelNativeAlarm" -> {
                        val id = call.argument<String>("id") ?: ""
                        val alarmId = id.hashCode()
                        val alarmManager = getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
                        val intent = Intent(this, AlarmReceiver::class.java)
                        val pending = android.app.PendingIntent.getBroadcast(
                            this,
                            alarmId,
                            intent,
                            android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE
                        )
                        alarmManager.cancel(pending)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, deviceChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPdfPageCount" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.error("ARG", "Missing path", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val pfd = ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY)
                            val renderer = PdfRenderer(pfd)
                            val count = renderer.pageCount
                            renderer.close()
                            pfd.close()
                            result.success(count)
                        } catch (e: Exception) {
                            result.error("PDF", e.message, null)
                        }
                    }
                    "renderPdfPage" -> {
                        val path = call.argument<String>("path")
                        val pageIndex = call.argument<Int>("page") ?: 0
                        if (path == null) {
                            result.error("ARG", "Missing path", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val pfd = ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY)
                            val renderer = PdfRenderer(pfd)
                            if (pageIndex < 0 || pageIndex >= renderer.pageCount) {
                                renderer.close()
                                pfd.close()
                                result.error("PDF", "Page out of range", null)
                                return@setMethodCallHandler
                            }
                            val page = renderer.openPage(pageIndex)
                            val width = (page.width * 2).coerceAtLeast(800)
                            val height = (page.height * 2).coerceAtLeast(1000)
                            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                            val canvas = Canvas(bitmap)
                            canvas.drawColor(Color.WHITE)
                            page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                            page.close()
                            renderer.close()
                            pfd.close()

                            val stream = ByteArrayOutputStream()
                            bitmap.compress(Bitmap.CompressFormat.PNG, 90, stream)
                            bitmap.recycle()
                            result.success(stream.toByteArray())
                        } catch (e: Exception) {
                            result.error("PDF", e.message, null)
                        }
                    }
                    "setTorch" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        try {
                            val camManager = getSystemService(Context.CAMERA_SERVICE) as CameraManager
                            val cameraId = camManager.cameraIdList.firstOrNull()
                            if (cameraId != null) {
                                camManager.setTorchMode(cameraId, enabled)
                                result.success(true)
                            } else {
                                result.success(false)
                            }
                        } catch (e: Exception) {
                            result.error("TORCH", e.message, null)
                        }
                    }
                    "getDeviceNetworkInfo" -> {
                        try {
                            val wifiMgr = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
                            val caps = cm.activeNetwork?.let { cm.getNetworkCapabilities(it) }
                            val btMgr = getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                            val btAdapter = btMgr?.adapter

                            val wifiConnected = caps?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
                            val mobileConnected = caps?.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) == true
                            val hasInternet = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true

                            var pairedCount = 0
                            try {
                                pairedCount = btAdapter?.bondedDevices?.size ?: 0
                            } catch (_: SecurityException) {}

                            result.success(
                                mapOf(
                                    "wifiEnabled" to wifiMgr.isWifiEnabled,
                                    "wifiConnected" to wifiConnected,
                                    "mobileConnected" to mobileConnected,
                                    "hasInternet" to hasInternet,
                                    "bluetoothEnabled" to (btAdapter?.isEnabled == true),
                                    "pairedCount" to pairedCount
                                )
                            )
                        } catch (e: Exception) {
                            result.error("NET", e.message, null)
                        }
                    }
                    "openSystemPanel" -> {
                        val panel = call.argument<String>("panel") ?: "wifi"
                        try {
                            val intent = when (panel) {
                                "wifi" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                    Intent(Settings.Panel.ACTION_WIFI)
                                } else {
                                    Intent(Settings.ACTION_WIFI_SETTINGS)
                                }
                                "internet" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                    Intent(Settings.Panel.ACTION_INTERNET_CONNECTIVITY)
                                } else {
                                    Intent(Settings.ACTION_WIRELESS_SETTINGS)
                                }
                                "bluetooth" -> Intent(Settings.ACTION_BLUETOOTH_SETTINGS)
                                "storage" -> Intent(Settings.ACTION_INTERNAL_STORAGE_SETTINGS)
                                "usage_stats" -> Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
                                "all_files" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                                    Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION).apply {
                                        data = Uri.parse("package:$packageName")
                                    }
                                } else {
                                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                        data = Uri.parse("package:$packageName")
                                    }
                                }
                                else -> Intent(Settings.ACTION_SETTINGS)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("PANEL", e.message, null)
                        }
                    }
                    "hasAllFilesPermission" -> {
                        val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            Environment.isExternalStorageManager()
                        } else {
                            true
                        }
                        result.success(granted)
                    }
                    "listDirectory" -> {
                        val path = call.argument<String>("path") ?: Environment.getExternalStorageDirectory().absolutePath
                        Thread {
                            val hasAllFiles = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                                Environment.isExternalStorageManager()
                            } else {
                                true
                            }
                            val dir = File(path)
                            if (!dir.exists() || !dir.isDirectory) {
                                runOnUiThread {
                                    result.success(mapOf(
                                        "status" to "not_found",
                                        "hasAllFiles" to hasAllFiles,
                                        "entries" to emptyList<Map<String, Any>>()
                                    ))
                                }
                                return@Thread
                            }
                            val files = try { dir.listFiles() } catch (_: Exception) { null }
                            if (files == null) {
                                val st = if (!hasAllFiles) "all_files_required" else "android_restricted"
                                runOnUiThread {
                                    result.success(mapOf(
                                        "status" to st,
                                        "hasAllFiles" to hasAllFiles,
                                        "entries" to emptyList<Map<String, Any>>()
                                    ))
                                }
                                return@Thread
                            }
                            val out = ArrayList<Map<String, Any>>(files.size)
                            for (f in files) {
                                try {
                                    val isDir = f.isDirectory
                                    val fname = f.name
                                    val ext = if (!isDir) f.extension.lowercase() else ""
                                    out.add(
                                        mapOf(
                                            "path" to f.absolutePath,
                                            "name" to fname,
                                            "ext" to ext,
                                            "isDir" to isDir,
                                            "size" to (if (isDir) 0L else f.length()),
                                            "modified" to f.lastModified(),
                                            "isHidden" to fname.startsWith(".")
                                        )
                                    )
                                } catch (_: Exception) {}
                            }
                            runOnUiThread {
                                result.success(mapOf(
                                    "status" to "ok",
                                    "hasAllFiles" to hasAllFiles,
                                    "entries" to out
                                ))
                            }
                        }.start()
                    }
                    "getStorageStats" -> {
                        try {
                            val stat = StatFs(Environment.getDataDirectory().path)
                            val totalBytes = stat.totalBytes
                            val freeBytes = stat.availableBytes
                            val cacheBytes = dirSize(cacheDir) + (externalCacheDir?.let { dirSize(it) } ?: 0L)
                            result.success(
                                mapOf(
                                    "totalBytes" to totalBytes,
                                    "freeBytes" to freeBytes,
                                    "cacheBytes" to cacheBytes
                                )
                            )
                        } catch (e: Exception) {
                            result.error("STORAGE", e.message, null)
                        }
                    }
                    "clearAppCache" -> {
                        try {
                            val freed = clearDir(cacheDir) + (externalCacheDir?.let { clearDir(it) } ?: 0L)
                            result.success(freed)
                        } catch (e: Exception) {
                            result.error("CACHE", e.message, null)
                        }
                    }
                    "scanPhonePhotos" -> {
                        val includeHidden = call.argument<Boolean>("includeHidden") ?: true
                        Thread {
                            val photos = mutableListOf<Map<String, Any>>()
                            val seen = HashSet<String>()
                            val imageExts = setOf("jpg", "jpeg", "png", "webp", "heic", "gif")

                            // 1. Query Android MediaStore
                            try {
                                val projection = arrayOf(
                                    MediaStore.Images.Media.DATA,
                                    MediaStore.Images.Media.DISPLAY_NAME,
                                    MediaStore.Images.Media.SIZE,
                                    MediaStore.Images.Media.DATE_MODIFIED
                                )
                                contentResolver.query(
                                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                                    projection,
                                    null,
                                    null,
                                    "${MediaStore.Images.Media.DATE_MODIFIED} DESC"
                                )?.use { cursor ->
                                    val pathCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media.DATA)
                                    val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media.DISPLAY_NAME)
                                    val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media.SIZE)
                                    while (cursor.moveToNext() && photos.size < 400) {
                                        val p = cursor.getString(pathCol) ?: continue
                                        if (seen.add(p) && File(p).exists()) {
                                            val f = File(p)
                                            val ext = f.extension.lowercase()
                                            if (imageExts.contains(ext) && f.length() > 0) {
                                                val isHidden = p.contains("/.") || f.name.startsWith(".")
                                                photos.add(
                                                    mapOf(
                                                        "path" to p,
                                                        "name" to (cursor.getString(nameCol) ?: f.name),
                                                        "size" to cursor.getLong(sizeCol),
                                                        "modified" to f.lastModified(),
                                                        "hidden" to isHidden
                                                    )
                                                )
                                            }
                                        }
                                    }
                                }
                            } catch (_: Exception) {}

                            // 2. Scan storage directly for hidden folders (.hidden, .nomedia, .thumbnails, etc.)
                            if (includeHidden) {
                                try {
                                    val root = Environment.getExternalStorageDirectory()
                                    scanDirForExt(root, imageExts, photos, seen, maxItems = 800, maxDepth = 7, markHiddenFolders = true)
                                } catch (_: Exception) {}
                            }

                            runOnUiThread { result.success(photos) }
                        }.start()
                    }
                    "scanPhoneFiles" -> {
                        val extsArg = call.argument<List<String>>("extensions")
                            ?: listOf("pdf", "doc", "docx", "ppt", "pptx", "zip", "txt", "csv", "json", "mp3", "wav", "m4a")
                        val extSet = extsArg.map { it.lowercase() }.toSet()
                        Thread {
                            val filesList = mutableListOf<Map<String, Any>>()
                            val seen = HashSet<String>()
                            // 1. Scan directory tree (works for all folders when MANAGE_EXTERNAL_STORAGE is granted)
                            try {
                                val root = Environment.getExternalStorageDirectory()
                                scanDirForExt(root, extSet, filesList, seen, maxItems = 700, maxDepth = 7, markHiddenFolders = false)
                            } catch (_: Exception) {}
                            // 2. Also query MediaStore.Files for indexed documents/archives
                            try {
                                val uri = MediaStore.Files.getContentUri("external")
                                val projection = arrayOf(
                                    MediaStore.Files.FileColumns.DATA,
                                    MediaStore.Files.FileColumns.DISPLAY_NAME,
                                    MediaStore.Files.FileColumns.SIZE
                                )
                                contentResolver.query(
                                    uri,
                                    projection,
                                    null,
                                    null,
                                    "${MediaStore.Files.FileColumns.DATE_MODIFIED} DESC"
                                )?.use { cursor ->
                                    val pathCol = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DATA)
                                    val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DISPLAY_NAME)
                                    val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.SIZE)
                                    while (cursor.moveToNext() && filesList.size < 600) {
                                        val p = cursor.getString(pathCol) ?: continue
                                        val ext = File(p).extension.lowercase()
                                        if (extSet.contains(ext) && seen.add(p) && File(p).exists()) {
                                            val f = File(p)
                                            filesList.add(
                                                mapOf(
                                                    "path" to p,
                                                    "name" to (cursor.getString(nameCol) ?: f.name),
                                                    "size" to cursor.getLong(sizeCol),
                                                    "modified" to f.lastModified(),
                                                    "hidden" to p.contains("/.")
                                                )
                                            )
                                        }
                                    }
                                }
                            } catch (_: Exception) {}
                            runOnUiThread { result.success(filesList) }
                        }.start()
                    }
                    "scanPhoneAudio" -> {
                        Thread {
                            val list = mutableListOf<Map<String, Any>>()
                            val seen = HashSet<String>()
                            val audioExts = setOf("mp3", "wav", "m4a", "aac", "ogg", "flac", "opus", "wma", "amr", "mid")
                            try {
                                val projection = arrayOf(
                                    MediaStore.Audio.Media.DATA,
                                    MediaStore.Audio.Media.DISPLAY_NAME,
                                    MediaStore.Audio.Media.SIZE
                                )
                                contentResolver.query(
                                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                                    projection,
                                    null,
                                    null,
                                    "${MediaStore.Audio.Media.DATE_MODIFIED} DESC"
                                )?.use { cursor ->
                                    val pathCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
                                    val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
                                    val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
                                    while (cursor.moveToNext() && list.size < 400) {
                                        val p = cursor.getString(pathCol) ?: continue
                                        if (seen.add(p) && File(p).exists()) {
                                            val f = File(p)
                                            list.add(
                                                mapOf(
                                                    "path" to p,
                                                    "name" to (cursor.getString(nameCol) ?: f.name),
                                                    "size" to cursor.getLong(sizeCol),
                                                    "modified" to f.lastModified()
                                                )
                                            )
                                        }
                                    }
                                }
                            } catch (_: Exception) {}
                            try {
                                val root = Environment.getExternalStorageDirectory()
                                scanDirForExt(root, audioExts, list, seen, maxItems = 600, maxDepth = 7, markHiddenFolders = false)
                            } catch (_: Exception) {}
                            runOnUiThread { result.success(list) }
                        }.start()
                    }
                    "scanPhoneVideos" -> {
                        Thread {
                            val list = mutableListOf<Map<String, Any>>()
                            val seen = HashSet<String>()
                            val videoExts = setOf("mp4", "mkv", "mov", "avi", "webm", "3gp", "flv", "ts", "m4v", "wmv")
                            try {
                                val projection = arrayOf(
                                    MediaStore.Video.Media.DATA,
                                    MediaStore.Video.Media.DISPLAY_NAME,
                                    MediaStore.Video.Media.SIZE
                                )
                                contentResolver.query(
                                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
                                    projection,
                                    null,
                                    null,
                                    "${MediaStore.Video.Media.DATE_MODIFIED} DESC"
                                )?.use { cursor ->
                                    val pathCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.DATA)
                                    val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.DISPLAY_NAME)
                                    val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.SIZE)
                                    while (cursor.moveToNext() && list.size < 300) {
                                        val p = cursor.getString(pathCol) ?: continue
                                        if (seen.add(p) && File(p).exists()) {
                                            val f = File(p)
                                            list.add(
                                                mapOf(
                                                    "path" to p,
                                                    "name" to (cursor.getString(nameCol) ?: f.name),
                                                    "size" to cursor.getLong(sizeCol),
                                                    "modified" to f.lastModified()
                                                )
                                            )
                                        }
                                    }
                                }
                            } catch (_: Exception) {}
                            try {
                                val root = Environment.getExternalStorageDirectory()
                                scanDirForExt(root, videoExts, list, seen, maxItems = 500, maxDepth = 7, markHiddenFolders = false)
                            } catch (_: Exception) {}
                            runOnUiThread { result.success(list) }
                        }.start()
                    }
                    "getVideoThumbnail" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        thumbExecutor.execute {
                            var bytes: ByteArray? = null
                            try {
                                val srcFile = File(path)
                                if (srcFile.exists() && srcFile.length() > 0L) {
                                    val thumbDir = File(cacheDir, "vault_video_thumbs")
                                    if (!thumbDir.exists()) thumbDir.mkdirs()
                                    val keyRaw = "$path|${srcFile.length()}|${srcFile.lastModified()}"
                                    val key = MessageDigest.getInstance("MD5")
                                        .digest(keyRaw.toByteArray())
                                        .joinToString("") { "%02x".format(it) }
                                    val cacheFile = File(thumbDir, "$key.jpg")
                                    if (cacheFile.exists() && cacheFile.length() > 0L) {
                                        bytes = cacheFile.readBytes()
                                    } else {
                                        val retriever = MediaMetadataRetriever()
                                        try {
                                            retriever.setDataSource(path)
                                            val bmp = retriever.getFrameAtTime(500000L, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
                                                ?: retriever.frameAtTime
                                            if (bmp != null) {
                                                val maxDim = 420f
                                                val w = bmp.width.toFloat()
                                                val h = bmp.height.toFloat()
                                                val scale = if (w > h) maxDim / w else maxDim / h
                                                val targetW = (w * scale.coerceAtMost(1f)).toInt().coerceAtLeast(1)
                                                val targetH = (h * scale.coerceAtMost(1f)).toInt().coerceAtLeast(1)
                                                val scaled = if (scale < 1f) {
                                                    Bitmap.createScaledBitmap(bmp, targetW, targetH, true)
                                                } else {
                                                    bmp
                                                }
                                                val stream = ByteArrayOutputStream()
                                                scaled.compress(Bitmap.CompressFormat.JPEG, 80, stream)
                                                val encoded = stream.toByteArray()
                                                bytes = encoded
                                                try { cacheFile.writeBytes(encoded) } catch (_: Exception) {}
                                                if (scaled != bmp) scaled.recycle()
                                                bmp.recycle()
                                            }
                                        } finally {
                                            try { retriever.release() } catch (_: Exception) {}
                                        }
                                    }
                                }
                            } catch (_: Exception) {}
                            runOnUiThread { result.success(bytes) }
                        }
                    }
                    "hasUsageStatsPermission" -> {
                        val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
                        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            appOps.unsafeCheckOpNoThrow(
                                AppOpsManager.OPSTR_GET_USAGE_STATS,
                                Process.myUid(),
                                packageName
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            appOps.checkOpNoThrow(
                                AppOpsManager.OPSTR_GET_USAGE_STATS,
                                Process.myUid(),
                                packageName
                            )
                        }
                        result.success(mode == AppOpsManager.MODE_ALLOWED)
                    }
                    "getAppUsageLogs" -> {
                        Thread {
                            val logs = mutableListOf<Map<String, Any>>()
                            try {
                                val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
                                val end = System.currentTimeMillis()
                                val start = end - 24L * 60L * 60L * 1000L
                                val events = usm.queryEvents(start, end)
                                val event = UsageEvents.Event()
                                val pm = packageManager
                                val temp = mutableListOf<Map<String, Any>>()
                                while (events.hasNextEvent()) {
                                    events.getNextEvent(event)
                                    if (event.eventType == UsageEvents.Event.ACTIVITY_RESUMED ||
                                        event.eventType == UsageEvents.Event.ACTIVITY_PAUSED) {
                                        val pkg = event.packageName ?: continue
                                        var appLabel = pkg
                                        try {
                                            val ai = pm.getApplicationInfo(pkg, 0)
                                            appLabel = pm.getApplicationLabel(ai).toString()
                                        } catch (_: Exception) {}
                                        temp.add(
                                            mapOf(
                                                "package" to pkg,
                                                "app" to appLabel,
                                                "type" to if (event.eventType == UsageEvents.Event.ACTIVITY_RESUMED) "Opened" else "Background",
                                                "timeMs" to event.timeStamp
                                            )
                                        )
                                    }
                                }
                                logs.addAll(temp.reversed().take(150))
                            } catch (_: Exception) {}
                            runOnUiThread { result.success(logs) }
                        }.start()
                    }
                    "getCallLogs" -> {
                        Thread {
                            val calls = mutableListOf<Map<String, Any>>()
                            try {
                                val projection = arrayOf(
                                    CallLog.Calls.CACHED_NAME,
                                    CallLog.Calls.NUMBER,
                                    CallLog.Calls.TYPE,
                                    CallLog.Calls.DATE,
                                    CallLog.Calls.DURATION
                                )
                                contentResolver.query(
                                    CallLog.Calls.CONTENT_URI,
                                    projection,
                                    null,
                                    null,
                                    "${CallLog.Calls.DATE} DESC"
                                )?.use { cursor ->
                                    val nameCol = cursor.getColumnIndexOrThrow(CallLog.Calls.CACHED_NAME)
                                    val numCol = cursor.getColumnIndexOrThrow(CallLog.Calls.NUMBER)
                                    val typeCol = cursor.getColumnIndexOrThrow(CallLog.Calls.TYPE)
                                    val dateCol = cursor.getColumnIndexOrThrow(CallLog.Calls.DATE)
                                    val durCol = cursor.getColumnIndexOrThrow(CallLog.Calls.DURATION)
                                    while (cursor.moveToNext() && calls.size < 200) {
                                        val typeCode = cursor.getInt(typeCol)
                                        val typeLabel = when (typeCode) {
                                            CallLog.Calls.INCOMING_TYPE -> "Incoming"
                                            CallLog.Calls.OUTGOING_TYPE -> "Outgoing"
                                            CallLog.Calls.MISSED_TYPE -> "Missed"
                                            CallLog.Calls.REJECTED_TYPE -> "Rejected"
                                            else -> "Other"
                                        }
                                        calls.add(
                                            mapOf(
                                                "name" to (cursor.getString(nameCol) ?: ""),
                                                "number" to (cursor.getString(numCol) ?: ""),
                                                "type" to typeLabel,
                                                "dateMs" to cursor.getLong(dateCol),
                                                "durationSec" to cursor.getLong(durCol)
                                            )
                                        )
                                    }
                                }
                            } catch (_: Exception) {}
                            runOnUiThread { result.success(calls) }
                        }.start()
                    }
                    "getCalendarEventsForMonth" -> {
                        val year = call.argument<Int>("year") ?: Calendar.getInstance().get(Calendar.YEAR)
                        val month = call.argument<Int>("month") ?: (Calendar.getInstance().get(Calendar.MONTH) + 1)
                        Thread {
                            val list = mutableListOf<Map<String, Any>>()
                            try {
                                val startCal = Calendar.getInstance().apply {
                                    set(year, month - 1, 1, 0, 0, 0)
                                    set(Calendar.MILLISECOND, 0)
                                }
                                val endCal = Calendar.getInstance().apply {
                                    set(year, month - 1, getActualMaximum(Calendar.DAY_OF_MONTH), 23, 59, 59)
                                    set(Calendar.MILLISECOND, 999)
                                }
                                val builder = CalendarContract.Instances.CONTENT_URI.buildUpon()
                                ContentUris.appendId(builder, startCal.timeInMillis)
                                ContentUris.appendId(builder, endCal.timeInMillis)

                                val projection = arrayOf(
                                    CalendarContract.Instances.TITLE,
                                    CalendarContract.Instances.DESCRIPTION,
                                    CalendarContract.Instances.BEGIN,
                                    CalendarContract.Instances.END,
                                    CalendarContract.Instances.ALL_DAY,
                                    CalendarContract.Instances.CALENDAR_DISPLAY_NAME,
                                    CalendarContract.Instances.EVENT_LOCATION
                                )
                                contentResolver.query(
                                    builder.build(),
                                    projection,
                                    null,
                                    null,
                                    "${CalendarContract.Instances.BEGIN} ASC"
                                )?.use { cursor ->
                                    val titleCol = cursor.getColumnIndexOrThrow(CalendarContract.Instances.TITLE)
                                    val descCol = cursor.getColumnIndexOrThrow(CalendarContract.Instances.DESCRIPTION)
                                    val beginCol = cursor.getColumnIndexOrThrow(CalendarContract.Instances.BEGIN)
                                    val endCol = cursor.getColumnIndexOrThrow(CalendarContract.Instances.END)
                                    val allDayCol = cursor.getColumnIndexOrThrow(CalendarContract.Instances.ALL_DAY)
                                    val calNameCol = cursor.getColumnIndexOrThrow(CalendarContract.Instances.CALENDAR_DISPLAY_NAME)
                                    val locCol = cursor.getColumnIndexOrThrow(CalendarContract.Instances.EVENT_LOCATION)
                                    while (cursor.moveToNext() && list.size < 300) {
                                        val title = cursor.getString(titleCol) ?: continue
                                        list.add(
                                            mapOf(
                                                "title" to title,
                                                "description" to (cursor.getString(descCol) ?: ""),
                                                "beginMs" to cursor.getLong(beginCol),
                                                "endMs" to cursor.getLong(endCol),
                                                "allDay" to (cursor.getInt(allDayCol) == 1),
                                                "calendar" to (cursor.getString(calNameCol) ?: "Calendar"),
                                                "location" to (cursor.getString(locCol) ?: "")
                                            )
                                        )
                                    }
                                }
                            } catch (_: Exception) {}
                            runOnUiThread { result.success(list) }
                        }.start()
                    }
                    "openWithSystemApp" -> {
                        val path = call.argument<String>("path")
                        val mime = call.argument<String>("mime") ?: "*/*"
                        if (path == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        try {
                            val file = File(path)
                            val uri = try {
                                FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                            } catch (_: Exception) {
                                val builder = StrictMode.VmPolicy.Builder()
                                StrictMode.setVmPolicy(builder.build())
                                Uri.fromFile(file)
                            }
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, mime)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(Intent.createChooser(intent, "Open with"))
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "shareFile" -> {
                        val path = call.argument<String>("path")
                        val mime = call.argument<String>("mime") ?: "*/*"
                        val subject = call.argument<String>("subject") ?: "Shared from RoyalPixel 36"
                        if (path == null || !File(path).exists()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        try {
                            val file = File(path)
                            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                                type = mime
                                putExtra(Intent.EXTRA_STREAM, uri)
                                putExtra(Intent.EXTRA_SUBJECT, subject)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            val chooser = Intent.createChooser(shareIntent, "Share File")
                            chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(chooser)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "startBackgroundRecording" -> {
                        val tag = call.argument<String>("tag") ?: "Call_Voice"
                        try {
                            val intent = Intent(this, BackgroundRecorderService::class.java).apply {
                                action = BackgroundRecorderService.ACTION_START
                                putExtra(BackgroundRecorderService.EXTRA_TAG, tag)
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("REC_START", e.message, null)
                        }
                    }
                    "pauseResumeBackgroundRecording" -> {
                        try {
                            val intent = Intent(this, BackgroundRecorderService::class.java).apply {
                                action = BackgroundRecorderService.ACTION_PAUSE_RESUME
                            }
                            startService(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "stopBackgroundRecording" -> {
                        try {
                            val intent = Intent(this, BackgroundRecorderService::class.java).apply {
                                action = BackgroundRecorderService.ACTION_STOP
                            }
                            startService(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "getBackgroundRecordingStatus" -> {
                        result.success(
                            mapOf(
                                "isRecording" to BackgroundRecorderService.isRecording,
                                "isPaused" to BackgroundRecorderService.isPaused,
                                "currentPath" to (BackgroundRecorderService.currentFilePath ?: ""),
                                "startTimeMs" to BackgroundRecorderService.startTimeMs,
                                "tag" to BackgroundRecorderService.currentTag,
                                "lastSavedPath" to (BackgroundRecorderService.lastSavedPath ?: ""),
                                "lastError" to (BackgroundRecorderService.lastError ?: "")
                            )
                        )
                    }
                    "scanCallRecordings" -> {
                        Thread {
                            val recList = mutableListOf<Map<String, Any>>()
                            val seen = HashSet<String>()
                            val audioExts = setOf("m4a", "mp3", "amr", "3gp", "aac", "wav", "ogg", "opus", "flac")
                            val extRoot = Environment.getExternalStorageDirectory()
                            val candidateDirs = listOf(
                                File(extRoot, "Recordings/RoyalPixel36_Calls"),
                                File(extRoot, "Music/Recordings/Call Recordings"),
                                File(extRoot, "Recordings/Call Recordings"),
                                File(extRoot, "Sounds/CallRecord"),
                                File(extRoot, "MIUI/sound_recorder/call_rec"),
                                File(extRoot, "CallRecordings"),
                                File(extRoot, "Recordings"),
                                File(getExternalFilesDir(Environment.DIRECTORY_RECORDINGS) ?: filesDir, "RoyalPixel36_Calls")
                            )
                            fun scanRecDir(dir: File, isRp: Boolean, depth: Int = 0) {
                                if (depth > 3 || !dir.exists() || !dir.isDirectory) return
                                dir.listFiles()?.forEach { f ->
                                    if (f.isDirectory) {
                                        scanRecDir(f, isRp || f.name.contains("RoyalPixel", true), depth + 1)
                                    } else if (audioExts.contains(f.extension.lowercase()) && seen.add(f.absolutePath)) {
                                        recList.add(
                                            mapOf(
                                                "path" to f.absolutePath,
                                                "name" to f.name,
                                                "size" to f.length(),
                                                "modified" to f.lastModified(),
                                                "sourceFolder" to (f.parentFile?.name ?: "Recordings"),
                                                "isRoyalPixel" to (isRp || f.name.startsWith("RP36_"))
                                            )
                                        )
                                    }
                                }
                            }
                            for (d in candidateDirs) {
                                scanRecDir(d, d.name.contains("RoyalPixel", true))
                            }
                            try {
                                val projection = arrayOf(
                                    MediaStore.Audio.Media.DATA,
                                    MediaStore.Audio.Media.DISPLAY_NAME,
                                    MediaStore.Audio.Media.SIZE
                                )
                                contentResolver.query(
                                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                                    projection,
                                    "${MediaStore.Audio.Media.DATA} LIKE ? OR ${MediaStore.Audio.Media.DATA} LIKE ?",
                                    arrayOf("%Call%", "%Record%"),
                                    "${MediaStore.Audio.Media.DATE_MODIFIED} DESC"
                                )?.use { cursor ->
                                    val pathCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
                                    val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
                                    val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
                                    while (cursor.moveToNext() && recList.size < 300) {
                                        val p = cursor.getString(pathCol) ?: continue
                                        val f = File(p)
                                        if (f.exists() && seen.add(p)) {
                                            recList.add(
                                                mapOf(
                                                    "path" to p,
                                                    "name" to (cursor.getString(nameCol) ?: f.name),
                                                    "size" to cursor.getLong(sizeCol),
                                                    "modified" to f.lastModified(),
                                                    "sourceFolder" to (f.parentFile?.name ?: "Recordings"),
                                                    "isRoyalPixel" to f.name.startsWith("RP36_")
                                                )
                                            )
                                        }
                                    }
                                }
                            } catch (_: Exception) {}
                            recList.sortByDescending { (it["modified"] as? Long) ?: 0L }
                            runOnUiThread { result.success(recList) }
                        }.start()
                    }
                    "setLauncherPreset" -> {
                        val activeAlias = call.argument<String>("alias") ?: ".AliasRoyalPixel"
                        val aliases = listOf(
                            ".AliasRoyalPixel",
                            ".AliasRoyalRoy",
                            ".AliasDreamPixel",
                            ".AliasRoyalDream",
                            ".AliasRoyPro"
                        )
                        try {
                            val pm = packageManager
                            for (a in aliases) {
                                val cn = ComponentName(packageName, "$packageName$a")
                                val state = if (a == activeAlias) {
                                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                                } else {
                                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                                }
                                pm.setComponentEnabledSetting(cn, state, PackageManager.DONT_KILL_APP)
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "setWidgetStyle" -> {
                        val bgColor = (call.argument<Number>("bgColor")?.toLong()?.toInt()) ?: 0xFF181826.toInt()
                        val accentColor = (call.argument<Number>("accentColor")?.toLong()?.toInt()) ?: 0xFF10B981.toInt()
                        val title = call.argument<String>("title") ?: "RoyalPixel 36"
                        getSharedPreferences("widget_prefs", Context.MODE_PRIVATE)
                            .edit()
                            .putInt("bg_color", bgColor)
                            .putInt("accent_color", accentColor)
                            .putString("title", title)
                            .apply()
                        DoremiWidgetProvider.refreshAllWidgets(this)
                        result.success(true)
                    }
                    "getDeepHardwareDiagnostics" -> {
                        try {
                            val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                            val memInfo = ActivityManager.MemoryInfo()
                            am.getMemoryInfo(memInfo)

                            val batteryIntent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                            val tempTenths = batteryIntent?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) ?: 0
                            val voltageMv = batteryIntent?.getIntExtra(BatteryManager.EXTRA_VOLTAGE, 0) ?: 0
                            val healthCode = batteryIntent?.getIntExtra(BatteryManager.EXTRA_HEALTH, BatteryManager.BATTERY_HEALTH_UNKNOWN) ?: 0

                            val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
                            val hasAccel = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) != null
                            val hasGyro = sm.getDefaultSensor(Sensor.TYPE_GYROSCOPE) != null
                            val hasMag = sm.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD) != null
                            val hasProx = sm.getDefaultSensor(Sensor.TYPE_PROXIMITY) != null
                            val hasLight = sm.getDefaultSensor(Sensor.TYPE_LIGHT) != null

                            val camMgr = getSystemService(Context.CAMERA_SERVICE) as CameraManager
                            val camIds = camMgr.cameraIdList
                            var hasFlash = false
                            for (id in camIds) {
                                val chars = camMgr.getCameraCharacteristics(id)
                                if (chars.get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true) {
                                    hasFlash = true
                                }
                            }

                            @Suppress("DEPRECATION")
                            val vibrator = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                            val hasVibrator = vibrator?.hasVibrator() == true
                            val hasMic = packageManager.hasSystemFeature(PackageManager.FEATURE_MICROPHONE)

                            result.success(
                                mapOf(
                                    "totalRamMb" to (memInfo.totalMem / (1024 * 1024)),
                                    "availRamMb" to (memInfo.availMem / (1024 * 1024)),
                                    "lowMemory" to memInfo.lowMemory,
                                    "batteryTempC" to (tempTenths / 10.0),
                                    "batteryVoltageMv" to voltageMv,
                                    "batteryHealthOk" to (healthCode == BatteryManager.BATTERY_HEALTH_GOOD),
                                    "hasAccel" to hasAccel,
                                    "hasGyro" to hasGyro,
                                    "hasMag" to hasMag,
                                    "hasProx" to hasProx,
                                    "hasLight" to hasLight,
                                    "cameraCount" to camIds.size,
                                    "hasFlash" to hasFlash,
                                    "hasVibrator" to hasVibrator,
                                    "hasMic" to hasMic
                                )
                            )
                        } catch (e: Exception) {
                            result.error("DIAG", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun scanDirForExt(
        dir: File,
        extSet: Set<String>,
        out: MutableList<Map<String, Any>>,
        seen: MutableSet<String>,
        maxItems: Int,
        maxDepth: Int,
        markHiddenFolders: Boolean,
        depth: Int = 0,
        parentHidden: Boolean = false
    ) {
        if (depth > maxDepth || out.size >= maxItems || !dir.exists() || !dir.isDirectory) return
        val name = dir.name
        if (depth == 2 && dir.parentFile?.name == "Android" && (name == "data" || name == "obb")) return // skip kernel-locked Android/data & obb, but keep Android/media!
        val isDirHidden = parentHidden || name.startsWith(".") || File(dir, ".nomedia").exists()

        val children = dir.listFiles() ?: return
        for (child in children) {
            if (out.size >= maxItems) break
            if (child.isDirectory) {
                scanDirForExt(child, extSet, out, seen, maxItems, maxDepth, markHiddenFolders, depth + 1, isDirHidden)
            } else {
                val ext = child.extension.lowercase()
                if (extSet.contains(ext) && child.length() > 0 && seen.add(child.absolutePath)) {
                    val hidden = isDirHidden || child.name.startsWith(".")
                    out.add(
                        mapOf(
                            "path" to child.absolutePath,
                            "name" to child.name,
                            "size" to child.length(),
                            "modified" to child.lastModified(),
                            "hidden" to hidden
                        )
                    )
                }
            }
        }
    }

    private fun dirSize(dir: File): Long {
        if (!dir.exists()) return 0L
        var size = 0L
        dir.listFiles()?.forEach { file ->
            size += if (file.isDirectory) dirSize(file) else file.length()
        }
        return size
    }

    private fun clearDir(dir: File): Long {
        if (!dir.exists()) return 0L
        var freed = 0L
        dir.listFiles()?.forEach { file ->
            if (file.isDirectory) {
                freed += clearDir(file)
                file.delete()
            } else {
                val len = file.length()
                if (file.delete()) freed += len
            }
        }
        return freed
    }
}
