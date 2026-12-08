import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../theme/app_colors.dart';

class MediaCameraScreen extends StatefulWidget {
  final int initialTab; // 0 = Photos & Camera, 1 = Music Player
  const MediaCameraScreen({super.key, this.initialTab = 0});

  @override
  State<MediaCameraScreen> createState() => _MediaCameraScreenState();
}

class _MediaCameraScreenState extends State<MediaCameraScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final ImagePicker _picker = ImagePicker();
  final List<String> _photos = [];

  final AudioPlayer _player = AudioPlayer();
  final List<PlatformFile> _tracks = [];
  int _currentTrackIndex = -1;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _tabController =
        TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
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

  @override
  void dispose() {
    _tabController.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _capturePhoto() async {
    final file = await _picker.pickImage(source: ImageSource.camera);
    if (file != null && mounted) {
      setState(() => _photos.insert(0, file.path));
    }
  }

  Future<void> _pickGalleryPhotos() async {
    final files = await _picker.pickMultiImage();
    if (files.isNotEmpty && mounted) {
      setState(() => _photos.insertAll(0, files.map((e) => e.path)));
    }
  }

  Future<void> _pickMusicFiles() async {
    final files = await FilePicker.pickFiles(type: FileType.audio);
    if (files.isNotEmpty && mounted) {
      setState(() {
        _tracks.addAll(files.where((f) => f.path != null));
      });
      if (_currentTrackIndex == -1 && _tracks.isNotEmpty) {
        await _playTrack(0);
      }
    }
  }

  Future<void> _playTrack(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    final path = _tracks[index].path;
    if (path == null) return;
    await _player.stop();
    await _player.play(DeviceFileSource(path));
    setState(() => _currentTrackIndex = index);
  }

  String _fmtDur(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Photos, Camera & Music'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.photo_camera), text: 'Photos & Camera'),
            Tab(icon: Icon(Icons.music_note), text: 'Music Player'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPhotosTab(),
          _buildMusicTab(),
        ],
      ),
    );
  }

  Widget _buildPhotosTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _capturePhoto,
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Take Photo'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickGalleryPhotos,
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Add Photos'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _photos.isEmpty
              ? const Center(
                  child: Text(
                    'Capture a photo or add photos from your phone.',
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
                  itemCount: _photos.length,
                  itemBuilder: (context, idx) {
                    final p = _photos[idx];
                    return GestureDetector(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (_) => Dialog(
                            backgroundColor: Colors.black,
                            child: InteractiveViewer(
                              child: Image.file(File(p)),
                            ),
                          ),
                        );
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(File(p), fit: BoxFit.cover),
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
          child: FilledButton.icon(
            onPressed: _pickMusicFiles,
            icon: const Icon(Icons.library_music),
            label: const Text('Select Local Songs (MP3 / WAV / M4A)'),
          ),
        ),
        if (currentTrack != null)
          Card(
            color: AppColors.surface,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Text(
                    currentTrack.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Slider(
                    value: _position.inSeconds
                        .toDouble()
                        .clamp(0, _duration.inSeconds.toDouble().clamp(1, 99999)),
                    max: _duration.inSeconds.toDouble().clamp(1, 99999),
                    onChanged: (v) =>
                        _player.seek(Duration(seconds: v.round())),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_fmtDur(_position),
                          style: const TextStyle(fontSize: 12)),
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
                            icon: Icon(_isPlaying
                                ? Icons.pause_circle
                                : Icons.play_circle),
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
                      Text(_fmtDur(_duration),
                          style: const TextStyle(fontSize: 12)),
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
                    'No songs loaded. Tap "Select Local Songs" to play.',
                    style: TextStyle(color: Colors.white60),
                  ),
                )
              : ListView.builder(
                  itemCount: _tracks.length,
                  itemBuilder: (context, idx) => ListTile(
                    leading: Icon(
                      idx == _currentTrackIndex
                          ? Icons.equalizer
                          : Icons.music_note,
                      color: idx == _currentTrackIndex
                          ? AppColors.gwenPink
                          : Colors.white70,
                    ),
                    title: Text(_tracks[idx].name),
                    onTap: () => _playTrack(idx),
                  ),
                ),
        ),
      ],
    );
  }
}
