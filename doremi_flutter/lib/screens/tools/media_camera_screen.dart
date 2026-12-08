import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_ui.dart';

class MediaCameraScreen extends StatefulWidget {
  final int initialTab; // 0 = Photos & Camera, 1 = Music Player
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

  // Photos: each map has {'path': String, 'hidden': bool}
  List<Map<String, dynamic>> _photos = [];
  bool _showHiddenOnly = false;
  bool _scanningPhotos = false;

  // Music
  final AudioPlayer _player = AudioPlayer();
  List<Map<String, String>> _tracks = []; // {'name': ..., 'path': ...}
  int _currentTrackIndex = -1;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _tabController =
        TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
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
      final list = jsonDecode(photosRaw) as List<dynamic>;
      _photos = list
          .map((e) => Map<String, dynamic>.from(e as Map))
          .where((p) => File(p['path'] as String).existsSync())
          .toList();
    }
    final tracksRaw = prefs.getString('saved_tracks_v2');
    if (tracksRaw != null) {
      final list = jsonDecode(tracksRaw) as List<dynamic>;
      _tracks = list
          .map((e) => Map<String, String>.from(e as Map))
          .where((t) => File(t['path']!).existsSync())
          .toList();
    }
    if (mounted) setState(() {});
  }

  Future<void> _saveMedia() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('saved_photos_v2', jsonEncode(_photos));
    await prefs.setString('saved_tracks_v2', jsonEncode(_tracks));
  }

  Future<void> _scanPhonePhotos() async {
    setState(() => _scanningPhotos = true);
    await [Permission.photos, Permission.storage].request();
    final hasAllFiles =
        await _deviceChannel.invokeMethod<bool>('hasAllFilesPermission') ?? false;
    if (!hasAllFiles && mounted) {
      final grant = await AppUi.confirmDialog(
        context,
        title: 'Show Hidden Photos?',
        message:
            'To scan hidden folders (.hidden, .nomedia), grant "All files access" permission.',
        confirmText: 'Open Settings',
      );
      if (grant) {
        await _deviceChannel.invokeMethod('openSystemPanel', {'panel': 'all_files'});
      }
    }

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
            });
            added++;
          }
        }
        await _saveMedia();
        setState(() {});
        if (mounted) {
          AppUi.showSnack(context, 'Scan complete: found $added photos (Total: ${_photos.length})');
        }
      }
    } catch (e) {
      if (mounted) AppUi.showSnack(context, 'Scan error: $e', isError: true);
    }
    if (mounted) setState(() => _scanningPhotos = false);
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
        _photos.insertAll(
          0,
          files.map((e) => {'path': e.path, 'hidden': false}),
        );
      });
      await _saveMedia();
    }
  }

  Future<void> _pickMusicFiles() async {
    final files = await FilePicker.pickFiles(type: FileType.audio);
    if (files.isNotEmpty && mounted) {
      setState(() {
        for (final f in files) {
          if (f.path != null) {
            _tracks.add({'name': f.name, 'path': f.path!});
          }
        }
      });
      await _saveMedia();
      if (_currentTrackIndex == -1 && _tracks.isNotEmpty) {
        await _playTrack(0);
      }
    }
  }

  Future<void> _playTrack(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    final path = _tracks[index]['path']!;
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
        title: const Text('Photos, Camera & Music'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.photo_camera), text: 'Photos & Hidden'),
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
                          builder: (ctx) => Dialog(
                            backgroundColor: Colors.black,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InteractiveViewer(
                                  child: Image.file(File(p)),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Text(
                                    p,
                                    style: const TextStyle(
                                        fontSize: 10, color: Colors.white60),
                                    maxLines: 2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(p),
                              fit: BoxFit.cover,
                              cacheWidth: 300,
                            ),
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
          child: FilledButton.icon(
            onPressed: _pickMusicFiles,
            icon: const Icon(Icons.library_music),
            label: const Text('Add Local Song (Saved Permanently)'),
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
                    'No songs loaded. Tap "Add Local Song" to play.',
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
                    title: Text(_tracks[idx]['name'] ?? ''),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.redAccent),
                      onPressed: () async {
                        final removed = _tracks[idx];
                        setState(() => _tracks.removeAt(idx));
                        await _saveMedia();
                        if (!mounted) return;
                        AppUi.showSnack(
                          context,
                          'Track removed',
                          actionLabel: 'Restore',
                          onAction: () async {
                            setState(() => _tracks.insert(idx, removed));
                            await _saveMedia();
                          },
                        );
                      },
                    ),
                    onTap: () => _playTrack(idx),
                  ),
                ),
        ),
      ],
    );
  }
}
