import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'file_details_screen.dart';
import 'image_viewer_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_manager.dart';
import '../../widgets/common_ui.dart';
import '../../widgets/media_view_modes.dart';

class MediaCameraScreen extends StatefulWidget {
  final int initialTab; // 0 = Photos, 1 = Audio, 2 = Videos
  const MediaCameraScreen({super.key, this.initialTab = 0});

  @override
  State<MediaCameraScreen> createState() => _MediaCameraScreenState();
}

class _MediaCameraScreenState extends State<MediaCameraScreen>
    with SingleTickerProviderStateMixin {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  late final TabController _tabController;
  final ImagePicker _picker = ImagePicker();

  // Photos
  List<Map<String, dynamic>> _photos = [];
  bool _showHiddenOnly = false;
  bool _scanningPhotos = false;
  String _photoSort = 'newest'; // newest, oldest, name
  String _photoFormat = 'All';

  // Audio
  final AudioPlayer _player = AudioPlayer();
  List<Map<String, String>> _tracks = [];
  int _currentTrackIndex = -1;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _scanningAudio = false;
  String _audioSort = 'newest';
  String _audioFormat = 'All';

  // Videos
  List<Map<String, String>> _videos = [];
  bool _scanningVideos = false;
  String _videoSort = 'newest';
  String _videoFormat = 'All';

  final ThemeManager _themeMgr = ThemeManager();
  late MediaViewMode _viewMode;
  final Map<String, int> _modCache = {};
  final Map<String, int> _sizeCache = {};

  int _getModifiedMs(String path, [dynamic rawMod]) {
    if (rawMod is int && rawMod > 0) return rawMod;
    if (rawMod is num && rawMod > 0) return rawMod.toInt();
    final cached = _modCache[path];
    if (cached != null) return cached;
    try {
      final st = File(path).statSync();
      final ms = st.modified.millisecondsSinceEpoch;
      _modCache[path] = ms;
      _sizeCache[path] = st.size;
      return ms;
    } catch (_) {
      return 0;
    }
  }

  int _getFileSize(String path, [dynamic rawSize]) {
    if (rawSize is int && rawSize > 0) return rawSize;
    if (rawSize is num && rawSize > 0) return rawSize.toInt();
    final cached = _sizeCache[path];
    if (cached != null) return cached;
    try {
      final s = File(path).statSync().size;
      _sizeCache[path] = s;
      return s;
    } catch (_) {
      return 0;
    }
  }

  static const _imgExts = {'JPG', 'JPEG', 'PNG', 'WEBP', 'HEIC', 'HEIF', 'GIF', 'BMP'};
  static const _audExts = {'MP3', 'WAV', 'M4A', 'AAC', 'OGG', 'FLAC', 'OPUS', 'WMA', 'AMR', 'MID'};
  static const _vidExts = {'MP4', 'MKV', 'MOV', 'AVI', 'WEBM', '3GP', 'M4V', 'WMV', 'FLV', 'TS'};

  String _extUpper(String path) {
    final seg = path.split('/').last;
    final dot = seg.lastIndexOf('.');
    if (dot < 0 || dot == seg.length - 1) return '';
    return seg.substring(dot + 1).toUpperCase();
  }

  @override
  void initState() {
    super.initState();
    _viewMode = MediaViewMode.values[_themeMgr.mediaViewIndex.clamp(0, 6)];
    _tabController =
        TabController(length: 3, vsync: this, initialIndex: widget.initialTab);
    _loadSavedMedia().then((_) => _autoScanIfStale());

    _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _isPlaying = state == PlayerState.playing);
    });
    _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _duration = d);
    });
    _player.onPlayerComplete.listen((_) {
      if (_currentTrackIndex + 1 < _tracks.length) {
        _playTrack(_currentTrackIndex + 1);
      }
    });
  }

  Future<void> _loadSavedMedia() async {
    final prefs = await SharedPreferences.getInstance();
    final photosRaw = prefs.getString('saved_photos_v2');
    if (photosRaw != null) {
      _photos = (jsonDecode(photosRaw) as List<dynamic>)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .where((p) {
            final path = p['path'] as String? ?? '';
            return _imgExts.contains(_extUpper(path)) && File(path).existsSync();
          })
          .toList();
    }
    final tracksRaw = prefs.getString('saved_tracks_v2');
    if (tracksRaw != null) {
      _tracks = (jsonDecode(tracksRaw) as List<dynamic>)
          .map((e) => Map<String, String>.from(e as Map))
          .where((t) {
            final path = t['path'] ?? '';
            return _audExts.contains(_extUpper(path)) && File(path).existsSync();
          })
          .toList();
    }
    final videosRaw = prefs.getString('saved_videos_v2');
    if (videosRaw != null) {
      _videos = (jsonDecode(videosRaw) as List<dynamic>)
          .map((e) => Map<String, String>.from(e as Map))
          .where((v) {
            final path = v['path'] ?? '';
            return _vidExts.contains(_extUpper(path)) && File(path).existsSync();
          })
          .toList();
    }
    if (mounted) setState(() {});
  }

  Future<void> _saveMedia() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('saved_photos_v2', jsonEncode(_photos));
    await prefs.setString('saved_tracks_v2', jsonEncode(_tracks));
    await prefs.setString('saved_videos_v2', jsonEncode(_videos));
  }

  Future<void> _moveToMediaTrash(Map<String, dynamic> trashItem) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('deleted_media_v2');
    final list = raw == null
        ? <Map<String, dynamic>>[]
        : (jsonDecode(raw) as List<dynamic>)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
    list.insert(0, trashItem);
    if (list.length > 50) list.removeLast();
    await prefs.setString('deleted_media_v2', jsonEncode(list));
  }

  Future<void> _autoScanIfStale() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    final allFiles =
        await _deviceChannel.invokeMethod<bool>('hasAllFilesPermission') ?? false;
    final photosOk = allFiles || await Permission.photos.isGranted;
    final audioOk = allFiles || await Permission.audio.isGranted;
    final videosOk = allFiles || await Permission.videos.isGranted;

    final lastPhoto = prefs.getInt('last_autoscan_photos_ms') ?? 0;
    if (photosOk && (_photos.isEmpty || now - lastPhoto > 90000)) {
      await _scanPhonePhotos(silent: true);
      await prefs.setInt('last_autoscan_photos_ms', now);
    }
    final lastAudio = prefs.getInt('last_autoscan_audio_ms') ?? 0;
    if (audioOk && (_tracks.isEmpty || now - lastAudio > 90000)) {
      await _scanPhoneAudio(silent: true);
      await prefs.setInt('last_autoscan_audio_ms', now);
    }
    final lastVideo = prefs.getInt('last_autoscan_videos_ms') ?? 0;
    if (videosOk && (_videos.isEmpty || now - lastVideo > 90000)) {
      await _scanPhoneVideos(silent: true);
      await prefs.setInt('last_autoscan_videos_ms', now);
    }
  }

  Future<void> _scanPhonePhotos({bool silent = false}) async {
    if (!mounted) return;
    setState(() => _scanningPhotos = true);
    if (!silent) await [Permission.photos, Permission.storage].request();
    try {
      final res = await _deviceChannel.invokeListMethod<dynamic>(
        'scanPhonePhotos',
        {'includeHidden': true},
      );
      if (res != null && mounted) {
        final existingPaths = _photos.map((e) => e['path']).toSet();
        int added = 0;
        for (final item in res) {
          final m = Map<String, dynamic>.from(item as Map);
          if (!existingPaths.contains(m['path'])) {
            _photos.add({
              'path': m['path'],
              'hidden': m['hidden'] == true,
              'size': m['size'] ?? 0,
              'modified': m['modified'] ?? 0,
            });
            added++;
          }
        }
        await _saveMedia();
        setState(() {});
        if (mounted && (!silent || added > 0)) {
          AppUi.showSnack(context, 'Photos synced: $added new (Total: ${_photos.length})');
        }
      }
    } catch (e) {
      if (mounted && !silent) AppUi.showSnack(context, 'Scan error: $e', isError: true);
    }
    if (mounted) setState(() => _scanningPhotos = false);
  }

  Future<void> _scanPhoneAudio({bool silent = false}) async {
    if (!mounted) return;
    setState(() => _scanningAudio = true);
    if (!silent) await [Permission.audio, Permission.storage].request();
    try {
      final res = await _deviceChannel.invokeListMethod<dynamic>('scanPhoneAudio');
      if (res != null && mounted) {
        final existing = _tracks.map((e) => e['path']).toSet();
        int added = 0;
        for (final item in res) {
          final m = Map<String, dynamic>.from(item as Map);
          final path = m['path'] as String;
          if (!existing.contains(path)) {
            _tracks.add({
              'name': m['name'] as String,
              'path': path,
              'size': '${m['size'] ?? 0}',
              'modified': '${m['modified'] ?? 0}',
            });
            added++;
          }
        }
        await _saveMedia();
        setState(() {});
        if (mounted && (!silent || added > 0)) {
          AppUi.showSnack(context, 'Audio synced: $added new (Total: ${_tracks.length})');
        }
      }
    } catch (e) {
      if (mounted && !silent) AppUi.showSnack(context, 'Audio scan error: $e', isError: true);
    }
    if (mounted) setState(() => _scanningAudio = false);
  }

  Future<void> _scanPhoneVideos({bool silent = false}) async {
    if (!mounted) return;
    setState(() => _scanningVideos = true);
    if (!silent) await [Permission.videos, Permission.storage].request();
    try {
      final res = await _deviceChannel.invokeListMethod<dynamic>('scanPhoneVideos');
      if (res != null && mounted) {
        final existing = _videos.map((e) => e['path']).toSet();
        int added = 0;
        for (final item in res) {
          final m = Map<String, dynamic>.from(item as Map);
          final path = m['path'] as String;
          if (!existing.contains(path)) {
            _videos.add({
              'name': m['name'] as String,
              'path': path,
              'size': '${m['size'] ?? 0}',
              'modified': '${m['modified'] ?? 0}',
            });
            added++;
          }
        }
        await _saveMedia();
        setState(() {});
        if (mounted && (!silent || added > 0)) {
          AppUi.showSnack(context, 'Videos synced: $added new (Total: ${_videos.length})');
        }
      }
    } catch (e) {
      if (mounted && !silent) AppUi.showSnack(context, 'Video scan error: $e', isError: true);
    }
    if (mounted) setState(() => _scanningVideos = false);
  }

  Future<void> _capturePhoto() async {
    final file = await _picker.pickImage(source: ImageSource.camera);
    if (file != null && mounted) {
      setState(() => _photos.insert(0, {'path': file.path, 'hidden': false}));
      await _saveMedia();
    }
  }

  Future<void> _pickGalleryPhotos() async {
    final files = await _picker.pickMultiImage();
    if (files.isNotEmpty && mounted) {
      setState(() {
        _photos.insertAll(0, files.map((e) => {'path': e.path, 'hidden': false}));
      });
      await _saveMedia();
    }
  }

  Future<void> _pickMusicFiles() async {
    final files = await FilePicker.pickFiles(type: FileType.audio);
    if (files.isNotEmpty && mounted) {
      setState(() {
        for (final f in files) {
          if (f.path != null) _tracks.add({'name': f.name, 'path': f.path!});
        }
      });
      await _saveMedia();
      if (_currentTrackIndex == -1 && _tracks.isNotEmpty) {
        await _playTrack(0);
      }
    }
  }

  Future<void> _pickVideoFile() async {
    final files = await FilePicker.pickFiles(type: FileType.video);
    if (files.isNotEmpty && mounted && files.first.path != null) {
      final v = {'name': files.first.name, 'path': files.first.path!};
      setState(() => _videos.insert(0, v));
      await _saveMedia();
      if (mounted) _openVideoPlayer(0);
    }
  }

  Future<void> _playTrack(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    final path = _tracks[index]['path']!;
    await _player.stop();
    await _player.play(DeviceFileSource(path));
    setState(() => _currentTrackIndex = index);
  }

  void _openVideoPlayer(int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoPlayerScreen(videos: _videos, initialIndex: index),
      ),
    );
  }

  String _fmtDur(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _tabController.dispose();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Photos, Audio & Videos'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.photo_camera), text: 'Photos'),
            Tab(icon: Icon(Icons.music_note), text: 'Audio'),
            Tab(icon: Icon(Icons.video_library), text: 'Videos'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPhotosTab(),
          _buildMusicTab(),
          _buildVideosTab(),
        ],
      ),
    );
  }

  Widget _buildPhotosTab() {
    final availableExts = _photos
        .map((p) => _extUpper(p['path'] as String))
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final visiblePhotos = _photos.where((p) {
      final path = p['path'] as String? ?? '';
      if (!_imgExts.contains(_extUpper(path))) return false;
      if (_showHiddenOnly && p['hidden'] != true) return false;
      if (_photoFormat != 'All' && _extUpper(path) != _photoFormat) {
        return false;
      }
      return true;
    }).toList();

    visiblePhotos.sort((a, b) {
      if (_photoSort == 'newest') {
        return _getModifiedMs(b['path'] as String, b['modified'])
            .compareTo(_getModifiedMs(a['path'] as String, a['modified']));
      } else if (_photoSort == 'oldest') {
        return _getModifiedMs(a['path'] as String, a['modified'])
            .compareTo(_getModifiedMs(b['path'] as String, b['modified']));
      }
      return (a['path'] as String)
          .split('/')
          .last
          .toLowerCase()
          .compareTo((b['path'] as String).split('/').last.toLowerCase());
    });

    final galleryPaths =
        visiblePhotos.map((e) => e['path'] as String).toList();
    final hiddenCount = _photos.where((p) => p['hidden'] == true).length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _capturePhoto,
                  icon: const Icon(Icons.camera_alt, size: 18),
                  label: const Text('Camera'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _scanningPhotos ? null : _scanPhonePhotos,
                  icon: _scanningPhotos
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.radar, size: 18),
                  label: Text(_scanningPhotos ? 'Scanning...' : 'Scan All'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Pick Gallery Photos',
                onPressed: _pickGalleryPhotos,
                icon: const Icon(Icons.photo_library_outlined),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              ChoiceChip(
                label: Text('All (${_photos.length})'),
                selected: !_showHiddenOnly,
                onSelected: (_) => setState(() => _showHiddenOnly = false),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: Text('Hidden ($hiddenCount)'),
                selected: _showHiddenOnly,
                onSelected: (_) => setState(() => _showHiddenOnly = true),
              ),
              const VerticalDivider(width: 14, indent: 8, endIndent: 8),
              ChoiceChip(
                label: const Text('Date ↓ Newest', style: TextStyle(fontSize: 11)),
                selected: _photoSort == 'newest',
                onSelected: (_) => setState(() => _photoSort = 'newest'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Date ↑ Oldest', style: TextStyle(fontSize: 11)),
                selected: _photoSort == 'oldest',
                onSelected: (_) => setState(() => _photoSort = 'oldest'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Name', style: TextStyle(fontSize: 11)),
                selected: _photoSort == 'name',
                onSelected: (_) => setState(() => _photoSort = 'name'),
              ),
            ],
          ),
        ),
        if (availableExts.isNotEmpty)
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: const Text('All Formats', style: TextStyle(fontSize: 10)),
                    selected: _photoFormat == 'All',
                    onSelected: (_) => setState(() => _photoFormat = 'All'),
                  ),
                ),
                ...availableExts.map(
                  (ext) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(ext, style: const TextStyle(fontSize: 10)),
                      selected: _photoFormat == ext,
                      onSelected: (_) => setState(() => _photoFormat = ext),
                    ),
                  ),
                ),
              ],
            ),
          ),
        MediaViewModeBar(
          current: _viewMode,
          onChanged: (m) {
            setState(() => _viewMode = m);
            _themeMgr.setMediaViewIndex(m.index);
          },
        ),
        Expanded(
          child: visiblePhotos.isEmpty
              ? Center(
                  child: Text(
                    _scanningPhotos
                        ? 'Auto-scanning phone & hidden photos...'
                        : 'No photos match filter. Tap "Scan All" to refresh.',
                    style: const TextStyle(color: Colors.white60),
                  ),
                )
              : MultiModeItemsView<Map<String, dynamic>>(
                  items: visiblePhotos,
                  mode: _viewMode,
                  getName: (item) => (item['path'] as String).split('/').last,
                  getPath: (item) => item['path'] as String,
                  getFormat: (item) {
                    final ext = _extUpper(item['path'] as String);
                    return item['hidden'] == true ? '$ext • HIDDEN' : ext;
                  },
                  getSize: (item) =>
                      _getFileSize(item['path'] as String, item['size']),
                  getModifiedMs: (item) =>
                      _getModifiedMs(item['path'] as String, item['modified']),
                  onTap: (item, idx) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ImageViewerScreen(
                          imagePath: item['path'] as String,
                          galleryPaths: galleryPaths,
                          initialIndex: idx,
                        ),
                      ),
                    );
                  },
                  onShare: (item) {
                    final p = item['path'] as String;
                    _deviceChannel.invokeMethod('shareFile', {
                      'path': p,
                      'mime': 'image/*',
                      'subject': p.split('/').last,
                    });
                  },
                  onDetails: (item) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            FileDetailsScreen(filePath: item['path'] as String),
                      ),
                    );
                  },
                  onLongPress: (item, _) async {
                    final p = item['path'] as String;
                    final isHidden = item['hidden'] == true;
                    final ok = await AppUi.confirmDialog(
                      context,
                      title: 'Remove Photo?',
                      message: 'Move photo to Trash?',
                      confirmText: 'Delete',
                      isDestructive: true,
                    );
                    if (!ok || !mounted) return;
                    setState(() => _photos.removeWhere((x) => x['path'] == p));
                    await _saveMedia();
                    await _moveToMediaTrash({
                      'type': 'photo',
                      'path': p,
                      'name': p.split('/').last,
                      'hidden': isHidden,
                    });
                    if (mounted) {
                      AppUi.showSnack(context, 'Moved photo to Trash');
                    }
                  },
                  leadingBuilder: (item, _, isGrid) => Image.file(
                    File(item['path'] as String),
                    fit: BoxFit.cover,
                    cacheWidth: isGrid ? 280 : 120,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.broken_image, color: Colors.white54),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildMusicTab() {
    final currentTrack =
        (_currentTrackIndex >= 0 && _currentTrackIndex < _tracks.length)
            ? _tracks[_currentTrackIndex]
            : null;
    final audioExts = _tracks
        .map((t) => _extUpper(t['path'] ?? ''))
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final visibleTracks = _tracks.where((t) {
      if (_audioFormat != 'All' && _extUpper(t['path'] ?? '') != _audioFormat) {
        return false;
      }
      return true;
    }).toList();
    visibleTracks.sort((a, b) {
      if (_audioSort == 'newest') {
        return _getModifiedMs(b['path']!, int.tryParse(b['modified'] ?? ''))
            .compareTo(
                _getModifiedMs(a['path']!, int.tryParse(a['modified'] ?? '')));
      } else if (_audioSort == 'oldest') {
        return _getModifiedMs(a['path']!, int.tryParse(a['modified'] ?? ''))
            .compareTo(
                _getModifiedMs(b['path']!, int.tryParse(b['modified'] ?? '')));
      }
      return (a['name'] ?? '')
          .toLowerCase()
          .compareTo((b['name'] ?? '').toLowerCase());
    });

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _scanningAudio ? null : _scanPhoneAudio,
                  icon: _scanningAudio
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.radar),
                  label: Text(_scanningAudio ? 'Scanning...' : 'Scan All Audio'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _pickMusicFiles,
                icon: const Icon(Icons.library_music),
                label: const Text('Pick'),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              ChoiceChip(
                label: const Text('Date ↓ Newest', style: TextStyle(fontSize: 11)),
                selected: _audioSort == 'newest',
                onSelected: (_) => setState(() => _audioSort = 'newest'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Date ↑ Oldest', style: TextStyle(fontSize: 11)),
                selected: _audioSort == 'oldest',
                onSelected: (_) => setState(() => _audioSort = 'oldest'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Name', style: TextStyle(fontSize: 11)),
                selected: _audioSort == 'name',
                onSelected: (_) => setState(() => _audioSort = 'name'),
              ),
              if (audioExts.isNotEmpty) ...[
                const VerticalDivider(width: 14, indent: 8, endIndent: 8),
                ChoiceChip(
                  label: const Text('All', style: TextStyle(fontSize: 10)),
                  selected: _audioFormat == 'All',
                  onSelected: (_) => setState(() => _audioFormat = 'All'),
                ),
                ...audioExts.map(
                  (ext) => Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text(ext, style: const TextStyle(fontSize: 10)),
                      selected: _audioFormat == ext,
                      onSelected: (_) => setState(() => _audioFormat = ext),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (currentTrack != null)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Text(
                    currentTrack['name'] ?? '',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Slider(
                    value: _position.inSeconds
                        .toDouble()
                        .clamp(0, _duration.inSeconds.toDouble().clamp(1, 99999)),
                    max: _duration.inSeconds.toDouble().clamp(1, 99999),
                    onChanged: (v) => _player.seek(Duration(seconds: v.round())),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_fmtDur(_position), style: const TextStyle(fontSize: 12)),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.skip_previous),
                            onPressed: _currentTrackIndex > 0
                                ? () => _playTrack(_currentTrackIndex - 1)
                                : null,
                          ),
                          IconButton(
                            iconSize: 36,
                            icon: Icon(_isPlaying ? Icons.pause_circle : Icons.play_circle),
                            onPressed: () {
                              if (_isPlaying) {
                                _player.pause();
                              } else {
                                _player.resume();
                              }
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.skip_next),
                            onPressed: _currentTrackIndex + 1 < _tracks.length
                                ? () => _playTrack(_currentTrackIndex + 1)
                                : null,
                          ),
                        ],
                      ),
                      Text(_fmtDur(_duration), style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        MediaViewModeBar(
          current: _viewMode,
          onChanged: (m) {
            setState(() => _viewMode = m);
            _themeMgr.setMediaViewIndex(m.index);
          },
        ),
        Expanded(
          child: visibleTracks.isEmpty
              ? Center(
                  child: Text(
                    _scanningAudio
                        ? 'Auto-scanning phone audio...'
                        : 'No audio tracks match filter. Tap "Scan All Audio" to refresh.',
                    style: const TextStyle(color: Colors.white60),
                  ),
                )
              : MultiModeItemsView<Map<String, String>>(
                  items: visibleTracks,
                  mode: _viewMode,
                  getName: (tr) => tr['name'] ?? '',
                  getPath: (tr) => tr['path'] ?? '',
                  getFormat: (tr) => _extUpper(tr['path'] ?? ''),
                  getSize: (tr) =>
                      _getFileSize(tr['path'] ?? '', int.tryParse(tr['size'] ?? '')),
                  getModifiedMs: (tr) => _getModifiedMs(
                      tr['path'] ?? '', int.tryParse(tr['modified'] ?? '')),
                  isHighlighted: (tr) => currentTrack?['path'] == tr['path'],
                  onTap: (tr, _) {
                    final origIdx =
                        _tracks.indexWhere((x) => x['path'] == tr['path']);
                    if (origIdx >= 0) _playTrack(origIdx);
                  },
                  onShare: (tr) {
                    _deviceChannel.invokeMethod('shareFile', {
                      'path': tr['path'],
                      'mime': 'audio/*',
                      'subject': tr['name'] ?? 'Audio',
                    });
                  },
                  onDetails: (tr) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            FileDetailsScreen(filePath: tr['path']!),
                      ),
                    );
                  },
                  onLongPress: (tr, _) async {
                    final ok = await AppUi.confirmDialog(
                      context,
                      title: 'Remove Audio?',
                      message: 'Move "${tr['name']}" to Trash?',
                      confirmText: 'Delete',
                      isDestructive: true,
                    );
                    if (!ok || !mounted) return;
                    final origIdx =
                        _tracks.indexWhere((x) => x['path'] == tr['path']);
                    if (origIdx < 0) return;
                    final removed = _tracks.removeAt(origIdx);
                    await _saveMedia();
                    await _moveToMediaTrash({
                      'type': 'audio',
                      'name': removed['name'],
                      'path': removed['path'],
                    });
                    if (mounted) {
                      setState(() {});
                      AppUi.showSnack(context, 'Moved audio to Trash');
                    }
                  },
                  leadingBuilder: (tr, _, isGrid) {
                    final isCurrent = currentTrack?['path'] == tr['path'];
                    return Container(
                      color: (isCurrent ? AppColors.gwenPink : Colors.purpleAccent)
                          .withValues(alpha: 0.16),
                      alignment: Alignment.center,
                      child: Icon(
                        isCurrent ? Icons.equalizer : Icons.music_note,
                        size: isGrid ? 36 : 22,
                        color: isCurrent ? AppColors.gwenPink : Colors.purpleAccent,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildVideosTab() {
    final videoExts = _videos
        .map((v) => _extUpper(v['path'] ?? ''))
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final visibleVideos = _videos.where((v) {
      if (_videoFormat != 'All' && _extUpper(v['path'] ?? '') != _videoFormat) {
        return false;
      }
      return true;
    }).toList();
    visibleVideos.sort((a, b) {
      if (_videoSort == 'newest') {
        return _getModifiedMs(b['path']!, int.tryParse(b['modified'] ?? ''))
            .compareTo(
                _getModifiedMs(a['path']!, int.tryParse(a['modified'] ?? '')));
      } else if (_videoSort == 'oldest') {
        return _getModifiedMs(a['path']!, int.tryParse(a['modified'] ?? ''))
            .compareTo(
                _getModifiedMs(b['path']!, int.tryParse(b['modified'] ?? '')));
      }
      return (a['name'] ?? '')
          .toLowerCase()
          .compareTo((b['name'] ?? '').toLowerCase());
    });

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _scanningVideos ? null : _scanPhoneVideos,
                  icon: _scanningVideos
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.radar),
                  label: Text(_scanningVideos ? 'Scanning...' : 'Scan All Videos'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _pickVideoFile,
                icon: const Icon(Icons.video_file_outlined),
                label: const Text('Pick'),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              ChoiceChip(
                label: const Text('Date ↓ Newest', style: TextStyle(fontSize: 11)),
                selected: _videoSort == 'newest',
                onSelected: (_) => setState(() => _videoSort = 'newest'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Date ↑ Oldest', style: TextStyle(fontSize: 11)),
                selected: _videoSort == 'oldest',
                onSelected: (_) => setState(() => _videoSort = 'oldest'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Name', style: TextStyle(fontSize: 11)),
                selected: _videoSort == 'name',
                onSelected: (_) => setState(() => _videoSort = 'name'),
              ),
              if (videoExts.isNotEmpty) ...[
                const VerticalDivider(width: 14, indent: 8, endIndent: 8),
                ChoiceChip(
                  label: const Text('All', style: TextStyle(fontSize: 10)),
                  selected: _videoFormat == 'All',
                  onSelected: (_) => setState(() => _videoFormat = 'All'),
                ),
                ...videoExts.map(
                  (ext) => Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text(ext, style: const TextStyle(fontSize: 10)),
                      selected: _videoFormat == ext,
                      onSelected: (_) => setState(() => _videoFormat = ext),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        MediaViewModeBar(
          current: _viewMode,
          onChanged: (m) {
            setState(() => _viewMode = m);
            _themeMgr.setMediaViewIndex(m.index);
          },
        ),
        Expanded(
          child: visibleVideos.isEmpty
              ? Center(
                  child: Text(
                    _scanningVideos
                        ? 'Auto-scanning phone videos...'
                        : 'No videos match filter. Tap "Scan All Videos" to refresh.',
                    style: const TextStyle(color: Colors.white60),
                  ),
                )
              : MultiModeItemsView<Map<String, String>>(
                  items: visibleVideos,
                  mode: _viewMode,
                  getName: (v) => v['name'] ?? '',
                  getPath: (v) => v['path'] ?? '',
                  getFormat: (v) => _extUpper(v['path'] ?? ''),
                  getSize: (v) =>
                      _getFileSize(v['path'] ?? '', int.tryParse(v['size'] ?? '')),
                  getModifiedMs: (v) => _getModifiedMs(
                      v['path'] ?? '', int.tryParse(v['modified'] ?? '')),
                  onTap: (v, idx) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => VideoPlayerScreen(
                          videos: visibleVideos,
                          initialIndex: idx,
                        ),
                      ),
                    );
                  },
                  onShare: (v) {
                    _deviceChannel.invokeMethod('shareFile', {
                      'path': v['path'],
                      'mime': 'video/*',
                      'subject': v['name'] ?? 'Video',
                    });
                  },
                  onDetails: (v) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => FileDetailsScreen(filePath: v['path']!),
                      ),
                    );
                  },
                  onLongPress: (v, _) async {
                    final ok = await AppUi.confirmDialog(
                      context,
                      title: 'Remove Video?',
                      message: 'Move "${v['name']}" to Trash?',
                      confirmText: 'Delete',
                      isDestructive: true,
                    );
                    if (!ok || !mounted) return;
                    final origIdx =
                        _videos.indexWhere((x) => x['path'] == v['path']);
                    if (origIdx < 0) return;
                    final removed = _videos.removeAt(origIdx);
                    await _saveMedia();
                    await _moveToMediaTrash({
                      'type': 'video',
                      'name': removed['name'],
                      'path': removed['path'],
                    });
                    if (mounted) {
                      setState(() {});
                      AppUi.showSnack(context, 'Moved video to Trash');
                    }
                  },
                  leadingBuilder: (v, _, _) => _VideoThumbWidget(path: v['path']!),
                ),
        ),
      ],
    );
  }
}

class _VideoThumbWidget extends StatefulWidget {
  final String path;
  const _VideoThumbWidget({required this.path});

  @override
  State<_VideoThumbWidget> createState() => _VideoThumbWidgetState();
}

class _VideoThumbWidgetState extends State<_VideoThumbWidget> {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');
  static final Map<String, Uint8List?> _cache = {};
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    if (_cache.containsKey(widget.path)) {
      _bytes = _cache[widget.path];
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final b = await _deviceChannel.invokeMethod<Uint8List>(
        'getVideoThumbnail',
        {'path': widget.path},
      );
      _cache[widget.path] = b;
      if (mounted && b != null) setState(() => _bytes = b);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_bytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Image.memory(_bytes!, width: 56, height: 42, fit: BoxFit.cover),
      );
    }
    return Container(
      width: 56,
      height: 42,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Icon(Icons.play_circle_outline, color: AppColors.gwenCyan),
    );
  }
}

class VideoPlayerScreen extends StatefulWidget {
  final List<Map<String, String>> videos;
  final int initialIndex;
  const VideoPlayerScreen({super.key, required this.videos, required this.initialIndex});

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  VideoPlayerController? _controller;
  late int _currentIndex;
  bool _ready = false;
  String? _videoError;
  bool _locked = false;
  bool _landscape = false;
  double _speed = 1.0;
  double _zoom = 1.0;
  bool _showCc = true;
  String _ccText = '';
  List<({Duration start, Duration end, String text})> _subs = [];
  Timer? _sleepTimer;
  int _sleepMinutes = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _loadVideo(_currentIndex);
  }

  Future<void> _loadVideo(int idx) async {
    final old = _controller;
    _controller = null;
    if (mounted) {
      setState(() {
        _ready = false;
        _videoError = null;
      });
    }
    await old?.dispose();

    final path = widget.videos[idx]['path']!;
    try {
      final ctrl = VideoPlayerController.file(
        File(path),
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      _controller = ctrl;
      await ctrl.initialize();
      if (ctrl.value.hasError) {
        if (mounted) {
          setState(() => _videoError = ctrl.value.errorDescription ?? 'Codec error');
        }
        return;
      }
      ctrl.addListener(_onTick);
      await ctrl.setPlaybackSpeed(_speed);
      await ctrl.play();
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      if (mounted) setState(() => _videoError = e.toString());
    }
  }

  Future<void> _openExternally() async {
    final path = widget.videos[_currentIndex]['path']!;
    await const MethodChannel('com.doremi.doremi_flutter/device')
        .invokeMethod('openWithSystemApp', {'path': path, 'mime': 'video/*'});
  }

  void _onTick() {
    if (!mounted || _controller == null) return;
    if (_showCc && _subs.isNotEmpty) {
      final pos = _controller!.value.position;
      final found = _subs
          .where((s) => pos >= s.start && pos <= s.end)
          .map((s) => s.text)
          .join('\n');
      if (found != _ccText) _ccText = found;
    }
    setState(() {});
  }

  Future<void> _toggleOrientation() async {
    _landscape = !_landscape;
    await SystemChrome.setPreferredOrientations(
      _landscape
          ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : [DeviceOrientation.portraitUp],
    );
    if (mounted) setState(() {});
  }

  Future<void> _cycleSpeed() async {
    const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    final next = speeds[(speeds.indexOf(_speed) + 1) % speeds.length];
    _speed = next;
    await _controller?.setPlaybackSpeed(_speed);
    if (mounted) setState(() {});
  }

  void _setSleepTimer(int mins) {
    _sleepTimer?.cancel();
    _sleepMinutes = mins;
    if (mins > 0) {
      _sleepTimer = Timer(Duration(minutes: mins), () {
        _controller?.pause();
        if (mounted) {
          setState(() => _sleepMinutes = 0);
          AppUi.showSnack(context, 'Sleep timer paused video');
        }
      });
    }
    setState(() {});
  }

  Future<void> _loadSrtSubtitles() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || files.first.path == null) return;
    final raw = await File(files.first.path!).readAsString();
    final parsed = <({Duration start, Duration end, String text})>[];
    final blocks = raw.split(RegExp(r'\r?\n\r?\n'));
    for (final b in blocks) {
      final lines = b.trim().split(RegExp(r'\r?\n'));
      if (lines.length < 3) continue;
      final match = RegExp(
        r'(\d{2}):(\d{2}):(\d{2})[,.](\d{3})\s*-->\s*(\d{2}):(\d{2}):(\d{2})[,.](\d{3})',
      ).firstMatch(lines[1]);
      if (match != null) {
        final s = Duration(
          hours: int.parse(match.group(1)!),
          minutes: int.parse(match.group(2)!),
          seconds: int.parse(match.group(3)!),
          milliseconds: int.parse(match.group(4)!),
        );
        final e = Duration(
          hours: int.parse(match.group(5)!),
          minutes: int.parse(match.group(6)!),
          seconds: int.parse(match.group(7)!),
          milliseconds: int.parse(match.group(8)!),
        );
        parsed.add((start: s, end: e, text: lines.skip(2).join('\n')));
      }
    }
    if (mounted) {
      setState(() {
        _subs = parsed;
        _showCc = true;
      });
      AppUi.showSnack(context, 'Loaded ${parsed.length} subtitles');
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.videos[_currentIndex]['name'] ?? 'Video';
    final ctrl = _controller;
    final pos = ctrl?.value.position ?? Duration.zero;
    final dur = ctrl?.value.duration ?? Duration.zero;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _locked
          ? null
          : AppBar(
              backgroundColor: Colors.black87,
              title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                  tooltip: 'Load .SRT Subtitles / CC',
                  icon: Icon(_showCc ? Icons.closed_caption : Icons.closed_caption_off),
                  onPressed: _loadSrtSubtitles,
                ),
                PopupMenuButton<int>(
                  tooltip: 'Sleep Timer',
                  icon: Icon(Icons.timer_outlined,
                      color: _sleepMinutes > 0 ? AppColors.gwenPink : Colors.white),
                  onSelected: _setSleepTimer,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 0, child: Text('Timer Off')),
                    PopupMenuItem(value: 5, child: Text('5 min')),
                    PopupMenuItem(value: 15, child: Text('15 min')),
                    PopupMenuItem(value: 30, child: Text('30 min')),
                    PopupMenuItem(value: 60, child: Text('60 min')),
                  ],
                ),
                IconButton(
                  tooltip: 'Rotate Screen',
                  icon: const Icon(Icons.screen_rotation),
                  onPressed: _toggleOrientation,
                ),
                IconButton(
                  tooltip: 'Open in External Player',
                  icon: const Icon(Icons.open_in_new),
                  onPressed: _openExternally,
                ),
              ],
            ),
      body: Stack(
        alignment: Alignment.center,
        children: [
          if (_videoError != null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, color: Colors.amber, size: 48),
                  const SizedBox(height: 10),
                  const Text(
                    'Video format/resolution needs external decoder (e.g., VLC / MX Player):',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 8),
                  Text(_videoError!,
                      maxLines: 3,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, color: Colors.white54)),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _openExternally,
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Open in Phone Player'),
                  ),
                ],
              ),
            )
          else if (_ready && ctrl != null)
            InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Transform.scale(
                scale: _zoom,
                child: AspectRatio(
                  aspectRatio: ctrl.value.aspectRatio,
                  child: VideoPlayer(ctrl),
                ),
              ),
            )
          else
            const CircularProgressIndicator(),
          if (_showCc && _ccText.isNotEmpty)
            Positioned(
              bottom: _locked ? 24 : 130,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _ccText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                ),
              ),
            ),
          if (_locked)
            Positioned(
              top: 32,
              right: 16,
              child: FloatingActionButton.small(
                backgroundColor: Colors.black54,
                onPressed: () => setState(() => _locked = false),
                child: const Icon(Icons.lock_open, color: Colors.white),
              ),
            )
          else if (_ready && ctrl != null)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                color: Colors.black87,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Text(_fmt(pos), style: const TextStyle(fontSize: 11)),
                        Expanded(
                          child: Slider(
                            value: pos.inMilliseconds
                                .toDouble()
                                .clamp(0, dur.inMilliseconds.toDouble().clamp(1, 9e12)),
                            max: dur.inMilliseconds.toDouble().clamp(1, 9e12),
                            onChanged: (v) =>
                                ctrl.seekTo(Duration(milliseconds: v.round())),
                          ),
                        ),
                        Text(_fmt(dur), style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton(
                          tooltip: 'Lock Controls',
                          icon: const Icon(Icons.lock_outline),
                          onPressed: () => setState(() => _locked = true),
                        ),
                        IconButton(
                          tooltip: 'Previous Video',
                          icon: const Icon(Icons.skip_previous),
                          onPressed: _currentIndex > 0
                              ? () {
                                  _currentIndex--;
                                  _loadVideo(_currentIndex);
                                }
                              : null,
                        ),
                        IconButton(
                          tooltip: '-10s',
                          icon: const Icon(Icons.replay_10),
                          onPressed: () => ctrl.seekTo(
                            pos - const Duration(seconds: 10),
                          ),
                        ),
                        IconButton(
                          iconSize: 36,
                          icon: Icon(
                              ctrl.value.isPlaying ? Icons.pause_circle : Icons.play_circle),
                          onPressed: () {
                            ctrl.value.isPlaying ? ctrl.pause() : ctrl.play();
                            setState(() {});
                          },
                        ),
                        IconButton(
                          tooltip: '+10s',
                          icon: const Icon(Icons.forward_10),
                          onPressed: () => ctrl.seekTo(
                            pos + const Duration(seconds: 10),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next Video',
                          icon: const Icon(Icons.skip_next),
                          onPressed: _currentIndex + 1 < widget.videos.length
                              ? () {
                                  _currentIndex++;
                                  _loadVideo(_currentIndex);
                                }
                              : null,
                        ),
                        TextButton(
                          onPressed: _cycleSpeed,
                          child: Text('${_speed}x',
                              style: const TextStyle(color: AppColors.gwenCyan)),
                        ),
                        IconButton(
                          tooltip: 'Zoom Cycle',
                          icon: const Icon(Icons.zoom_in),
                          onPressed: () => setState(
                            () => _zoom = _zoom >= 2.0 ? 1.0 : _zoom + 0.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
