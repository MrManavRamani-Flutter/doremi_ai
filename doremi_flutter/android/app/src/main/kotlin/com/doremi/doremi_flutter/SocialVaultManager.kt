package com.doremi.doremi_flutter

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Permanent local vault for Telegram and Snapchat media with:
 * - Separate sync targeting ("telegram", "snapchat", or null for both)
 * - Exact per-app SHA-256 deduplication (no duplicate copies across Xender/Instagram/DCIM)
 * - 30-day recoverable soft-delete Trash bin
 * - Deep scan for scattered `Snapchat-*` files across accessible storage
 */
class SocialVaultManager(private val context: Context) {

    data class SourceSpec(
        val id: String,
        val app: String,
        val label: String,
        val path: String,
        val vaultPrefix: String
    )

    companion object {
        private const val INDEX_FILE_NAME = "vault_index.json"
        private const val FILES_DIR_NAME = "files"
        private const val TRASH_DIR_NAME = "trash"
        private const val TEMP_DIR_NAME = ".tmp_copy"
        private const val DEEP_SNAP_ROOT = "/storage/emulated/0"

        val KNOWN_SOURCES = listOf(
            SourceSpec("tg_media", "telegram", "Telegram (Android/media)", "/storage/emulated/0/Android/media/org.telegram.messenger/Telegram", "telegram/android_media"),
            SourceSpec("tg_pictures", "telegram", "Telegram Pictures", "/storage/emulated/0/Pictures/Telegram", "telegram/pictures"),
            SourceSpec("tg_movies", "telegram", "Telegram Movies", "/storage/emulated/0/Movies/Telegram", "telegram/movies"),
            SourceSpec("tg_download", "telegram", "Telegram Downloads", "/storage/emulated/0/Download/Telegram", "telegram/downloads"),
            SourceSpec("tg_music", "telegram", "Telegram Music", "/storage/emulated/0/Music/Telegram", "telegram/music"),
            SourceSpec("tg_legacy", "telegram", "Telegram (Legacy)", "/storage/emulated/0/Telegram", "telegram/legacy"),
            SourceSpec("snap_dcim", "snapchat", "Snapchat (DCIM)", "/storage/emulated/0/DCIM/Snapchat", "snapchat/dcim"),
            SourceSpec("snap_xender", "snapchat", "Snapchat (Xender Backup)", "/storage/emulated/0/Xender/folder/Snapchat", "snapchat/xender"),
            SourceSpec("snap_pictures", "snapchat", "Snapchat Pictures", "/storage/emulated/0/Pictures/Snapchat", "snapchat/pictures"),
            SourceSpec("snap_movies", "snapchat", "Snapchat Movies", "/storage/emulated/0/Movies/Snapchat", "snapchat/movies"),
            SourceSpec("snap_media", "snapchat", "Snapchat (Android/media)", "/storage/emulated/0/Android/media/com.snapchat.android", "snapchat/android_media"),
            SourceSpec("snap_legacy", "snapchat", "Snapchat (Root)", "/storage/emulated/0/Snapchat", "snapchat/root"),
            SourceSpec("snap_download", "snapchat", "Snapchat Downloads", "/storage/emulated/0/Download/Snapchat", "snapchat/downloads")
        )
    }

    private val lock = Any()
    private val isSyncing = AtomicBoolean(false)
    private val cancelRequested = AtomicBoolean(false)

    @Volatile private var syncingApp: String = ""
    @Volatile private var scannedCount = 0
    @Volatile private var copiedCount = 0
    @Volatile private var skippedCount = 0
    @Volatile private var failedCount = 0
    @Volatile private var copiedBytes = 0L
    @Volatile private var currentFolder = ""
    @Volatile private var lastError = ""
    @Volatile private var tgLastSyncMs = 0L
    @Volatile private var snapLastSyncMs = 0L

    private fun vaultRoot(): File = File(VaultStorageHelper.appFlutterDir(context), "social_vault").also { if (!it.exists()) it.mkdirs() }
    private fun filesRoot(): File = File(vaultRoot(), FILES_DIR_NAME).also { if (!it.exists()) it.mkdirs() }
    private fun trashRoot(): File = File(vaultRoot(), TRASH_DIR_NAME).also { if (!it.exists()) it.mkdirs() }
    private fun tempRoot(): File = File(vaultRoot(), TEMP_DIR_NAME).also { if (!it.exists()) it.mkdirs() }
    private fun indexFile(): File = File(vaultRoot(), INDEX_FILE_NAME)

    fun getVaultRootPath(): String = vaultRoot().absolutePath

    private data class LoadedIndex(
        val items: LinkedHashMap<String, JSONObject>,
        val trash: LinkedHashMap<String, JSONObject>,
        val tombstones: JSONArray
    )

    private fun loadIndexLocked(): LoadedIndex {
        val items = LinkedHashMap<String, JSONObject>()
        val trash = LinkedHashMap<String, JSONObject>()
        var tombstones = JSONArray()
        val file = indexFile()
        if (!file.exists()) return LoadedIndex(items, trash, tombstones)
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
            tgLastSyncMs = maxOf(tgLastSyncMs, obj.optLong("tgLastSyncMs", 0L))
            snapLastSyncMs = maxOf(snapLastSyncMs, obj.optLong("snapLastSyncMs", 0L))
        } catch (_: Exception) {}
        return LoadedIndex(items, trash, tombstones)
    }

    private fun saveIndexLocked(idx: LoadedIndex) {
        val root = JSONObject()
        root.put("version", 2)
        root.put("updatedAtMs", System.currentTimeMillis())
        root.put("tgLastSyncMs", tgLastSyncMs)
        root.put("snapLastSyncMs", snapLastSyncMs)
        val arr = JSONArray()
        for (v in idx.items.values) arr.put(v)
        root.put("items", arr)
        val tArr = JSONArray()
        for (v in idx.trash.values) tArr.put(v)
        root.put("trash", tArr)
        root.put("tombstones", idx.tombstones)

        val target = indexFile()
        val tmp = File(vaultRoot(), "$INDEX_FILE_NAME.tmp")
        tmp.writeText(root.toString(), Charsets.UTF_8)
        if (!tmp.renameTo(target)) {
            target.writeText(root.toString(), Charsets.UTF_8)
            tmp.delete()
        }
    }

    private fun purgeExpiredTrashLocked(idx: LoadedIndex): Boolean {
        val cutoff = System.currentTimeMillis() - VaultStorageHelper.TRASH_RETENTION_MS
        val expired = ArrayList<String>()
        for ((id, obj) in idx.trash) {
            if (obj.optLong("deletedAtMs", 0L) < cutoff) {
                val f = File(obj.optString("trashPath"))
                if (f.exists()) f.delete()
                expired.add(id)
            }
        }
        for (id in expired) idx.trash.remove(id)
        return expired.isNotEmpty()
    }

    private fun dedupeByAppHashLocked(idx: LoadedIndex): Boolean {
        val kept = HashSet<String>()
        val dupes = ArrayList<String>()
        for ((id, obj) in idx.items) {
            val sha = obj.optString("sha256")
            if (sha.isEmpty()) continue
            val appKey = "${obj.optString("app")}::$sha"
            if (!kept.add(appKey)) {
                val vFile = File(obj.optString("vaultPath"))
                if (vFile.exists()) {
                    vFile.delete()
                    VaultStorageHelper.cleanupEmptyParents(vFile.parentFile, filesRoot())
                }
                dupes.add(id)
            }
        }
        for (id in dupes) idx.items.remove(id)
        return dupes.isNotEmpty()
    }

    fun detectSourcePaths(): Map<String, Any> {
        val list = KNOWN_SOURCES.map { src ->
            val dir = File(src.path)
            val exists = try { dir.exists() && dir.isDirectory } catch (_: Exception) { false }
            val readable = try { exists && dir.listFiles() != null } catch (_: Exception) { false }
            val count = if (readable) {
                try { dir.listFiles()?.count { !it.name.startsWith(".trashed-") && !(it.name.equals(".nomedia", true) && it.length() == 0L) } ?: 0 } catch (_: Exception) { 0 }
            } else 0
            mapOf(
                "id" to src.id,
                "app" to src.app,
                "label" to src.label,
                "path" to src.path,
                "exists" to exists,
                "readable" to readable,
                "itemCount" to count
            )
        }
        return mapOf(
            "hasAllFiles" to VaultStorageHelper.hasAllFilesPermission(),
            "vaultPath" to vaultRoot().absolutePath,
            "sources" to list
        )
    }

    fun getVaultStatus(): Map<String, Any> {
        val stats = synchronized(lock) {
            val idx = loadIndexLocked()
            if (purgeExpiredTrashLocked(idx)) saveIndexLocked(idx)
            var totalBytes = 0L; var removed = 0; var existing = 0; var tgCount = 0; var snapCount = 0
            var tgTrash = 0; var snapTrash = 0
            for (obj in idx.items.values) {
                val vp = obj.optString("vaultPath")
                if (vp.isEmpty() || !File(vp).exists()) continue
                existing++; totalBytes += obj.optLong("size", 0L)
                if (!obj.optBoolean("sourceExists", true)) removed++
                if (obj.optString("app") == "snapchat") snapCount++ else tgCount++
            }
            for (obj in idx.trash.values) {
                if (obj.optString("app") == "snapchat") snapTrash++ else tgTrash++
            }
            mapOf(
                "totalItems" to existing,
                "totalBytes" to totalBytes,
                "removedCount" to removed,
                "telegramCount" to tgCount,
                "snapchatCount" to snapCount,
                "telegramTrashCount" to tgTrash,
                "snapchatTrashCount" to snapTrash,
                "tombstoneCount" to idx.tombstones.length()
            )
        }
        return stats + mapOf(
            "isSyncing" to isSyncing.get(),
            "syncingApp" to syncingApp,
            "hasAllFiles" to VaultStorageHelper.hasAllFilesPermission(),
            "vaultPath" to vaultRoot().absolutePath,
            "scanned" to scannedCount,
            "copied" to copiedCount,
            "skipped" to skippedCount,
            "failed" to failedCount,
            "copiedBytes" to copiedBytes,
            "currentFolder" to currentFolder,
            "lastError" to lastError,
            "tgLastSyncMs" to tgLastSyncMs,
            "snapLastSyncMs" to snapLastSyncMs,
            "lastSyncFinishedMs" to maxOf(tgLastSyncMs, snapLastSyncMs)
        )
    }

    fun listVaultItems(): Map<String, Any> {
        return synchronized(lock) {
            val idx = loadIndexLocked()
            var dirty = purgeExpiredTrashLocked(idx) or dedupeByAppHashLocked(idx)
            val out = ArrayList<Map<String, Any>>(idx.items.size)
            var totalBytes = 0L; var removed = 0
            val toRemove = ArrayList<String>()
            for ((id, obj) in idx.items) {
                val vp = obj.optString("vaultPath")
                val vf = File(vp)
                if (vp.isEmpty() || !vf.exists()) {
                    toRemove.add(id); dirty = true; continue
                }
                var ext = obj.optString("ext").lowercase()
                val rawExt = obj.optString("rawExt", ext).lowercase()
                var detected = obj.optBoolean("detectedFromMagic", false)
                if (!detected && VaultStorageHelper.SNIFFABLE_EXTS.contains(ext)) {
                    val sniffed = VaultStorageHelper.detectRealExtension(vf)
                    if (sniffed != null) {
                        ext = sniffed; detected = true
                        obj.put("ext", sniffed); obj.put("detectedFromMagic", true); dirty = true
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
                if (!srcExists) removed++
                out.add(itemToMap(id, obj, vf, ext, rawExt, detected, size, srcExists))
            }
            if (dirty) {
                for (id in toRemove) idx.items.remove(id)
                saveIndexLocked(idx)
            }
            mapOf(
                "vaultPath" to vaultRoot().absolutePath,
                "totalItems" to out.size,
                "totalBytes" to totalBytes,
                "removedCount" to removed,
                "tombstoneCount" to idx.tombstones.length(),
                "tgLastSyncMs" to tgLastSyncMs,
                "snapLastSyncMs" to snapLastSyncMs,
                "items" to out
            )
        }
    }

    private fun itemToMap(
        id: String, obj: JSONObject, vf: File, ext: String,
        rawExt: String, detected: Boolean, size: Long, srcExists: Boolean
    ): Map<String, Any> = mapOf(
        "id" to id,
        "app" to obj.optString("app", "telegram"),
        "name" to obj.optString("name", vf.name),
        "originalName" to obj.optString("originalName", vf.name),
        "relativePath" to obj.optString("relativePath"),
        "sourceRoot" to obj.optString("sourceRoot"),
        "sourceLabel" to obj.optString("sourceLabel"),
        "vaultPath" to obj.optString("vaultPath"),
        "ext" to ext,
        "rawExt" to rawExt,
        "detectedFromMagic" to detected,
        "size" to size,
        "sourceModifiedMs" to obj.optLong("sourceModifiedMs", 0L),
        "savedAtMs" to obj.optLong("savedAtMs", 0L),
        "sha256" to obj.optString("sha256"),
        "sourceExists" to srcExists
    )

    fun cancelSync(): Boolean {
        if (!isSyncing.get()) return false
        cancelRequested.set(true)
        return true
    }

    /** targetApp: "telegram", "snapchat", or null to sync both */
    fun startSync(targetApp: String? = null): Map<String, Any> {
        if (!VaultStorageHelper.hasAllFilesPermission()) {
            return mapOf("started" to false, "error" to "all_files_required")
        }
        if (!isSyncing.compareAndSet(false, true)) {
            return mapOf("started" to false, "error" to "already_syncing")
        }

        val syncTg = targetApp == null || targetApp == "telegram"
        val syncSnap = targetApp == null || targetApp == "snapchat"
        syncingApp = targetApp ?: "all"
        cancelRequested.set(false)
        scannedCount = 0; copiedCount = 0; skippedCount = 0; failedCount = 0
        copiedBytes = 0L; currentFolder = ""; lastError = ""

        Thread {
            try {
                try { tempRoot().listFiles()?.forEach { it.delete() } } catch (_: Exception) {}
                val idx = synchronized(lock) { loadIndexLocked() }
                val byAppHash = HashMap<String, JSONObject>()
                val byFastKey = HashMap<String, JSONObject>()
                val tombHash = HashSet<String>()
                val tombFast = HashSet<String>()

                for (obj in idx.items.values) {
                    if (!File(obj.optString("vaultPath")).exists()) continue
                    val sha = obj.optString("sha256")
                    if (sha.isNotEmpty()) byAppHash["${obj.optString("app")}::$sha"] = obj
                    byFastKey["${obj.optString("sourceRoot")}::${obj.optString("relativePath")}::${obj.optLong("size", -1L)}::${obj.optLong("sourceModifiedMs", -1L)}"] = obj
                }
                for (i in 0 until idx.tombstones.length()) {
                    val t = idx.tombstones.optJSONObject(i) ?: continue
                    val sha = t.optString("sha256")
                    if (sha.isNotEmpty()) tombHash.add("${t.optString("app")}::$sha")
                    tombFast.add("${t.optString("sourceRoot")}::${t.optString("relativePath")}::${t.optLong("size", -1L)}::${t.optLong("sourceModifiedMs", -1L)}")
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

                fun ingestFile(child: File, app: String, srcRoot: String, label: String, prefixSegs: List<String>, rawRel: String) {
                    val fSize = child.length()
                    if (fSize <= 0L) return
                    val fMod = child.lastModified()
                    scannedCount++
                    val fastKey = "$srcRoot::$rawRel::$fSize::$fMod"
                    if (tombFast.contains(fastKey)) { skippedCount++; return }
                    byFastKey[fastKey]?.let { existing ->
                        seenIds.add(existing.optString("id"))
                        if (!existing.optBoolean("sourceExists", true)) {
                            existing.put("sourceExists", true); pendingDirty++
                        }
                        skippedCount++; flushIfNeeded(); return
                    }

                    val tmpFile = File(tempRoot(), "copy_${System.nanoTime()}.part")
                    val sha256 = VaultStorageHelper.copyAndHash(child, tmpFile, cancelRequested)
                    val appHashKey = "$app::$sha256"
                    if (tombHash.contains(appHashKey)) {
                        tmpFile.delete(); tombFast.add(fastKey); skippedCount++; return
                    }
                    // Exact per-app deduplication: same bytes in Xender + Instagram stored ONCE!
                    byAppHash[appHashKey]?.let { existing ->
                        tmpFile.delete()
                        seenIds.add(existing.optString("id"))
                        existing.put("sourceExists", true)
                        byFastKey[fastKey] = existing
                        skippedCount++; pendingDirty++; flushIfNeeded(); return
                    }

                    val rawExt = child.extension.lowercase()
                    val sniffed = if (VaultStorageHelper.SNIFFABLE_EXTS.contains(rawExt)) VaultStorageHelper.detectRealExtension(tmpFile) else null
                    val effectiveExt = sniffed ?: rawExt
                    val detected = sniffed != null

                    val segs = (if (detected) "$rawRel.$sniffed" else rawRel)
                        .split('/').filter { it.isNotEmpty() }.map { VaultStorageHelper.sanitizeSegment(it) }
                    val dstFile = VaultStorageHelper.uniqueDestination(filesRoot(), (prefixSegs + segs).joinToString("/"), sha256.take(8))
                    VaultStorageHelper.moveFileSafely(tmpFile, dstFile)

                    val baseId = "${app}_${sha256.take(14)}_${rawRel.hashCode().toUInt().toString(16)}"
                    var finalId = baseId; var n = 2
                    while (idx.items.containsKey(finalId)) { finalId = "${baseId}_$n"; n++ }

                    val entry = JSONObject().apply {
                        put("id", finalId); put("app", app); put("name", dstFile.name)
                        put("originalName", child.name); put("relativePath", rawRel)
                        put("sourceRoot", srcRoot); put("sourceLabel", label)
                        put("vaultPath", dstFile.absolutePath); put("ext", effectiveExt)
                        put("rawExt", rawExt); put("detectedFromMagic", detected)
                        put("size", dstFile.length()); put("sourceModifiedMs", fMod)
                        put("savedAtMs", System.currentTimeMillis()); put("sha256", sha256)
                        put("sourceExists", true)
                    }
                    idx.items[finalId] = entry
                    byAppHash[appHashKey] = entry
                    byFastKey[fastKey] = entry
                    seenIds.add(finalId)
                    copiedCount++; copiedBytes += dstFile.length(); pendingDirty++
                    flushIfNeeded()
                }

                // 1. Scan exact known sources for selected app(s)
                for (src in KNOWN_SOURCES) {
                    if (cancelRequested.get()) break
                    if (src.app == "telegram" && !syncTg) continue
                    if (src.app == "snapchat" && !syncSnap) continue
                    val rootDir = File(src.path)
                    if (!rootDir.exists() || !rootDir.isDirectory) continue
                    if (try { rootDir.listFiles() == null } catch (_: Exception) { true }) continue
                    scannedRoots.add(src.path)
                    val stack = ArrayDeque<File>().apply { addLast(rootDir) }
                    while (stack.isNotEmpty() && !cancelRequested.get()) {
                        val dir = stack.removeLast()
                        currentFolder = src.label
                        val children = try { dir.listFiles() } catch (_: Exception) { null } ?: continue
                        for (child in children) {
                            if (cancelRequested.get()) break
                            try {
                                val nm = child.name
                                if (nm.startsWith(".trashed-")) continue
                                if (child.isDirectory) {
                                    if (!nm.equals(".trash", true)) stack.addLast(child)
                                    continue
                                }
                                if (!child.isFile || (nm.equals(".nomedia", true) && child.length() == 0L)) continue
                                val rel = child.absolutePath.removePrefix(rootDir.absolutePath).trimStart('/')
                                ingestFile(child, src.app, src.path, src.label, src.vaultPrefix.split('/'), rel)
                            } catch (e: InterruptedException) { throw e } catch (_: Exception) { failedCount++ }
                        }
                    }
                }

                // 2. Deep scan for scattered `Snapchat-*` files only when syncing Snapchat
                if (syncSnap && !cancelRequested.get()) {
                    val extRoot = File(DEEP_SNAP_ROOT)
                    if (extRoot.exists() && extRoot.isDirectory) {
                        val knownLower = KNOWN_SOURCES.map { it.path.lowercase() }.toSet()
                        val deepStack = ArrayDeque<Pair<File, Int>>().apply { addLast(extRoot to 0) }
                        while (deepStack.isNotEmpty() && !cancelRequested.get()) {
                            val (dir, depth) = deepStack.removeLast()
                            if (depth > 6) continue
                            val dLow = dir.absolutePath.lowercase()
                            if (dLow.startsWith("/storage/emulated/0/android/data") ||
                                dLow.startsWith("/storage/emulated/0/android/obb") ||
                                dLow.startsWith("/storage/emulated/0/android/media/com.whatsapp")) continue
                            if (depth > 0 && knownLower.contains(dLow)) continue
                            val children = try { dir.listFiles() } catch (_: Exception) { null } ?: continue
                            for (child in children) {
                                if (cancelRequested.get()) break
                                try {
                                    val nm = child.name
                                    if (nm.startsWith(".trashed-")) continue
                                    if (child.isDirectory) {
                                        if (!nm.equals(".trash", true) && !nm.equals(".thumbs", true) && !nm.equals(".shared", true)) {
                                            deepStack.addLast(child to (depth + 1))
                                        }
                                        continue
                                    }
                                    if (!child.isFile || !nm.lowercase().startsWith("snapchat-")) continue
                                    val parentName = child.parentFile?.name ?: "Phone"
                                    val rel = child.absolutePath.removePrefix(DEEP_SNAP_ROOT).trimStart('/')
                                    currentFolder = "Deep Scan/$parentName"
                                    ingestFile(child, "snapchat", DEEP_SNAP_ROOT, "Snapchat ($parentName)", listOf("snapchat", "deep_found"), rel)
                                } catch (e: InterruptedException) { throw e } catch (_: Exception) { failedCount++ }
                            }
                        }
                        scannedRoots.add(DEEP_SNAP_ROOT)
                    }
                }

                // Mark removed items (NEVER delete from vault)
                if (!cancelRequested.get() && scannedRoots.isNotEmpty()) {
                    for (obj in idx.items.values) {
                        val app = obj.optString("app")
                        if (app == "telegram" && !syncTg) continue
                        if (app == "snapchat" && !syncSnap) continue
                        if (!scannedRoots.contains(obj.optString("sourceRoot"))) continue
                        val exists = seenIds.contains(obj.optString("id"))
                        if (obj.optBoolean("sourceExists", true) != exists) {
                            obj.put("sourceExists", exists); pendingDirty++
                        }
                    }
                }

                val now = System.currentTimeMillis()
                if (!cancelRequested.get()) {
                    if (syncTg) tgLastSyncMs = now
                    if (syncSnap) snapLastSyncMs = now
                }
                flushIfNeeded(force = true)
                currentFolder = ""
            } catch (_: InterruptedException) {
                lastError = "Sync cancelled"
            } catch (e: Exception) {
                lastError = e.message ?: "Sync failed"
            } finally {
                try { tempRoot().listFiles()?.forEach { it.delete() } } catch (_: Exception) {}
                syncingApp = ""
                isSyncing.set(false)
            }
        }.start()

        return mapOf("started" to true, "syncingApp" to syncingApp)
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
                    put("app", obj.optString("app"))
                    put("sourceRoot", obj.optString("sourceRoot"))
                    put("relativePath", obj.optString("relativePath"))
                    put("sha256", obj.optString("sha256"))
                    put("size", obj.optLong("size", 0L))
                    put("sourceModifiedMs", obj.optLong("sourceModifiedMs", 0L))
                    put("deletedAtMs", now)
                })
                deletedCount++
            }
            saveIndexLocked(idx)
        }
        return mapOf("deletedCount" to deletedCount, "freedBytes" to movedBytes)
    }

    fun listTrashItems(targetApp: String? = null): List<Map<String, Any>> {
        return synchronized(lock) {
            val idx = loadIndexLocked()
            if (purgeExpiredTrashLocked(idx)) saveIndexLocked(idx)
            idx.trash.values
                .filter { targetApp == null || it.optString("app") == targetApp }
                .map { obj ->
                    mapOf(
                        "id" to obj.optString("id"),
                        "app" to obj.optString("app"),
                        "name" to obj.optString("name"),
                        "sourceLabel" to obj.optString("sourceLabel"),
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
                if (tFile.exists()) {
                    VaultStorageHelper.moveFileSafely(tFile, dst)
                }
                if (dst.exists()) {
                    obj.remove("trashPath"); obj.remove("deletedAtMs")
                    idx.items[id] = obj
                    restored++
                }
            }
            saveIndexLocked(idx)
        }
        return restored
    }

    fun emptyTrash(ids: List<String>? = null, targetApp: String? = null): Map<String, Any> {
        var count = 0; var freed = 0L
        synchronized(lock) {
            val idx = loadIndexLocked()
            val toDelete = idx.trash.entries
                .filter { (id, obj) ->
                    (ids == null || ids.contains(id)) &&
                        (targetApp == null || obj.optString("app") == targetApp)
                }
                .map { it.key }
            for (id in toDelete) {
                val obj = idx.trash.remove(id) ?: continue
                val f = File(obj.optString("trashPath"))
                if (f.exists()) {
                    val len = f.length()
                    if (f.delete()) freed += len
                }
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
            saveIndexLocked(LoadedIndex(idx.items, idx.trash, JSONArray()))
            cleared
        }
    }
}
