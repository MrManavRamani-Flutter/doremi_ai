import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_manager.dart';
import '../../widgets/common_ui.dart';
import '../../widgets/vault_media_viewers.dart';
import 'file_details_screen.dart';
import 'folder_explorer_screen.dart';
import 'image_viewer_screen.dart';

class DeepMediaItem {
  final String path;
  final String name;
  final String ext;
  final String mediaType; // "image" | "video" | "audio"
  final String group; // "recyclers" | "hidden" | "instagram" | "xender" | "albums" | "media" | "other"
  final String folder;
  final int size;
  final int modifiedMs;
  final bool isHidden;

  const DeepMediaItem({
    required this.path,
    required this.name,
    required this.ext,
    required this.mediaType,
    required this.group,
    required this.folder,
    required this.size,
    required this.modifiedMs,
    required this.isHidden,
  });

  factory DeepMediaItem.fromMap(Map<String, dynamic> m) => DeepMediaItem(
        path: m['path']?.toString() ?? '',
        name: m['name']?.toString() ?? '',
        ext: (m['ext']?.toString() ?? '').toLowerCase(),
        mediaType: m['mediaType']?.toString() ?? 'image',
        group: m['group']?.toString() ?? 'other',
        folder: m['folder']?.toString() ?? 'Internal',
        size: (m['size'] as num?)?.toInt() ?? 0,
        modifiedMs: (m['modifiedMs'] as num?)?.toInt() ?? 0,
        isHidden: m['isHidden'] == true,
      );

  bool get isVideo => mediaType == 'video';
  bool get isImage => mediaType == 'image';
  bool get isAudio => mediaType == 'audio';
}

enum _DeepSort { newest, oldest, largest, name }

/// Completely separate explorer for all Android-accessible hidden recyclers,
/// thumbnail caches, Instagram, Xender, Albums & extra folders (excludes
/// WhatsApp, Telegram & Snapchat primary roots — zero mixing!).
class DeepMediaScreen extends StatefulWidget {
  const DeepMediaScreen({super.key});

  @override
  State<DeepMediaScreen> createState() => _DeepMediaScreenState();
}

class _DeepMediaScreenState extends State<DeepMediaScreen> {
  static const _channel = MethodChannel('com.doremi.doremi_flutter/deep_media');
  static const _deviceChannel = MethodChannel('com.doremi.doremi_flutter/device');

  static const _groupLabels = <String, String>{
    'all': 'All Sources',
    'recyclers': 'Recyclers',
    'hidden': 'Hidden',
    'instagram': 'Instagram',
    'xender': 'Xender',
    'albums': 'Albums',
    'media': 'Movies & Music',
    'other': 'Other',
  };

  final ThemeManager _themeMgr = ThemeManager();
  final TextEditingController _searchCtrl = TextEditingController();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final ValueNotifier<Duration> _audioPos = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> _audioDur = ValueNotifier(Duration.zero);
  final List<StreamSubscription<dynamic>> _audioSubs = [];

  bool _loading = true;
  bool _hasAllFiles = true;
  bool _truncated = false;
  List<DeepMediaItem> _allItems = [];
  Map<String, int> _groupCounts = {};

  String _mediaFilter = 'all'; // all | image | video | audio
  String _groupFilter = 'all';
  _DeepSort _sort = _DeepSort.newest;
  bool _gridMode = true;

  DeepMediaItem? _playingAudio;
  bool _isAudioPlaying = false;

  // Memoized list
  int _version = 0;
  int _lastVer = -1;
  String _lastMedia = '';
  String _lastGroup = '';
  _DeepSort? _lastSort;
  String _lastSearch = '';
  List<DeepMediaItem> _cachedVisible = [];

  @override
  void initState() {
    super.initState();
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
    _scan();
  }

  @override
  void dispose() {
    for (final s in _audioSubs) {
      s.cancel();
    }
    _audioSubs.clear();
    _audioPos.dispose();
    _audioDur.dispose();
    _audioPlayer.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    setState(() => _loading = true);
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('scanDeepMedia');
      if (res != null && mounted) {
        final rawItems = (res['items'] as List<dynamic>?) ?? [];
        final parsed = rawItems
            .map((e) => DeepMediaItem.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
        final rawGroups = (res['groupCounts'] as Map?) ?? {};
        final gCounts = <String, int>{
          for (final entry in rawGroups.entries)
            entry.key.toString(): (entry.value as num?)?.toInt() ?? 0,
        };
        setState(() {
          _hasAllFiles = res['hasAllFiles'] != false;
          _truncated = res['truncated'] == true;
          _allItems = parsed;
          _groupCounts = gCounts;
          _version++;
          _loading = false;
        });
        return;
      }
    } on MissingPluginException {
      // Headless widget tests
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  List<DeepMediaItem> _visibleItems() {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (_lastVer == _version &&
        _lastMedia == _mediaFilter &&
        _lastGroup == _groupFilter &&
        _lastSort == _sort &&
        _lastSearch == q) {
      return _cachedVisible;
    }

    final list = _allItems.where((item) {
      if (_mediaFilter != 'all' && item.mediaType != _mediaFilter) return false;
      if (_groupFilter != 'all' && item.group != _groupFilter) return false;
      if (q.isNotEmpty &&
          !item.name.toLowerCase().contains(q) &&
          !item.folder.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      switch (_sort) {
        case _DeepSort.newest:
          return b.modifiedMs.compareTo(a.modifiedMs);
        case _DeepSort.oldest:
          return a.modifiedMs.compareTo(b.modifiedMs);
        case _DeepSort.largest:
          return b.size.compareTo(a.size);
        case _DeepSort.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      }
    });

    _cachedVisible = list;
    _lastVer = _version;
    _lastMedia = _mediaFilter;
    _lastGroup = _groupFilter;
    _lastSort = _sort;
    _lastSearch = q;
    return list;
  }

  VaultMediaDescriptor _toDesc(DeepMediaItem item) => VaultMediaDescriptor(
        id: item.path,
        name: item.name,
        vaultPath: item.path,
        ext: item.ext,
        size: item.size,
        folderLabel: item.folder,
        sourceExists: true,
      );

  Future<void> _share(String path, String mime, String name) async {
    try {
      await _deviceChannel.invokeMethod('shareFile', {
        'path': path,
        'mime': mime,
        'subject': name,
      });
    } catch (_) {}
  }

  Future<void> _openExternal(String path, String mime) async {
    try {
      await _deviceChannel.invokeMethod('openWithSystemApp', {
        'path': path,
        'mime': mime,
      });
    } catch (_) {}
  }

  Future<bool> _confirmDelete(DeepMediaItem item) async {
    final ok = await AppUi.confirmDialog(
      context,
      title: 'Delete File from Phone?',
      message:
          'Permanently delete "${item.name}" (${VaultMediaDescriptor.formatBytes(item.size)}) from your device storage?',
      confirmText: 'Delete',
      isDestructive: true,
    );
    if (!ok || !mounted) return false;
    try {
      final f = File(item.path);
      if (await f.exists()) await f.delete();
      setState(() {
        _allItems.removeWhere((e) => e.path == item.path);
        _version++;
      });
      if (mounted) AppUi.showSnack(context, 'Deleted ${item.name}');
      return true;
    } catch (e) {
      if (mounted) AppUi.showSnack(context, 'Delete failed: $e', isError: true);
      return false;
    }
  }

  Future<void> _openItem(DeepMediaItem item, List<DeepMediaItem> visible) async {
    if (item.isVideo) {
      final vids = visible.where((e) => e.isVideo).toList();
      final idx = vids.indexWhere((e) => e.path == item.path);
      final byPath = {for (final e in vids) e.path: e};
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VaultVideoPlayerScreen(
            videos: vids.map(_toDesc).toList(),
            initialIndex: idx < 0 ? 0 : idx,
            accentColor: AppColors.gwenCyan,
            onShare: (d) => _share(d.vaultPath, 'video/*', d.name),
            onExternal: (d) => _openExternal(d.vaultPath, 'video/*'),
            onDelete: (d) => _confirmDelete(byPath[d.vaultPath]!),
          ),
        ),
      );
      return;
    }
    if (item.isImage) {
      final imgs = visible.where((e) => e.isImage).toList();
      final idx = imgs.indexWhere((e) => e.path == item.path);
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ImageViewerScreen(
            imagePath: item.path,
            galleryPaths: imgs.map((e) => e.path).toList(),
            initialIndex: idx < 0 ? 0 : idx,
          ),
        ),
      );
      return;
    }
    if (item.isAudio) {
      await _playAudio(item);
    }
  }

  Future<void> _playAudio(DeepMediaItem item) async {
    try {
      if (_playingAudio?.path == item.path && _isAudioPlaying) {
        await _audioPlayer.pause();
        return;
      }
      if (_playingAudio?.path == item.path && !_isAudioPlaying) {
        await _audioPlayer.resume();
        return;
      }
      await _audioPlayer.stop();
      _audioPos.value = Duration.zero;
      await _audioPlayer.play(DeviceFileSource(item.path));
      if (mounted) {
        setState(() {
          _playingAudio = item;
          _isAudioPlaying = true;
        });
      }
    } catch (_) {
      await _openExternal(item.path, 'audio/*');
    }
  }

  Future<void> _showAccessReport() async {
    Map<String, dynamic>? report;
    try {
      report = await _channel.invokeMapMethod<String, dynamic>('getAccessReport');
    } catch (_) {}
    if (!mounted) return;
    final accessible = (report?['accessible'] as List<dynamic>?) ?? [];
    final restricted = (report?['restricted'] as List<dynamic>?) ?? [];

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Android 15 Access Report', style: TextStyle(fontSize: 16)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Accessible Hidden & Extra Folders:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.gwenEmerald),
              ),
              const SizedBox(height: 6),
              ...accessible.map((e) {
                final m = Map<String, dynamic>.from(e as Map);
                final ok = m['readable'] == true;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    '${ok ? "✓" : "–"} ${m['path']}',
                    style: TextStyle(fontSize: 10.5, fontFamily: 'monospace', color: ok ? Colors.white70 : Colors.white38),
                  ),
                );
              }),
              const Divider(height: 18),
              const Text(
                'Blocked by Android 15 Kernel (No Root):',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.amber),
              ),
              const SizedBox(height: 6),
              ...restricted.map((e) {
                final m = Map<String, dynamic>.from(e as Map);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                    '🔒 ${m['path']}\n   ${m['reason']}',
                    style: const TextStyle(fontSize: 10.5, color: Colors.white60),
                  ),
                );
              }),
            ],
          ),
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
    final visible = _visibleItems();
    final imgCount = _allItems.where((e) => e.isImage).length;
    final vidCount = _allItems.where((e) => e.isVideo).length;
    final audCount = _allItems.where((e) => e.isAudio).length;
    final visibleGroups = [
      'all',
      for (final g in ['recyclers', 'hidden', 'instagram', 'xender', 'albums', 'media', 'other'])
        if ((_groupCounts[g] ?? 0) > 0) g,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.manage_search_rounded, color: AppColors.gwenCyan),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Hidden & Extra Media',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Android Access Report',
            icon: const Icon(Icons.admin_panel_settings_outlined),
            onPressed: _showAccessReport,
          ),
          IconButton(
            tooltip: 'Rescan',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _scan,
          ),
        ],
      ),
      body: Column(
        children: [
          if (!_hasAllFiles)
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
                  const Expanded(
                    child: Text(
                      'Grant All Files Access to scan hidden & recycler folders',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () => _deviceChannel
                        .invokeMethod('openSystemPanel', {'panel': 'all_files'}),
                    child: const Text('Grant'),
                  ),
                ],
              ),
            ),

          // Compact info summary
          Container(
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _themeMgr.current.surface,
              borderRadius: BorderRadius.circular(_themeMgr.cardRadius),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Row(
              children: [
                const Icon(Icons.perm_media_outlined, color: AppColors.gwenCyan, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _loading
                        ? 'Scanning accessible phone folders...'
                        : '${_allItems.length} files found • $imgCount img • $vidCount vid • $audCount audio${_truncated ? " (capped)" : ""}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Open Folder Explorer',
                  icon: const Icon(Icons.folder_open, size: 19, color: Colors.white70),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const FolderExplorerScreen()),
                  ),
                ),
              ],
            ),
          ),

          // Search + Sort + Grid/List
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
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
                        hintText: 'Search images, videos, audio, folders...',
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
                PopupMenuButton<_DeepSort>(
                  tooltip: 'Sort',
                  initialValue: _sort,
                  onSelected: (s) => setState(() => _sort = s),
                  icon: const Icon(Icons.sort_rounded, size: 22),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: _DeepSort.newest, child: Text('Newest')),
                    PopupMenuItem(value: _DeepSort.oldest, child: Text('Oldest')),
                    PopupMenuItem(value: _DeepSort.largest, child: Text('Largest')),
                    PopupMenuItem(value: _DeepSort.name, child: Text('Name A–Z')),
                  ],
                ),
                IconButton(
                  tooltip: 'Toggle View',
                  icon: Icon(_gridMode ? Icons.view_list : Icons.grid_view, size: 21),
                  onPressed: () => setState(() => _gridMode = !_gridMode),
                ),
              ],
            ),
          ),

          // Media Type Tabs (All / Images / Videos / Audio — hide empty)
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _typeChip('all', 'All (${_allItems.length})'),
                if (imgCount > 0) _typeChip('image', 'Images ($imgCount)'),
                if (vidCount > 0) _typeChip('video', 'Videos ($vidCount)'),
                if (audCount > 0) _typeChip('audio', 'Audio ($audCount)'),
              ],
            ),
          ),

          // Group Chips (Recyclers / Hidden / Instagram / Xender / Albums / Movies & Music / Other)
          if (visibleGroups.length > 1)
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: visibleGroups.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, idx) {
                  final g = visibleGroups[idx];
                  final count = g == 'all' ? _allItems.length : (_groupCounts[g] ?? 0);
                  final selected = _groupFilter == g;
                  return ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      g == 'all' ? 'All Sources' : '${_groupLabels[g] ?? g} ($count)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: AppColors.gwenCyan.withValues(alpha: 0.25),
                    onSelected: (_) => setState(() => _groupFilter = g),
                  );
                },
              ),
            ),

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : visible.isEmpty
                    ? const Center(
                        child: Text(
                          'No accessible media found for this filter.',
                          style: TextStyle(color: Colors.white54),
                        ),
                      )
                    : _gridMode
                        ? GridView.builder(
                            cacheExtent: 250,
                            addAutomaticKeepAlives: false,
                            padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
                            itemCount: visible.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 6,
                              mainAxisSpacing: 6,
                              childAspectRatio: 0.94,
                            ),
                            itemBuilder: (_, idx) => _buildGridTile(visible[idx], visible),
                          )
                        : ListView.separated(
                            cacheExtent: 250,
                            addAutomaticKeepAlives: false,
                            padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
                            itemCount: visible.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 6),
                            itemBuilder: (_, idx) => _buildListTile(visible[idx], visible),
                          ),
          ),

          if (_playingAudio != null) _buildAudioMiniPlayer(),
        ],
      ),
    );
  }

  Widget _typeChip(String key, String label) {
    final selected = _mediaFilter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        visualDensity: VisualDensity.compact,
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            color: selected ? Colors.black : null,
          ),
        ),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppColors.gwenCyan,
        onSelected: (_) => setState(() => _mediaFilter = key),
      ),
    );
  }

  Widget _buildGridTile(DeepMediaItem item, List<DeepMediaItem> visible) {
    return RepaintBoundary(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openItem(item, visible),
        onLongPress: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => FileDetailsScreen(filePath: item.path)),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: _themeMgr.current.surface,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildThumb(item, 120),
              if (item.isVideo)
                const Center(
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: Colors.black54,
                    child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22),
                  ),
                ),
              if (item.isHidden || item.group == 'recyclers')
                Positioned(
                  top: 4,
                  left: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      item.group == 'recyclers' ? 'REC' : 'HID',
                      style: TextStyle(
                        fontSize: 8.5,
                        color: item.group == 'recyclers' ? Colors.amber : AppColors.gwenCyan,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              if (item.isAudio)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    color: Colors.black54,
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    child: Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 9.5, color: Colors.white),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListTile(DeepMediaItem item, List<DeepMediaItem> visible) {
    return Container(
      decoration: BoxDecoration(
        color: _themeMgr.current.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: _buildThumb(item, 46),
        ),
        title: Text(
          item.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${item.folder} • ${VaultMediaDescriptor.formatBytes(item.size)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: Colors.white54),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.info_outline, size: 19, color: Colors.white54),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => FileDetailsScreen(filePath: item.path)),
          ),
        ),
        onTap: () => _openItem(item, visible),
      ),
    );
  }

  Widget _buildThumb(DeepMediaItem item, double size) {
    if (item.isVideo) {
      return VaultVideoThumbnail(
        vaultPath: item.path,
        size: size,
        fallback: _iconBox(Icons.videocam, Colors.deepOrangeAccent, size),
      );
    }
    if (item.isImage) {
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final targetPx = (size * dpr).round().clamp(160, 400);
      return Image.file(
        File(item.path),
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        cacheWidth: item.ext == 'gif' ? null : targetPx,
        errorBuilder: (_, _, _) => _iconBox(Icons.broken_image_outlined, Colors.white54, size),
      );
    }
    return _iconBox(Icons.audiotrack, Colors.purpleAccent, size);
  }

  Widget _iconBox(IconData icon, Color color, double size) => Container(
        width: size,
        height: size,
        color: color.withValues(alpha: 0.14),
        alignment: Alignment.center,
        child: Icon(icon, color: color, size: size > 80 ? 30 : 22),
      );

  String _fmtDur(Duration d) =>
      '${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';

  Widget _buildAudioMiniPlayer() {
    final item = _playingAudio!;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: _themeMgr.current.surface,
        border: const Border(top: BorderSide(color: AppColors.gwenCyan)),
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
                      const Icon(Icons.audiotrack, color: AppColors.gwenCyan, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${_fmtDur(pos)} / ${_fmtDur(dur)}',
                              style: const TextStyle(fontSize: 10.5, color: Colors.white60),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(_isAudioPlaying ? Icons.pause : Icons.play_arrow),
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
                      activeColor: AppColors.gwenCyan,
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
}
