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

class WhatsAppVaultManager(private val context: Context) {

    companion object {
        const val PRIMARY_WHATSAPP_PATH = "/storage/emulated/0/Android/media/com.whatsapp/WhatsApp"
        const val LEGACY_WHATSAPP_PATH = "/storage/emulated/0/WhatsApp"
        const val BUSINESS_WHATSAPP_PATH = "/storage/emulated/0/Android/media/com.whatsapp.w4b/WhatsApp Business"
        private const val INDEX_FILE_NAME = "vault_index.json"
        private const val FILES_DIR_NAME = "files"
        private const val TEMP_DIR_NAME = ".tmp_copy"
        val CORE_WHATSAPP_FOLDERS = listOf(
            ".Shared",
            ".StickerThumbs",
            ".Thumbs",
            "Backups",
            "Media"
        )
        private val EXCLUDED_TOP_FOLDERS = setOf(".trash", "databases")
        private val SNIFFABLE_EXTS = setOf("", "tmp", "thumb", "stickerthumb", "chk", "enc", "cache", "bin")
        private val VIDEO_EXTS = setOf("mp4", "mkv", "mov", "avi", "webm", "3gp", "m4v", "flv", "ts", "wmv")
    }

    private val lock = Any()
    private val isSyncing = AtomicBoolean(false)
    private val cancelRequested = AtomicBoolean(false)

    @Volatile private var scannedCount: Int = 0
    @Volatile private var copiedCount: Int = 0
    @Volatile private var skippedCount: Int = 0
    @Volatile private var failedCount: Int = 0
    @Volatile private var copiedBytes: Long = 0L
    @Volatile private var currentFolder: String = ""
    @Volatile private var lastError: String = ""
    @Volatile private var lastSyncFinishedMs: Long = 0L

    private fun vaultRoot(): File {
        // Matches Flutter's getApplicationDocumentsDirectory() on Android (app_flutter/)
        val base = File(context.filesDir.parentFile ?: context.filesDir, "app_flutter")
        val dir = File(base, "whatsapp_vault")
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
        val candidates = listOf(
            mapOf("id" to "primary", "label" to "WhatsApp (Android/media)", "path" to PRIMARY_WHATSAPP_PATH),
            mapOf("id" to "legacy", "label" to "WhatsApp (Legacy)", "path" to LEGACY_WHATSAPP_PATH),
            mapOf("id" to "business", "label" to "WhatsApp Business", "path" to BUSINESS_WHATSAPP_PATH)
        )
        val result = ArrayList<Map<String, Any>>()
        for (c in candidates) {
            val p = c["path"] as String
            val dir = File(p)
            val exists = try { dir.exists() && dir.isDirectory } catch (_: Exception) { false }
            val readable = try { exists && dir.listFiles() != null } catch (_: Exception) { false }
            result.add(
                mapOf(
                    "id" to (c["id"] as String),
                    "label" to (c["label"] as String),
                    "path" to p,
                    "exists" to exists,
                    "readable" to readable
                )
            )
        }
        return mapOf(
            "hasAllFiles" to hasAllFilesPermission(),
            "vaultPath" to vaultRoot().absolutePath,
            "sources" to result
        )
    }

    private data class LoadedIndex(
        val items: LinkedHashMap<String, JSONObject>,
        val tombstones: JSONArray,
        val visitedFolders: JSONObject
    )

    private fun loadIndexLocked(): LoadedIndex {
        val items = LinkedHashMap<String, JSONObject>()
        var tombstones = JSONArray()
        var visitedFolders = JSONObject()
        val file = indexFile()
        if (!file.exists()) return LoadedIndex(items, tombstones, visitedFolders)
        try {
            val raw = file.readText(Charsets.UTF_8)
            val obj = JSONObject(raw)
            val arr = obj.optJSONArray("items") ?: JSONArray()
            for (i in 0 until arr.length()) {
                val it = arr.optJSONObject(i) ?: continue
                val id = it.optString("id")
                if (id.isNotEmpty()) items[id] = it
            }
            tombstones = obj.optJSONArray("tombstones") ?: JSONArray()
            visitedFolders = obj.optJSONObject("visitedFolders") ?: JSONObject()
        } catch (_: Exception) {
            // Keep empty safe structure if index unreadable
        }
        return LoadedIndex(items, tombstones, visitedFolders)
    }

    private fun saveIndexLocked(index: LoadedIndex) {
        val root = JSONObject()
        root.put("version", 2)
        root.put("updatedAtMs", System.currentTimeMillis())
        val arr = JSONArray()
        for (v in index.items.values) arr.put(v)
        root.put("items", arr)
        root.put("tombstones", index.tombstones)
        root.put("visitedFolders", index.visitedFolders)

        val target = indexFile()
        val tmp = File(vaultRoot(), "$INDEX_FILE_NAME.tmp")
        tmp.writeText(root.toString(), Charsets.UTF_8)
        if (!tmp.renameTo(target)) {
            target.writeText(root.toString(), Charsets.UTF_8)
            tmp.delete()
        }
    }

    /**
     * Reads first 16 bytes to detect real media/document format inside `.tmp`,
     * `.thumb`, `.stickerthumb`, or extensionless files (e.g. `.Shared`, `.Thumbs`,
     * `.StickerThumbs`, `.trash`).
     */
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
                // JPEG: FF D8 FF
                b0 == 0xFF && b1 == 0xD8 && b2 == 0xFF -> "jpg"
                // PNG: 89 50 4E 47
                b0 == 0x89 && b1 == 0x50 && b2 == 0x4E && b3 == 0x47 -> "png"
                // WEBP: RIFF....WEBP
                read >= 12 &&
                    b0 == 0x52 && b1 == 0x49 && b2 == 0x46 && b3 == 0x46 &&
                    header[8].toInt() == 0x57 && header[9].toInt() == 0x45 &&
                    header[10].toInt() == 0x42 && header[11].toInt() == 0x50 -> "webp"
                // GIF: GIF8
                b0 == 0x47 && b1 == 0x49 && b2 == 0x46 && b3 == 0x38 -> "gif"
                // MP4/MOV/M4A/HEIC/AVIF: ....ftyp<brand>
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
                // OGG / OPUS: OggS
                b0 == 0x4F && b1 == 0x67 && b2 == 0x67 && b3 == 0x53 -> "ogg"
                // PDF: %PDF
                b0 == 0x25 && b1 == 0x50 && b2 == 0x44 && b3 == 0x46 -> "pdf"
                // ZIP/DOCX/PPTX: PK\x03\x04
                b0 == 0x50 && b1 == 0x4B && b2 == 0x03 && b3 == 0x04 -> "zip"
                // MP3 (ID3 tag or frame sync)
                (b0 == 0x49 && b1 == 0x44 && b2 == 0x33) ||
                    (b0 == 0xFF && (b1 == 0xFB || b1 == 0xF3 || b1 == 0xF2)) -> "mp3"
                else -> null
            }
        } catch (_: Exception) {
            null
        }
    }

    /** Distinguishes real video vs audio-only `.m4a` inside ISO BMFF / MP4 containers. */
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

    private fun isExcludedRelativePath(relPath: String): Boolean {
        val normalized = relPath.trimStart('/').lowercase()
        return EXCLUDED_TOP_FOLDERS.any { ex ->
            normalized == ex || normalized.startsWith("$ex/")
        }
    }

    /** Permanently removes previously vaulted `.trash` and `Databases` items. */
    private fun purgeExcludedEntriesLocked(idx: LoadedIndex): Boolean {
        var changed = false
        val toRemove = ArrayList<String>()
        for ((id, obj) in idx.items) {
            val rp = obj.optString("relativePath")
            if (isExcludedRelativePath(rp)) {
                val vPath = obj.optString("vaultPath")
                if (vPath.isNotEmpty()) {
                    val vFile = File(vPath)
                    if (vFile.exists()) {
                        vFile.delete()
                        cleanupEmptyParents(vFile.parentFile)
                    }
                }
                toRemove.add(id)
                changed = true
            }
        }
        for (id in toRemove) idx.items.remove(id)

        val keysToRemove = ArrayList<String>()
        val keys = idx.visitedFolders.keys()
        while (keys.hasNext()) {
            val k = keys.next()
            if (EXCLUDED_TOP_FOLDERS.contains(k.lowercase())) {
                keysToRemove.add(k)
            }
        }
        for (k in keysToRemove) {
            idx.visitedFolders.remove(k)
            changed = true
        }
        return changed
    }

    private fun visitedFoldersToList(visited: JSONObject): List<Map<String, Any>> {
        val out = ArrayList<Map<String, Any>>()
        val keys = visited.keys()
        while (keys.hasNext()) {
            val k = keys.next()
            val obj = visited.optJSONObject(k) ?: continue
            out.add(
                mapOf(
                    "name" to k,
                    "actualName" to obj.optString("actualName", k),
                    "exists" to obj.optBoolean("exists", false),
                    "visited" to obj.optBoolean("visited", false),
                    "fileCount" to obj.optInt("fileCount", 0),
                    "totalBytes" to obj.optLong("totalBytes", 0L),
                    "lastVisitedMs" to obj.optLong("lastVisitedMs", 0L)
                )
            )
        }
        return out
    }

    private fun sanitizeSegment(raw: String): String {
        val cleaned = raw.replace(Regex("[\\\\:*?\"<>|]"), "_")
        return if (cleaned.isEmpty() || cleaned == "." || cleaned == "..") "_" else cleaned
    }

    private fun relativeSafePath(basePrefix: String, rawRel: String): String {
        val segs = rawRel.split('/').filter { it.isNotEmpty() }.map { sanitizeSegment(it) }
        val combined = if (basePrefix.isEmpty()) segs else listOf(sanitizeSegment(basePrefix)) + segs
        return combined.joinToString("/")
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
                    if (cancelRequested.get()) {
                        throw InterruptedException("Sync cancelled")
                    }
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

    private fun entryKey(sourceRoot: String, relPath: String): String = "$sourceRoot::$relPath"

    fun getVaultStatus(): Map<String, Any> {
        var visitedList: List<Map<String, Any>> = emptyList()
        val stats = synchronized(lock) {
            val idx = loadIndexLocked()
            if (purgeExcludedEntriesLocked(idx)) {
                saveIndexLocked(idx)
            }
            visitedList = visitedFoldersToList(idx.visitedFolders)
            var totalBytes = 0L
            var removedCount = 0
            var existingItems = 0
            for (obj in idx.items.values) {
                val vPath = obj.optString("vaultPath")
                if (vPath.isEmpty() || !File(vPath).exists()) continue
                existingItems++
                totalBytes += obj.optLong("size", 0L)
                if (!obj.optBoolean("sourceExists", true)) {
                    removedCount++
                }
            }
            Triple(Triple(existingItems, totalBytes, removedCount), idx.tombstones.length(), idx.items.size)
        }
        return mapOf(
            "isSyncing" to isSyncing.get(),
            "hasAllFiles" to hasAllFilesPermission(),
            "vaultPath" to vaultRoot().absolutePath,
            "totalItems" to stats.first.first,
            "totalBytes" to stats.first.second,
            "removedFromWaCount" to stats.first.third,
            "tombstoneCount" to stats.second,
            "visitedFolders" to visitedList,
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
            var dirty = purgeExcludedEntriesLocked(idx)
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
                var detectedFromMagic = obj.optBoolean("detectedFromMagic", false)
                // Upgrade previously saved `.tmp`/`.thumb`/extensionless items lazily
                if (!detectedFromMagic && SNIFFABLE_EXTS.contains(ext)) {
                    val sniffed = detectRealExtension(vFile)
                    if (sniffed != null) {
                        ext = sniffed
                        detectedFromMagic = true
                        obj.put("ext", sniffed)
                        obj.put("rawExt", rawExt)
                        obj.put("detectedFromMagic", true)
                        dirty = true
                    }
                } else if (detectedFromMagic && VIDEO_EXTS.contains(ext)) {
                    // Re-verify previously sniffed `ftyp` files so HEIC/M4A/corrupt files aren't mislabeled as mp4
                    val verified = detectRealExtension(vFile)
                    if (verified == null) {
                        ext = rawExt
                        detectedFromMagic = false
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
                        "name" to obj.optString("name", vFile.name),
                        "originalName" to obj.optString("originalName", vFile.name),
                        "relativePath" to obj.optString("relativePath"),
                        "sourceRoot" to obj.optString("sourceRoot"),
                        "sourceLabel" to obj.optString("sourceLabel"),
                        "vaultPath" to vPath,
                        "ext" to ext,
                        "rawExt" to rawExt,
                        "detectedFromMagic" to detectedFromMagic,
                        "size" to size,
                        "sourceModifiedMs" to obj.optLong("sourceModifiedMs", 0L),
                        "savedAtMs" to obj.optLong("savedAtMs", 0L),
                        "sha256" to obj.optString("sha256"),
                        "sourceExists" to srcExists,
                        "isReplacedHistory" to obj.optBoolean("isReplacedHistory", false)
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
                "removedFromWaCount" to removedCount,
                "tombstoneCount" to idx.tombstones.length(),
                "visitedFolders" to visitedFoldersToList(idx.visitedFolders),
                "items" to out
            )
        }
    }

    fun cancelSync(): Boolean {
        if (!isSyncing.get()) return false
        cancelRequested.set(true)
        return true
    }

    fun startSync(sources: List<Map<String, String>>): Map<String, Any> {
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

        val effectiveSources = if (sources.isNotEmpty()) {
            sources
        } else {
            val primary = File(PRIMARY_WHATSAPP_PATH)
            val legacy = File(LEGACY_WHATSAPP_PATH)
            when {
                primary.exists() && primary.isDirectory -> listOf(
                    mapOf("path" to PRIMARY_WHATSAPP_PATH, "prefix" to "", "label" to "WhatsApp")
                )
                legacy.exists() && legacy.isDirectory -> listOf(
                    mapOf("path" to LEGACY_WHATSAPP_PATH, "prefix" to "", "label" to "WhatsApp (Legacy)")
                )
                else -> emptyList()
            }
        }

        Thread {
            try {
                // Clean leftover temp files from interrupted previous sync
                try {
                    tempRoot().listFiles()?.forEach { it.delete() }
                } catch (_: Exception) {}

                val indexSnapshot = synchronized(lock) { loadIndexLocked() }

                // Lookup maps for O(1) duplicate / tombstone checks
                val byHashKey = HashMap<String, JSONObject>() // "$srcRoot::$relPath::$sha256"
                val byFastKey = HashMap<String, JSONObject>() // "$srcRoot::$relPath::$size::$modMs"
                val tombstoneHash = HashSet<String>()
                val tombstoneFast = HashSet<String>()

                for (obj in indexSnapshot.items.values) {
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

                for (i in 0 until indexSnapshot.tombstones.length()) {
                    val t = indexSnapshot.tombstones.optJSONObject(i) ?: continue
                    val sr = t.optString("sourceRoot")
                    val rp = t.optString("relativePath")
                    val sha = t.optString("sha256")
                    val sz = t.optLong("size", -1L)
                    val mod = t.optLong("sourceModifiedMs", -1L)
                    if (sha.isNotEmpty()) tombstoneHash.add("$sr::$rp::$sha")
                    tombstoneFast.add("$sr::$rp::$sz::$mod")
                }

                val seenEntryIds = HashSet<String>()
                val scannedRoots = HashSet<String>()
                val seenSourceRelKeys = HashSet<String>()
                var pendingDirty = 0

                fun flushIfNeeded(force: Boolean = false) {
                    if (force || pendingDirty >= 25) {
                        synchronized(lock) {
                            saveIndexLocked(indexSnapshot)
                        }
                        pendingDirty = 0
                    }
                }

                for (srcInfo in effectiveSources) {
                    if (cancelRequested.get()) break
                    val rootPath = srcInfo["path"] ?: continue
                    val prefix = srcInfo["prefix"] ?: ""
                    val label = srcInfo["label"] ?: "WhatsApp"
                    val rootDir = File(rootPath)
                    if (!rootDir.exists() || !rootDir.isDirectory) {
                        continue
                    }
                    val canList = try { rootDir.listFiles() != null } catch (_: Exception) { false }
                    if (!canList) {
                        lastError = "Permission denied reading $rootPath"
                        continue
                    }
                    scannedRoots.add(rootPath)

                    // Track explicit visit status for all 7 core folders (case-insensitive)
                    val isPrimaryRoot = rootPath == PRIMARY_WHATSAPP_PATH || prefix.isEmpty()
                    val coreStats = LinkedHashMap<String, Triple<String, Int, Long>>() // canonical -> (actualName, count, bytes)
                    val topChildren = try { rootDir.listFiles() } catch (_: Exception) { null } ?: emptyArray()
                    val topDirMap = HashMap<String, File>()
                    for (tc in topChildren) {
                        if (tc.isDirectory) topDirMap[tc.name.lowercase()] = tc
                    }
                    if (isPrimaryRoot) {
                        val nowVisit = System.currentTimeMillis()
                        for (canon in CORE_WHATSAPP_FOLDERS) {
                            val match = topDirMap[canon.lowercase()]
                            val exists = match != null && match.exists()
                            val vObj = JSONObject()
                            vObj.put("actualName", match?.name ?: canon)
                            vObj.put("exists", exists)
                            vObj.put("visited", exists && (try { match.listFiles() != null } catch (_: Exception) { false }))
                            vObj.put("fileCount", 0)
                            vObj.put("totalBytes", 0L)
                            vObj.put("lastVisitedMs", if (exists) nowVisit else 0L)
                            indexSnapshot.visitedFolders.put(canon, vObj)
                            if (match != null) coreStats[match.name.lowercase()] = Triple(canon, 0, 0L)
                        }
                        // Also record any extra top-level folder present inside WhatsApp/ (except excluded)
                        for (tc in topChildren) {
                            if (!tc.isDirectory) continue
                            val low = tc.name.lowercase()
                            if (EXCLUDED_TOP_FOLDERS.contains(low)) continue
                            if (!coreStats.containsKey(low)) {
                                val vObj = JSONObject()
                                vObj.put("actualName", tc.name)
                                vObj.put("exists", true)
                                vObj.put("visited", try { tc.listFiles() != null } catch (_: Exception) { false })
                                vObj.put("fileCount", 0)
                                vObj.put("totalBytes", 0L)
                                vObj.put("lastVisitedMs", nowVisit)
                                indexSnapshot.visitedFolders.put(tc.name, vObj)
                                coreStats[low] = Triple(tc.name, 0, 0L)
                            }
                        }
                    }

                    val stack = ArrayDeque<File>()
                    stack.addLast(rootDir)

                    while (stack.isNotEmpty() && !cancelRequested.get()) {
                        val dir = stack.removeLast()
                        val relDir = dir.absolutePath.removePrefix(rootDir.absolutePath).trimStart('/')
                        currentFolder = if (relDir.isEmpty()) label else relDir

                        val children = try { dir.listFiles() } catch (_: Exception) { null } ?: continue
                        for (child in children) {
                            if (cancelRequested.get()) break
                            try {
                                if (child.isDirectory) {
                                    val childRel = child.absolutePath.removePrefix(rootDir.absolutePath).trimStart('/')
                                    if (isExcludedRelativePath(childRel)) {
                                        continue
                                    }
                                    stack.addLast(child)
                                    continue
                                }
                                if (!child.isFile) continue
                                val fName = child.name
                                // Skip 0-byte .nomedia marker files while still scanning the folders containing them
                                if (fName.equals(".nomedia", ignoreCase = true) && child.length() == 0L) {
                                    continue
                                }
                                val fSize = child.length()
                                if (fSize <= 0L) continue
                                val fMod = child.lastModified()
                                val rawRel = child.absolutePath.removePrefix(rootDir.absolutePath).trimStart('/')
                                if (isExcludedRelativePath(rawRel)) {
                                    continue
                                }
                                if (isPrimaryRoot && rawRel.contains('/')) {
                                    val topLow = rawRel.substringBefore('/').lowercase()
                                    val prev = coreStats[topLow]
                                    if (prev != null) {
                                        coreStats[topLow] = Triple(prev.first, prev.second + 1, prev.third + fSize)
                                    }
                                }
                                val srcRelKey = entryKey(rootPath, rawRel)
                                seenSourceRelKeys.add(srcRelKey)
                                scannedCount++

                                val fastKey = "$rootPath::$rawRel::$fSize::$fMod"

                                // 1. Fast check: user explicitly deleted this exact version
                                if (tombstoneFast.contains(fastKey)) {
                                    skippedCount++
                                    continue
                                }

                                // 2. Fast check: already backed up in vault with exact size & modified time
                                val existingFast = byFastKey[fastKey]
                                if (existingFast != null) {
                                    val eid = existingFast.optString("id")
                                    seenEntryIds.add(eid)
                                    if (!existingFast.optBoolean("sourceExists", true)) {
                                        existingFast.put("sourceExists", true)
                                        existingFast.put("isReplacedHistory", false)
                                        pendingDirty++
                                    }
                                    skippedCount++
                                    flushIfNeeded()
                                    continue
                                }

                                // 3. Copy to temp file while computing SHA-256 (single I/O pass)
                                val tmpFile = File(tempRoot(), "copy_${System.nanoTime()}.part")
                                val sha256 = copyAndHash(child, tmpFile)
                                val hashKey = "$rootPath::$rawRel::$sha256"

                                // 4. Check tombstones by content hash (prevents resurrecting deleted item)
                                if (tombstoneHash.contains(hashKey)) {
                                    tmpFile.delete()
                                    tombstoneFast.add(fastKey)
                                    skippedCount++
                                    continue
                                }

                                // 5. Check existing vault entry by content hash (same file, maybe touched timestamp)
                                val existingHash = byHashKey[hashKey]
                                if (existingHash != null) {
                                    tmpFile.delete()
                                    val eid = existingHash.optString("id")
                                    seenEntryIds.add(eid)
                                    existingHash.put("sourceExists", true)
                                    existingHash.put("sourceModifiedMs", fMod)
                                    existingHash.put("isReplacedHistory", false)
                                    byFastKey[fastKey] = existingHash
                                    skippedCount++
                                    pendingDirty++
                                    flushIfNeeded()
                                    continue
                                }

                                // 6. Detect real media/doc format for .tmp / .thumb / extensionless files
                                val rawExt = child.extension.lowercase()
                                val sniffedExt = if (SNIFFABLE_EXTS.contains(rawExt)) {
                                    detectRealExtension(tmpFile)
                                } else null
                                val effectiveExt = sniffedExt ?: rawExt
                                val detectedFromMagic = sniffedExt != null

                                // 7. Brand new file OR updated content at the same path!
                                //    NEVER overwrite existing vault copy — keep old versions safely!
                                val shortHash = sha256.take(8)
                                val relWithReadableExt = if (detectedFromMagic) {
                                    "$rawRel.$sniffedExt"
                                } else {
                                    rawRel
                                }
                                val safeRel = relativeSafePath(prefix, relWithReadableExt)
                                val dstFile = uniqueDestination(safeRel, shortHash)
                                dstFile.parentFile?.mkdirs()

                                val moved = tmpFile.renameTo(dstFile)
                                if (!moved) {
                                    tmpFile.copyTo(dstFile, overwrite = false)
                                    tmpFile.delete()
                                }

                                val newId = sha256.take(16) + "_" + rawRel.hashCode().toUInt().toString(16)
                                var finalId = newId
                                var suffix = 2
                                while (indexSnapshot.items.containsKey(finalId)) {
                                    finalId = "${newId}_$suffix"
                                    suffix++
                                }

                                val entry = JSONObject()
                                entry.put("id", finalId)
                                entry.put("name", dstFile.name)
                                entry.put("originalName", fName)
                                entry.put("relativePath", rawRel)
                                entry.put("sourceRoot", rootPath)
                                entry.put("sourceLabel", label)
                                entry.put("vaultPath", dstFile.absolutePath)
                                entry.put("ext", effectiveExt)
                                entry.put("rawExt", rawExt)
                                entry.put("detectedFromMagic", detectedFromMagic)
                                entry.put("size", dstFile.length())
                                entry.put("sourceModifiedMs", fMod)
                                entry.put("savedAtMs", System.currentTimeMillis())
                                entry.put("sha256", sha256)
                                entry.put("sourceExists", true)
                                entry.put("isReplacedHistory", false)

                                indexSnapshot.items[finalId] = entry
                                byHashKey[hashKey] = entry
                                byFastKey[fastKey] = entry
                                seenEntryIds.add(finalId)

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

                    if (isPrimaryRoot) {
                        for ((_, triple) in coreStats) {
                            val existingObj = indexSnapshot.visitedFolders.optJSONObject(triple.first)
                            if (existingObj != null) {
                                existingObj.put("fileCount", triple.second)
                                existingObj.put("totalBytes", triple.third)
                            }
                        }
                        pendingDirty++
                    }
                }

                // Update sourceExists flags for items whose sourceRoot was actually scanned.
                // NEVER delete any item from the vault!
                if (!cancelRequested.get() && scannedRoots.isNotEmpty()) {
                    for (obj in indexSnapshot.items.values) {
                        val sr = obj.optString("sourceRoot")
                        if (!scannedRoots.contains(sr)) continue
                        val eid = obj.optString("id")
                        val rp = obj.optString("relativePath")
                        val srcRelKey = entryKey(sr, rp)

                        if (seenEntryIds.contains(eid)) {
                            if (!obj.optBoolean("sourceExists", true)) {
                                obj.put("sourceExists", true)
                                obj.put("isReplacedHistory", false)
                                pendingDirty++
                            }
                        } else if (seenSourceRelKeys.contains(srcRelKey)) {
                            // Same path still exists in WhatsApp, meaning WhatsApp replaced it with a newer file!
                            // Old version stays safely preserved in vault.
                            if (obj.optBoolean("sourceExists", true) || !obj.optBoolean("isReplacedHistory", false)) {
                                obj.put("sourceExists", false)
                                obj.put("isReplacedHistory", true)
                                pendingDirty++
                            }
                        } else {
                            // Removed/deleted from WhatsApp! Stays safely preserved in vault.
                            if (obj.optBoolean("sourceExists", true)) {
                                obj.put("sourceExists", false)
                                obj.put("isReplacedHistory", false)
                                pendingDirty++
                            }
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
                try {
                    tempRoot().listFiles()?.forEach { it.delete() }
                } catch (_: Exception) {}
                isSyncing.set(false)
            }
        }.start()

        return mapOf(
            "started" to true,
            "sourceCount" to effectiveSources.size,
            "vaultPath" to vaultRoot().absolutePath
        )
    }

    fun deleteVaultItems(ids: List<String>): Map<String, Any> {
        var deletedCount = 0
        var freedBytes = 0L
        synchronized(lock) {
            val idx = loadIndexLocked()
            val idSet = ids.toHashSet()
            for (id in idSet) {
                val obj = idx.items.remove(id) ?: continue
                val vPath = obj.optString("vaultPath")
                val vFile = File(vPath)
                if (vFile.exists()) {
                    val len = vFile.length()
                    if (vFile.delete()) {
                        freedBytes += len
                    }
                    // Clean empty parent directories inside vault/files
                    cleanupEmptyParents(vFile.parentFile)
                }
                // Record tombstone so next auto-sync won't resurrect user-deleted item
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
        return mapOf(
            "deletedCount" to deletedCount,
            "freedBytes" to freedBytes
        )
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
            val fresh = LoadedIndex(idx.items, JSONArray(), idx.visitedFolders)
            saveIndexLocked(fresh)
            cleared
        }
    }
}
