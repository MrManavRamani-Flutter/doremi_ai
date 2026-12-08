import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_ui.dart';
import 'file_details_screen.dart';
import 'file_doc_reader_screen.dart';
import 'image_viewer_screen.dart';
import 'media_camera_screen.dart';

enum ExplorerSortMode {
  dateDesc,
  dateAsc,
  nameAsc,
  nameDesc,
  sizeDesc,
  formatAsc,
}

class _FolderEntryItem {
  final String path;
  final String name;
  final String ext; // lowercased without leading dot, '' for folder
  final bool isDir;
  final int size;
  final DateTime modified;
  final bool isHidden;

  const _FolderEntryItem({
    required this.path,
    required this.name,
    required this.ext,
    required this.isDir,
    required this.size,
    required this.modified,
    required this.isHidden,
  });
}

class FolderExplorerScreen extends StatefulWidget {
  final String folderPath;
  final String? highlightPath;

  const FolderExplorerScreen({
    super.key,
    this.folderPath = '/storage/emulated/0',
    this.highlightPath,
  });

  @override
  State<FolderExplorerScreen> createState() => _FolderExplorerScreenState();
}

class _FolderExplorerScreenState extends State<FolderExplorerScreen> {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  late String _currentPath;
  final TextEditingController _searchCtrl = TextEditingController();

  bool _loading = true;
  bool _permissionError = false;
  bool _showHidden = true;
  bool _foldersFirst = true;
  ExplorerSortMode _sortMode = ExplorerSortMode.dateDesc;
  String _categoryFilter = 'All';
  String _extFilter = 'All';

  List<_FolderEntryItem> _rawItems = [];
  List<MapEntry<String, String>> _quickRoots = [];

  static const _imageExts = {
    'jpg', 'jpeg', 'png', 'webp', 'gif', 'heic', 'heif', 'bmp', 'wbmp'
  };
  static const _videoExts = {
    'mp4', 'mkv', 'mov', 'avi', 'webm', '3gp', 'm4v', 'wmv', 'flv', 'ts'
  };
  static const _audioExts = {
    'mp3', 'wav', 'm4a', 'aac', 'ogg', 'flac', 'opus', 'wma', 'amr', 'mid'
  };
  static const _docExts = {
    'pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'txt', 'csv',
    'json', 'log', 'md', 'xml', 'srt', 'html'
  };
  static const _archiveApkExts = {'zip', 'rar', '7z', 'tar', 'gz', 'apk'};

  static const _categories = [
    'All',
    'Folders',
    'Images',
    'Videos',
    'Audio',
    'Docs',
    'ZIP/APK',
  ];

  @override
  void initState() {
    super.initState();
    _currentPath = widget.folderPath;
    _discoverQuickRoots();
    _loadDirectory(_currentPath);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _discoverQuickRoots() {
    final candidates = <MapEntry<String, String>>[
      const MapEntry('Root', '/storage/emulated/0'),
      const MapEntry('Download', '/storage/emulated/0/Download'),
      const MapEntry('DCIM', '/storage/emulated/0/DCIM'),
      const MapEntry('Camera', '/storage/emulated/0/DCIM/Camera'),
      const MapEntry('Screenshots', '/storage/emulated/0/Pictures/Screenshots'),
      const MapEntry('Pictures', '/storage/emulated/0/Pictures'),
      const MapEntry('Documents', '/storage/emulated/0/Documents'),
      const MapEntry('Movies', '/storage/emulated/0/Movies'),
      const MapEntry('Music', '/storage/emulated/0/Music'),
      const MapEntry(
          'WhatsApp', '/storage/emulated/0/Android/media/com.whatsapp/WhatsApp'),
      const MapEntry('WhatsApp Old', '/storage/emulated/0/WhatsApp'),
      const MapEntry('Telegram', '/storage/emulated/0/Telegram'),
    ];
    final valid = <MapEntry<String, String>>[];
    for (final c in candidates) {
      try {
        if (Directory(c.value).existsSync()) {
          valid.add(c);
        }
      } catch (_) {}
    }
    if (valid.isEmpty) {
      valid.add(MapEntry('Folder', widget.folderPath));
    }
    _quickRoots = valid;
  }

  Future<void> _loadDirectory(String path) async {
    setState(() {
      _currentPath = path;
      _loading = true;
      _permissionError = false;
      _extFilter = 'All';
    });

    final dir = Directory(path);
    final items = <_FolderEntryItem>[];
    bool denied = false;

    try {
      final entities = await dir.list(followLinks: false).toList();
      for (final e in entities) {
        final isDir = e is Directory;
        final segs = e.uri.pathSegments.where((s) => s.isNotEmpty).toList();
        final name = segs.isEmpty ? e.path : segs.last;
        String ext = '';
        if (!isDir && name.contains('.')) {
          final dot = name.lastIndexOf('.');
          if (dot > 0 && dot < name.length - 1) {
            ext = name.substring(dot + 1).toLowerCase();
          }
        }
        DateTime mod = DateTime.fromMillisecondsSinceEpoch(0);
        int size = 0;
        try {
          final st = await e.stat();
          mod = st.modified;
          size = isDir ? 0 : st.size;
        } catch (_) {}
        items.add(
          _FolderEntryItem(
            path: e.path,
            name: name,
            ext: ext,
            isDir: isDir,
            size: size,
            modified: mod,
            isHidden: name.startsWith('.'),
          ),
        );
      }
    } catch (_) {
      denied = true;
    }

    if (mounted) {
      setState(() {
        _rawItems = items;
        _permissionError = denied;
        _loading = false;
      });
    }
  }

  bool _matchesCategory(_FolderEntryItem item) {
    switch (_categoryFilter) {
      case 'Folders':
        return item.isDir;
      case 'Images':
        return !item.isDir && _imageExts.contains(item.ext);
      case 'Videos':
        return !item.isDir && _videoExts.contains(item.ext);
      case 'Audio':
        return !item.isDir && _audioExts.contains(item.ext);
      case 'Docs':
        return !item.isDir && _docExts.contains(item.ext);
      case 'ZIP/APK':
        return !item.isDir && _archiveApkExts.contains(item.ext);
      default:
        return true;
    }
  }

  List<_FolderEntryItem> get _filteredAndSorted {
    final query = _searchCtrl.text.trim().toLowerCase();
    final list = _rawItems.where((item) {
      if (!_showHidden && item.isHidden) return false;
      if (!_matchesCategory(item)) return false;
      if (_extFilter != 'All' && (item.isDir || item.ext != _extFilter)) {
        return false;
      }
      if (query.isNotEmpty && !item.name.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      if (_foldersFirst && a.isDir != b.isDir) {
        return a.isDir ? -1 : 1;
      }
      switch (_sortMode) {
        case ExplorerSortMode.dateDesc:
          final cmp = b.modified.compareTo(a.modified);
          return cmp != 0
              ? cmp
              : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case ExplorerSortMode.dateAsc:
          final cmp = a.modified.compareTo(b.modified);
          return cmp != 0
              ? cmp
              : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case ExplorerSortMode.nameAsc:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case ExplorerSortMode.nameDesc:
          return b.name.toLowerCase().compareTo(a.name.toLowerCase());
        case ExplorerSortMode.sizeDesc:
          final cmp = b.size.compareTo(a.size);
          return cmp != 0
              ? cmp
              : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case ExplorerSortMode.formatAsc:
          final cmp = a.ext.compareTo(b.ext);
          return cmp != 0
              ? cmp
              : b.modified.compareTo(a.modified);
      }
    });
    return list;
  }

  List<String> get _availableExts {
    final set = <String>{};
    for (final i in _rawItems) {
      if (!i.isDir && i.ext.isNotEmpty && _matchesCategory(i)) {
        set.add(i.ext);
      }
    }
    final sorted = set.toList()..sort();
    return sorted;
  }

  void _goUp() {
    if (_currentPath == '/' || _currentPath == '/storage/emulated/0') return;
    final parent = Directory(_currentPath).parent.path;
    _loadDirectory(parent);
  }

  String _fmtDate(DateTime dt) {
    if (dt.millisecondsSinceEpoch <= 0) return '-';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  String _fmtSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  void _openEntry(_FolderEntryItem item, List<_FolderEntryItem> currentList) {
    if (item.isDir) {
      _loadDirectory(item.path);
      return;
    }

    if (_imageExts.contains(item.ext)) {
      final gallery = currentList
          .where((e) => !e.isDir && _imageExts.contains(e.ext))
          .map((e) => e.path)
          .toList();
      final idx = gallery.indexOf(item.path);
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ImageViewerScreen(
            imagePath: item.path,
            galleryPaths: gallery,
            initialIndex: idx < 0 ? 0 : idx,
          ),
        ),
      );
      return;
    }

    if (_videoExts.contains(item.ext)) {
      final videos = currentList
          .where((e) => !e.isDir && _videoExts.contains(e.ext))
          .map((e) => {'name': e.name, 'path': e.path})
          .toList();
      final idx = videos.indexWhere((v) => v['path'] == item.path);
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VideoPlayerScreen(
            videos: videos,
            initialIndex: idx < 0 ? 0 : idx,
          ),
        ),
      );
      return;
    }

    if (_docExts.contains(item.ext) || item.ext == 'zip') {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => FileDocReaderScreen(initialFilePath: item.path),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FileDetailsScreen(filePath: item.path),
      ),
    );
  }

  IconData _iconFor(_FolderEntryItem item) {
    if (item.isDir) return Icons.folder;
    if (_imageExts.contains(item.ext)) return Icons.image;
    if (_videoExts.contains(item.ext)) return Icons.movie;
    if (_audioExts.contains(item.ext)) return Icons.audiotrack;
    if (item.ext == 'pdf') return Icons.picture_as_pdf;
    if (item.ext == 'zip' || item.ext == 'rar' || item.ext == '7z') {
      return Icons.folder_zip;
    }
    if (item.ext == 'apk') return Icons.android;
    return Icons.description;
  }

  Color _colorFor(_FolderEntryItem item) {
    if (item.isDir) return Colors.amber;
    if (_imageExts.contains(item.ext)) return AppColors.gwenPink;
    if (_videoExts.contains(item.ext)) return Colors.deepOrangeAccent;
    if (_audioExts.contains(item.ext)) return Colors.purpleAccent;
    if (item.ext == 'pdf') return Colors.redAccent;
    if (item.ext == 'apk') return AppColors.gwenEmerald;
    return AppColors.gwenCyan;
  }

  String _sortLabel(ExplorerSortMode mode) {
    switch (mode) {
      case ExplorerSortMode.dateDesc:
        return 'Date ↓ Newest';
      case ExplorerSortMode.dateAsc:
        return 'Date ↑ Oldest';
      case ExplorerSortMode.nameAsc:
        return 'Name A → Z';
      case ExplorerSortMode.nameDesc:
        return 'Name Z → A';
      case ExplorerSortMode.sizeDesc:
        return 'Size ↓ Largest';
      case ExplorerSortMode.formatAsc:
        return 'Format (Ext)';
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filteredAndSorted;
    final exts = _availableExts;
    final canGoUp =
        _currentPath != '/' && _currentPath != '/storage/emulated/0';

    return PopScope(
      canPop: _currentPath == widget.folderPath,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goUp();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Direct File & Folder Explorer',
                  style: TextStyle(fontSize: 16)),
              Text(
                _currentPath,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: AppColors.gwenCyan),
              ),
            ],
          ),
          actions: [
            if (canGoUp)
              IconButton(
                tooltip: 'Parent Folder (..)',
                icon: const Icon(Icons.drive_folder_upload),
                onPressed: _goUp,
              ),
            IconButton(
              tooltip: _showHidden ? 'Hide .* Hidden Items' : 'Show .* Hidden Items',
              icon: Icon(
                _showHidden ? Icons.visibility : Icons.visibility_off,
                color: _showHidden ? AppColors.gwenPink : Colors.white54,
              ),
              onPressed: () => setState(() => _showHidden = !_showHidden),
            ),
            IconButton(
              tooltip: 'Reload Folder',
              icon: const Icon(Icons.refresh),
              onPressed: () => _loadDirectory(_currentPath),
            ),
          ],
        ),
        body: Column(
          children: [
            // 1. Quick Storage Root Jump Chips
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: _quickRoots.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, idx) {
                  final r = _quickRoots[idx];
                  final active = _currentPath == r.value;
                  return ActionChip(
                    avatar: Icon(
                      Icons.folder_open,
                      size: 15,
                      color: active ? AppColors.gwenPink : AppColors.gwenCyan,
                    ),
                    backgroundColor: active
                        ? AppColors.gwenPink.withValues(alpha: 0.2)
                        : null,
                    label: Text(r.key, style: const TextStyle(fontSize: 12)),
                    onPressed: () => _loadDirectory(r.value),
                  );
                },
              ),
            ),

            // 2. Search + Sort Controls Row
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 40,
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search in folder...',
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
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<ExplorerSortMode>(
                    tooltip: 'Sort Order',
                    initialValue: _sortMode,
                    onSelected: (m) => setState(() => _sortMode = m),
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: AppColors.gwenCyan.withValues(alpha: 0.4)),
                        color: AppColors.gwenCyan.withValues(alpha: 0.12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.sort,
                              size: 16, color: AppColors.gwenCyan),
                          const SizedBox(width: 5),
                          Text(_sortLabel(_sortMode),
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    itemBuilder: (_) => ExplorerSortMode.values
                        .map(
                          (m) => PopupMenuItem(
                            value: m,
                            child: Row(
                              children: [
                                if (m == _sortMode)
                                  const Icon(Icons.check,
                                      size: 16, color: AppColors.gwenEmerald)
                                else
                                  const SizedBox(width: 16),
                                const SizedBox(width: 8),
                                Text(_sortLabel(m)),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),

            // 3. Date Ascending / Descending Quick Toggles + Folders First + Format Filter
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  FilterChip(
                    label: const Text('Newest ↓', style: TextStyle(fontSize: 11)),
                    selected: _sortMode == ExplorerSortMode.dateDesc,
                    onSelected: (_) =>
                        setState(() => _sortMode = ExplorerSortMode.dateDesc),
                  ),
                  const SizedBox(width: 6),
                  FilterChip(
                    label: const Text('Oldest ↑', style: TextStyle(fontSize: 11)),
                    selected: _sortMode == ExplorerSortMode.dateAsc,
                    onSelected: (_) =>
                        setState(() => _sortMode = ExplorerSortMode.dateAsc),
                  ),
                  const SizedBox(width: 6),
                  FilterChip(
                    label: const Text('Folders Top',
                        style: TextStyle(fontSize: 11)),
                    selected: _foldersFirst,
                    onSelected: (v) => setState(() => _foldersFirst = v),
                  ),
                  const VerticalDivider(width: 16, indent: 8, endIndent: 8),
                  ..._categories.map(
                    (cat) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(cat, style: const TextStyle(fontSize: 11)),
                        selected: _categoryFilter == cat,
                        onSelected: (_) => setState(() {
                          _categoryFilter = cat;
                          _extFilter = 'All';
                        }),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 4. Exact Extension Format Chips (when folder has multiple extensions)
            if (exts.isNotEmpty)
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: const Text('All Formats',
                            style: TextStyle(fontSize: 10)),
                        selected: _extFilter == 'All',
                        onSelected: (_) => setState(() => _extFilter = 'All'),
                      ),
                    ),
                    ...exts.map(
                      (ext) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('.$ext',
                              style: const TextStyle(fontSize: 10)),
                          selected: _extFilter == ext,
                          onSelected: (_) => setState(() => _extFilter = ext),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Count & Status Strip
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              child: Row(
                children: [
                  Text(
                    'Showing ${visible.length} of ${_rawItems.length} items',
                    style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.gwenEmerald,
                        fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  if (canGoUp)
                    InkWell(
                      onTap: _goUp,
                      child: const Row(
                        children: [
                          Icon(Icons.arrow_upward,
                              size: 14, color: AppColors.gwenCyan),
                          SizedBox(width: 3),
                          Text('Up One Folder',
                              style: TextStyle(
                                  fontSize: 11, color: AppColors.gwenCyan)),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            // 5. File & Folder List
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _permissionError
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.lock_outline,
                                    size: 48, color: Colors.amber),
                                const SizedBox(height: 12),
                                const Text(
                                  'All Files Access permission is needed to browse every folder on Android.',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 12),
                                FilledButton.icon(
                                  icon: const Icon(Icons.security),
                                  label: const Text('Grant All Files Access'),
                                  onPressed: () async {
                                    await _deviceChannel.invokeMethod(
                                        'openSystemPanel',
                                        {'panel': 'all_files'});
                                    if (context.mounted) {
                                      AppUi.showSnack(context,
                                          'Enable All Files Access, then tap Refresh.');
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        )
                      : visible.isEmpty
                          ? const Center(
                              child: Text(
                                'No files or folders match current filter.',
                                style: TextStyle(color: Colors.white60),
                              ),
                            )
                          : ListView.builder(
                              itemCount: visible.length,
                              itemBuilder: (context, idx) {
                                final item = visible[idx];
                                final isHighlighted =
                                    item.path == widget.highlightPath;
                                final isImg =
                                    !item.isDir && _imageExts.contains(item.ext);
                                return ListTile(
                                  tileColor: isHighlighted
                                      ? AppColors.gwenPink.withValues(alpha: 0.18)
                                      : null,
                                  leading: isImg
                                      ? ClipRRect(
                                          borderRadius: BorderRadius.circular(8),
                                          child: Image.file(
                                            File(item.path),
                                            width: 44,
                                            height: 44,
                                            fit: BoxFit.cover,
                                            cacheWidth: 130,
                                            errorBuilder: (_, _, _) => Icon(
                                                _iconFor(item),
                                                color: _colorFor(item)),
                                          ),
                                        )
                                      : CircleAvatar(
                                          backgroundColor: _colorFor(item)
                                              .withValues(alpha: 0.16),
                                          child: Icon(_iconFor(item),
                                              color: _colorFor(item)),
                                        ),
                                  title: Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13.5),
                                  ),
                                  subtitle: Text(
                                    '${item.isDir ? 'FOLDER' : item.ext.toUpperCase()} • ${item.isDir ? 'Tap to open' : _fmtSize(item.size)} • ${_fmtDate(item.modified)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.white60),
                                  ),
                                  trailing: item.isDir
                                      ? const Icon(Icons.chevron_right)
                                      : IconButton(
                                          tooltip: 'File Details & Origin',
                                          icon: const Icon(Icons.info_outline,
                                              size: 20,
                                              color: AppColors.gwenCyan),
                                          onPressed: () {
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    FileDetailsScreen(
                                                        filePath: item.path),
                                              ),
                                            );
                                          },
                                        ),
                                  onTap: () => _openEntry(item, visible),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
