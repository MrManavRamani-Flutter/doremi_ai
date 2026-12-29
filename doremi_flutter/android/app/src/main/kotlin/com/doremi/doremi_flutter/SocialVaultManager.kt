package com.doremi.doremi_flutter

import android.content.Context
import android.media.MediaMetadataRetriever
import android.os.Build
import android.os.Environment
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Permanent local vault for Telegram and Snapchat media (videos, images, GIFs,
 * stickers, audio & documents). Preserves copies inside app-private storage even
 * after deletion from Telegram/Snapchat until explicitly deleted by the user.
 */
class SocialVaultManager(private val context: Context) {

    data class SourceSpec(
        val id: String,
        val app: String, // "telegram" | "snapchat"
        val label: String,
        val path: String,
        val vaultPrefix: String
    )

    companion object {
        private const val INDEX_FILE_NAME = "vault_index.json"
        private const val FILES_DIR_NAME = "files"
        private const val TEMP_DIR_NAME = ".tmp_copy"

        private val SNIFFABLE_EXTS = setOf("", "tmp", "thumb", "stickerthumb", "cache", "bin")
        private val VIDEO_EXTS = setOf("mp4", "mkv", "mov", "avi", "webm", "3gp", "m4v", "flv", "ts", "wmv")

        val KNOWN_SOURCES = listOf(
            // Verified Telegram paths (incl. OPPO Android 15 paths)
            SourceSpec("tg_media", "telegram", "Telegram (Android/media)", "/storage/emulated/0/Android/media/org.telegram.messenger/Telegram", "telegram/android_media"),
            SourceSpec("tg_pictures", "telegram", "Telegram Pictures", "/storage/emulated/0/Pictures/Telegram", "telegram/pictures"),
            SourceSpec("tg_movies", "telegram", "Telegram Movies", "/storage/emulated/0/Movies/Telegram", "telegram/movies"),
            SourceSpec("tg_download", "telegram", "Telegram Downloads", "/storage/emulated/0/Download/Telegram", "telegram/downloads"),
            SourceSpec("tg_music", "telegram", "Telegram Music", "/storage/emulated/0/Music/Telegram", "telegram/music"),
            SourceSpec("tg_legacy", "telegram", "Telegram (Legacy)", "/storage/emulated/0/Telegram", "telegram/legacy"),
            // Verified Snapchat paths (incl. OPPO Android 15 + Xender backup folder!)
            SourceSpec("snap_dcim", "snapchat", "Snapchat (DCIM)", "/storage/emulated/0/DCIM/Snapchat", "snapchat/dcim"),
            SourceSpec("snap_xender", "snapchat", "Snapchat (Xender Backup)", "/storage/emulated/0/Xender/folder/Snapchat", "snapchat/xender"),
            SourceSpec("snap_pictures", "snapchat", "Snapchat Pictures", "/storage/emulated/0/Pictures/Snapchat", "snapchat/pictures"),
            SourceSpec("snap_movies", "snapchat", "Snapchat Movies", "/storage/emulated/0/Movies/Snapchat", "snapchat/movies"),
            SourceSpec("snap_media", "snapchat", "Snapchat (Android/media)", "/storage/emulated/0/Android/media/com.snapchat.android", "snapchat/android_media"),
            SourceSpec("snap_legacy", "snapchat", "Snapchat (Root)", "/storage/emulated/0/Snapchat", "snapchat/root"),
            SourceSpec("snap_download", "snapchat", "Snapchat Downloads", "/storage/emulated/0/Download/Snapchat", "snapchat/downloads")
        )

        private const val DEEP_SNAP_ROOT = "/storage/emulated/0"
    }

    private val lock = Any()
    private val isSyncing = AtomicBoolean(false)
    private val cancelRequested = AtomicBoolean(false)

    @Volatile private var scannedCount = 0
    @Volatile private var copiedCount = 0
    @Volatile private var skippedCount = 0
    @Volatile private var failedCount = 0
    @Volatile private var copiedBytes = 0L
    @Volatile private var currentFolder = ""
    @Volatile private var lastError = ""
    @Volatile private var lastSyncFinishedMs = 0L

    private fun vaultRoot(): File {
        val base = File(context.filesDir.parentFile ?: context.filesDir, "app_flutter")
        val dir = File(base, "social_vault")
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    private fun filesRoot(): File {
        val dir = File(vaultRoot(), FILES_DIR_NAME)
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    private fun tempRoot(): File {
        val dir = File(vaultRoot(), TEMP_DIR_NAME)
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    private fun indexFile(): File = File(vaultRoot(), INDEX_FILE_NAME)

    fun hasAllFilesPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            true
        }
    }

    fun getVaultRootPath(): String = vaultRoot().absolutePath

    fun detectSourcePaths(): Map<String, Any> {
        val list = ArrayList<Map<String, Any>>()
        for (src in KNOWN_SOURCES) {
            val dir = File(src.path)
            val exists = try { dir.exists() && dir.isDirectory } catch (_: Exception) { false }
            val readable = try { exists && dir.listFiles() != null } catch (_: Exception) { false }
            val directCount = if (readable) {
                try { dir.listFiles()?.count { !it.name.startsWith(".trashed-") && !(it.name.equals(".nomedia", true) && it.length() == 0L) } ?: 0 } catch (_: Exception) { 0 }
            } else 0
            list.add(
                mapOf(
                    "id" to src.id,
                    "app" to src.app,
                    "label" to src.label,
                    "path" to src.path,
                    "exists" to exists,
                    "readable" to readable,
                    "itemCount" to directCount
                )
            )
        }
        return mapOf(
            "hasAllFiles" to hasAllFilesPermission(),
            "vaultPath" to vaultRoot().absolutePath,
            "sources" to list
        )
    }

    private data class LoadedIndex(
        val items: LinkedHashMap<String, JSONObject>,
        val tombstones: JSONArray
    )

    private fun loadIndexLocked(): LoadedIndex {
        val items = LinkedHashMap<String, JSONObject>()
        var tombstones = JSONArray()
        val file = indexFile()
        if (!file.exists()) return LoadedIndex(items, tombstones)
        try {
            val obj = JSONObject(file.readText(Charsets.UTF_8))
            val arr = obj.optJSONArray("items") ?: JSONArray()
            for (i in 0 until arr.length()) {
                val it = arr.optJSONObject(i) ?: continue
                val id = it.optString("id")
                if (id.isNotEmpty()) items[id] = it
            }
            tombstones = obj.optJSONArray("tombstones") ?: JSONArray()
        } catch (_: Exception) {}
        return LoadedIndex(items, tombstones)
    }

    private fun saveIndexLocked(index: LoadedIndex) {
        val root = JSONObject()
        root.put("version", 1)
        root.put("updatedAtMs", System.currentTimeMillis())
        val arr = JSONArray()
        for (v in index.items.values) arr.put(v)
        root.put("items", arr)
        root.put("tombstones", index.tombstones)

        val target = indexFile()
        val tmp = File(vaultRoot(), "$INDEX_FILE_NAME.tmp")
        tmp.writeText(root.toString(), Charsets.UTF_8)
        if (!tmp.renameTo(target)) {
            target.writeText(root.toString(), Charsets.UTF_8)
            tmp.delete()
        }
    }

    private fun detectRealExtension(file: File): String? {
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

    private fun sanitizeSegment(raw: String): String {
        val cleaned = raw.replace(Regex("[\\\\:*?\"<>|]"), "_")
        return if (cleaned.isEmpty() || cleaned == "." || cleaned == "..") "_" else cleaned
    }

    private fun uniqueDestination(relPath: String, shortHash: String): File {
        val fRoot = filesRoot()
        val candidate = File(fRoot, relPath)
        if (!candidate.exists()) return candidate
        val parent = candidate.parentFile ?: fRoot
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

    private fun copyAndHash(src: File, dst: File): String {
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

    fun getVaultStatus(): Map<String, Any> {
        val stats = synchronized(lock) {
            val idx = loadIndexLocked()
            var totalBytes = 0L
            var removedCount = 0
            var existingItems = 0
            var tgCount = 0
            var snapCount = 0
            for (obj in idx.items.values) {
                val vPath = obj.optString("vaultPath")
                if (vPath.isEmpty() || !File(vPath).exists()) continue
                existingItems++
                totalBytes += obj.optLong("size", 0L)
                if (!obj.optBoolean("sourceExists", true)) removedCount++
                when (obj.optString("app")) {
                    "telegram" -> tgCount++
                    "snapchat" -> snapCount++
                }
            }
            arrayOf<Any>(existingItems, totalBytes, removedCount, tgCount, snapCount, idx.tombstones.length())
        }
        return mapOf(
            "isSyncing" to isSyncing.get(),
            "hasAllFiles" to hasAllFilesPermission(),
            "vaultPath" to vaultRoot().absolutePath,
            "totalItems" to stats[0],
            "totalBytes" to stats[1],
            "removedCount" to stats[2],
            "telegramCount" to stats[3],
            "snapchatCount" to stats[4],
            "tombstoneCount" to stats[5],
            "scanned" to scannedCount,
            "copied" to copiedCount,
            "skipped" to skippedCount,
            "failed" to failedCount,
            "copiedBytes" to copiedBytes,
            "currentFolder" to currentFolder,
            "lastError" to lastError,
            "lastSyncFinishedMs" to lastSyncFinishedMs
        )
    }

    fun listVaultItems(): Map<String, Any> {
        return synchronized(lock) {
            val idx = loadIndexLocked()
            val out = ArrayList<Map<String, Any>>(idx.items.size)
            var totalBytes = 0L
            var removedCount = 0
            var dirty = false
            val toRemove = ArrayList<String>()

            for ((id, obj) in idx.items) {
                val vPath = obj.optString("vaultPath")
                val vFile = File(vPath)
                if (vPath.isEmpty() || !vFile.exists()) {
                    toRemove.add(id)
                    dirty = true
                    continue
                }
                var ext = obj.optString("ext").lowercase()
                val rawExt = obj.optString("rawExt", ext).lowercase()
                var detected = obj.optBoolean("detectedFromMagic", false)
                if (!detected && SNIFFABLE_EXTS.contains(ext)) {
                    val sniffed = detectRealExtension(vFile)
                    if (sniffed != null) {
                        ext = sniffed
                        detected = true
                        obj.put("ext", sniffed)
                        obj.put("detectedFromMagic", true)
                        dirty = true
                    }
                } else if (detected && VIDEO_EXTS.contains(ext)) {
                    val verified = detectRealExtension(vFile)
                    if (verified == null) {
                        ext = rawExt
                        detected = false
                        obj.put("ext", rawExt)
                        obj.put("detectedFromMagic", false)
                        dirty = true
                    } else if (verified != ext) {
                        ext = verified
                        obj.put("ext", verified)
                        dirty = true
                    }
                }
                val size = obj.optLong("size", vFile.length())
                val srcExists = obj.optBoolean("sourceExists", true)
                totalBytes += size
                if (!srcExists) removedCount++
                out.add(
                    mapOf(
                        "id" to id,
                        "app" to obj.optString("app", "telegram"),
                        "name" to obj.optString("name", vFile.name),
                        "originalName" to obj.optString("originalName", vFile.name),
                        "relativePath" to obj.optString("relativePath"),
                        "sourceRoot" to obj.optString("sourceRoot"),
                        "sourceLabel" to obj.optString("sourceLabel"),
                        "vaultPath" to vPath,
                        "ext" to ext,
                        "rawExt" to rawExt,
                        "detectedFromMagic" to detected,
                        "size" to size,
                        "sourceModifiedMs" to obj.optLong("sourceModifiedMs", 0L),
                        "savedAtMs" to obj.optLong("savedAtMs", 0L),
                        "sha256" to obj.optString("sha256"),
                        "sourceExists" to srcExists
                    )
                )
            }
            if (dirty) {
                for (id in toRemove) idx.items.remove(id)
                saveIndexLocked(idx)
            }
            mapOf(
                "vaultPath" to vaultRoot().absolutePath,
                "totalItems" to out.size,
                "totalBytes" to totalBytes,
                "removedCount" to removedCount,
                "tombstoneCount" to idx.tombstones.length(),
                "items" to out
            )
        }
    }

    fun cancelSync(): Boolean {
        if (!isSyncing.get()) return false
        cancelRequested.set(true)
        return true
    }

    fun startSync(): Map<String, Any> {
        if (!hasAllFilesPermission()) {
            return mapOf("started" to false, "error" to "all_files_required")
        }
        if (!isSyncing.compareAndSet(false, true)) {
            return mapOf("started" to false, "error" to "already_syncing")
        }

        cancelRequested.set(false)
        scannedCount = 0
        copiedCount = 0
        skippedCount = 0
        failedCount = 0
        copiedBytes = 0L
        currentFolder = ""
        lastError = ""

        Thread {
            try {
                try { tempRoot().listFiles()?.forEach { it.delete() } } catch (_: Exception) {}
                val idx = synchronized(lock) { loadIndexLocked() }

                val byHashKey = HashMap<String, JSONObject>()
                val byFastKey = HashMap<String, JSONObject>()
                val tombHash = HashSet<String>()
                val tombFast = HashSet<String>()

                for (obj in idx.items.values) {
                    val vPath = obj.optString("vaultPath")
                    if (vPath.isEmpty() || !File(vPath).exists()) continue
                    val sr = obj.optString("sourceRoot")
                    val rp = obj.optString("relativePath")
                    val sha = obj.optString("sha256")
                    val sz = obj.optLong("size", -1L)
                    val mod = obj.optLong("sourceModifiedMs", -1L)
                    if (sha.isNotEmpty()) byHashKey["$sr::$rp::$sha"] = obj
                    byFastKey["$sr::$rp::$sz::$mod"] = obj
                }
                for (i in 0 until idx.tombstones.length()) {
                    val t = idx.tombstones.optJSONObject(i) ?: continue
                    val sr = t.optString("sourceRoot")
                    val rp = t.optString("relativePath")
                    val sha = t.optString("sha256")
                    val sz = t.optLong("size", -1L)
                    val mod = t.optLong("sourceModifiedMs", -1L)
                    if (sha.isNotEmpty()) tombHash.add("$sr::$rp::$sha")
                    tombFast.add("$sr::$rp::$sz::$mod")
                }

                val scannedRoots = HashSet<String>()
                val seenIds = HashSet<String>()
                var pendingDirty = 0

                fun flushIfNeeded(force: Boolean = false) {
                    if (force || pendingDirty >= 20) {
                        synchronized(lock) { saveIndexLocked(idx) }
                        pendingDirty = 0
                    }
                }

                for (src in KNOWN_SOURCES) {
                    if (cancelRequested.get()) break
                    val rootDir = File(src.path)
                    if (!rootDir.exists() || !rootDir.isDirectory) continue
                    val canList = try { rootDir.listFiles() != null } catch (_: Exception) { false }
                    if (!canList) continue
                    scannedRoots.add(src.path)

                    val stack = ArrayDeque<File>()
                    stack.addLast(rootDir)
                    while (stack.isNotEmpty() && !cancelRequested.get()) {
                        val dir = stack.removeLast()
                        val relDir = dir.absolutePath.removePrefix(rootDir.absolutePath).trimStart('/')
                        currentFolder = if (relDir.isEmpty()) src.label else "${src.label}/$relDir"

                        val children = try { dir.listFiles() } catch (_: Exception) { null } ?: continue
                        for (child in children) {
                            if (cancelRequested.get()) break
                            try {
                                val fName = child.name
                                // Skip Android MediaStore trashed files & 0-byte .nomedia markers
                                if (fName.startsWith(".trashed-")) continue
                                if (child.isDirectory) {
                                    if (fName.equals(".trash", ignoreCase = true)) continue
                                    stack.addLast(child)
                                    continue
                                }
                                if (!child.isFile) continue
                                if (fName.equals(".nomedia", ignoreCase = true) && child.length() == 0L) continue
                                val fSize = child.length()
                                if (fSize <= 0L) continue
                                val fMod = child.lastModified()
                                val rawRel = child.absolutePath.removePrefix(rootDir.absolutePath).trimStart('/')
                                scannedCount++

                                val fastKey = "${src.path}::$rawRel::$fSize::$fMod"
                                if (tombFast.contains(fastKey)) {
                                    skippedCount++
                                    continue
                                }
                                val existingFast = byFastKey[fastKey]
                                if (existingFast != null) {
                                    seenIds.add(existingFast.optString("id"))
                                    if (!existingFast.optBoolean("sourceExists", true)) {
                                        existingFast.put("sourceExists", true)
                                        pendingDirty++
                                    }
                                    skippedCount++
                                    flushIfNeeded()
                                    continue
                                }

                                val tmpFile = File(tempRoot(), "copy_${System.nanoTime()}.part")
                                val sha256 = copyAndHash(child, tmpFile)
                                val hashKey = "${src.path}::$rawRel::$sha256"
                                if (tombHash.contains(hashKey)) {
                                    tmpFile.delete()
                                    tombFast.add(fastKey)
                                    skippedCount++
                                    continue
                                }
                                val existingHash = byHashKey[hashKey]
                                if (existingHash != null) {
                                    tmpFile.delete()
                                    seenIds.add(existingHash.optString("id"))
                                    existingHash.put("sourceExists", true)
                                    existingHash.put("sourceModifiedMs", fMod)
                                    byFastKey[fastKey] = existingHash
                                    skippedCount++
                                    pendingDirty++
                                    flushIfNeeded()
                                    continue
                                }

                                val rawExt = child.extension.lowercase()
                                val sniffed = if (SNIFFABLE_EXTS.contains(rawExt)) detectRealExtension(tmpFile) else null
                                val effectiveExt = sniffed ?: rawExt
                                val detected = sniffed != null

                                val segs = (if (detected) "$rawRel.$sniffed" else rawRel)
                                    .split('/').filter { it.isNotEmpty() }.map { sanitizeSegment(it) }
                                val safeRel = (src.vaultPrefix.split('/') + segs).joinToString("/")
                                val dstFile = uniqueDestination(safeRel, sha256.take(8))
                                dstFile.parentFile?.mkdirs()
                                if (!tmpFile.renameTo(dstFile)) {
                                    tmpFile.copyTo(dstFile, overwrite = false)
                                    tmpFile.delete()
                                }

                                val baseId = "${src.app}_${sha256.take(14)}_${rawRel.hashCode().toUInt().toString(16)}"
                                var finalId = baseId
                                var suffix = 2
                                while (idx.items.containsKey(finalId)) {
                                    finalId = "${baseId}_$suffix"
                                    suffix++
                                }

                                val entry = JSONObject()
                                entry.put("id", finalId)
                                entry.put("app", src.app)
                                entry.put("name", dstFile.name)
                                entry.put("originalName", fName)
                                entry.put("relativePath", rawRel)
                                entry.put("sourceRoot", src.path)
                                entry.put("sourceLabel", src.label)
                                entry.put("vaultPath", dstFile.absolutePath)
                                entry.put("ext", effectiveExt)
                                entry.put("rawExt", rawExt)
                                entry.put("detectedFromMagic", detected)
                                entry.put("size", dstFile.length())
                                entry.put("sourceModifiedMs", fMod)
                                entry.put("savedAtMs", System.currentTimeMillis())
                                entry.put("sha256", sha256)
                                entry.put("sourceExists", true)

                                idx.items[finalId] = entry
                                byHashKey[hashKey] = entry
                                byFastKey[fastKey] = entry
                                seenIds.add(finalId)
                                copiedCount++
                                copiedBytes += dstFile.length()
                                pendingDirty++
                                flushIfNeeded()
                            } catch (e: InterruptedException) {
                                throw e
                            } catch (_: Exception) {
                                failedCount++
                            }
                        }
                    }
                }

                // 2. Deep scan accessible phone storage for scattered `Snapchat-*` files
                //    (e.g. Pictures/Instagram, DCIM/Restored, Xender/image, Pictures/Screenshots, etc.)
                if (!cancelRequested.get()) {
                    val extRoot = File(DEEP_SNAP_ROOT)
                    if (extRoot.exists() && extRoot.isDirectory) {
                        val knownRootsLower = KNOWN_SOURCES.map { it.path.lowercase() }.toSet()
                        val deepStack = ArrayDeque<Pair<File, Int>>()
                        deepStack.addLast(extRoot to 0)
                        while (deepStack.isNotEmpty() && !cancelRequested.get()) {
                            val (dir, depth) = deepStack.removeLast()
                            if (depth > 6) continue
                            val dPath = dir.absolutePath
                            val dLow = dPath.lowercase()
                            // Skip kernel-locked Android/data & Android/obb and already-scanned exact roots
                            if (dLow.startsWith("/storage/emulated/0/android/data") ||
                                dLow.startsWith("/storage/emulated/0/android/obb") ||
                                dLow.startsWith("/storage/emulated/0/android/media/com.whatsapp")) {
                                continue
                            }
                            if (depth > 0 && knownRootsLower.contains(dLow)) {
                                continue
                            }
                            val children = try { dir.listFiles() } catch (_: Exception) { null } ?: continue
                            for (child in children) {
                                if (cancelRequested.get()) break
                                try {
                                    val fName = child.name
                                    if (fName.startsWith(".trashed-")) continue
                                    if (child.isDirectory) {
                                        if (fName.equals(".trash", true) ||
                                            fName.equals(".thumbs", true) ||
                                            fName.equals(".shared", true)) {
                                            continue
                                        }
                                        deepStack.addLast(child to (depth + 1))
                                        continue
                                    }
                                    if (!child.isFile) continue
                                    if (!fName.lowercase().startsWith("snapchat-")) continue
                                    val fSize = child.length()
                                    if (fSize <= 0L) continue
                                    val fMod = child.lastModified()
                                    val parentFolder = child.parentFile?.name ?: "Phone"
                                    val rawRel = child.absolutePath.removePrefix(DEEP_SNAP_ROOT).trimStart('/')
                                    scannedCount++
                                    currentFolder = "Deep Scan/$parentFolder"

                                    val fastKey = "$DEEP_SNAP_ROOT::$rawRel::$fSize::$fMod"
                                    if (tombFast.contains(fastKey)) {
                                        skippedCount++
                                        continue
                                    }
                                    val existingFast = byFastKey[fastKey]
                                    if (existingFast != null) {
                                        seenIds.add(existingFast.optString("id"))
                                        if (!existingFast.optBoolean("sourceExists", true)) {
                                            existingFast.put("sourceExists", true)
                                            pendingDirty++
                                        }
                                        skippedCount++
                                        flushIfNeeded()
                                        continue
                                    }

                                    val tmpFile = File(tempRoot(), "copy_${System.nanoTime()}.part")
                                    val sha256 = copyAndHash(child, tmpFile)
                                    val hashKey = "$DEEP_SNAP_ROOT::$rawRel::$sha256"
                                    if (tombHash.contains(hashKey)) {
                                        tmpFile.delete()
                                        tombFast.add(fastKey)
                                        skippedCount++
                                        continue
                                    }
                                    val existingHash = byHashKey[hashKey]
                                    if (existingHash != null) {
                                        tmpFile.delete()
                                        seenIds.add(existingHash.optString("id"))
                                        existingHash.put("sourceExists", true)
                                        existingHash.put("sourceModifiedMs", fMod)
                                        byFastKey[fastKey] = existingHash
                                        skippedCount++
                                        pendingDirty++
                                        flushIfNeeded()
                                        continue
                                    }

                                    val rawExt = child.extension.lowercase()
                                    val sniffed = if (SNIFFABLE_EXTS.contains(rawExt)) detectRealExtension(tmpFile) else null
                                    val effectiveExt = sniffed ?: rawExt
                                    val detected = sniffed != null

                                    val segs = (if (detected) "$rawRel.$sniffed" else rawRel)
                                        .split('/').filter { it.isNotEmpty() }.map { sanitizeSegment(it) }
                                    val safeRel = (listOf("snapchat", "deep_found") + segs).joinToString("/")
                                    val dstFile = uniqueDestination(safeRel, sha256.take(8))
                                    dstFile.parentFile?.mkdirs()
                                    if (!tmpFile.renameTo(dstFile)) {
                                        tmpFile.copyTo(dstFile, overwrite = false)
                                        tmpFile.delete()
                                    }

                                    val baseId = "snapchat_${sha256.take(14)}_${rawRel.hashCode().toUInt().toString(16)}"
                                    var finalId = baseId
                                    var suffix = 2
                                    while (idx.items.containsKey(finalId)) {
                                        finalId = "${baseId}_$suffix"
                                        suffix++
                                    }

                                    val entry = JSONObject()
                                    entry.put("id", finalId)
                                    entry.put("app", "snapchat")
                                    entry.put("name", dstFile.name)
                                    entry.put("originalName", fName)
                                    entry.put("relativePath", rawRel)
                                    entry.put("sourceRoot", DEEP_SNAP_ROOT)
                                    entry.put("sourceLabel", "Snapchat ($parentFolder)")
                                    entry.put("vaultPath", dstFile.absolutePath)
                                    entry.put("ext", effectiveExt)
                                    entry.put("rawExt", rawExt)
                                    entry.put("detectedFromMagic", detected)
                                    entry.put("size", dstFile.length())
                                    entry.put("sourceModifiedMs", fMod)
                                    entry.put("savedAtMs", System.currentTimeMillis())
                                    entry.put("sha256", sha256)
                                    entry.put("sourceExists", true)

                                    idx.items[finalId] = entry
                                    byHashKey[hashKey] = entry
                                    byFastKey[fastKey] = entry
                                    seenIds.add(finalId)
                                    copiedCount++
                                    copiedBytes += dstFile.length()
                                    pendingDirty++
                                    flushIfNeeded()
                                } catch (e: InterruptedException) {
                                    throw e
                                } catch (_: Exception) {
                                    failedCount++
                                }
                            }
                        }
                        scannedRoots.add(DEEP_SNAP_ROOT)
                    }
                }

                // Mark removed items (NEVER delete from vault)
                if (!cancelRequested.get() && scannedRoots.isNotEmpty()) {
                    for (obj in idx.items.values) {
                        val sr = obj.optString("sourceRoot")
                        if (!scannedRoots.contains(sr)) continue
                        val eid = obj.optString("id")
                        if (seenIds.contains(eid)) {
                            if (!obj.optBoolean("sourceExists", true)) {
                                obj.put("sourceExists", true)
                                pendingDirty++
                            }
                        } else if (obj.optBoolean("sourceExists", true)) {
                            obj.put("sourceExists", false)
                            pendingDirty++
                        }
                    }
                }

                flushIfNeeded(force = true)
                lastSyncFinishedMs = System.currentTimeMillis()
                currentFolder = ""
            } catch (_: InterruptedException) {
                lastError = "Sync cancelled"
            } catch (e: Exception) {
                lastError = e.message ?: "Sync failed"
            } finally {
                try { tempRoot().listFiles()?.forEach { it.delete() } } catch (_: Exception) {}
                isSyncing.set(false)
            }
        }.start()

        return mapOf("started" to true, "vaultPath" to vaultRoot().absolutePath)
    }

    fun deleteVaultItems(ids: List<String>): Map<String, Any> {
        var deletedCount = 0
        var freedBytes = 0L
        synchronized(lock) {
            val idx = loadIndexLocked()
            for (id in ids.toHashSet()) {
                val obj = idx.items.remove(id) ?: continue
                val vFile = File(obj.optString("vaultPath"))
                if (vFile.exists()) {
                    val len = vFile.length()
                    if (vFile.delete()) freedBytes += len
                    cleanupEmptyParents(vFile.parentFile)
                }
                val tomb = JSONObject()
                tomb.put("sourceRoot", obj.optString("sourceRoot"))
                tomb.put("relativePath", obj.optString("relativePath"))
                tomb.put("sha256", obj.optString("sha256"))
                tomb.put("size", obj.optLong("size", 0L))
                tomb.put("sourceModifiedMs", obj.optLong("sourceModifiedMs", 0L))
                tomb.put("deletedAtMs", System.currentTimeMillis())
                idx.tombstones.put(tomb)
                deletedCount++
            }
            saveIndexLocked(idx)
        }
        return mapOf("deletedCount" to deletedCount, "freedBytes" to freedBytes)
    }

    private fun cleanupEmptyParents(dir: File?) {
        val stop = filesRoot().absolutePath
        var cur = dir
        while (cur != null && cur.absolutePath != stop && cur.absolutePath.startsWith(stop)) {
            val list = cur.listFiles()
            if (list == null || list.isNotEmpty()) break
            if (!cur.delete()) break
            cur = cur.parentFile
        }
    }

    fun clearTombstones(): Int {
        return synchronized(lock) {
            val idx = loadIndexLocked()
            val cleared = idx.tombstones.length()
            saveIndexLocked(LoadedIndex(idx.items, JSONArray()))
            cleared
        }
    }
}
