import "dart:async";
import "dart:io";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:video_player/video_player.dart";
import "vault_video_thumbnail.dart";

class VaultVideoPlayerScreen extends StatefulWidget {
  final List<VaultMediaDescriptor> videos;
  final int initialIndex;
  final Color accentColor;
  final void Function(VaultMediaDescriptor item) onShare;
  final void Function(VaultMediaDescriptor item) onExternal;
  final Future<bool> Function(VaultMediaDescriptor item) onDelete;

  const VaultVideoPlayerScreen({
    super.key,
    required this.videos,
    required this.initialIndex,
    this.accentColor = const Color(0xFF25D366),
    required this.onShare,
    required this.onExternal,
    required this.onDelete,
  });

  @override
  State<VaultVideoPlayerScreen> createState() => _VaultVideoPlayerScreenState();
}

class _VaultVideoPlayerScreenState extends State<VaultVideoPlayerScreen> {
  static const _deviceChannel = MethodChannel('com.doremi.doremi_flutter/device');
  static const double _minScale = 1.0;
  static const double _maxScale = 8.0;

  late final List<VaultMediaDescriptor> _videos;
  late int _index;
  VideoPlayerController? _controller;
  Uint8List? _previewThumb;
  bool _failed = false;
  String _friendlyReason = '';

  final TransformationController _txCtrl = TransformationController();
  double _zoom = 1.0;
  Offset? _doubleTapPos;
  bool _showHud = true;
  bool _muted = false;
  bool _looping = true;
  bool _landscape = false;
  double _speed = 1.0;

  VaultMediaDescriptor get _current => _videos[_index];

  @override
  void initState() {
    super.initState();
    _videos = List<VaultMediaDescriptor>.from(widget.videos);
    _index = widget.initialIndex.clamp(0, _videos.length - 1);
    _txCtrl.addListener(_onZoomChanged);
    _loadCurrent();
  }

  void _onZoomChanged() {
    final s = _txCtrl.value.getMaxScaleOnAxis();
    if ((s - _zoom).abs() > 0.02 && mounted) {
      setState(() => _zoom = s);
    }
  }

  void _resetZoom() {
    _txCtrl.value = Matrix4.identity();
    if (mounted) setState(() => _zoom = 1.0);
  }

  void _zoomTo(double targetScale, Offset focalPoint) {
    final clamped = targetScale.clamp(_minScale, _maxScale);
    if (clamped <= 1.01) {
      _resetZoom();
      return;
    }
    final current = _txCtrl.value.getMaxScaleOnAxis();
    final factor = clamped / current;
    final next = Matrix4.translationValues(focalPoint.dx, focalPoint.dy, 0)
      ..multiply(Matrix4.diagonal3Values(factor, factor, 1))
      ..multiply(Matrix4.translationValues(-focalPoint.dx, -focalPoint.dy, 0))
      ..multiply(_txCtrl.value);
    _txCtrl.value = next;
  }

  void _handleDoubleTap(Size viewport) {
    final focal = _doubleTapPos ?? Offset(viewport.width / 2, viewport.height / 2);
    if (_zoom < 1.8) {
      _zoomTo(2.0, focal);
    } else if (_zoom < 3.6) {
      _zoomTo(4.0, focal);
    } else {
      _resetZoom();
    }
  }

  Future<void> _cycleSpeed() async {
    const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    _speed = speeds[(speeds.indexOf(_speed) + 1) % speeds.length];
    await _controller?.setPlaybackSpeed(_speed);
    if (mounted) setState(() {});
  }

  Future<void> _toggleMute() async {
    _muted = !_muted;
    await _controller?.setVolume(_muted ? 0.0 : 1.0);
    if (mounted) setState(() {});
  }

  Future<void> _toggleLoop() async {
    _looping = !_looping;
    await _controller?.setLooping(_looping);
    if (mounted) setState(() {});
  }

  Future<void> _toggleOrientation() async {
    _landscape = !_landscape;
    await SystemChrome.setPreferredOrientations(
      _landscape
          ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : [DeviceOrientation.portraitUp],
    );
    _resetZoom();
    if (mounted) setState(() {});
  }

  Future<void> _seekRelative(Duration delta) async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final dur = ctrl.value.duration;
    final target = ctrl.value.position + delta;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > dur ? dur : target);
    await ctrl.seekTo(clamped);
  }

  Future<void> _loadCurrent() async {
    final old = _controller;
    _controller = null;
    _resetZoom();
    if (mounted) {
      setState(() {
        _failed = false;
        _friendlyReason = '';
        _previewThumb = null;
      });
    }
    await old?.dispose();

    final item = _current;
    _deviceChannel
        .invokeMethod<Uint8List>('getVideoThumbnail', {'path': item.vaultPath})
        .then((bytes) {
      if (mounted && _current.id == item.id && bytes != null) {
        setState(() => _previewThumb = bytes);
      }
    }).catchError((_) {});

    try {
      final f = File(item.vaultPath);
      if (!f.existsSync() || f.lengthSync() <= 0) {
        if (mounted) {
          setState(() {
            _failed = true;
            _friendlyReason = 'This video file is empty or missing.';
          });
        }
        return;
      }
      final ctrl = VideoPlayerController.file(
        f,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      _controller = ctrl;
      await ctrl.initialize();
      if (!mounted || _current.id != item.id) {
        await ctrl.dispose();
        return;
      }
      if (ctrl.value.hasError) {
        setState(() {
          _failed = true;
          _friendlyReason =
              'Unsupported video codec or format for inline playback.';
        });
        return;
      }
      await ctrl.setLooping(_looping);
      await ctrl.setVolume(_muted ? 0.0 : 1.0);
      await ctrl.setPlaybackSpeed(_speed);
      ctrl.addListener(_onTick);
      await ctrl.play();
      if (mounted) setState(() {});
    } on PlatformException {
      if (mounted) {
        setState(() {
          _failed = true;
          _friendlyReason =
              'Your device inline player does not support this video encoding.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _friendlyReason = 'Unable to play this video inside the app.';
        });
      }
    }
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    if (_landscape) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
    _txCtrl.removeListener(_onZoomChanged);
    _txCtrl.dispose();
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final hasPrev = _index > 0;
    final hasNext = _index + 1 < _videos.length;
    final isReady = ctrl != null && ctrl.value.isInitialized && !_failed;
    final rawW = isReady ? ctrl.value.size.width : 0.0;
    final rawH = isReady ? ctrl.value.size.height : 0.0;
    final zoomPct = (_zoom * 100).round();

    final subtitleParts = <String>[
      if (rawW > 0 && rawH > 0) '${rawW.round()} × ${rawH.round()} px',
      if (_zoom > 1.02) 'Zoom $zoomPct%',
      if (_videos.length > 1) '${_index + 1}/${_videos.length}',
    ];

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_failed)
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_previewThumb != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Image.memory(
                              _previewThumb!,
                              height: 220,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.medium,
                            ),
                            CircleAvatar(
                              radius: 26,
                              backgroundColor: Colors.black54,
                              child: IconButton(
                                icon: const Icon(Icons.play_arrow_rounded,
                                    color: Colors.white, size: 32),
                                onPressed: () => widget.onExternal(_current),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ] else ...[
                      const Icon(Icons.video_file_outlined,
                          color: Colors.amber, size: 54),
                      const SizedBox(height: 12),
                    ],
                    const Text(
                      'Open in Phone Video Player',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _friendlyReason,
                      textAlign: TextAlign.center,
                      style:
                          const TextStyle(fontSize: 12.5, color: Colors.white70),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: widget.accentColor,
                            foregroundColor: Colors.black,
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Play in External Player'),
                          onPressed: () => widget.onExternal(_current),
                        ),
                        if (hasNext)
                          OutlinedButton.icon(
                            icon: const Icon(Icons.skip_next),
                            label: const Text('Next Video'),
                            onPressed: () {
                              _index++;
                              _loadCurrent();
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          else if (!isReady)
            Center(
              child: CircularProgressIndicator(color: widget.accentColor),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final viewport = Size(
                  constraints.maxWidth,
                  constraints.maxHeight,
                );
                final videoChild = (rawW > 0 && rawH > 0)
                    ? FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width: rawW,
                          height: rawH,
                          child: VideoPlayer(ctrl),
                        ),
                      )
                    : AspectRatio(
                        aspectRatio: 16 / 9,
                        child: VideoPlayer(ctrl),
                      );

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _showHud = !_showHud),
                  onDoubleTapDown: (d) => _doubleTapPos = d.localPosition,
                  onDoubleTap: () => _handleDoubleTap(viewport),
                  child: ClipRect(
                    child: InteractiveViewer(
                      transformationController: _txCtrl,
                      minScale: _minScale,
                      maxScale: _maxScale,
                      panEnabled: _zoom > 1.01,
                      scaleEnabled: true,
                      child: SizedBox(
                        width: viewport.width,
                        height: viewport.height,
                        child: Center(child: videoChild),
                      ),
                    ),
                  ),
                );
              },
            ),

          if (_showHud || _failed)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: 0.85),
                      Colors.transparent,
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 4,
                  left: 4,
                  right: 4,
                  bottom: 16,
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _current.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          if (subtitleParts.isNotEmpty)
                            Text(
                              subtitleParts.join(' • '),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: widget.accentColor,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (isReady)
                      IconButton(
                        tooltip: _landscape ? 'Portrait' : 'Rotate Landscape',
                        icon: Icon(
                          _landscape
                              ? Icons.screen_lock_portrait
                              : Icons.screen_rotation,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: _toggleOrientation,
                      ),
                    IconButton(
                      tooltip: 'Open in Phone Video Player',
                      icon: const Icon(Icons.open_in_new,
                          color: Colors.white, size: 20),
                      onPressed: () => widget.onExternal(_current),
                    ),
                    IconButton(
                      tooltip: 'Share',
                      icon: const Icon(Icons.share,
                          color: Colors.white, size: 20),
                      onPressed: () => widget.onShare(_current),
                    ),
                    IconButton(
                      tooltip: 'Delete from Vault',
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.redAccent, size: 21),
                      onPressed: () async {
                        await ctrl?.pause();
                        final deleted = await widget.onDelete(_current);
                        if (deleted && context.mounted) {
                          Navigator.of(context).pop(true);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),

          if (isReady && _showHud)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.88),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                  12,
                  18,
                  12,
                  MediaQuery.of(context).padding.bottom + 8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final z in const [1.0, 2.0, 4.0, 6.0, 8.0])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  '${z.toInt()}x',
                                  style: const TextStyle(fontSize: 10.5),
                                ),
                                selected: (_zoom - z).abs() < 0.35,
                                selectedColor:
                                    widget.accentColor.withValues(alpha: 0.32),
                                onSelected: (_) {
                                  final sz = MediaQuery.sizeOf(context);
                                  _zoomTo(
                                    z,
                                    Offset(sz.width / 2, sz.height / 2),
                                  );
                                },
                              ),
                            ),
                          if (_zoom > 1.05)
                            TextButton.icon(
                              onPressed: _resetZoom,
                              icon: const Icon(Icons.fit_screen, size: 15),
                              label: const Text('Reset',
                                  style: TextStyle(fontSize: 11)),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    VideoProgressIndicator(
                      ctrl,
                      allowScrubbing: true,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 6),
                      colors: VideoProgressColors(
                        playedColor: widget.accentColor,
                        bufferedColor: Colors.white24,
                        backgroundColor: Colors.white12,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          _fmt(ctrl.value.position),
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white70),
                        ),
                        const Spacer(),
                        Text(
                          _fmt(ctrl.value.duration),
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white70),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: _muted ? 'Unmute' : 'Mute',
                          icon: Icon(
                            _muted ? Icons.volume_off : Icons.volume_up,
                            color: _muted ? Colors.redAccent : Colors.white,
                            size: 20,
                          ),
                          onPressed: _toggleMute,
                        ),
                        IconButton(
                          color: hasPrev ? Colors.white : Colors.white24,
                          icon: const Icon(Icons.skip_previous, size: 26),
                          onPressed: hasPrev
                              ? () {
                                  _index--;
                                  _loadCurrent();
                                }
                              : null,
                        ),
                        IconButton(
                          tooltip: 'Back 10s',
                          icon: const Icon(Icons.replay_10,
                              color: Colors.white, size: 24),
                          onPressed: () =>
                              _seekRelative(const Duration(seconds: -10)),
                        ),
                        IconButton(
                          iconSize: 44,
                          color: widget.accentColor,
                          icon: Icon(
                            ctrl.value.isPlaying
                                ? Icons.pause_circle_filled
                                : Icons.play_circle_filled,
                          ),
                          onPressed: () {
                            if (ctrl.value.isPlaying) {
                              ctrl.pause();
                            } else {
                              ctrl.play();
                            }
                          },
                        ),
                        IconButton(
                          tooltip: 'Forward 10s',
                          icon: const Icon(Icons.forward_10,
                              color: Colors.white, size: 24),
                          onPressed: () =>
                              _seekRelative(const Duration(seconds: 10)),
                        ),
                        IconButton(
                          color: hasNext ? Colors.white : Colors.white24,
                          icon: const Icon(Icons.skip_next, size: 26),
                          onPressed: hasNext
                              ? () {
                                  _index++;
                                  _loadCurrent();
                                }
                              : null,
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Playback Options',
                          icon: Text(
                            '${_speed}x',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: widget.accentColor,
                            ),
                          ),
                          onSelected: (v) {
                            if (v == 'speed') _cycleSpeed();
                            if (v == 'loop') _toggleLoop();
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'speed',
                              child: Text('Speed: ${_speed}x (Tap to cycle)'),
                            ),
                            CheckedPopupMenuItem(
                              value: 'loop',
                              checked: _looping,
                              child: const Text('Loop Video'),
                            ),
                          ],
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

