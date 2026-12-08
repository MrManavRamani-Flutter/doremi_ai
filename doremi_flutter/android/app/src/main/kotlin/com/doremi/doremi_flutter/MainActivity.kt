package com.doremi.doremi_flutter

import android.app.ActivityManager
import android.appwidget.AppWidgetManager
import android.bluetooth.BluetoothManager
import android.content.ComponentName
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
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.os.StatFs
import android.os.Vibrator
import android.provider.MediaStore
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File

class MainActivity : FlutterActivity() {
    private val widgetChannelName = "com.doremi.doremi_flutter/widget"
    private val deviceChannelName = "com.doremi.doremi_flutter/device"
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
                                            val isHidden = p.contains("/.") || File(p).name.startsWith(".")
                                            photos.add(
                                                mapOf(
                                                    "path" to p,
                                                    "name" to (cursor.getString(nameCol) ?: File(p).name),
                                                    "size" to cursor.getLong(sizeCol),
                                                    "hidden" to isHidden
                                                )
                                            )
                                        }
                                    }
                                }
                            } catch (_: Exception) {}

                            // 2. Scan storage directly for hidden folders (.hidden, .nomedia, .thumbnails, etc.)
                            if (includeHidden) {
                                try {
                                    val root = Environment.getExternalStorageDirectory()
                                    scanDirForExt(root, imageExts, photos, seen, maxItems = 600, maxDepth = 5, markHiddenFolders = true)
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
                                scanDirForExt(root, extSet, filesList, seen, maxItems = 500, maxDepth = 5, markHiddenFolders = false)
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
                                            filesList.add(
                                                mapOf(
                                                    "path" to p,
                                                    "name" to (cursor.getString(nameCol) ?: File(p).name),
                                                    "size" to cursor.getLong(sizeCol),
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
                            val audioExts = setOf("mp3", "wav", "m4a", "aac", "ogg", "flac")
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
                                            list.add(
                                                mapOf(
                                                    "path" to p,
                                                    "name" to (cursor.getString(nameCol) ?: File(p).name),
                                                    "size" to cursor.getLong(sizeCol)
                                                )
                                            )
                                        }
                                    }
                                }
                            } catch (_: Exception) {}
                            try {
                                val root = Environment.getExternalStorageDirectory()
                                scanDirForExt(root, audioExts, list, seen, maxItems = 500, maxDepth = 5, markHiddenFolders = false)
                            } catch (_: Exception) {}
                            runOnUiThread { result.success(list) }
                        }.start()
                    }
                    "scanPhoneVideos" -> {
                        Thread {
                            val list = mutableListOf<Map<String, Any>>()
                            val seen = HashSet<String>()
                            val videoExts = setOf("mp4", "mkv", "mov", "avi", "webm", "3gp")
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
                                            list.add(
                                                mapOf(
                                                    "path" to p,
                                                    "name" to (cursor.getString(nameCol) ?: File(p).name),
                                                    "size" to cursor.getLong(sizeCol)
                                                )
                                            )
                                        }
                                    }
                                }
                            } catch (_: Exception) {}
                            try {
                                val root = Environment.getExternalStorageDirectory()
                                scanDirForExt(root, videoExts, list, seen, maxItems = 400, maxDepth = 5, markHiddenFolders = false)
                            } catch (_: Exception) {}
                            runOnUiThread { result.success(list) }
                        }.start()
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
        if (name == "Android" && depth == 1) return // skip Android/data restricted dirs
        val isDirHidden = parentHidden || name.startsWith(".") || File(dir, ".nomedia").exists()

        val children = dir.listFiles() ?: return
        for (child in children) {
            if (out.size >= maxItems) break
            if (child.isDirectory) {
                scanDirForExt(child, extSet, out, seen, maxItems, maxDepth, markHiddenFolders, depth + 1, isDirHidden)
            } else {
                val ext = child.extension.lowercase()
                if (extSet.contains(ext) && seen.add(child.absolutePath)) {
                    val hidden = isDirHidden || child.name.startsWith(".")
                    out.add(
                        mapOf(
                            "path" to child.absolutePath,
                            "name" to child.name,
                            "size" to child.length(),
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
