package com.doremi.doremi_flutter

import android.content.Context
import android.media.MediaMetadataRetriever
import android.os.Build
import android.os.Environment
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Shared low-level storage, hashing, magic-byte sniffing, and cleanup utilities
 * used by both WhatsAppVaultManager and SocialVaultManager (single source of truth).
 */
object VaultStorageHelper {
    val SNIFFABLE_EXTS = setOf("", "tmp", "thumb", "stickerthumb", "chk", "enc", "cache", "bin")
    val VIDEO_EXTS = setOf("mp4", "mkv", "mov", "avi", "webm", "3gp", "m4v", "flv", "ts", "wmv")
    const val TRASH_RETENTION_MS = 30L * 24L * 60L * 60L * 1000L // 30 days

    fun hasAllFilesPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            true
        }
    }

    fun appFlutterDir(context: Context): File {
        return File(context.filesDir.parentFile ?: context.filesDir, "app_flutter")
    }

    fun sanitizeSegment(raw: String): String {
        val cleaned = raw.replace(Regex("[\\\\:*?\"<>|]"), "_")
        return if (cleaned.isEmpty() || cleaned == "." || cleaned == "..") "_" else cleaned
    }

    fun uniqueDestination(root: File, relPath: String, shortHash: String): File {
        val candidate = File(root, relPath)
        if (!candidate.exists()) return candidate
        val parent = candidate.parentFile ?: root
        val name = candidate.name
        val dot = name.lastIndexOf('.')
        val stem = if (dot > 0) name.substring(0, dot) else name
        val ext = if (dot > 0) name.substring(dot) else ""
        var versioned = File(parent, "${stem}_$shortHash$ext")
        var counter = 2
        while (versioned.exists()) {
            versioned = File(parent, "${stem}_${shortHash}_$counter$ext")
            counter++
        }
        return versioned
    }

    fun copyAndHash(src: File, dst: File, cancelRequested: AtomicBoolean): String {
        dst.parentFile?.mkdirs()
        val digest = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(64 * 1024)
        BufferedInputStream(FileInputStream(src), 64 * 1024).use { input ->
            BufferedOutputStream(FileOutputStream(dst), 64 * 1024).use { output ->
                while (true) {
                    if (cancelRequested.get()) throw InterruptedException("Sync cancelled")
                    val read = input.read(buffer)
                    if (read <= 0) break
                    digest.update(buffer, 0, read)
                    output.write(buffer, 0, read)
                }
                output.flush()
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    fun detectRealExtension(file: File): String? {
        return try {
            val header = ByteArray(16)
            val read = FileInputStream(file).use { it.read(header) }
            if (read < 4) return null
            val b0 = header[0].toInt() and 0xFF
            val b1 = header[1].toInt() and 0xFF
            val b2 = header[2].toInt() and 0xFF
            val b3 = header[3].toInt() and 0xFF
            when {
                b0 == 0xFF && b1 == 0xD8 && b2 == 0xFF -> "jpg"
                b0 == 0x89 && b1 == 0x50 && b2 == 0x4E && b3 == 0x47 -> "png"
                read >= 12 &&
                    b0 == 0x52 && b1 == 0x49 && b2 == 0x46 && b3 == 0x46 &&
                    header[8].toInt() == 0x57 && header[9].toInt() == 0x45 &&
                    header[10].toInt() == 0x42 && header[11].toInt() == 0x50 -> "webp"
                b0 == 0x47 && b1 == 0x49 && b2 == 0x46 && b3 == 0x38 -> "gif"
                read >= 12 &&
                    header[4].toInt() == 0x66 && header[5].toInt() == 0x74 &&
                    header[6].toInt() == 0x79 && header[7].toInt() == 0x70 -> {
                    val brand = String(header, 8, 4, Charsets.US_ASCII).lowercase()
                    when (brand) {
                        "heic", "heix", "hevc", "hevx", "mif1", "msf1" -> "heic"
                        "avif", "avis" -> "avif"
                        "m4a ", "m4b " -> "m4a"
                        else -> inspectFtypContainer(file)
                    }
                }
                b0 == 0x4F && b1 == 0x67 && b2 == 0x67 && b3 == 0x53 -> "ogg"
                b0 == 0x25 && b1 == 0x50 && b2 == 0x44 && b3 == 0x46 -> "pdf"
                b0 == 0x50 && b1 == 0x4B && b2 == 0x03 && b3 == 0x04 -> "zip"
                (b0 == 0x49 && b1 == 0x44 && b2 == 0x33) ||
                    (b0 == 0xFF && (b1 == 0xFB || b1 == 0xF3 || b1 == 0xF2)) -> "mp3"
                else -> null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun inspectFtypContainer(file: File): String? {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(file.absolutePath)
            val hasVideo = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_VIDEO)
            val hasAudio = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_AUDIO)
            when {
                hasVideo.equals("yes", ignoreCase = true) -> "mp4"
                hasAudio.equals("yes", ignoreCase = true) -> "m4a"
                else -> null
            }
        } catch (_: Exception) {
            null
        } finally {
            try { retriever.release() } catch (_: Exception) {}
        }
    }

    fun moveFileSafely(src: File, dst: File): Boolean {
        dst.parentFile?.mkdirs()
        if (src.renameTo(dst)) return true
        return try {
            src.copyTo(dst, overwrite = true)
            src.delete()
        } catch (_: Exception) {
            false
        }
    }

    fun cleanupEmptyParents(dir: File?, stopDir: File) {
        val stop = stopDir.absolutePath
        var cur = dir
        while (cur != null && cur.absolutePath != stop && cur.absolutePath.startsWith(stop)) {
            val list = cur.listFiles()
            if (list == null || list.isNotEmpty()) break
            if (!cur.delete()) break
            cur = cur.parentFile
        }
    }
}

