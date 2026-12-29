import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import '../../services/whatsapp_vault_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_manager.dart';
import '../../widgets/common_ui.dart';
import '../../widgets/vault_media_viewers.dart';
import '../../widgets/vault_trash_sheet.dart';
import '../../widgets/whatsapp_icon.dart';
import 'file_details_screen.dart';
import 'file_doc_reader_screen.dart';
import 'folder_explorer_screen.dart';
import 'image_viewer_screen.dart';


part "whatsapp_vault_dialogs.dart";
part "whatsapp_vault_sections.dart";
part "whatsapp_vault_items.dart";

enum _WaSortMode { newest, oldest, name, largest }

enum _WaViewStyle { grid3, grid4, list }

class WhatsAppVaultScreen extends StatefulWidget {
  final WaVaultCategory initialCategory;
  const WhatsAppVaultScreen({
    super.key,
    this.initialCategory = WaVaultCategory.useful,
  });

  @override
  State<WhatsAppVaultScreen> createState() => _WhatsAppVaultScreenState();
}

class _WhatsAppVaultScreenState extends State<WhatsAppVaultScreen>
    with WidgetsBindingObserver {
  void _refresh([VoidCallback? fn]) => setState(fn ?? () {});

  final WhatsAppVaultService _vault = WhatsAppVaultService();
  final ThemeManager _themeMgr = ThemeManager();
  final TextEditingController _searchCtrl = TextEditingController();

  late WaVaultCategory _category;
  _WaSortMode _sortMode = _WaSortMode.newest;
  _WaViewStyle _viewStyle = _WaViewStyle.grid3;
  String _folderCursor = ''; // Relative folder inside WhatsApp root
  bool _sharedViewableOnly = true;
  final Set<String> _selectedIds = {};

  // Built-in audio / voice note player (ValueNotifier avoids rebuilding the whole grid every tick)
  final AudioPlayer _audioPlayer = AudioPlayer();
  WhatsAppVaultItem? _playingAudio;
  bool _isAudioPlaying = false;
  final ValueNotifier<Duration> _audioPos = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> _audioDur = ValueNotifier(Duration.zero);
  final List<StreamSubscription<dynamic>> _audioSubs = [];

  // Memoized filtering/counts cache for zero-lag scrolling
  int _itemsVersion = 0;
  int _lastCountsVersion = -1;
  Map<WaVaultCategory, int> _cachedCounts = {};
  int _lastFilterVersion = -1;
  WaVaultCategory? _lastFilterCat;
  _WaSortMode? _lastFilterSort;
  String _lastFilterSearch = '';
  String _lastFilterFolder = '';
  bool _lastFilterSharedOnly = true;
  bool _lastFilterApplyFolder = false;
  List<WhatsAppVaultItem> _cachedVisible = [];

  bool _wasSyncing = false;
  bool _didResumeSyncCheck = false;

  bool get _inSelectionMode => _selectedIds.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
    WidgetsBinding.instance.addObserver(this);
    _vault.addListener(_onVaultChanged);

    _audioSubs.addAll([
      _audioPlayer.onPlayerStateChanged.listen((s) {
        if (mounted) setState(() => _isAudioPlaying = s == PlayerState.playing);
      }),
      _audioPlayer.onPositionChanged.listen((p) {
        if (mounted) _audioPos.value = p;
      }),
      _audioPlayer.onDurationChanged.listen((d) {
        if (mounted) _audioDur.value = d;
      }),
      _audioPlayer.onPlayerComplete.listen((_) {
        if (mounted) {
          _audioPos.value = Duration.zero;
          setState(() => _isAudioPlaying = false);
        }
      }),
    ]);

    _boot();
  }

  Future<void> _boot() async {
    await _vault.initialize();
    if (!mounted) return;
    if (_vault.hasAllFiles && _vault.autoSyncEnabled && !_vault.isSyncing) {
      unawaited(_vault.startSync());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_didResumeSyncCheck) {
      _didResumeSyncCheck = true;
      _vault.refreshSourcesAndStatus().then((_) {
        _didResumeSyncCheck = false;
        if (mounted &&
            _vault.hasAllFiles &&
            _vault.autoSyncEnabled &&
            !_vault.isSyncing) {
          _vault.startSync();
        }
      });
    }
  }

  void _onVaultChanged() {
    if (!mounted) return;
    _itemsVersion++;
    if (_wasSyncing && !_vault.isSyncing) {
      if (_vault.lastError.isNotEmpty) {
        AppUi.showSnack(context, _vault.lastError, isError: true);
      } else {
        final msg = _vault.copied > 0
            ? 'Synced: ${_vault.copied} new saved (${WhatsAppVaultService.formatBytes(_vault.copiedBytes)})'
            : 'All WhatsApp files are up to date';
        AppUi.showSnack(context, msg);
      }
    }
    _wasSyncing = _vault.isSyncing;
    setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _vault.removeListener(_onVaultChanged);
    _searchCtrl.dispose();
    for (final s in _audioSubs) {
      s.cancel();
    }
    _audioSubs.clear();
    _audioPos.dispose();
    _audioDur.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  List<WhatsAppVaultItem> _filteredItems({
    bool applyFolder = false,
    WaVaultCategory? categoryOverride,
  }) {
    final activeCat = categoryOverride ?? _category;
    final q = _searchCtrl.text.trim().toLowerCase();
    if (_lastFilterVersion == _itemsVersion &&
        _lastFilterCat == activeCat &&
        _lastFilterSort == _sortMode &&
        _lastFilterSearch == q &&
        _lastFilterFolder == _folderCursor &&
        _lastFilterSharedOnly == _sharedViewableOnly &&
        _lastFilterApplyFolder == applyFolder) {
      return _cachedVisible;
    }

    final list = _vault.items.where((item) {
      if (applyFolder) {
        if (item.folderPath != _folderCursor) return false;
      } else if (activeCat != WaVaultCategory.all) {
        if (!item.matchesCategory(activeCat)) return false;
        if (activeCat == WaVaultCategory.shared &&
            _sharedViewableOnly &&
            !item.isUseful) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final matchName = item.name.toLowerCase().contains(q);
        final matchOrig = item.originalName.toLowerCase().contains(q);
        final matchRel = item.relativePath.toLowerCase().contains(q);
        if (!matchName && !matchOrig && !matchRel) return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      switch (_sortMode) {
        case _WaSortMode.newest:
          return b.displayTimeMs.compareTo(a.displayTimeMs);
        case _WaSortMode.oldest:
          return a.displayTimeMs.compareTo(b.displayTimeMs);
        case _WaSortMode.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case _WaSortMode.largest:
          return b.size.compareTo(a.size);
      }
    });

    _cachedVisible = list;
    _lastFilterVersion = _itemsVersion;
    _lastFilterCat = activeCat;
    _lastFilterSort = _sortMode;
    _lastFilterSearch = q;
    _lastFilterFolder = _folderCursor;
    _lastFilterSharedOnly = _sharedViewableOnly;
    _lastFilterApplyFolder = applyFolder;
    return list;
  }

  Map<WaVaultCategory, int> _categoryCounts() {
    if (_lastCountsVersion == _itemsVersion) return _cachedCounts;
    final map = <WaVaultCategory, int>{
      for (final c in WaVaultCategory.values) c: 0,
    };
    map[WaVaultCategory.all] = _vault.items.length;
    final folderSet = <String>{};
    for (final item in _vault.items) {
      for (final c in WaVaultCategory.values) {
        if (c == WaVaultCategory.all || c == WaVaultCategory.folders) continue;
        if (item.matchesCategory(c)) {
          map[c] = (map[c] ?? 0) + 1;
        }
      }
      folderSet.add(item.folderPath);
    }
    map[WaVaultCategory.folders] = folderSet.length;
    _cachedCounts = map;
    _lastCountsVersion = _itemsVersion;
    return map;
  }

  VaultMediaDescriptor _toDescriptor(WhatsAppVaultItem item) =>
      VaultMediaDescriptor(
        id: item.id,
        name: item.name,
        vaultPath: item.vaultPath,
        ext: item.ext,
        size: item.size,
        folderLabel: item.parentFolderName,
        sourceExists: item.sourceExists,
      );

  List<_FolderSummary> _childFoldersAtCursor() {
    final q = _searchCtrl.text.trim().toLowerCase();
    final map = <String, _FolderSummary>{};
    final prefix = _folderCursor.isEmpty ? '' : '$_folderCursor/';

    for (final item in _vault.items) {
      final fp = item.folderPath;
      if (fp == _folderCursor) continue;
      if (prefix.isNotEmpty && !fp.startsWith(prefix)) continue;

      final rest = prefix.isEmpty ? fp : fp.substring(prefix.length);
      if (rest.isEmpty) continue;
      final childName = rest.split('/').first;
      final childPath = prefix.isEmpty ? childName : '$prefix$childName';

      if (q.isNotEmpty &&
          !childName.toLowerCase().contains(q) &&
          !childPath.toLowerCase().contains(q)) {
        continue;
      }

      final existing = map[childPath];
      if (existing == null) {
        map[childPath] = _FolderSummary(
          name: childName,
          fullRelativePath: childPath,
          count: 1,
          totalBytes: item.size,
          removedCount: item.sourceExists ? 0 : 1,
          latestMs: item.displayTimeMs,
        );
      } else {
        existing.count += 1;
        existing.totalBytes += item.size;
        if (!item.sourceExists) existing.removedCount += 1;
        if (item.displayTimeMs > existing.latestMs) {
          existing.latestMs = item.displayTimeMs;
        }
      }
    }

    final list = map.values.toList();
    list.sort((a, b) {
      if (_sortMode == _WaSortMode.name) {
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      }
      if (_sortMode == _WaSortMode.largest) {
        return b.totalBytes.compareTo(a.totalBytes);
      }
      if (_sortMode == _WaSortMode.oldest) {
        return a.latestMs.compareTo(b.latestMs);
      }
      return b.latestMs.compareTo(a.latestMs);
    });
    return list;
  }

  bool _isStickerItem(WhatsAppVaultItem item) =>
      item.isImage &&
      (item.primaryCategory == WaVaultCategory.stickers ||
          item.isInStickerThumbs);

  Future<void> _openItem(
    WhatsAppVaultItem item,
    List<WhatsAppVaultItem> visible,
  ) async {
    if (_inSelectionMode) {
      _toggleSelect(item.id);
      return;
    }

    if (!File(item.vaultPath).existsSync()) {
      AppUi.showSnack(context, 'File not found in vault storage.', isError: true);
      return;
    }

    // Strictly handle VIDEOS first so a video is NEVER opened in the Image viewer.
    if (item.isVideo) {
      final videoItems = visible.where((e) => e.isVideo).toList();
      final idx = videoItems.indexWhere((e) => e.id == item.id);
      final byId = {for (final e in videoItems) e.id: e};
      final deleted = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => VaultVideoPlayerScreen(
            videos: videoItems.map(_toDescriptor).toList(),
            initialIndex: idx < 0 ? 0 : idx,
            accentColor: WhatsAppIcon.brandGreen,
            onShare: (d) => _vault.shareItem(byId[d.id]!),
            onExternal: (d) => _vault.openExternal(byId[d.id]!),
            onDelete: (d) => _confirmDeleteItems([byId[d.id]!]),
          ),
        ),
      );
      if (deleted == true && mounted) setState(() {});
      return;
    }

    // Dedicated Sticker Viewer (checkerboard / dark / light bg + zoom + swipe)
    if (_isStickerItem(item)) {
      final stickerItems = visible.where(_isStickerItem).toList();
      final idx = stickerItems.indexWhere((e) => e.id == item.id);
      final byId = {for (final e in stickerItems) e.id: e};
      final deleted = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => VaultStickerViewerScreen(
            items: stickerItems.map(_toDescriptor).toList(),
            initialIndex: idx < 0 ? 0 : idx,
            title: 'Sticker Preview',
            accentColor: WhatsAppIcon.brandGreen,
            onShare: (d) => _vault.shareItem(byId[d.id]!),
            onExternal: (d) => _vault.openExternal(byId[d.id]!),
            onDelete: (d) => _confirmDeleteItems([byId[d.id]!]),
          ),
        ),
      );
      if (deleted == true && mounted) setState(() {});
      return;
    }

    if (item.isImage) {
      final imageItems = visible
          .where((e) => e.isImage && !e.isVideo && !_isStickerItem(e))
          .toList();
      final idx = imageItems.indexWhere((e) => e.id == item.id);
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ImageViewerScreen(
            imagePath: item.vaultPath,
            galleryPaths: imageItems.map((e) => e.vaultPath).toList(),
            initialIndex: idx < 0 ? 0 : idx,
          ),
        ),
      );
      return;
    }

    if (item.isAudio) {
      await _playAudioItem(item);
      return;
    }

    if (item.ext == 'pdf' ||
        item.ext == 'zip' ||
        item.ext == 'rar' ||
        item.ext == 'docx' ||
        item.ext == 'pptx' ||
        item.ext == 'txt' ||
        item.ext == 'csv' ||
        item.ext == 'json' ||
        item.ext == 'xml' ||
        item.ext == 'html' ||
        item.ext == 'log' ||
        item.ext == 'md') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => FileDocReaderScreen(initialFilePath: item.vaultPath),
        ),
      );
      return;
    }

    _showItemDetailsSheet(item, visible);
  }

  Future<void> _playAudioItem(WhatsAppVaultItem item) async {
    try {
      if (_playingAudio?.id == item.id && _isAudioPlaying) {
        await _audioPlayer.pause();
        return;
      }
      if (_playingAudio?.id == item.id && !_isAudioPlaying) {
        await _audioPlayer.resume();
        return;
      }
      await _audioPlayer.stop();
      await _audioPlayer.play(DeviceFileSource(item.vaultPath));
      if (mounted) {
        setState(() {
          _playingAudio = item;
          _isAudioPlaying = true;
          _audioPos.value = Duration.zero;
        });
      }
    } catch (e) {
      if (mounted) {
        AppUi.showSnack(context, 'Cannot play audio inline. Opening externally.');
      }
      await _vault.openExternal(item);
    }
  }

  void _toggleSelect(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<bool> _confirmDeleteItems(List<WhatsAppVaultItem> targets) async {
    if (targets.isEmpty) return false;
    final totalBytes = targets.fold<int>(0, (sum, e) => sum + e.size);
    final label = targets.length == 1
        ? '"${targets.first.name}"'
        : '${targets.length} selected items';
    final ok = await AppUi.confirmDialog(
      context,
      title: 'Delete from App Vault?',
      message:
          'Permanently delete $label (${WhatsAppVaultService.formatBytes(totalBytes)}) from this app?\n\n'
          '• Original WhatsApp file will NOT be touched.\n'
          '• Deleted item will NOT be re-imported on next auto-sync unless you clear the Skip List.',
      confirmText: 'Delete',
      isDestructive: true,
    );
    if (!ok || !mounted) return false;

    if (_playingAudio != null &&
        targets.any((t) => t.id == _playingAudio!.id)) {
      await _audioPlayer.stop();
      _playingAudio = null;
      _isAudioPlaying = false;
    }

    final ids = targets.map((e) => e.id).toList();
    final res = await _vault.deleteItems(ids);
    _selectedIds.removeAll(ids);
    if (mounted) {
      AppUi.showSnack(
        context,
        'Moved ${res.deletedCount} item(s) to Vault Trash',
        actionLabel: 'Restore',
        onAction: () => _vault.restoreTrashItems(ids),
        seconds: 5,
      );
      setState(() {});
    }
    return true;
  }

  Future<void> _confirmDeleteFolder(_FolderSummary folder) async {
    final prefix = '${folder.fullRelativePath}/';
    final targets = _vault.items
        .where((e) =>
            e.folderPath == folder.fullRelativePath ||
            e.folderPath.startsWith(prefix))
        .toList();
    if (targets.isEmpty) return;
    final ok = await AppUi.confirmDialog(
      context,
      title: 'Delete Folder from Vault?',
      message:
          'Delete "${folder.name}" (${targets.length} files, ${WhatsAppVaultService.formatBytes(folder.totalBytes)}) from your app vault?\n\n'
          'Original WhatsApp files stay untouched.',
      confirmText: 'Delete Folder',
      isDestructive: true,
    );
    if (!ok || !mounted) return;
    final res = await _vault.deleteItems(targets.map((e) => e.id).toList());
    if (mounted) {
      AppUi.showSnack(
        context,
        'Removed ${res.deletedCount} file(s) from vault',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final counts = _categoryCounts();
    // Hide every empty category tab dynamically; show a tab only once it has data.
    // Keep `Folders` visible so users can always inspect the 5-folder sync status.
    final visibleCategories = WaVaultCategory.values.where((cat) {
      if (cat == WaVaultCategory.folders) return true;
      return (counts[cat] ?? 0) > 0;
    }).toList();

    final effectiveCategory =
        _vault.items.isNotEmpty && !visibleCategories.contains(_category)
            ? visibleCategories.first
            : _category;
    final isFolderMode = effectiveCategory == WaVaultCategory.folders;
    final visibleItems = _filteredItems(
      applyFolder: isFolderMode,
      categoryOverride: effectiveCategory,
    );
    final childFolders = isFolderMode ? _childFoldersAtCursor() : <_FolderSummary>[];

    return Scaffold(
      appBar: AppBar(
        title: _inSelectionMode
            ? Text('${_selectedIds.length} Selected')
            : const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WhatsAppIcon(size: 26),
                  SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'WhatsApp Vault',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
        leading: _inSelectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _selectedIds.clear()),
              )
            : null,
        actions: [
          if (_inSelectionMode) ...[
            IconButton(
              tooltip: 'Select All',
              icon: const Icon(Icons.select_all),
              onPressed: () {
                setState(() {
                  if (_selectedIds.length == visibleItems.length) {
                    _selectedIds.clear();
                  } else {
                    _selectedIds.addAll(visibleItems.map((e) => e.id));
                  }
                });
              },
            ),
            IconButton(
              tooltip: 'Delete Selected from Vault',
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: () {
                final targets = visibleItems
                    .where((e) => _selectedIds.contains(e.id))
                    .toList();
                _confirmDeleteItems(targets);
              },
            ),
          ] else ...[
            IconButton(
              tooltip: _vault.isSyncing ? 'Stop Sync' : 'Sync WhatsApp Now',
              icon: _vault.isSyncing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: WhatsAppIcon.brandGreen,
                      ),
                    )
                  : const Icon(Icons.sync, color: WhatsAppIcon.brandGreen),
              onPressed: () {
                if (_vault.isSyncing) {
                  _vault.cancelSync();
                } else {
                  _vault.startSync();
                }
              },
            ),
            PopupMenuButton<String>(
              onSelected: (val) async {
                switch (val) {
                  case 'auto_sync':
                    await _vault.setAutoSyncEnabled(!_vault.autoSyncEnabled);
                    if (context.mounted) {
                      AppUi.showSnack(
                        context,
                        _vault.autoSyncEnabled
                            ? 'Auto-sync enabled'
                            : 'Auto-sync paused',
                      );
                    }
                    break;
                  case 'sources':
                    await _showSourcesDialog();
                    break;
                  case 'storage':
                    await _showStorageInfoDialog();
                    break;
                  case 'trash':
                    await showVaultTrashSheet(
                      context,
                      vaultTitle: 'WhatsApp',
                      accentColor: WhatsAppIcon.brandGreen,
                      loadTrash: _vault.listTrashItems,
                      onRestore: _vault.restoreTrashItems,
                      onEmpty: _vault.emptyTrash,
                    );
                    break;
                  case 'open_explorer':
                    if (!context.mounted) return;
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const FolderExplorerScreen(
                          folderPath: WhatsAppVaultService.primaryWhatsAppPath,
                        ),
                      ),
                    );
                    break;
                  case 'clear_skip':
                    final ok = await AppUi.confirmDialog(
                      context,
                      title: 'Clear Deleted Skip List?',
                      message:
                          'There are ${_vault.tombstoneCount} previously deleted item(s) remembered so auto-sync skips them.\n\nClearing this lets the next sync re-import any of them that still exist in WhatsApp.',
                      confirmText: 'Clear & Re-Sync',
                    );
                    if (!ok || !context.mounted) return;
                    await _vault.clearDeletedSkipList();
                    await _vault.startSync();
                    break;
                }
              },
              itemBuilder: (_) => [
                CheckedPopupMenuItem(
                  value: 'auto_sync',
                  checked: _vault.autoSyncEnabled,
                  child: const Text('Auto-Sync on App Open'),
                ),
                const PopupMenuItem(
                  value: 'sources',
                  child: Text('WhatsApp Source Folders'),
                ),
                const PopupMenuItem(
                  value: 'open_explorer',
                  child: Text('Browse Source in Explorer'),
                ),
                const PopupMenuItem(
                  value: 'storage',
                  child: Text('Vault Storage Info'),
                ),
                PopupMenuItem(
                  value: 'trash',
                  child: Text(_vault.trashCount > 0
                      ? 'Vault Trash (${_vault.trashCount})'
                      : 'Vault Trash'),
                ),
                if (_vault.tombstoneCount > 0)
                  PopupMenuItem(
                    value: 'clear_skip',
                    child: Text('Clear Skip List (${_vault.tombstoneCount})'),
                  ),
              ],
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          // 1. Permission banner if All Files Access is missing
          if (!_vault.hasAllFiles)
            Container(
              width: double.infinity,
              color: Colors.amber.withValues(alpha: 0.14),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.lock_open_rounded,
                      color: Colors.amber, size: 20),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Enable "All Files Access" to read Android/media/com.whatsapp/WhatsApp',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.amber,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: _vault.openAllFilesSettings,
                    child: const Text('Grant'),
                  ),
                ],
              ),
            ),

          // 2. Hero Vault Summary Card
          _buildSummaryCard(),

          // 3. Search + Sort + View Style row
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Search files, statuses, stickers…',
                        prefixIcon: const Icon(Icons.search, size: 18),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                        contentPadding: EdgeInsets.zero,
                        isDense: true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                PopupMenuButton<_WaSortMode>(
                  tooltip: 'Sort',
                  initialValue: _sortMode,
                  onSelected: (m) => setState(() => _sortMode = m),
                  icon: const Icon(Icons.sort_rounded),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: _WaSortMode.newest, child: Text('Newest ↓')),
                    PopupMenuItem(
                        value: _WaSortMode.oldest, child: Text('Oldest ↑')),
                    PopupMenuItem(
                        value: _WaSortMode.name, child: Text('Name A–Z')),
                    PopupMenuItem(
                        value: _WaSortMode.largest, child: Text('Largest ↓')),
                  ],
                ),
                IconButton(
                  tooltip: 'Switch View',
                  icon: Icon(
                    _viewStyle == _WaViewStyle.list
                        ? Icons.view_list
                        : _viewStyle == _WaViewStyle.grid4
                            ? Icons.apps
                            : Icons.grid_view,
                  ),
                  onPressed: () {
                    setState(() {
                      _viewStyle = _WaViewStyle.values[
                          (_viewStyle.index + 1) % _WaViewStyle.values.length];
                    });
                  },
                ),
              ],
            ),
          ),

          // 4. Category Chips (only tabs with data are displayed)
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: visibleCategories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, idx) {
                final cat = visibleCategories[idx];
                final count = counts[cat] ?? 0;
                final selected = effectiveCategory == cat;
                final isRemovedChip = cat == WaVaultCategory.removedFromWa;
                return ChoiceChip(
                  label: Text(
                    count > 0 ? '${cat.label} ($count)' : cat.label,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isRemovedChip && !selected && count > 0
                          ? Colors.amber
                          : null,
                    ),
                  ),
                  selected: selected,
                  selectedColor: isRemovedChip
                      ? Colors.amber.withValues(alpha: 0.28)
                      : WhatsAppIcon.brandGreen.withValues(alpha: 0.28),
                  onSelected: (_) => setState(() {
                    _category = cat;
                    if (cat != WaVaultCategory.folders) _folderCursor = '';
                  }),
                );
              },
            ),
          ),

          // 5. Folder Breadcrumb bar (in Folders mode) or Shared .tmp toggle
          if (isFolderMode) _buildBreadcrumbBar(),
          if (effectiveCategory == WaVaultCategory.shared) _buildSharedFilterBar(),

          // 6. Main Content
          Expanded(
            child: _vault.loadingItems && _vault.items.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : isFolderMode
                    ? _buildFolderBrowser(childFolders, visibleItems)
                    : _vault.items.isEmpty
                        ? _buildEmptyState()
                        : _buildItemsView(visibleItems),
          ),

          // 7. Inline Audio / Voice Note Mini-Player
          if (_playingAudio != null) _buildAudioMiniPlayer(),
        ],
      ),
    );
  }

}

class _FolderSummary {
  final String name;
  final String fullRelativePath;
  int count;
  int totalBytes;
  int removedCount;
  int latestMs;

  _FolderSummary({
    required this.name,
    required this.fullRelativePath,
    required this.count,
    required this.totalBytes,
    required this.removedCount,
    required this.latestMs,
  });
}

