package com.doremi.doremi_flutter

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Permanent local backup manager for WhatsApp (Android/media/com.whatsapp/WhatsApp).
 * Uses shared VaultStorageHelper, excludes `.trash` & `Databases`, tracks all 5 core
 * folders, and provides a 30-day recoverable soft-delete Trash bin.
 */
class WhatsAppVaultManager(private val context: Context) {

    companion object {
        const val PRIMARY_WHATSAPP_PATH = "/storage/emulated/0/Android/media/com.whatsapp/WhatsApp"
        const val LEGACY_WHATSAPP_PATH = "/storage/emulated/0/WhatsApp"
        const val BUSINESS_WHATSAPP_PATH = "/storage/emulated/0/Android/media/com.whatsapp.w4b/WhatsApp Business"
        private const val INDEX_FILE_NAME = "vault_index.json"
        private const val FILES_DIR_NAME = "files"
        private const val TRASH_DIR_NAME = "trash"
        private const val TEMP_DIR_NAME = ".tmp_copy"
        val CORE_WHATSAPP_FOLDERS = listOf(".Shared", ".StickerThumbs", ".Thumbs", "Backups", "Media")
        private val EXCLUDED_TOP_FOLDERS = setOf(".trash", "databases")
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

    private fun vaultRoot(): File = File(VaultStorageHelper.appFlutterDir(context), "whatsapp_vault").also { if (!it.exists()) it.mkdirs() }
    private fun filesRoot(): File = File(vaultRoot(), FILES_DIR_NAME).also { if (!it.exists()) it.mkdirs() }
    private fun trashRoot(): File = File(vaultRoot(), TRASH_DIR_NAME).also { if (!it.exists()) it.mkdirs() }
    private fun tempRoot(): File = File(vaultRoot(), TEMP_DIR_NAME).also { if (!it.exists()) it.mkdirs() }
    private fun indexFile(): File = File(vaultRoot(), INDEX_FILE_NAME)

    fun hasAllFilesPermission(): Boolean = VaultStorageHelper.hasAllFilesPermission()
    fun getVaultRootPath(): String = vaultRoot().absolutePath

    private fun isExcludedRelativePath(relPath: String): Boolean {
        val norm = relPath.trimStart('/').lowercase()
        return EXCLUDED_TOP_FOLDERS.any { ex -> norm == ex || norm.startsWith("$ex/") }
    }

    private data class LoadedIndex(
        val items: LinkedHashMap<String, JSONObject>,
        val trash: LinkedHashMap<String, JSONObject>,
        val tombstones: JSONArray,
        val visitedFolders: JSONObject
    )

    private fun loadIndexLocked(): LoadedIndex {
        val items = LinkedHashMap<String, JSONObject>()
        val trash = LinkedHashMap<String, JSONObject>()
        var tombstones = JSONArray()
        var visited = JSONObject()
        val file = indexFile()
        if (!file.exists()) return LoadedIndex(items, trash, tombstones, visited)
        try {
            val obj = JSONObject(file.readText(Charsets.UTF_8))
            val arr = obj.optJSONArray("items") ?: JSONArray()
            for (i in 0 until arr.length()) {
                val it = arr.optJSONObject(i) ?: continue
                val id = it.optString("id")
                if (id.isNotEmpty()) items[id] = it
            }
            val tArr = obj.optJSONArray("trash") ?: JSONArray()
            for (i in 0 until tArr.length()) {
                val it = tArr.optJSONObject(i) ?: continue
                val id = it.optString("id")
                if (id.isNotEmpty()) trash[id] = it
            }
            tombstones = obj.optJSONArray("tombstones") ?: JSONArray()
            visited = obj.optJSONObject("visitedFolders") ?: JSONObject()
            lastSyncFinishedMs = maxOf(lastSyncFinishedMs, obj.optLong("lastSyncFinishedMs", 0L))
        } catch (_: Exception) {}
        return LoadedIndex(items, trash, tombstones, visited)
    }

    private fun saveIndexLocked(idx: LoadedIndex) {
        val root = JSONObject().apply {
            put("version", 3)
            put("updatedAtMs", System.currentTimeMillis())
            put("lastSyncFinishedMs", lastSyncFinishedMs)
            put("items", JSONArray().apply { idx.items.values.forEach { put(it) } })
            put("trash", JSONArray().apply { idx.trash.values.forEach { put(it) } })
            put("tombstones", idx.tombstones)
            put("visitedFolders", idx.visitedFolders)
        }
        val target = indexFile()
        val tmp = File(vaultRoot(), "$INDEX_FILE_NAME.tmp")
        tmp.writeText(root.toString(), Charsets.UTF_8)
        if (!tmp.renameTo(target)) {
            target.writeText(root.toString(), Charsets.UTF_8)
            tmp.delete()
        }
    }

    private fun purgeExcludedAndExpiredLocked(idx: LoadedIndex): Boolean {
        var changed = false
        val dropIds = ArrayList<String>()
        for ((id, obj) in idx.items) {
            if (isExcludedRelativePath(obj.optString("relativePath"))) {
                val f = File(obj.optString("vaultPath"))
                if (f.exists()) {
                    f.delete()
                    VaultStorageHelper.cleanupEmptyParents(f.parentFile, filesRoot())
                }
                dropIds.add(id); changed = true
            }
        }
        dropIds.forEach { idx.items.remove(it) }

        val dropKeys = ArrayList<String>()
        val keys = idx.visitedFolders.keys()
        while (keys.hasNext()) {
            val k = keys.next()
            if (EXCLUDED_TOP_FOLDERS.contains(k.lowercase())) dropKeys.add(k)
        }
        dropKeys.forEach { idx.visitedFolders.remove(it); changed = true }

        val cutoff = System.currentTimeMillis() - VaultStorageHelper.TRASH_RETENTION_MS
        val expiredTrash = ArrayList<String>()
        for ((id, obj) in idx.trash) {
            if (obj.optLong("deletedAtMs", 0L) < cutoff) {
                File(obj.optString("trashPath")).takeIf { it.exists() }?.delete()
                expiredTrash.add(id); changed = true
            }
        }
        expiredTrash.forEach { idx.trash.remove(it) }
        return changed
    }

    private fun visitedFoldersToList(visited: JSONObject): List<Map<String, Any>> {
        val out = ArrayList<Map<String, Any>>()
        val keys = visited.keys()
        while (keys.hasNext()) {
            val k = keys.next()
            val obj = visited.optJSONObject(k) ?: continue
            out.add(mapOf(
                "name" to k,
                "actualName" to obj.optString("actualName", k),
                "exists" to obj.optBoolean("exists", false),
                "visited" to obj.optBoolean("visited", false),
                "fileCount" to obj.optInt("fileCount", 0),
                "totalBytes" to obj.optLong("totalBytes", 0L),
                "lastVisitedMs" to obj.optLong("lastVisitedMs", 0L)
            ))
        }
        return out
    }

    fun detectSourcePaths(): Map<String, Any> {
        val candidates = listOf(
            Triple("primary", "WhatsApp (Android/media)", PRIMARY_WHATSAPP_PATH),
            Triple("legacy", "WhatsApp (Legacy)", LEGACY_WHATSAPP_PATH),
            Triple("business", "WhatsApp Business", BUSINESS_WHATSAPP_PATH)
        )
        val result = candidates.map { (id, label, path) ->
            val dir = File(path)
            val exists = try { dir.exists() && dir.isDirectory } catch (_: Exception) { false }
            val readable = try { exists && dir.listFiles() != null } catch (_: Exception) { false }
            mapOf("id" to id, "label" to label, "path" to path, "exists" to exists, "readable" to readable)
        }
        return mapOf("hasAllFiles" to hasAllFilesPermission(), "vaultPath" to vaultRoot().absolutePath, "sources" to result)
    }

    fun getVaultStatus(): Map<String, Any> {
        var visitedList: List<Map<String, Any>> = emptyList()
        val stats = synchronized(lock) {
            val idx = loadIndexLocked()
            if (purgeExcludedAndExpiredLocked(idx)) saveIndexLocked(idx)
            visitedList = visitedFoldersToList(idx.visitedFolders)
            var bytes = 0L; var removed = 0; var existing = 0
            for (obj in idx.items.values) {
                val vp = obj.optString("vaultPath")
                if (vp.isEmpty() || !File(vp).exists()) continue
                existing++; bytes += obj.optLong("size", 0L)
                if (!obj.optBoolean("sourceExists", true)) removed++
            }
            Triple(existing, bytes, Pair(removed, Pair(idx.tombstones.length(), idx.trash.size)))
        }
        return mapOf(
            "isSyncing" to isSyncing.get(),
            "hasAllFiles" to hasAllFilesPermission(),
            "vaultPath" to vaultRoot().absolutePath,
            "totalItems" to stats.first,
            "totalBytes" to stats.second,
            "removedFromWaCount" to stats.third.first,
            "tombstoneCount" to stats.third.second.first,
            "trashCount" to stats.third.second.second,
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
            var dirty = purgeExcludedAndExpiredLocked(idx)
            val out = ArrayList<Map<String, Any>>(idx.items.size)
            var totalBytes = 0L; var removedCount = 0
            val toRemove = ArrayList<String>()
            for ((id, obj) in idx.items) {
                val vp = obj.optString("vaultPath")
                val vf = File(vp)
                if (vp.isEmpty() || !vf.exists()) { toRemove.add(id); dirty = true; continue }
                var ext = obj.optString("ext").lowercase()
                val rawExt = obj.optString("rawExt", ext).lowercase()
                var detected = obj.optBoolean("detectedFromMagic", false)
                if (!detected && VaultStorageHelper.SNIFFABLE_EXTS.contains(ext)) {
                    val sniffed = VaultStorageHelper.detectRealExtension(vf)
                    if (sniffed != null) {
                        ext = sniffed; detected = true
                        obj.put("ext", sniffed); obj.put("rawExt", rawExt); obj.put("detectedFromMagic", true); dirty = true
                    }
                } else if (detected && VaultStorageHelper.VIDEO_EXTS.contains(ext)) {
                    val verified = VaultStorageHelper.detectRealExtension(vf)
                    if (verified == null) {
                        ext = rawExt; detected = false
                        obj.put("ext", rawExt); obj.put("detectedFromMagic", false); dirty = true
                    } else if (verified != ext) {
                        ext = verified; obj.put("ext", verified); dirty = true
                    }
                }
                val size = obj.optLong("size", vf.length())
                val srcExists = obj.optBoolean("sourceExists", true)
                totalBytes += size
                if (!srcExists) removedCount++
                out.add(mapOf(
                    "id" to id, "name" to obj.optString("name", vf.name),
                    "originalName" to obj.optString("originalName", vf.name),
                    "relativePath" to obj.optString("relativePath"),
                    "sourceRoot" to obj.optString("sourceRoot"),
                    "sourceLabel" to obj.optString("sourceLabel"),
                    "vaultPath" to vp, "ext" to ext, "rawExt" to rawExt,
                    "detectedFromMagic" to detected, "size" to size,
                    "sourceModifiedMs" to obj.optLong("sourceModifiedMs", 0L),
                    "savedAtMs" to obj.optLong("savedAtMs", 0L),
                    "sha256" to obj.optString("sha256"),
                    "sourceExists" to srcExists,
                    "isReplacedHistory" to obj.optBoolean("isReplacedHistory", false)
                ))
            }
            if (dirty) {
                toRemove.forEach { idx.items.remove(it) }
                saveIndexLocked(idx)
            }
            mapOf(
                "vaultPath" to vaultRoot().absolutePath,
                "totalItems" to out.size, "totalBytes" to totalBytes,
                "removedFromWaCount" to removedCount,
                "tombstoneCount" to idx.tombstones.length(),
                "trashCount" to idx.trash.size,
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
        if (!hasAllFilesPermission()) return mapOf("started" to false, "error" to "all_files_required")
        if (!isSyncing.compareAndSet(false, true)) return mapOf("started" to false, "error" to "already_syncing")

        cancelRequested.set(false)
        scannedCount = 0; copiedCount = 0; skippedCount = 0; failedCount = 0
        copiedBytes = 0L; currentFolder = ""; lastError = ""

        val effectiveSources = if (sources.isNotEmpty()) sources else {
            val p = File(PRIMARY_WHATSAPP_PATH); val l = File(LEGACY_WHATSAPP_PATH)
            when {
                p.exists() && p.isDirectory -> listOf(mapOf("path" to PRIMARY_WHATSAPP_PATH, "prefix" to "", "label" to "WhatsApp"))
                l.exists() && l.isDirectory -> listOf(mapOf("path" to LEGACY_WHATSAPP_PATH, "prefix" to "", "label" to "WhatsApp (Legacy)"))
                else -> emptyList()
            }
        }

        Thread {
            try {
                try { tempRoot().listFiles()?.forEach { it.delete() } } catch (_: Exception) {}
                val idx = synchronized(lock) { loadIndexLocked() }
                val byHashKey = HashMap<String, JSONObject>()
                val byFastKey = HashMap<String, JSONObject>()
                val tombHash = HashSet<String>()
                val tombFast = HashSet<String>()
                for (obj in idx.items.values) {
                    if (!File(obj.optString("vaultPath")).exists()) continue
                    val sr = obj.optString("sourceRoot"); val rp = obj.optString("relativePath")
                    val sha = obj.optString("sha256")
                    if (sha.isNotEmpty()) byHashKey["$sr::$rp::$sha"] = obj
                    byFastKey["$sr::$rp::${obj.optLong("size", -1L)}::${obj.optLong("sourceModifiedMs", -1L)}"] = obj
                }
                for (i in 0 until idx.tombstones.length()) {
                    val t = idx.tombstones.optJSONObject(i) ?: continue
                    val sr = t.optString("sourceRoot"); val rp = t.optString("relativePath")
                    val sha = t.optString("sha256")
                    if (sha.isNotEmpty()) tombHash.add("$sr::$rp::$sha")
                    tombFast.add("$sr::$rp::${t.optLong("size", -1L)}::${t.optLong("sourceModifiedMs", -1L)}")
                }

                val seenIds = HashSet<String>(); val scannedRoots = HashSet<String>()
                val seenSrcRelKeys = HashSet<String>()
                var pendingDirty = 0
                fun flush(force: Boolean = false) {
                    if (force || pendingDirty >= 25) {
                        synchronized(lock) { saveIndexLocked(idx) }
                        pendingDirty = 0
                    }
                }

                for (srcInfo in effectiveSources) {
                    if (cancelRequested.get()) break
                    val rootPath = srcInfo["path"] ?: continue
                    val prefix = srcInfo["prefix"] ?: ""
                    val label = srcInfo["label"] ?: "WhatsApp"
                    val rootDir = File(rootPath)
                    if (!rootDir.exists() || !rootDir.isDirectory) continue
                    val topChildren = try { rootDir.listFiles() } catch (_: Exception) { null } ?: run {
                        lastError = "Permission denied reading $rootPath"; continue
                    }
                    scannedRoots.add(rootPath)
                    val isPrimary = rootPath == PRIMARY_WHATSAPP_PATH || prefix.isEmpty()
                    val coreStats = LinkedHashMap<String, Triple<String, Int, Long>>()
                    val topMap = topChildren.filter { it.isDirectory }.associateBy { it.name.lowercase() }
                    if (isPrimary) {
                        val nowV = System.currentTimeMillis()
                        for (canon in CORE_WHATSAPP_FOLDERS) {
                            val match = topMap[canon.lowercase()]
                            val exists = match != null && match.exists()
                            idx.visitedFolders.put(canon, JSONObject().apply {
                                put("actualName", match?.name ?: canon); put("exists", exists)
                                put("visited", exists && (try { match.listFiles() != null } catch (_: Exception) { false }))
                                put("fileCount", 0); put("totalBytes", 0L); put("lastVisitedMs", if (exists) nowV else 0L)
                            })
                            if (match != null) coreStats[match.name.lowercase()] = Triple(canon, 0, 0L)
                        }
                    }

                    val stack = ArrayDeque<File>().apply { addLast(rootDir) }
                    while (stack.isNotEmpty() && !cancelRequested.get()) {
                        val dir = stack.removeLast()
                        val relDir = dir.absolutePath.removePrefix(rootDir.absolutePath).trimStart('/')
                        currentFolder = if (relDir.isEmpty()) label else relDir
                        val children = try { dir.listFiles() } catch (_: Exception) { null } ?: continue
                        for (child in children) {
                            if (cancelRequested.get()) break
                            try {
                                val rawRel = child.absolutePath.removePrefix(rootDir.absolutePath).trimStart('/')
                                if (isExcludedRelativePath(rawRel)) continue
                                if (child.isDirectory) { stack.addLast(child); continue }
                                if (!child.isFile || (child.name.equals(".nomedia", true) && child.length() == 0L)) continue
                                val fSize = child.length(); if (fSize <= 0L) continue
                                val fMod = child.lastModified()
                                if (isPrimary && rawRel.contains('/')) {
                                    coreStats[rawRel.substringBefore('/').lowercase()]?.let { prev ->
                                        coreStats[rawRel.substringBefore('/').lowercase()] = Triple(prev.first, prev.second + 1, prev.third + fSize)
                                    }
                                }
                                seenSrcRelKeys.add("$rootPath::$rawRel"); scannedCount++
                                val fastKey = "$rootPath::$rawRel::$fSize::$fMod"
                                if (tombFast.contains(fastKey)) { skippedCount++; continue }
                                byFastKey[fastKey]?.let { ex ->
                                    seenIds.add(ex.optString("id"))
                                    if (!ex.optBoolean("sourceExists", true)) {
                                        ex.put("sourceExists", true); ex.put("isReplacedHistory", false); pendingDirty++
                                    }
                                    skippedCount++; flush(); continue
                                }

                                val tmpFile = File(tempRoot(), "copy_${System.nanoTime()}.part")
                                val sha256 = VaultStorageHelper.copyAndHash(child, tmpFile, cancelRequested)
                                val hashKey = "$rootPath::$rawRel::$sha256"
                                if (tombHash.contains(hashKey)) {
                                    tmpFile.delete(); tombFast.add(fastKey); skippedCount++; continue
                                }
                                byHashKey[hashKey]?.let { ex ->
                                    tmpFile.delete(); seenIds.add(ex.optString("id"))
                                    ex.put("sourceExists", true); ex.put("sourceModifiedMs", fMod); ex.put("isReplacedHistory", false)
                                    byFastKey[fastKey] = ex; skippedCount++; pendingDirty++; flush(); continue
                                }

                                val rawExt = child.extension.lowercase()
                                val sniffed = if (VaultStorageHelper.SNIFFABLE_EXTS.contains(rawExt)) VaultStorageHelper.detectRealExtension(tmpFile) else null
                                val effectiveExt = sniffed ?: rawExt
                                val detected = sniffed != null
                                val segs = (if (detected) "$rawRel.$sniffed" else rawRel).split('/').filter { it.isNotEmpty() }.map { VaultStorageHelper.sanitizeSegment(it) }
                                val relSegs = if (prefix.isEmpty()) segs else listOf(VaultStorageHelper.sanitizeSegment(prefix)) + segs
                                val dstFile = VaultStorageHelper.uniqueDestination(filesRoot(), relSegs.joinToString("/"), sha256.take(8))
                                VaultStorageHelper.moveFileSafely(tmpFile, dstFile)

                                val baseId = "${sha256.take(16)}_${rawRel.hashCode().toUInt().toString(16)}"
                                var finalId = baseId; var n = 2
                                while (idx.items.containsKey(finalId)) { finalId = "${baseId}_$n"; n++ }

                                val entry = JSONObject().apply {
                                    put("id", finalId); put("name", dstFile.name); put("originalName", child.name)
                                    put("relativePath", rawRel); put("sourceRoot", rootPath); put("sourceLabel", label)
                                    put("vaultPath", dstFile.absolutePath); put("ext", effectiveExt); put("rawExt", rawExt)
                                    put("detectedFromMagic", detected); put("size", dstFile.length())
                                    put("sourceModifiedMs", fMod); put("savedAtMs", System.currentTimeMillis())
                                    put("sha256", sha256); put("sourceExists", true); put("isReplacedHistory", false)
                                }
                                idx.items[finalId] = entry; byHashKey[hashKey] = entry; byFastKey[fastKey] = entry
                                seenIds.add(finalId); copiedCount++; copiedBytes += dstFile.length(); pendingDirty++; flush()
                            } catch (e: InterruptedException) { throw e } catch (_: Exception) { failedCount++ }
                        }
                    }
                    if (isPrimary) {
                        coreStats.values.forEach { (canon, cnt, bts) ->
                            idx.visitedFolders.optJSONObject(canon)?.apply { put("fileCount", cnt); put("totalBytes", bts) }
                        }
                        pendingDirty++
                    }
                }

                if (!cancelRequested.get() && scannedRoots.isNotEmpty()) {
                    for (obj in idx.items.values) {
                        val sr = obj.optString("sourceRoot")
                        if (!scannedRoots.contains(sr)) continue
                        val eid = obj.optString("id")
                        val srcRelKey = "$sr::${obj.optString("relativePath")}"
                        when {
                            seenIds.contains(eid) -> if (!obj.optBoolean("sourceExists", true)) {
                                obj.put("sourceExists", true); obj.put("isReplacedHistory", false); pendingDirty++
                            }
                            seenSrcRelKeys.contains(srcRelKey) -> if (obj.optBoolean("sourceExists", true) || !obj.optBoolean("isReplacedHistory", false)) {
                                obj.put("sourceExists", false); obj.put("isReplacedHistory", true); pendingDirty++
                            }
                            else -> if (obj.optBoolean("sourceExists", true)) {
                                obj.put("sourceExists", false); obj.put("isReplacedHistory", false); pendingDirty++
                            }
                        }
                    }
                }
                if (!cancelRequested.get()) lastSyncFinishedMs = System.currentTimeMillis()
                flush(force = true); currentFolder = ""
            } catch (_: InterruptedException) {
                lastError = "Sync cancelled"
            } catch (e: Exception) {
                lastError = e.message ?: "Sync failed"
            } finally {
                try { tempRoot().listFiles()?.forEach { it.delete() } } catch (_: Exception) {}
                isSyncing.set(false)
            }
        }.start()

        return mapOf("started" to true, "sourceCount" to effectiveSources.size, "vaultPath" to vaultRoot().absolutePath)
    }

    /** Soft-deletes items to recoverable 30-day Trash bin inside the vault. */
    fun deleteVaultItems(ids: List<String>): Map<String, Any> {
        var deletedCount = 0; var movedBytes = 0L
        synchronized(lock) {
            val idx = loadIndexLocked()
            val now = System.currentTimeMillis()
            for (id in ids.toHashSet()) {
                val obj = idx.items.remove(id) ?: continue
                val vFile = File(obj.optString("vaultPath"))
                if (vFile.exists()) {
                    movedBytes += vFile.length()
                    val tFile = File(trashRoot(), "${id}_${VaultStorageHelper.sanitizeSegment(vFile.name)}")
                    VaultStorageHelper.moveFileSafely(vFile, tFile)
                    VaultStorageHelper.cleanupEmptyParents(vFile.parentFile, filesRoot())
                    obj.put("trashPath", tFile.absolutePath)
                }
                obj.put("deletedAtMs", now)
                idx.trash[id] = obj
                idx.tombstones.put(JSONObject().apply {
                    put("sourceRoot", obj.optString("sourceRoot")); put("relativePath", obj.optString("relativePath"))
                    put("sha256", obj.optString("sha256")); put("size", obj.optLong("size", 0L))
                    put("sourceModifiedMs", obj.optLong("sourceModifiedMs", 0L)); put("deletedAtMs", now)
                })
                deletedCount++
            }
            saveIndexLocked(idx)
        }
        return mapOf("deletedCount" to deletedCount, "freedBytes" to movedBytes)
    }

    fun listTrashItems(): List<Map<String, Any>> {
        return synchronized(lock) {
            val idx = loadIndexLocked()
            if (purgeExcludedAndExpiredLocked(idx)) saveIndexLocked(idx)
            idx.trash.values
                .map { obj ->
                    mapOf(
                        "id" to obj.optString("id"),
                        "name" to obj.optString("name"),
                        "sourceLabel" to obj.optString("relativePath"),
                        "ext" to obj.optString("ext"),
                        "size" to obj.optLong("size", 0L),
                        "deletedAtMs" to obj.optLong("deletedAtMs", 0L)
                    )
                }
                .sortedByDescending { (it["deletedAtMs"] as? Long) ?: 0L }
        }
    }

    fun restoreTrashItems(ids: List<String>): Int {
        var restored = 0
        synchronized(lock) {
            val idx = loadIndexLocked()
            for (id in ids.toHashSet()) {
                val obj = idx.trash.remove(id) ?: continue
                val tFile = File(obj.optString("trashPath"))
                val dst = File(obj.optString("vaultPath"))
                if (tFile.exists()) VaultStorageHelper.moveFileSafely(tFile, dst)
                if (dst.exists()) {
                    obj.remove("trashPath"); obj.remove("deletedAtMs")
                    idx.items[id] = obj; restored++
                }
            }
            saveIndexLocked(idx)
        }
        return restored
    }

    fun emptyTrash(ids: List<String>? = null): Map<String, Any> {
        var count = 0; var freed = 0L
        synchronized(lock) {
            val idx = loadIndexLocked()
            val toDelete = idx.trash.keys.filter { ids == null || ids.contains(it) }
            for (id in toDelete) {
                val obj = idx.trash.remove(id) ?: continue
                val f = File(obj.optString("trashPath"))
                if (f.exists()) { val len = f.length(); if (f.delete()) freed += len }
                count++
            }
            saveIndexLocked(idx)
        }
        return mapOf("deletedCount" to count, "freedBytes" to freed)
    }

    fun clearTombstones(): Int {
        return synchronized(lock) {
            val idx = loadIndexLocked()
            val cleared = idx.tombstones.length()
            saveIndexLocked(LoadedIndex(idx.items, idx.trash, JSONArray(), idx.visitedFolders))
            cleared
        }
    }
}
