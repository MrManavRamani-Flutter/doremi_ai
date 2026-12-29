import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import '../../services/whatsapp_vault_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_manager.dart';
import '../../widgets/common_ui.dart';
import '../../widgets/vault_media_viewers.dart';
import '../../widgets/whatsapp_icon.dart';
import 'file_details_screen.dart';
import 'file_doc_reader_screen.dart';
import 'folder_explorer_screen.dart';
import 'image_viewer_screen.dart';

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

    _audioPlayer.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _isAudioPlaying = s == PlayerState.playing);
    });
    _audioPlayer.onPositionChanged.listen((p) {
      if (mounted) _audioPos.value = p;
    });
    _audioPlayer.onDurationChanged.listen((d) {
      if (mounted) _audioDur.value = d;
    });
    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        _audioPos.value = Duration.zero;
        setState(() => _isAudioPlaying = false);
      }
    });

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
    map[WaVaultCategory.folders] = folderSet.isEmpty
        ? WhatsAppVaultService.coreFolderNames.length
        : folderSet.length;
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

    final res = await _vault.deleteItems(targets.map((e) => e.id).toList());
    _selectedIds.removeAll(targets.map((e) => e.id));
    if (mounted) {
      AppUi.showSnack(
        context,
        'Deleted ${res.deletedCount} item(s) • Freed ${WhatsAppVaultService.formatBytes(res.freedBytes)}',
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

  void _showItemDetailsSheet(
    WhatsAppVaultItem item,
    List<WhatsAppVaultItem> visible,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _themeMgr.current.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final statusColor = !item.sourceExists
            ? Colors.amber
            : WhatsAppIcon.brandGreen;
        final statusLabel = item.isReplacedHistory
            ? 'Preserved old version (replaced on WhatsApp)'
            : !item.sourceExists
                ? 'Safe in App (Removed from WhatsApp)'
                : 'Synced with WhatsApp';

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildThumbnail(item, size: 52),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                fontSize: 11,
                                color: statusColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _detailRow('Category', item.primaryCategory.label),
                if (item.originalName.isNotEmpty && item.originalName != item.name)
                  _detailRow('Original File', item.originalName),
                _detailRow('WA Folder', item.folderPath.isEmpty ? 'WhatsApp Root' : item.folderPath),
                _detailRow('File Size', WhatsAppVaultService.formatBytes(item.size)),
                _detailRow(
                  'Format',
                  item.detectedFromMagic
                      ? '.${item.ext.toUpperCase()} (auto-detected from .${item.rawExt.isEmpty ? "raw" : item.rawExt})'
                      : item.ext.isEmpty
                          ? 'FILE'
                          : '.${item.ext.toUpperCase()}',
                ),
                _detailRow('WA Modified', WhatsAppVaultService.formatDateTime(item.sourceModifiedMs)),
                _detailRow('Saved in App', WhatsAppVaultService.formatDateTime(item.savedAtMs)),
                if (item.sha256.isNotEmpty)
                  _detailRow('SHA-256', '${item.sha256.substring(0, item.sha256.length.clamp(0, 16))}…'),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: WhatsAppIcon.brandGreen,
                        foregroundColor: Colors.black,
                      ),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('Open'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openItem(item, visible);
                      },
                    ),
                    FilledButton.tonalIcon(
                      icon: const Icon(Icons.share, size: 18),
                      label: const Text('Share'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _vault.shareItem(item);
                      },
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.info_outline, size: 18),
                      label: const Text('File Info'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                FileDetailsScreen(filePath: item.vaultPath),
                          ),
                        );
                      },
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        side: const BorderSide(color: Colors.redAccent),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Delete from Vault'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _confirmDeleteItems([item]);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.white54),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showSourcesDialog() async {
    await _vault.refreshSourcesAndStatus();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Row(
            children: [
              WhatsAppIcon(size: 24),
              SizedBox(width: 10),
              Text('WhatsApp Folders', style: TextStyle(fontSize: 17)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Primary Path (Always Synced):',
                  style: TextStyle(fontSize: 12, color: AppColors.gwenCyan),
                ),
                const SizedBox(height: 4),
                const SelectableText(
                  WhatsAppVaultService.primaryWhatsAppPath,
                  style: TextStyle(fontSize: 11.5, fontFamily: 'monospace'),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include Legacy WhatsApp',
                      style: TextStyle(fontSize: 13)),
                  subtitle: const Text('/storage/emulated/0/WhatsApp',
                      style: TextStyle(fontSize: 11)),
                  value: _vault.includeLegacy,
                  onChanged: (v) async {
                    await _vault.setIncludeLegacy(v);
                    setLocal(() {});
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include WhatsApp Business',
                      style: TextStyle(fontSize: 13)),
                  subtitle: const Text('Android/media/com.whatsapp.w4b',
                      style: TextStyle(fontSize: 11)),
                  value: _vault.includeBusiness,
                  onChanged: (v) async {
                    await _vault.setIncludeBusiness(v);
                    setLocal(() {});
                  },
                ),
                const Divider(),
                const Text(
                  'Detected on this phone:',
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
                const SizedBox(height: 6),
                if (_vault.sources.isEmpty)
                  const Text('Grant All Files Access to detect folders.',
                      style: TextStyle(fontSize: 11.5, color: Colors.white54))
                else
                  ..._vault.sources.map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Icon(
                            s.exists
                                ? (s.readable
                                    ? Icons.check_circle
                                    : Icons.lock)
                                : Icons.cancel_outlined,
                            size: 16,
                            color: s.exists
                                ? (s.readable
                                    ? WhatsAppIcon.brandGreen
                                    : Colors.amber)
                                : Colors.white38,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${s.label} (${s.exists ? (s.readable ? "Ready" : "Locked") : "Not Found"})',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                _vault.startSync();
              },
              child: const Text('Sync Now'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showStorageInfoDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('App Vault Storage'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Every WhatsApp file (Statuses, Profile Pics, Stickers, Images, Videos, Audio, Docs, Databases, Backups) is copied permanently into private app storage:',
              style: TextStyle(fontSize: 12.5, color: Colors.white70),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                _vault.vaultPath.isEmpty
                    ? 'Internal App Documents/whatsapp_vault'
                    : _vault.vaultPath,
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '• Total stored files: ${_vault.items.length}\n'
              '• Total space used: ${WhatsAppVaultService.formatBytes(_vault.totalBytes)}\n'
              '• Kept after WA deletion: ${_vault.removedFromWaCount}\n'
              '• Deleted skip list: ${_vault.tombstoneCount}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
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

  Widget _buildSummaryCard() {
    final preset = _themeMgr.current;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 2),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_themeMgr.cardRadius),
        gradient: LinearGradient(
          colors: [
            preset.surface,
            WhatsAppIcon.brandDarkGreen.withValues(alpha: 0.26),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: WhatsAppIcon.brandGreen.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const WhatsAppIcon(size: 38),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_vault.items.length} files stored permanently',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Android/media/com.whatsapp/WhatsApp',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: Colors.white60),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _vault.isSyncing
                      ? Colors.redAccent
                      : WhatsAppIcon.brandGreen,
                  foregroundColor:
                      _vault.isSyncing ? Colors.white : Colors.black,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () {
                  if (_vault.isSyncing) {
                    _vault.cancelSync();
                  } else {
                    _vault.startSync();
                  }
                },
                icon: Icon(
                  _vault.isSyncing ? Icons.stop : Icons.sync,
                  size: 16,
                ),
                label: Text(_vault.isSyncing ? 'Stop' : 'Sync'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _statPill(
                Icons.storage_rounded,
                WhatsAppVaultService.formatBytes(_vault.totalBytes),
                AppColors.gwenCyan,
              ),
              const SizedBox(width: 8),
              _statPill(
                Icons.shield_outlined,
                '${_vault.removedFromWaCount} kept safe',
                Colors.amber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Last: ${WhatsAppVaultService.formatDateTime(_vault.lastSyncMs)}',
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, color: Colors.white60),
                ),
              ),
            ],
          ),
          if (_vault.isSyncing) ...[
            const SizedBox(height: 10),
            const ClipRRect(
              borderRadius: BorderRadius.all(Radius.circular(4)),
              child: LinearProgressIndicator(
                minHeight: 4,
                color: WhatsAppIcon.brandGreen,
                backgroundColor: Colors.white12,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Scanned ${_vault.scanned} • New ${_vault.copied} (${WhatsAppVaultService.formatBytes(_vault.copiedBytes)}) • ${_vault.currentFolder.isEmpty ? "Preparing…" : _vault.currentFolder}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statPill(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreadcrumbBar() {
    final segs = _folderCursor.isEmpty
        ? <String>[]
        : _folderCursor.split('/').where((s) => s.isNotEmpty).toList();
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        children: [
          ActionChip(
            avatar: const Icon(Icons.home, size: 14),
            label: const Text('WhatsApp Root', style: TextStyle(fontSize: 11)),
            onPressed: () => setState(() => _folderCursor = ''),
          ),
          for (int i = 0; i < segs.length; i++) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 2),
              child: Icon(Icons.chevron_right, size: 16, color: Colors.white54),
            ),
            ActionChip(
              label: Text(segs[i], style: const TextStyle(fontSize: 11)),
              onPressed: () {
                setState(() {
                  _folderCursor = segs.take(i + 1).join('/');
                });
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const WhatsAppIcon(size: 64),
            const SizedBox(height: 16),
            Text(
              _vault.isSyncing
                  ? 'Saving WhatsApp data into app…'
                  : 'Your WhatsApp Vault is Ready',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'All folders under Android/media/com.whatsapp/WhatsApp (Statuses, Profile Pics, Stickers, Photos, Videos, Audio, Documents & Backups) will be saved permanently here.\n\nEven if deleted from WhatsApp, they stay safe in this app until you delete them.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.white70),
            ),
            const SizedBox(height: 18),
            if (!_vault.isSyncing)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: WhatsAppIcon.brandGreen,
                  foregroundColor: Colors.black,
                ),
                onPressed: _vault.hasAllFiles
                    ? _vault.startSync
                    : _vault.openAllFilesSettings,
                icon: Icon(
                  _vault.hasAllFiles ? Icons.sync : Icons.lock_open,
                ),
                label: Text(
                  _vault.hasAllFiles
                      ? 'Backup WhatsApp Now'
                      : 'Grant All Files Access',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSharedFilterBar() {
    final sharedAll =
        _vault.items.where((i) => i.isInShared).toList();
    final viewableCount = sharedAll.where((i) => i.isUseful).length;
    final rawCount = sharedAll.length - viewableCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
      child: Row(
        children: [
          FilterChip(
            avatar: Icon(
              _sharedViewableOnly ? Icons.visibility : Icons.filter_alt_off,
              size: 14,
              color: WhatsAppIcon.brandGreen,
            ),
            label: Text(
              _sharedViewableOnly
                  ? 'Viewable Media ($viewableCount)'
                  : 'All .Shared incl. raw .tmp (${sharedAll.length})',
              style: const TextStyle(fontSize: 11),
            ),
            selected: _sharedViewableOnly,
            onSelected: (v) => setState(() => _sharedViewableOnly = v),
          ),
          const SizedBox(width: 8),
          if (rawCount > 0)
            Expanded(
              child: Text(
                '$rawCount raw .tmp hidden',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10.5, color: Colors.white54),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCoreFoldersStatusCard() {
    final visitedByLower = <String, VisitedFolderInfo>{
      for (final vf in _vault.visitedFolders) vf.name.toLowerCase(): vf,
    };
    const meta = {
      '.Shared': ('Shared cache (.tmp & recovered media)', Icons.folder_copy),
      '.StickerThumbs': ('Sticker thumbnails', Icons.sticky_note_2),
      '.Thumbs': ('Media thumbnails', Icons.photo_size_select_actual),
      'Backups': ('WhatsApp backup files', Icons.backup),
      'Media': ('Statuses, Profile Pics, Stickers, Photos, Videos, Audio, Docs', Icons.perm_media),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                WhatsAppIcon(size: 18),
                SizedBox(width: 8),
                Text(
                  'All 5 WhatsApp Folders Status',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ...WhatsAppVaultService.coreFolderNames.map((canon) {
              final vf = visitedByLower[canon.toLowerCase()];
              final storedItems = _vault.items
                  .where((i) => i.topFolder.toLowerCase() == canon.toLowerCase())
                  .toList();
              final usefulCount = storedItems.where((i) => i.isUseful).length;
              final storedBytes =
                  storedItems.fold<int>(0, (s, e) => s + e.size);
              final (desc, icon) = meta[canon] ?? ('WhatsApp folder', Icons.folder);
              final visited = vf?.visited == true;
              final exists = vf?.exists == true;

              final badgeColor = storedItems.isNotEmpty
                  ? WhatsAppIcon.brandGreen
                  : visited
                      ? AppColors.gwenCyan
                      : Colors.white38;
              final badgeText = storedItems.isNotEmpty
                  ? '${storedItems.length} saved'
                  : visited
                      ? 'Visited (0)'
                      : (vf != null && !exists ? 'Not found' : 'Not synced');

              return ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                leading: Icon(icon, size: 19, color: badgeColor),
                title: Text(
                  vf?.actualName ?? canon,
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  storedItems.isNotEmpty
                      ? '$usefulCount useful • ${WhatsAppVaultService.formatBytes(storedBytes)} — $desc'
                      : desc,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5),
                ),
                trailing: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 10,
                      color: badgeColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                onTap: () {
                  final target = vf?.actualName ??
                      storedItems.firstOrNull?.topFolder ??
                      canon;
                  setState(() => _folderCursor = target);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildFolderBrowser(
    List<_FolderSummary> folders,
    List<WhatsAppVaultItem> directFiles,
  ) {
    final showCoreCard = _folderCursor.isEmpty;
    if (!showCoreCard && folders.isEmpty && directFiles.isEmpty) {
      return const Center(
        child: Text(
          'No folders or files here.',
          style: TextStyle(color: Colors.white60),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
      children: [
        if (showCoreCard) _buildCoreFoldersStatusCard(),
        if (_folderCursor.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.arrow_upward, color: AppColors.gwenCyan),
              title: const Text('Up One Folder'),
              onTap: () {
                final idx = _folderCursor.lastIndexOf('/');
                setState(() {
                  _folderCursor = idx <= 0 ? '' : _folderCursor.substring(0, idx);
                });
              },
            ),
          ),
        ...folders.map(
          (f) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor:
                    WhatsAppIcon.brandGreen.withValues(alpha: 0.16),
                child: Icon(
                  f.name.startsWith('.')
                      ? Icons.folder_special
                      : Icons.folder_rounded,
                  color: WhatsAppIcon.brandGreen,
                ),
              ),
              title: Text(
                f.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Row(
                children: [
                  Text(
                    '${f.count} files • ${WhatsAppVaultService.formatBytes(f.totalBytes)}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  if (f.removedCount > 0) ...[
                    const SizedBox(width: 6),
                    Text(
                      '• ${f.removedCount} kept',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.amber,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              trailing: IconButton(
                tooltip: 'Delete folder from vault',
                icon: const Icon(Icons.delete_outline,
                    size: 20, color: Colors.white54),
                onPressed: () => _confirmDeleteFolder(f),
              ),
              onTap: () => setState(() => _folderCursor = f.fullRelativePath),
            ),
          ),
        ),
        if (directFiles.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
            child: Text(
              'Files in this folder (${directFiles.length})',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.white60,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ...directFiles.map((item) => _buildListTile(item, directFiles)),
        ],
      ],
    );
  }

  Widget _buildItemsView(List<WhatsAppVaultItem> items) {
    if (items.isEmpty) {
      return const Center(
        child: Text(
          'No items match this filter.',
          style: TextStyle(color: Colors.white60),
        ),
      );
    }

    if (_viewStyle == _WaViewStyle.list) {
      return ListView.builder(
        cacheExtent: 250,
        addAutomaticKeepAlives: false,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
        itemCount: items.length,
        itemBuilder: (_, idx) => _buildListTile(items[idx], items),
      );
    }

    final cols = _viewStyle == _WaViewStyle.grid4 ? 4 : 3;
    return GridView.builder(
      cacheExtent: 250,
      addAutomaticKeepAlives: false,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 20),
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (_, idx) => _buildGridTile(items[idx], items),
    );
  }

  Widget _buildGridTile(
    WhatsAppVaultItem item,
    List<WhatsAppVaultItem> visible,
  ) {
    final selected = _selectedIds.contains(item.id);
    return RepaintBoundary(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openItem(item, visible),
        onLongPress: () => _toggleSelect(item.id),
        child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: _themeMgr.current.surface,
          border: Border.all(
            color: selected
                ? WhatsAppIcon.brandGreen
                : !item.sourceExists
                    ? Colors.amber.withValues(alpha: 0.55)
                    : Colors.white12,
            width: selected ? 2.2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildThumbnail(item, size: 160),
            if (item.isVideo) ...[
              const Center(
                child: CircleAvatar(
                  radius: 17,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.play_arrow_rounded,
                      color: Colors.white, size: 22),
                ),
              ),
              Positioned(
                top: 4,
                right: selected ? 28 : 4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: const Text(
                    'VIDEO',
                    style: TextStyle(
                      fontSize: 8.5,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ],
            if (!item.sourceExists)
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.amber, width: 0.8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shield, size: 10, color: Colors.amber),
                      SizedBox(width: 2),
                      Text(
                        'Kept',
                        style: TextStyle(
                          fontSize: 9,
                          color: Colors.amber,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (selected)
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  decoration: const BoxDecoration(
                    color: WhatsAppIcon.brandGreen,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(2),
                  child: const Icon(Icons.check, size: 14, color: Colors.black),
                ),
              ),
            if (!item.isImage)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  color: Colors.black.withValues(alpha: 0.65),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                  child: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildListTile(
    WhatsAppVaultItem item,
    List<WhatsAppVaultItem> visible,
  ) {
    final selected = _selectedIds.contains(item.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      color: selected
          ? WhatsAppIcon.brandGreen.withValues(alpha: 0.16)
          : null,
      child: ListTile(
        leading: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _buildThumbnail(item, size: 46),
            ),
            if (selected)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: WhatsAppIcon.brandGreen.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.check, color: Colors.black),
                ),
              ),
          ],
        ),
        title: Text(
          item.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        subtitle: Row(
          children: [
            Flexible(
              child: Text(
                '${item.parentFolderName} • ${WhatsAppVaultService.formatBytes(item.size)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11),
              ),
            ),
            if (!item.sourceExists) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Kept safe',
                  style: TextStyle(
                    fontSize: 9.5,
                    color: Colors.amber,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            if (item.detectedFromMagic) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.gwenCyan.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item.ext.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 9.5,
                    color: AppColors.gwenCyan,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.more_vert, size: 20),
          onPressed: () => _showItemDetailsSheet(item, visible),
        ),
        onTap: () => _openItem(item, visible),
        onLongPress: () => _toggleSelect(item.id),
      ),
    );
  }

  Widget _buildThumbnail(WhatsAppVaultItem item, {required double size}) {
    if (item.isVideo) {
      return VaultVideoThumbnail(
        vaultPath: item.vaultPath,
        size: size,
        fallback: _fallbackIconBox(item, size),
      );
    }
    if (item.isImage) {
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final targetPx = (size * dpr).round().clamp(160, 420);
      final isSticker = _isStickerItem(item);
      final isSmallThumb = item.isInThumbs || item.isInStickerThumbs;
      final useContain = isSticker || isSmallThumb;
      return Container(
        width: size,
        height: size,
        color: isSticker
            ? const Color(0xFF1F242D)
            : isSmallThumb
                ? Colors.black26
                : null,
        padding: isSticker ? EdgeInsets.all(size > 80 ? 8 : 3) : EdgeInsets.zero,
        alignment: Alignment.center,
        child: Image.file(
          File(item.vaultPath),
          width: useContain ? null : size,
          height: useContain ? null : size,
          fit: useContain ? BoxFit.contain : BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          cacheWidth: item.ext == 'gif' ? null : targetPx,
          errorBuilder: (_, _, _) => _fallbackIconBox(item, size),
        ),
      );
    }
    return _fallbackIconBox(item, size);
  }

  Widget _fallbackIconBox(WhatsAppVaultItem item, double size) {
    final (icon, color) = switch (item.primaryCategory) {
      WaVaultCategory.statuses => (Icons.amp_stories, WhatsAppIcon.brandGreen),
      WaVaultCategory.profilePics => (Icons.account_circle, AppColors.gwenCyan),
      WaVaultCategory.stickers => (Icons.sticky_note_2, Colors.amber),
      WaVaultCategory.thumbs => (Icons.photo_size_select_actual, Colors.lightBlueAccent),
      WaVaultCategory.shared => (Icons.folder_copy, Colors.orangeAccent),
      WaVaultCategory.videos => (Icons.videocam, Colors.deepOrangeAccent),
      WaVaultCategory.audio => (Icons.audiotrack, Colors.purpleAccent),
      WaVaultCategory.documents => (Icons.description, AppColors.gwenCyan),
      WaVaultCategory.backups => (Icons.backup, Colors.tealAccent),
      _ => (Icons.insert_drive_file, Colors.white70),
    };
    return Container(
      width: size,
      height: size,
      color: color.withValues(alpha: 0.14),
      alignment: Alignment.center,
      child: Icon(icon, color: color, size: size > 80 ? 36 : 24),
    );
  }

  Widget _buildAudioMiniPlayer() {
    final item = _playingAudio!;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: _themeMgr.current.surface,
        border: const Border(top: BorderSide(color: WhatsAppIcon.brandGreen)),
      ),
      child: SafeArea(
        top: false,
        child: ValueListenableBuilder<Duration>(
          valueListenable: _audioPos,
          builder: (_, pos, _) => ValueListenableBuilder<Duration>(
            valueListenable: _audioDur,
            builder: (_, dur, _) {
              final totalMs = dur.inMilliseconds.clamp(1, 99999999);
              final posMs = pos.inMilliseconds.clamp(0, totalMs);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.audiotrack,
                          color: WhatsAppIcon.brandGreen, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${_fmtDur(pos)} / ${_fmtDur(dur)}',
                              style: const TextStyle(
                                  fontSize: 10.5, color: Colors.white60),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                            _isAudioPlaying ? Icons.pause : Icons.play_arrow),
                        onPressed: () => _playAudioItem(item),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () async {
                          await _audioPlayer.stop();
                          if (mounted) {
                            setState(() {
                              _playingAudio = null;
                              _isAudioPlaying = false;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 16,
                    child: Slider(
                      value: posMs.toDouble(),
                      max: totalMs.toDouble(),
                      activeColor: WhatsAppIcon.brandGreen,
                      onChanged: (v) =>
                          _audioPlayer.seek(Duration(milliseconds: v.round())),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  String _fmtDur(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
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

