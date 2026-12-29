package com.doremi.doremi_flutter

import android.content.Context
import android.os.Environment
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Separate deep scanner for ALL Android-accessible hidden recyclers, thumbnail caches,
 * Instagram, Xender, Camera/Albums, and overlooked folders under /storage/emulated/0.
 *
 * Strictly EXCLUDES WhatsApp, Telegram, and Snapchat primary roots (no mixing!),
 * and respects Android 15 kernel boundaries (does NOT touch /data/data, /Android/data,
 * /Android/obb, /system, or dual-profile /storage/emulated/999).
 */
class DeepMediaManager(private val context: Context) {

    companion object {
        private const val ROOT_PATH = "/storage/emulated/0"
        private const val MAX_ITEMS = 6000
        private const val MAX_DEPTH = 6

        private val IMAGE_EXTS = setOf("jpg", "jpeg", "png", "webp", "gif", "heic", "heif", "avif", "bmp")
        private val VIDEO_EXTS = setOf("mp4", "mkv", "mov", "avi", "webm", "3gp", "m4v", "flv", "ts", "wmv")
        private val AUDIO_EXTS = setOf("mp3", "wav", "m4a", "aac", "ogg", "flac", "opus", "wma", "amr", "mid")

        // Strictly excluded so WhatsApp, Telegram & Snapchat stay completely separate
        private val EXCLUDED_PREFIXES = listOf(
            "android/data",
            "android/obb",
            "android/media/com.whatsapp",
            "android/media/com.whatsapp.w4b",
            "android/media/org.telegram.messenger",
            "dcim/snapchat",
            "xender/folder/snapchat",
            "xender/folder/telegram",
            "xender/folder/whatsapp",
            "pictures/telegram",
            "movies/telegram",
            "download/telegram",
            "music/telegram",
            "whatsapp"
        )
    }

    fun handle(call: MethodCall, result: MethodChannel.Result, runOnUi: (() -> Unit) -> Unit): Boolean {
        return when (call.method) {
            "scanDeepMedia" -> {
                Thread {
                    val data = scanAccessibleMedia()
                    runOnUi { result.success(data) }
                }.start()
                true
            }
            "getAccessReport" -> {
                Thread {
                    val report = buildAccessReport()
                    runOnUi { result.success(report) }
                }.start()
                true
            }
            else -> false
        }
    }

    private fun isExcluded(relPath: String): Boolean {
        val low = relPath.trimStart('/').lowercase()
        return EXCLUDED_PREFIXES.any { low == it || low.startsWith("$it/") }
    }

    private fun classifyGroup(relPath: String, isHidden: Boolean): String {
        val low = relPath.lowercase()
        return when {
            low.startsWith(".filemanagerrecycler") ||
                low.startsWith(".soundrecordrecycler") ||
                low.startsWith("dcim/restored") -> "recyclers"
            low.contains("instagram") -> "instagram"
            low.startsWith("xender/") -> "xender"
            isHidden ||
                low.contains("/.thumbnails") ||
                low.contains("/.cache") ||
                low.contains(".convert_tmp_files") ||
                low.startsWith(".filemoshare") ||
                low.startsWith(".slogan") -> "hidden"
            low.startsWith("dcim/") ||
                low.startsWith("water park/") ||
                low.startsWith("pictures/") -> "albums"
            low.startsWith("movies/") ||
                low.startsWith("music/") ||
                low.startsWith("recordings/") ||
                low.startsWith("download/") ||
                low.startsWith("myfiles/") -> "media"
            else -> "other"
        }
    }

    private fun classifyMediaType(ext: String): String? {
        return when {
            VIDEO_EXTS.contains(ext) -> "video"
            IMAGE_EXTS.contains(ext) -> "image"
            AUDIO_EXTS.contains(ext) -> "audio"
            else -> null
        }
    }

    private fun scanAccessibleMedia(): Map<String, Any> {
        val hasAllFiles = VaultStorageHelper.hasAllFilesPermission()
        if (!hasAllFiles) {
            return mapOf(
                "hasAllFiles" to false,
                "items" to emptyList<Map<String, Any>>(),
                "folderCounts" to emptyMap<String, Int>(),
                "truncated" to false
            )
        }

        val root = File(ROOT_PATH)
        if (!root.exists() || !root.isDirectory) {
            return mapOf(
                "hasAllFiles" to true,
                "items" to emptyList<Map<String, Any>>(),
                "folderCounts" to emptyMap<String, Int>(),
                "truncated" to false
            )
        }

        val items = ArrayList<Map<String, Any>>(1024)
        val groupCounts = HashMap<String, Int>()
        val folderCounts = HashMap<String, Int>()
        val stack = ArrayDeque<Pair<File, Int>>()
        stack.addLast(root to 0)
        var truncated = false

        while (stack.isNotEmpty()) {
            if (items.size >= MAX_ITEMS) {
                truncated = true
                break
            }
            val (dir, depth) = stack.removeLast()
            if (depth > MAX_DEPTH) continue
            val children = try { dir.listFiles() } catch (_: Exception) { null } ?: continue

            for (child in children) {
                if (items.size >= MAX_ITEMS) {
                    truncated = true
                    break
                }
                val fName = child.name
                if (fName.startsWith(".trashed-")) continue
                val rel = child.absolutePath.removePrefix(ROOT_PATH).trimStart('/')
                if (isExcluded(rel)) continue

                if (child.isDirectory) {
                    stack.addLast(child to (depth + 1))
                    continue
                }
                if (!child.isFile) continue
                val size = child.length()
                if (size <= 0L) continue

                val ext = child.extension.lowercase()
                val mediaType = classifyMediaType(ext) ?: continue

                // Skip Snapchat-* files inside Pictures/Instagram, Restored, Screenshots, etc.
                if (fName.lowercase().startsWith("snapchat-")) continue

                val isHidden = rel.startsWith(".") || rel.contains("/.")
                val group = classifyGroup(rel, isHidden)
                val folderPath = rel.substringBeforeLast('/', "")
                val folderLabel = if (folderPath.isEmpty()) "Internal Root" else folderPath

                items.add(
                    mapOf(
                        "path" to child.absolutePath,
                        "name" to fName,
                        "ext" to ext,
                        "mediaType" to mediaType,
                        "group" to group,
                        "folder" to folderLabel,
                        "size" to size,
                        "modifiedMs" to child.lastModified(),
                        "isHidden" to isHidden
                    )
                )
                groupCounts[group] = (groupCounts[group] ?: 0) + 1
                folderCounts[folderLabel] = (folderCounts[folderLabel] ?: 0) + 1
            }
        }

        items.sortByDescending { (it["modifiedMs"] as? Long) ?: 0L }

        return mapOf(
            "hasAllFiles" to true,
            "totalItems" to items.size,
            "truncated" to truncated,
            "groupCounts" to groupCounts,
            "folderCounts" to folderCounts,
            "items" to items
        )
    }

    private fun buildAccessReport(): Map<String, Any> {
        val accessibleRoots = listOf(
            "/storage/emulated/0/.SoundRecordRecycler",
            "/storage/emulated/0/.FileManagerRecycler",
            "/storage/emulated/0/DCIM/Restored",
            "/storage/emulated/0/DCIM/001_jal manav",
            "/storage/emulated/0/DCIM/Camera",
            "/storage/emulated/0/DCIM/.thumbnails",
            "/storage/emulated/0/Pictures/Instagram",
            "/storage/emulated/0/Pictures/.thumbnails",
            "/storage/emulated/0/Movies",
            "/storage/emulated/0/Music",
            "/storage/emulated/0/Water Park",
            "/storage/emulated/0/Xender",
            "/storage/emulated/0/MyFiles",
            "/storage/emulated/0/Download"
        ).map { p ->
            val d = File(p)
            val exists = d.exists() && d.isDirectory
            val readable = exists && (try { d.listFiles() != null } catch (_: Exception) { false })
            mapOf("path" to p, "exists" to exists, "readable" to readable)
        }

        val restricted = listOf(
            mapOf("path" to "/data/data/*", "reason" to "Android app sandbox (root required)"),
            mapOf("path" to "/data/app/*", "reason" to "System-protected APK directory"),
            mapOf("path" to "/system, /odm, /vendor", "reason" to "Read-only OS system partitions"),
            mapOf("path" to "/storage/emulated/999", "reason" to "Separate Dual/Clone App user profile"),
            mapOf("path" to "/Android/data & /Android/obb", "reason" to "Restricted by Android 15 kernel for all third-party apps")
        )

        return mapOf(
            "hasAllFiles" to VaultStorageHelper.hasAllFilesPermission(),
            "storageRoot" to Environment.getExternalStorageDirectory().absolutePath,
            "accessible" to accessibleRoots,
            "restricted" to restricted
        )
    }
}

