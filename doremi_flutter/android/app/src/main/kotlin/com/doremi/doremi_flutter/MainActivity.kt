package com.doremi.doremi_flutter

import android.appwidget.AppWidgetManager
import android.bluetooth.BluetoothManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.hardware.camera2.CameraManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.os.StatFs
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
                if (call.method == "getInitialAction") {
                    result.success(pendingAction)
                    pendingAction = null
                } else if (call.method == "pinWidget") {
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
                } else {
                    result.notImplemented()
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
                                else -> Intent(Settings.ACTION_SETTINGS)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("PANEL", e.message, null)
                        }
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
                    else -> result.notImplemented()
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
