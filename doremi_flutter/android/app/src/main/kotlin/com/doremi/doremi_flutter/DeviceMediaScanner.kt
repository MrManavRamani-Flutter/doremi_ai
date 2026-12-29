package com.doremi.doremi_flutter

import android.app.Activity
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.os.Environment
import android.provider.MediaStore
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.ExecutorService

/**
 * Handles heavy phone media/file scanning, disk-cached video thumbnails,
 * and storage size helpers off the main UI thread.
 */
class DeviceMediaScanner(
    private val activity: Activity,
    private val thumbExecutor: ExecutorService
) {
    fun handle(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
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
                                activity.contentResolver.query(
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

                            activity.runOnUiThread { result.success(photos) }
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
                                activity.contentResolver.query(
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
                            activity.runOnUiThread { result.success(filesList) }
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
                                activity.contentResolver.query(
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
                            activity.runOnUiThread { result.success(list) }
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
                                activity.contentResolver.query(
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
                            activity.runOnUiThread { result.success(list) }
                        }.start()
                    }
                    "getVideoThumbnail" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.success(null)
                            return true
                        }
                        thumbExecutor.execute {
                            var bytes: ByteArray? = null
                            try {
                                val srcFile = File(path)
                                if (srcFile.exists() && srcFile.length() > 0L) {
                                    val thumbDir = File(activity.cacheDir, "vault_video_thumbs")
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
                            activity.runOnUiThread { result.success(bytes) }
                        }
                    }
            else -> return false
        }
        return true
    }

    fun scanDirForExt(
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

    fun dirSize(dir: File): Long {
        if (!dir.exists()) return 0L
        var size = 0L
        dir.listFiles()?.forEach { file ->
            size += if (file.isDirectory) dirSize(file) else file.length()
        }
        return size
    }

    fun clearDir(dir: File): Long {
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
