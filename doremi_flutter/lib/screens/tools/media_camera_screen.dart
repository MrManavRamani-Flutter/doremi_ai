import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_ui.dart';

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

  // Audio
  final AudioPlayer _player = AudioPlayer();
  List<Map<String, String>> _tracks = [];
  int _currentTrackIndex = -1;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _scanningAudio = false;

  // Videos
  List<Map<String, String>> _videos = [];
  bool _scanningVideos = false;

  @override
  void initState() {
    super.initState();
    _tabController =
        TabController(length: 3, vsync: this, initialIndex: widget.initialTab);
    _loadSavedMedia();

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
          .where((p) => File(p['path'] as String).existsSync())
          .toList();
    }
    final tracksRaw = prefs.getString('saved_tracks_v2');
    if (tracksRaw != null) {
      _tracks = (jsonDecode(tracksRaw) as List<dynamic>)
          .map((e) => Map<String, String>.from(e as Map))
          .where((t) => File(t['path']!).existsSync())
          .toList();
    }
    final videosRaw = prefs.getString('saved_videos_v2');
    if (videosRaw != null) {
      _videos = (jsonDecode(videosRaw) as List<dynamic>)
          .map((e) => Map<String, String>.from(e as Map))
          .where((v) => File(v['path']!).existsSync())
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

  Future<void> _scanPhonePhotos() async {
    setState(() => _scanningPhotos = true);
    await [Permission.photos, Permission.storage].request();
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
            _photos.add({'path': m['path'], 'hidden': m['hidden'] == true});
            added++;
          }
        }
        await _saveMedia();
        setState(() {});
        if (mounted) AppUi.showSnack(context, 'Found $added new photos (Total: ${_photos.length})');
      }
    } catch (e) {
      if (mounted) AppUi.showSnack(context, 'Scan error: $e', isError: true);
    }
    if (mounted) setState(() => _scanningPhotos = false);
  }

  Future<void> _scanPhoneAudio() async {
    setState(() => _scanningAudio = true);
    await [Permission.audio, Permission.storage].request();
    try {
      final res = await _deviceChannel.invokeListMethod<dynamic>('scanPhoneAudio');
      if (res != null && mounted) {
        final existing = _tracks.map((e) => e['path']).toSet();
        int added = 0;
        for (final item in res) {
          final m = Map<String, dynamic>.from(item as Map);
          final path = m['path'] as String;
          if (!existing.contains(path)) {
            _tracks.add({'name': m['name'] as String, 'path': path});
            added++;
          }
        }
        await _saveMedia();
        setState(() {});
        if (mounted) AppUi.showSnack(context, 'Found $added new audio files (Total: ${_tracks.length})');
      }
    } catch (e) {
      if (mounted) AppUi.showSnack(context, 'Audio scan error: $e', isError: true);
    }
    if (mounted) setState(() => _scanningAudio = false);
  }

  Future<void> _scanPhoneVideos() async {
    setState(() => _scanningVideos = true);
    await [Permission.videos, Permission.storage].request();
    try {
      final res = await _deviceChannel.invokeListMethod<dynamic>('scanPhoneVideos');
      if (res != null && mounted) {
        final existing = _videos.map((e) => e['path']).toSet();
        int added = 0;
        for (final item in res) {
          final m = Map<String, dynamic>.from(item as Map);
          final path = m['path'] as String;
          if (!existing.contains(path)) {
            _videos.add({'name': m['name'] as String, 'path': path});
            added++;
          }
        }
        await _saveMedia();
        setState(() {});
        if (mounted) AppUi.showSnack(context, 'Found $added new videos (Total: ${_videos.length})');
      }
    } catch (e) {
      if (mounted) AppUi.showSnack(context, 'Video scan error: $e', isError: true);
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
      if (mounted) _openVideoPlayer(v['path']!, v['name']!);
    }
  }

  Future<void> _playTrack(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    final path = _tracks[index]['path']!;
    await _player.stop();
    await _player.play(DeviceFileSource(path));
    setState(() => _currentTrackIndex = index);
  }

  void _openVideoPlayer(String path, String name) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _VideoPlayerPage(path: path, title: name)),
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
    final visiblePhotos = _showHiddenOnly
        ? _photos.where((p) => p['hidden'] == true).toList()
        : _photos;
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              ChoiceChip(
                label: Text('All (${_photos.length})'),
                selected: !_showHiddenOnly,
                onSelected: (_) => setState(() => _showHiddenOnly = false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text('Hidden ($hiddenCount)'),
                selected: _showHiddenOnly,
                onSelected: (_) => setState(() => _showHiddenOnly = true),
              ),
            ],
          ),
        ),
        Expanded(
          child: visiblePhotos.isEmpty
              ? const Center(
                  child: Text(
                    'Tap "Scan All" to fetch all phone & hidden photos.',
                    style: TextStyle(color: Colors.white60),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: visiblePhotos.length,
                  itemBuilder: (context, idx) {
                    final item = visiblePhotos[idx];
                    final p = item['path'] as String;
                    final isHidden = item['hidden'] == true;
                    return GestureDetector(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (_) => Dialog(
                            backgroundColor: Colors.black,
                            child: InteractiveViewer(child: Image.file(File(p))),
                          ),
                        );
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(File(p), fit: BoxFit.cover, cacheWidth: 300),
                          ),
                          if (isHidden)
                            Positioned(
                              top: 4,
                              right: 4,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: Colors.black87,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Icon(Icons.visibility_off,
                                    size: 14, color: AppColors.gwenPink),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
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
        if (currentTrack != null)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12),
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
        Expanded(
          child: _tracks.isEmpty
              ? const Center(
                  child: Text(
                    'Tap "Scan All Audio" to load all songs on your phone.',
                    style: TextStyle(color: Colors.white60),
                  ),
                )
              : ListView.builder(
                  itemCount: _tracks.length,
                  itemBuilder: (context, idx) => ListTile(
                    leading: Icon(
                      idx == _currentTrackIndex ? Icons.equalizer : Icons.music_note,
                      color: idx == _currentTrackIndex
                          ? AppColors.gwenPink
                          : Colors.white70,
                    ),
                    title: Text(_tracks[idx]['name'] ?? '',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () => _playTrack(idx),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildVideosTab() {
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
        Expanded(
          child: _videos.isEmpty
              ? const Center(
                  child: Text(
                    'Tap "Scan All Videos" to find and play all phone videos.',
                    style: TextStyle(color: Colors.white60),
                  ),
                )
              : ListView.builder(
                  itemCount: _videos.length,
                  itemBuilder: (context, idx) {
                    final v = _videos[idx];
                    return ListTile(
                      leading: _VideoThumbWidget(path: v['path']!),
                      title: Text(v['name'] ?? '',
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(v['path'] ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11)),
                      onTap: () => _openVideoPlayer(v['path']!, v['name']!),
                    );
                  },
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

class _VideoPlayerPage extends StatefulWidget {
  final String path;
  final String title;
  const _VideoPlayerPage({required this.path, required this.title});

  @override
  State<_VideoPlayerPage> createState() => _VideoPlayerPageState();
}

class _VideoPlayerPageState extends State<_VideoPlayerPage> {
  late final VideoPlayerController _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(File(widget.path))
      ..initialize().then((_) {
        if (mounted) {
          setState(() => _ready = true);
          _controller.play();
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(widget.title)),
      body: Center(
        child: _ready
            ? AspectRatio(
                aspectRatio: _controller.value.aspectRatio,
                child: VideoPlayer(_controller),
              )
            : const CircularProgressIndicator(),
      ),
      floatingActionButton: _ready
          ? FloatingActionButton(
              onPressed: () {
                setState(() {
                  _controller.value.isPlaying
                      ? _controller.pause()
                      : _controller.play();
                });
              },
              child: Icon(_controller.value.isPlaying ? Icons.pause : Icons.play_arrow),
            )
          : null,
    );
  }
}
