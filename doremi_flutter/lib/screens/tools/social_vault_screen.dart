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
import '../../widgets/vault_trash_sheet.dart';
import 'file_details_screen.dart';
import 'file_doc_reader_screen.dart';
import 'image_viewer_screen.dart';

part "social_vault_views.dart";
part "social_vault_dialogs.dart";


enum _SocialSortMode { newest, oldest, name, largest }

enum _SocialViewStyle { grid3, grid4, list }

/// Dedicated Telegram Vault screen (clean single-brand experience).
class TelegramVaultScreen extends StatelessWidget {
  const TelegramVaultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SocialVaultScreen(initialApp: SocialAppFilter.telegram);
  }
}

/// Dedicated Snapchat Vault screen (clean single-brand experience).
class SnapchatVaultScreen extends StatelessWidget {
  const SnapchatVaultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SocialVaultScreen(initialApp: SocialAppFilter.snapchat);
  }
}

class SocialVaultScreen extends StatefulWidget {
  final SocialAppFilter initialApp;
  const SocialVaultScreen({
    super.key,
    this.initialApp = SocialAppFilter.telegram,
  });

  @override
  State<SocialVaultScreen> createState() => _SocialVaultScreenState();
}

class _SocialVaultScreenState extends State<SocialVaultScreen>
    with WidgetsBindingObserver {
  void _refresh([VoidCallback? fn]) => setState(fn ?? () {});

  final SocialVaultService _vault = SocialVaultService();
  final ThemeManager _themeMgr = ThemeManager();
  final TextEditingController _searchCtrl = TextEditingController();

  late final SocialAppFilter _appMode;
  SocialMediaCategory _category = SocialMediaCategory.all;
  _SocialSortMode _sortMode = _SocialSortMode.newest;
  _SocialViewStyle _viewStyle = _SocialViewStyle.grid3;
  final Set<String> _selectedIds = {};

  final AudioPlayer _audioPlayer = AudioPlayer();
  SocialVaultItem? _playingAudio;
  bool _isAudioPlaying = false;
  final ValueNotifier<Duration> _audioPos = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> _audioDur = ValueNotifier(Duration.zero);
  final List<StreamSubscription<dynamic>> _audioSubs = [];

  int _itemsVersion = 0;
  int _lastItemsVersion = -1;
  SocialMediaCategory? _lastCategory;
  _SocialSortMode? _lastSortMode;
  String _lastSearch = '';
  Map<SocialMediaCategory, int> _cachedCounts = {};
  List<SocialVaultItem> _cachedVisible = [];
  List<SocialVaultItem> _cachedAppItems = [];
  int _cachedAppBytes = 0;
  int _cachedAppRemoved = 0;

  bool _wasSyncing = false;
  bool _didResumeSyncCheck = false;

  bool get _isSnap => _appMode == SocialAppFilter.snapchat;
  String get _appKey => _isSnap ? 'snapchat' : 'telegram';
  bool get _isThisSyncing =>
      _vault.isSyncing &&
      (_vault.syncingApp.isEmpty ||
          _vault.syncingApp == 'all' ||
          _vault.syncingApp == _appKey);
  bool get _inSelectionMode => _selectedIds.isNotEmpty;
  String get _appName => _isSnap ? 'Snapchat' : 'Telegram';
  Color get _accent =>
      _isSnap ? const Color(0xFFFFDE00) : TelegramIcon.brandBlue;
  Color get _accentFg => Colors.black;
  Widget _brandIcon(double size) =>
      _isSnap ? SnapchatIcon(size: size) : TelegramIcon(size: size);

  @override
  void initState() {
    super.initState();
    _appMode = widget.initialApp == SocialAppFilter.all
        ? SocialAppFilter.telegram
        : widget.initialApp;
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
    if (_vault.hasAllFiles &&
        _vault.autoSyncEnabledFor(_appKey) &&
        !_vault.isSyncing) {
      unawaited(_vault.startSync(targetApp: _appKey));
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
            _vault.autoSyncEnabledFor(_appKey) &&
            !_vault.isSyncing) {
          _vault.startSync(targetApp: _appKey);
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
            : '$_appName is up to date';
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

  void _ensureMemo() {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (_lastItemsVersion == _itemsVersion &&
        _lastCategory == _category &&
        _lastSortMode == _sortMode &&
        _lastSearch == q) {
      return;
    }

    final appItems = _vault.items.where((i) => i.matchesApp(_appMode)).toList();
    int totalBytes = 0;
    int removedCount = 0;
    final counts = <SocialMediaCategory, int>{
      for (final c in SocialMediaCategory.values) c: 0,
    };
    counts[SocialMediaCategory.all] = appItems.length;
    for (final item in appItems) {
      totalBytes += item.size;
      counts[item.primaryCategory] = (counts[item.primaryCategory] ?? 0) + 1;
      if (!item.sourceExists) {
        removedCount++;
        counts[SocialMediaCategory.removed] =
            (counts[SocialMediaCategory.removed] ?? 0) + 1;
      }
    }

    final activeCat = appItems.isNotEmpty && (counts[_category] ?? 0) == 0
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

    _cachedAppItems = appItems;
    _cachedAppBytes = totalBytes;
    _cachedAppRemoved = removedCount;
    _cachedCounts = counts;
    _cachedVisible = filtered;
    _lastItemsVersion = _itemsVersion;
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
        folderLabel: item.sourceLabel.isEmpty ? _appName : item.sourceLabel,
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
            accentColor: _accent,
            onShare: (d) => _vault.shareItem(byId[d.id]!),
            onExternal: (d) => _vault.openExternal(byId[d.id]!),
            onDelete: (d) => _confirmDeleteItems([byId[d.id]!]),
          ),
        ),
      );
      if (deleted == true && mounted) setState(() {});
      return;
    }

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
            accentColor: _accent,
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
      title: 'Delete from $_appName Vault?',
      message:
          'Permanently delete $label (${SocialVaultService.formatBytes(bytes)}) from this app?\n\n'
          '• Original $_appName file is NOT touched.\n'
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

    final ids = targets.map((e) => e.id).toList();
    final res = await _vault.deleteItems(ids);
    _selectedIds.removeAll(ids);
    if (mounted) {
      AppUi.showSnack(
        context,
        'Moved ${res.deletedCount} item(s) to $_appName Trash',
        actionLabel: 'Restore',
        onAction: () => _vault.restoreTrashItems(ids),
        seconds: 5,
      );
      setState(() {});
    }
    return true;
  }
  @override
  Widget build(BuildContext context) {
    _ensureMemo();
    final counts = _cachedCounts;
    final visible = _cachedVisible;
    final appItems = _cachedAppItems;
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
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _brandIcon(26),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      '$_appName Vault',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold),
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
              tooltip: _isThisSyncing ? 'Stop Sync' : 'Sync $_appName',
              icon: _isThisSyncing
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _accent,
                      ),
                    )
                  : Icon(Icons.sync, color: _accent),
              onPressed: () => _isThisSyncing
                  ? _vault.cancelSync()
                  : _vault.startSync(targetApp: _appKey),
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'auto') {
                  await _vault.setAutoSyncFor(
                      _appKey, !_vault.autoSyncEnabledFor(_appKey));
                } else if (v == 'sources') {
                  await _showSourcesDialog();
                } else if (v == 'trash') {
                  await showVaultTrashSheet(
                    context,
                    vaultTitle: _appName,
                    accentColor: _accent,
                    loadTrash: () => _vault.listTrashItems(targetApp: _appKey),
                    onRestore: _vault.restoreTrashItems,
                    onEmpty: (ids) =>
                        _vault.emptyTrash(ids: ids, targetApp: _appKey),
                  );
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
                  await _vault.startSync(targetApp: _appKey);
                }
              },
              itemBuilder: (_) {
                final tCount = _vault.trashCountFor(_appKey);
                return [
                  CheckedPopupMenuItem(
                    value: 'auto',
                    checked: _vault.autoSyncEnabledFor(_appKey),
                    child: Text('Auto-Sync $_appName'),
                  ),
                  const PopupMenuItem(
                    value: 'sources',
                    child: Text('Folder Paths'),
                  ),
                  PopupMenuItem(
                    value: 'trash',
                    child: Text(tCount > 0 ? 'Vault Trash ($tCount)' : 'Vault Trash'),
                  ),
                  if (_vault.tombstoneCount > 0)
                    PopupMenuItem(
                      value: 'clear_skip',
                      child: Text('Clear Skip List (${_vault.tombstoneCount})'),
                    ),
                ];
              },
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          if (!_vault.hasAllFiles)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.lock_open, color: Colors.amber, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Enable All Files Access to back up $_appName',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: _vault.openAllFilesSettings,
                    child: const Text('Grant'),
                  ),
                ],
              ),
            ),

          // Clean, compact summary bar
          Container(
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: _themeMgr.current.surface,
              borderRadius: BorderRadius.circular(_themeMgr.cardRadius),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    _brandIcon(32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${appItems.length} saved • ${SocialVaultService.formatBytes(_cachedAppBytes)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            _cachedAppRemoved > 0
                                ? '$_cachedAppRemoved kept safe after delete'
                                : 'Last sync: ${SocialVaultService.formatDateTime(_vault.lastSyncMsFor(_appKey))}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _cachedAppRemoved > 0
                                  ? Colors.amber
                                  : Colors.white54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            _vault.isSyncing ? Colors.redAccent : _accent,
                        foregroundColor:
                            _vault.isSyncing ? Colors.white : _accentFg,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: () => _isThisSyncing
                          ? _vault.cancelSync()
                          : _vault.startSync(targetApp: _appKey),
                      child: Text(_isThisSyncing ? 'Stop' : 'Sync'),
                    ),
                  ],
                ),
                if (_isThisSyncing) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      minHeight: 3,
                      color: _accent,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Clean search + sort + view toggle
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
                        hintText: 'Search $_appName...',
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
                  icon: const Icon(Icons.sort_rounded, size: 22),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: _SocialSortMode.newest, child: Text('Newest')),
                    PopupMenuItem(
                        value: _SocialSortMode.oldest, child: Text('Oldest')),
                    PopupMenuItem(
                        value: _SocialSortMode.name, child: Text('Name A–Z')),
                    PopupMenuItem(
                        value: _SocialSortMode.largest, child: Text('Largest')),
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
                    size: 21,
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
          if (visibleCats.length > 1)
            SizedBox(
              height: 40,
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
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.normal,
                        color: selected ? _accentFg : null,
                      ),
                    ),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: _accent,
                    onSelected: (_) => setState(() => _category = cat),
                  );
                },
              ),
            ),

          Expanded(
            child: _vault.loadingItems && appItems.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : appItems.isEmpty
                    ? _buildEmptyState()
                    : _buildItemsView(visible),
          ),

          if (_playingAudio != null) _buildAudioMiniPlayer(),
        ],
      ),
    );
  }

}
