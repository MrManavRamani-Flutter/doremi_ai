import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import '../../services/social_vault_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_manager.dart';
import '../../widgets/common_ui.dart';
import '../../widgets/social_icons.dart';
import '../../widgets/vault_media_viewers.dart';
import 'file_details_screen.dart';
import 'file_doc_reader_screen.dart';
import 'image_viewer_screen.dart';

enum _SocialSortMode { newest, oldest, name, largest }

enum _SocialViewStyle { grid3, grid4, list }

class SocialVaultScreen extends StatefulWidget {
  final SocialAppFilter initialApp;
  const SocialVaultScreen({
    super.key,
    this.initialApp = SocialAppFilter.all,
  });

  @override
  State<SocialVaultScreen> createState() => _SocialVaultScreenState();
}

class _SocialVaultScreenState extends State<SocialVaultScreen>
    with WidgetsBindingObserver {
  final SocialVaultService _vault = SocialVaultService();
  final ThemeManager _themeMgr = ThemeManager();
  final TextEditingController _searchCtrl = TextEditingController();

  late SocialAppFilter _appFilter;
  SocialMediaCategory _category = SocialMediaCategory.all;
  _SocialSortMode _sortMode = _SocialSortMode.newest;
  _SocialViewStyle _viewStyle = _SocialViewStyle.grid3;
  final Set<String> _selectedIds = {};

  // Audio mini-player using ValueNotifier so ticks never rebuild the grid
  final AudioPlayer _audioPlayer = AudioPlayer();
  SocialVaultItem? _playingAudio;
  bool _isAudioPlaying = false;
  final ValueNotifier<Duration> _audioPos = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> _audioDur = ValueNotifier(Duration.zero);

  // Memoized filtering/counting cache
  int _lastItemsVersion = -1;
  SocialAppFilter? _lastAppFilter;
  SocialMediaCategory? _lastCategory;
  _SocialSortMode? _lastSortMode;
  String _lastSearch = '';
  Map<SocialMediaCategory, int> _cachedCounts = {};
  List<SocialVaultItem> _cachedVisible = [];
  int _itemsVersion = 0;

  bool _wasSyncing = false;
  bool _didResumeSyncCheck = false;

  bool get _inSelectionMode => _selectedIds.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _appFilter = widget.initialApp;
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
            ? 'Synced: ${_vault.copied} new saved (${SocialVaultService.formatBytes(_vault.copiedBytes)})'
            : 'Telegram & Snapchat are up to date';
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

  void _ensureMemo() {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (_lastItemsVersion == _itemsVersion &&
        _lastAppFilter == _appFilter &&
        _lastCategory == _category &&
        _lastSortMode == _sortMode &&
        _lastSearch == q) {
      return;
    }

    final counts = <SocialMediaCategory, int>{
      for (final c in SocialMediaCategory.values) c: 0,
    };
    final appItems = _vault.items.where((i) => i.matchesApp(_appFilter)).toList();
    counts[SocialMediaCategory.all] = appItems.length;
    for (final item in appItems) {
      counts[item.primaryCategory] = (counts[item.primaryCategory] ?? 0) + 1;
      if (!item.sourceExists) {
        counts[SocialMediaCategory.removed] =
            (counts[SocialMediaCategory.removed] ?? 0) + 1;
      }
    }

    final activeCat =
        appItems.isNotEmpty && (counts[_category] ?? 0) == 0
            ? SocialMediaCategory.all
            : _category;

    final filtered = appItems.where((item) {
      if (activeCat != SocialMediaCategory.all &&
          !item.matchesCategory(activeCat)) {
        return false;
      }
      if (q.isNotEmpty) {
        if (!item.name.toLowerCase().contains(q) &&
            !item.sourceLabel.toLowerCase().contains(q) &&
            !item.relativePath.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (_sortMode) {
        case _SocialSortMode.newest:
          return b.displayTimeMs.compareTo(a.displayTimeMs);
        case _SocialSortMode.oldest:
          return a.displayTimeMs.compareTo(b.displayTimeMs);
        case _SocialSortMode.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case _SocialSortMode.largest:
          return b.size.compareTo(a.size);
      }
    });

    _cachedCounts = counts;
    _cachedVisible = filtered;
    _lastItemsVersion = _itemsVersion;
    _lastAppFilter = _appFilter;
    _lastCategory = _category;
    _lastSortMode = _sortMode;
    _lastSearch = q;
  }

  VaultMediaDescriptor _toDescriptor(SocialVaultItem item) =>
      VaultMediaDescriptor(
        id: item.id,
        name: item.name,
        vaultPath: item.vaultPath,
        ext: item.ext,
        size: item.size,
        folderLabel: item.sourceLabel.isEmpty
            ? (item.isSnapchat ? 'Snapchat' : 'Telegram')
            : item.sourceLabel,
        sourceExists: item.sourceExists,
      );

  Future<void> _openItem(
    SocialVaultItem item,
    List<SocialVaultItem> visible,
  ) async {
    if (_inSelectionMode) {
      _toggleSelect(item.id);
      return;
    }
    if (!File(item.vaultPath).existsSync()) {
      AppUi.showSnack(context, 'File not found in vault storage.', isError: true);
      return;
    }

    // Videos & MP4 GIFs open in original-quality zoomable video player
    if (item.isVideo || (item.isGif && item.ext != 'gif')) {
      final list = visible
          .where((e) => e.isVideo || (e.isGif && e.ext != 'gif'))
          .toList();
      final idx = list.indexWhere((e) => e.id == item.id);
      final byId = {for (final e in list) e.id: e};
      final deleted = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => VaultVideoPlayerScreen(
            videos: list.map(_toDescriptor).toList(),
            initialIndex: idx < 0 ? 0 : idx,
            accentColor: TelegramIcon.brandBlue,
            onShare: (d) => _vault.shareItem(byId[d.id]!),
            onExternal: (d) => _vault.openExternal(byId[d.id]!),
            onDelete: (d) => _confirmDeleteItems([byId[d.id]!]),
          ),
        ),
      );
      if (deleted == true && mounted) setState(() {});
      return;
    }

    // Stickers & animated `.gif` open in checkerboard/dark/light preview viewer
    if ((item.isSticker && item.ext != 'tgs') || item.ext == 'gif') {
      final isGifView = item.ext == 'gif';
      final list = visible
          .where((e) => isGifView
              ? e.ext == 'gif'
              : (e.isSticker && e.ext != 'tgs'))
          .toList();
      final idx = list.indexWhere((e) => e.id == item.id);
      final byId = {for (final e in list) e.id: e};
      final deleted = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => VaultStickerViewerScreen(
            items: list.map(_toDescriptor).toList(),
            initialIndex: idx < 0 ? 0 : idx,
            title: isGifView ? 'GIF Preview' : 'Sticker Preview',
            accentColor: TelegramIcon.brandBlue,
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
      final list = visible.where((e) => e.isImage).toList();
      final idx = list.indexWhere((e) => e.id == item.id);
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ImageViewerScreen(
            imagePath: item.vaultPath,
            galleryPaths: list.map((e) => e.vaultPath).toList(),
            initialIndex: idx < 0 ? 0 : idx,
          ),
        ),
      );
      return;
    }

    if (item.isAudio) {
      await _playAudio(item);
      return;
    }

    if (const {
      'pdf', 'zip', 'rar', 'docx', 'pptx', 'txt', 'csv', 'json', 'xml', 'html', 'log', 'md', 'vcf'
    }.contains(item.ext)) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => FileDocReaderScreen(initialFilePath: item.vaultPath),
        ),
      );
      return;
    }

    _showItemDetailsSheet(item, visible);
  }

  Future<void> _playAudio(SocialVaultItem item) async {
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
      _audioPos.value = Duration.zero;
      await _audioPlayer.play(DeviceFileSource(item.vaultPath));
      if (mounted) {
        setState(() {
          _playingAudio = item;
          _isAudioPlaying = true;
        });
      }
    } catch (_) {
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

  Future<bool> _confirmDeleteItems(List<SocialVaultItem> targets) async {
    if (targets.isEmpty) return false;
    final bytes = targets.fold<int>(0, (s, e) => s + e.size);
    final label = targets.length == 1
        ? '"${targets.first.name}"'
        : '${targets.length} selected items';
    final ok = await AppUi.confirmDialog(
      context,
      title: 'Delete from App Vault?',
      message:
          'Permanently delete $label (${SocialVaultService.formatBytes(bytes)}) from this app?\n\n'
          '• Original Telegram/Snapchat file is NOT touched.\n'
          '• Deleted item will stay skipped on future syncs.',
      confirmText: 'Delete',
      isDestructive: true,
    );
    if (!ok || !mounted) return false;

    if (_playingAudio != null && targets.any((t) => t.id == _playingAudio!.id)) {
      await _audioPlayer.stop();
      _playingAudio = null;
      _isAudioPlaying = false;
    }

    final res = await _vault.deleteItems(targets.map((e) => e.id).toList());
    _selectedIds.removeAll(targets.map((e) => e.id));
    if (mounted) {
      AppUi.showSnack(
        context,
        'Deleted ${res.deletedCount} item(s) • Freed ${SocialVaultService.formatBytes(res.freedBytes)}',
      );
      setState(() {});
    }
    return true;
  }

  void _showItemDetailsSheet(
    SocialVaultItem item,
    List<SocialVaultItem> visible,
  ) {
    final badgeColor = !item.sourceExists
        ? Colors.amber
        : item.isSnapchat
            ? SnapchatIcon.brandYellow
            : TelegramIcon.brandBlue;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _themeMgr.current.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: _buildThumbnail(item, size: 52),
                  ),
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
                        Text(
                          !item.sourceExists
                              ? 'Safe in App (Removed from ${item.isSnapchat ? "Snapchat" : "Telegram"})'
                              : item.sourceLabel,
                          style: TextStyle(
                            fontSize: 11,
                            color: badgeColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _detailRow('App', item.isSnapchat ? 'Snapchat' : 'Telegram'),
              _detailRow('Type', item.primaryCategory.label),
              _detailRow('Folder', item.sourceLabel),
              _detailRow('Size', SocialVaultService.formatBytes(item.size)),
              _detailRow('Format', item.ext.isEmpty ? 'FILE' : '.${item.ext.toUpperCase()}'),
              _detailRow('Modified', SocialVaultService.formatDateTime(item.sourceModifiedMs)),
              _detailRow('Saved', SocialVaultService.formatDateTime(item.savedAtMs)),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.open_in_new, size: 17),
                    label: const Text('Open'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openItem(item, visible);
                    },
                  ),
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.share, size: 17),
                    label: const Text('Share'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _vault.shareItem(item);
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.info_outline, size: 17),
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
                    icon: const Icon(Icons.delete_outline, size: 17),
                    label: const Text('Delete'),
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
      ),
    );
  }

  Widget _detailRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 72,
              child: Text(k,
                  style: const TextStyle(fontSize: 12, color: Colors.white54)),
            ),
            Expanded(
              child: Text(v, style: const TextStyle(fontSize: 12)),
            ),
          ],
        ),
      );

  Future<void> _showSourcesDialog() async {
    await _vault.refreshSourcesAndStatus();
    if (!mounted) return;
    final found = _vault.sources.where((s) => s.exists).toList();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            TelegramSnapBadge(size: 28),
            SizedBox(width: 10),
            Expanded(
              child: Text('Detected Paths', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (found.isEmpty)
                const Text(
                  'No Telegram or Snapchat folders detected yet. Grant All Files Access and tap Refresh.',
                  style: TextStyle(fontSize: 12.5, color: Colors.white70),
                )
              else
                ...found.map(
                  (s) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        s.app == 'snapchat'
                            ? const SnapchatIcon(size: 22)
                            : const TelegramIcon(size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${s.label} (${s.itemCount} items)',
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600),
                              ),
                              SelectableText(
                                s.path,
                                style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Colors.white60,
                                    fontFamily: 'monospace'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const Divider(height: 18),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: SnapchatIcon.brandYellow.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: SnapchatIcon.brandYellow.withValues(alpha: 0.35),
                  ),
                ),
                child: const Text(
                  'Looking for Snapchat Memories?\n'
                  '• All on-phone Snapchat files (incl. Xender backup, DCIM, Instagram, Restored & Screenshots) are auto-synced here.\n'
                  '• Cloud-only Memories inside Snapchat are private to Snapchat. To bring them here: open Snapchat → Memories → Select → Export → Camera Roll, then tap Sync.',
                  style: TextStyle(fontSize: 11.5, color: Colors.white70),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    _ensureMemo();
    final counts = _cachedCounts;
    final visible = _cachedVisible;

    final tgTotal = _vault.items.where((i) => i.isTelegram).length;
    final snapTotal = _vault.items.where((i) => i.isSnapchat).length;
    final visibleCats = SocialMediaCategory.values
        .where((c) => (counts[c] ?? 0) > 0)
        .toList();
    final activeCat = visibleCats.contains(_category)
        ? _category
        : (visibleCats.isNotEmpty
            ? visibleCats.first
            : SocialMediaCategory.all);

    return Scaffold(
      appBar: AppBar(
        title: _inSelectionMode
            ? Text('${_selectedIds.length} Selected')
            : const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TelegramSnapBadge(size: 28),
                  SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Telegram & Snap',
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
                  if (_selectedIds.length == visible.length) {
                    _selectedIds.clear();
                  } else {
                    _selectedIds.addAll(visible.map((e) => e.id));
                  }
                });
              },
            ),
            IconButton(
              tooltip: 'Delete Selected',
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: () => _confirmDeleteItems(
                visible.where((e) => _selectedIds.contains(e.id)).toList(),
              ),
            ),
          ] else ...[
            IconButton(
              tooltip: _vault.isSyncing ? 'Stop Sync' : 'Sync Now',
              icon: _vault.isSyncing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync, color: TelegramIcon.brandBlue),
              onPressed: () =>
                  _vault.isSyncing ? _vault.cancelSync() : _vault.startSync(),
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'auto') {
                  await _vault.setAutoSyncEnabled(!_vault.autoSyncEnabled);
                } else if (v == 'sources') {
                  await _showSourcesDialog();
                } else if (v == 'clear_skip') {
                  final ok = await AppUi.confirmDialog(
                    context,
                    title: 'Clear Deleted Skip List?',
                    message:
                        'Allow ${_vault.tombstoneCount} deleted item(s) to be re-imported if still present?',
                    confirmText: 'Clear & Sync',
                  );
                  if (!ok || !mounted) return;
                  await _vault.clearDeletedSkipList();
                  await _vault.startSync();
                }
              },
              itemBuilder: (_) => [
                CheckedPopupMenuItem(
                  value: 'auto',
                  checked: _vault.autoSyncEnabled,
                  child: const Text('Auto-Sync on App Open'),
                ),
                const PopupMenuItem(
                  value: 'sources',
                  child: Text('Detected Folder Paths'),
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
          if (!_vault.hasAllFiles)
            Container(
              width: double.infinity,
              color: Colors.amber.withValues(alpha: 0.14),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.lock_open, color: Colors.amber, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Enable "All Files Access" to back up Telegram & Snapchat',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.amber,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: _vault.openAllFilesSettings,
                    child: const Text('Grant'),
                  ),
                ],
              ),
            ),

          _buildSummaryCard(tgTotal, snapTotal),

          // Source pills (All / Telegram / Snapchat)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('All (${_vault.items.length})',
                      style: const TextStyle(fontSize: 11.5)),
                  selected: _appFilter == SocialAppFilter.all,
                  onSelected: (_) =>
                      setState(() => _appFilter = SocialAppFilter.all),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: const TelegramIcon(size: 16),
                  label: Text('Telegram ($tgTotal)',
                      style: const TextStyle(fontSize: 11.5)),
                  selected: _appFilter == SocialAppFilter.telegram,
                  selectedColor: TelegramIcon.brandBlue.withValues(alpha: 0.28),
                  onSelected: (_) =>
                      setState(() => _appFilter = SocialAppFilter.telegram),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: const SnapchatIcon(size: 16),
                  label: Text('Snap ($snapTotal)',
                      style: const TextStyle(fontSize: 11.5)),
                  selected: _appFilter == SocialAppFilter.snapchat,
                  selectedColor:
                      SnapchatIcon.brandYellow.withValues(alpha: 0.26),
                  onSelected: (_) =>
                      setState(() => _appFilter = SocialAppFilter.snapchat),
                ),
              ],
            ),
          ),

          // Search + Sort + View Mode
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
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
                        hintText: 'Search videos, photos, GIFs, stickers…',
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
                const SizedBox(width: 4),
                PopupMenuButton<_SocialSortMode>(
                  tooltip: 'Sort',
                  initialValue: _sortMode,
                  onSelected: (m) => setState(() => _sortMode = m),
                  icon: const Icon(Icons.sort_rounded),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: _SocialSortMode.newest, child: Text('Newest ↓')),
                    PopupMenuItem(
                        value: _SocialSortMode.oldest, child: Text('Oldest ↑')),
                    PopupMenuItem(
                        value: _SocialSortMode.name, child: Text('Name A–Z')),
                    PopupMenuItem(
                        value: _SocialSortMode.largest,
                        child: Text('Largest ↓')),
                  ],
                ),
                IconButton(
                  tooltip: 'Switch View',
                  icon: Icon(
                    _viewStyle == _SocialViewStyle.list
                        ? Icons.view_list
                        : _viewStyle == _SocialViewStyle.grid4
                            ? Icons.apps
                            : Icons.grid_view,
                  ),
                  onPressed: () {
                    setState(() {
                      _viewStyle = _SocialViewStyle.values[
                          (_viewStyle.index + 1) %
                              _SocialViewStyle.values.length];
                    });
                  },
                ),
              ],
            ),
          ),

          // Dynamic category tabs (only non-empty categories shown)
          if (visibleCats.isNotEmpty)
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: visibleCats.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, idx) {
                  final cat = visibleCats[idx];
                  final count = counts[cat] ?? 0;
                  final selected = activeCat == cat;
                  return ChoiceChip(
                    label: Text(
                      '${cat.label} ($count)',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: selected,
                    selectedColor:
                        TelegramIcon.brandBlue.withValues(alpha: 0.28),
                    onSelected: (_) => setState(() => _category = cat),
                  );
                },
              ),
            ),

          Expanded(
            child: _vault.loadingItems && _vault.items.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _vault.items.isEmpty
                    ? _buildEmptyState()
                    : _buildItemsView(visible),
          ),

          if (_playingAudio != null) _buildAudioMiniPlayer(),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(int tgTotal, int snapTotal) {
    final preset = _themeMgr.current;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 2),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_themeMgr.cardRadius),
        gradient: LinearGradient(
          colors: [
            preset.surface,
            TelegramIcon.brandDarkBlue.withValues(alpha: 0.28),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: TelegramIcon.brandBlue.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const TelegramSnapBadge(size: 36),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_vault.items.length} files saved permanently',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(
                      'Telegram: $tgTotal • Snapchat: $snapTotal',
                      style:
                          const TextStyle(fontSize: 11, color: Colors.white60),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _vault.isSyncing
                      ? Colors.redAccent
                      : TelegramIcon.brandBlue,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () =>
                    _vault.isSyncing ? _vault.cancelSync() : _vault.startSync(),
                icon: Icon(
                  _vault.isSyncing ? Icons.stop : Icons.sync,
                  size: 16,
                ),
                label: Text(_vault.isSyncing ? 'Stop' : 'Sync'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                SocialVaultService.formatBytes(_vault.totalBytes),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.gwenCyan,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (_vault.removedCount > 0) ...[
                const SizedBox(width: 10),
                Text(
                  '${_vault.removedCount} kept safe',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.amber,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const Spacer(),
              Text(
                'Last: ${SocialVaultService.formatDateTime(_vault.lastSyncMs)}',
                style: const TextStyle(fontSize: 10.5, color: Colors.white60),
              ),
            ],
          ),
          if (_vault.isSyncing) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(
              minHeight: 3.5,
              color: TelegramIcon.brandBlue,
              backgroundColor: Colors.white12,
            ),
            const SizedBox(height: 4),
            Text(
              'Scanned ${_vault.scanned} • New ${_vault.copied} • ${_vault.currentFolder}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, color: Colors.white70),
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
            const TelegramSnapBadge(size: 56),
            const SizedBox(height: 16),
            Text(
              _vault.isSyncing
                  ? 'Backing up Telegram & Snapchat…'
                  : 'Telegram & Snapchat Vault Ready',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Automatically scans Telegram (Android/media, Pictures, Movies, Downloads, Music) and Snapchat (DCIM/Snapchat & fallbacks).\n\nVideos, Images, GIFs, Stickers, Audio & Documents stay safe here until you delete them.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.white70),
            ),
            const SizedBox(height: 16),
            if (!_vault.isSyncing)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _vault.hasAllFiles
                        ? _vault.startSync
                        : _vault.openAllFilesSettings,
                    icon: Icon(_vault.hasAllFiles ? Icons.sync : Icons.lock_open),
                    label: Text(_vault.hasAllFiles
                        ? 'Backup Now'
                        : 'Grant All Files Access'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _showSourcesDialog,
                    icon: const Icon(Icons.folder_outlined),
                    label: const Text('View Paths'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemsView(List<SocialVaultItem> items) {
    if (items.isEmpty) {
      return const Center(
        child: Text(
          'No items match current filter.',
          style: TextStyle(color: Colors.white60),
        ),
      );
    }

    if (_viewStyle == _SocialViewStyle.list) {
      return ListView.builder(
        cacheExtent: 250,
        addAutomaticKeepAlives: false,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
        itemCount: items.length,
        itemBuilder: (_, idx) => _buildListTile(items[idx], items),
      );
    }

    final cols = _viewStyle == _SocialViewStyle.grid4 ? 4 : 3;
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

  Widget _buildGridTile(SocialVaultItem item, List<SocialVaultItem> visible) {
    final selected = _selectedIds.contains(item.id);
    final isVid = item.isVideo || (item.isGif && item.ext != 'gif');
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
                  ? TelegramIcon.brandBlue
                  : !item.sourceExists
                      ? Colors.amber.withValues(alpha: 0.6)
                      : Colors.white12,
              width: selected ? 2.2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildThumbnail(item, size: 120),
              if (isVid)
                const Center(
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: Colors.black54,
                    child: Icon(Icons.play_arrow_rounded,
                        color: Colors.white, size: 22),
                  ),
                ),
              // App badge bottom-left
              Positioned(
                bottom: 4,
                left: 4,
                child: item.isSnapchat
                    ? const SnapchatIcon(size: 16)
                    : const TelegramIcon(size: 16),
              ),
              if (item.isGif || isVid || item.isSticker)
                Positioned(
                  top: 4,
                  right: selected ? 26 : 4,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      item.isGif
                          ? 'GIF'
                          : item.isSticker
                              ? 'STK'
                              : 'VIDEO',
                      style: const TextStyle(
                        fontSize: 8.5,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              if (!item.sourceExists)
                Positioned(
                  top: 4,
                  left: 4,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: Colors.amber, width: 0.8),
                    ),
                    child: const Text(
                      'Kept',
                      style: TextStyle(
                        fontSize: 8.5,
                        color: Colors.amber,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              if (selected)
                const Positioned(
                  top: 4,
                  right: 4,
                  child: CircleAvatar(
                    radius: 10,
                    backgroundColor: TelegramIcon.brandBlue,
                    child: Icon(Icons.check, size: 13, color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListTile(SocialVaultItem item, List<SocialVaultItem> visible) {
    final selected = _selectedIds.contains(item.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      color: selected ? TelegramIcon.brandBlue.withValues(alpha: 0.16) : null,
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: _buildThumbnail(item, size: 46),
        ),
        title: Text(
          item.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        subtitle: Row(
          children: [
            item.isSnapchat
                ? const SnapchatIcon(size: 13)
                : const TelegramIcon(size: 13),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                '${item.sourceLabel} • ${SocialVaultService.formatBytes(item.size)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11),
              ),
            ),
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

  Widget _buildThumbnail(SocialVaultItem item, {required double size}) {
    if (item.isVideo || (item.isGif && item.ext != 'gif')) {
      return VaultVideoThumbnail(
        vaultPath: item.vaultPath,
        size: size,
        fallback: _fallbackIcon(item, size),
      );
    }
    if (item.isRasterPreviewable) {
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final targetPx = (size * dpr).round().clamp(160, 400);
      final useContain = item.isSticker;
      return Container(
        width: size,
        height: size,
        color: useContain ? const Color(0xFF1F242D) : null,
        padding: useContain ? EdgeInsets.all(size > 80 ? 8 : 3) : EdgeInsets.zero,
        alignment: Alignment.center,
        child: Image.file(
          File(item.vaultPath),
          width: useContain ? null : size,
          height: useContain ? null : size,
          fit: useContain ? BoxFit.contain : BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          cacheWidth: item.ext == 'gif' ? null : targetPx,
          errorBuilder: (_, _, _) => _fallbackIcon(item, size),
        ),
      );
    }
    return _fallbackIcon(item, size);
  }

  Widget _fallbackIcon(SocialVaultItem item, double size) {
    final (icon, color) = switch (item.primaryCategory) {
      SocialMediaCategory.videos => (Icons.videocam, Colors.deepOrangeAccent),
      SocialMediaCategory.gifs => (Icons.gif_box, Colors.pinkAccent),
      SocialMediaCategory.stickers => (Icons.sticky_note_2, Colors.amber),
      SocialMediaCategory.audio => (Icons.audiotrack, Colors.purpleAccent),
      SocialMediaCategory.documents => (Icons.description, AppColors.gwenCyan),
      _ => (Icons.insert_drive_file, Colors.white70),
    };
    return Container(
      width: size,
      height: size,
      color: color.withValues(alpha: 0.14),
      alignment: Alignment.center,
      child: Icon(icon, color: color, size: size > 80 ? 32 : 22),
    );
  }

  Widget _buildAudioMiniPlayer() {
    final item = _playingAudio!;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: _themeMgr.current.surface,
        border: const Border(top: BorderSide(color: TelegramIcon.brandBlue)),
      ),
      child: SafeArea(
        top: false,
        child: ValueListenableBuilder<Duration>(
          valueListenable: _audioPos,
          builder: (_, pos, _) => ValueListenableBuilder<Duration>(
            valueListenable: _audioDur,
            builder: (_, dur, _) {
              final maxMs = dur.inMilliseconds.clamp(1, 99999999);
              final posMs = pos.inMilliseconds.clamp(0, maxMs);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.audiotrack,
                          color: TelegramIcon.brandBlue, size: 22),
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
                        onPressed: () => _playAudio(item),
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
                      max: maxMs.toDouble(),
                      activeColor: TelegramIcon.brandBlue,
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

