part of "media_camera_screen.dart";

extension _MediaCameraVideosExt on _MediaCameraScreenState {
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
                onSelected: (_) => _refresh(() => _videoSort = 'newest'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Date ↑ Oldest', style: TextStyle(fontSize: 11)),
                selected: _videoSort == 'oldest',
                onSelected: (_) => _refresh(() => _videoSort = 'oldest'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Name', style: TextStyle(fontSize: 11)),
                selected: _videoSort == 'name',
                onSelected: (_) => _refresh(() => _videoSort = 'name'),
              ),
              if (videoExts.isNotEmpty) ...[
                const VerticalDivider(width: 14, indent: 8, endIndent: 8),
                ChoiceChip(
                  label: const Text('All', style: TextStyle(fontSize: 10)),
                  selected: _videoFormat == 'All',
                  onSelected: (_) => _refresh(() => _videoFormat = 'All'),
                ),
                ...videoExts.map(
                  (ext) => Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text(ext, style: const TextStyle(fontSize: 10)),
                      selected: _videoFormat == ext,
                      onSelected: (_) => _refresh(() => _videoFormat = ext),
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
            _refresh(() => _viewMode = m);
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
                    _MediaCameraScreenState._deviceChannel.invokeMethod('shareFile', {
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
                      _refresh(() {});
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
      final b = await _MediaCameraScreenState._deviceChannel.invokeMethod<Uint8List>(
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
