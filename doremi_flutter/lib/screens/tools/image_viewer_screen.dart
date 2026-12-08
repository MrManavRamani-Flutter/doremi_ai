import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_ui.dart';
import 'file_details_screen.dart';

class ImageViewerScreen extends StatefulWidget {
  final String imagePath;
  final List<String>? galleryPaths;
  final int initialIndex;

  const ImageViewerScreen({
    super.key,
    required this.imagePath,
    this.galleryPaths,
    this.initialIndex = 0,
  });

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> {
  static const double _minScale = 0.25;
  static const double _maxScale = 100.0;

  late final List<String> _paths;
  late int _index;
  final TransformationController _txCtrl = TransformationController();
  double _currentScale = 1.0;
  bool _showHud = true;
  bool _rawPixelFilter = false;
  Offset? _doubleTapPos;
  int? _imgWidth;
  int? _imgHeight;
  int? _fileBytes;

  String get _currentPath => _paths[_index];

  @override
  void initState() {
    super.initState();
    final rawList = widget.galleryPaths;
    if (rawList != null && rawList.isNotEmpty) {
      _paths = List<String>.from(rawList);
      _index = widget.initialIndex.clamp(0, _paths.length - 1);
    } else {
      _paths = [widget.imagePath];
      _index = 0;
    }
    _txCtrl.addListener(_onTransformChanged);
    _loadImageMetadata();
  }

  @override
  void dispose() {
    _txCtrl.removeListener(_onTransformChanged);
    _txCtrl.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final s = _txCtrl.value.getMaxScaleOnAxis();
    if ((s - _currentScale).abs() > 0.01 && mounted) {
      setState(() => _currentScale = s);
    }
  }

  Future<void> _loadImageMetadata() async {
    setState(() {
      _imgWidth = null;
      _imgHeight = null;
      _fileBytes = null;
    });
    try {
      final f = File(_currentPath);
      if (!await f.exists()) return;
      final st = await f.stat();
      if (mounted) {
        setState(() => _fileBytes = st.size);
      }
      final stream = FileImage(f).resolve(ImageConfiguration.empty);
      late ImageStreamListener listener;
      listener = ImageStreamListener(
        (ImageInfo info, bool _) {
          if (mounted) {
            setState(() {
              _imgWidth = info.image.width;
              _imgHeight = info.image.height;
            });
          }
          stream.removeListener(listener);
        },
        onError: (_, _) => stream.removeListener(listener),
      );
      stream.addListener(listener);
    } catch (_) {}
  }

  void _zoomToScale(double targetScale, Offset focalPoint) {
    final current = _txCtrl.value.getMaxScaleOnAxis();
    final clamped = targetScale.clamp(_minScale, _maxScale);
    final factor = clamped / current;
    if ((factor - 1.0).abs() < 0.001) return;

    final next = Matrix4.translationValues(focalPoint.dx, focalPoint.dy, 0)
      ..multiply(Matrix4.diagonal3Values(factor, factor, 1))
      ..multiply(Matrix4.translationValues(-focalPoint.dx, -focalPoint.dy, 0))
      ..multiply(_txCtrl.value);
    _txCtrl.value = next;
  }

  void _zoomByFactor(double factor, Size viewport) {
    final current = _txCtrl.value.getMaxScaleOnAxis();
    _zoomToScale(
      current * factor,
      Offset(viewport.width / 2, viewport.height / 2),
    );
  }

  void _resetZoom() {
    _txCtrl.value = Matrix4.identity();
  }

  void _handleDoubleTap() {
    if (_currentScale > 1.08) {
      _resetZoom();
    } else if (_doubleTapPos != null) {
      _zoomToScale(4.0, _doubleTapPos!);
    }
  }

  void _stepImage(int delta) {
    final next = (_index + delta).clamp(0, _paths.length - 1);
    if (next == _index) return;
    _txCtrl.value = Matrix4.identity();
    setState(() {
      _index = next;
      _currentScale = 1.0;
    });
    _loadImageMetadata();
  }

  String _fmtSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final file = File(_currentPath);
    final name = file.uri.pathSegments.where((s) => s.isNotEmpty).last;
    final zoomPct = (_currentScale * 100).round();

    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = constraints.biggest;
          return Stack(
            children: [
              // 1. Full Native-Resolution Lossless Interactive Viewer
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => setState(() => _showHud = !_showHud),
                  onDoubleTapDown: (d) => _doubleTapPos = d.localPosition,
                  onDoubleTap: _handleDoubleTap,
                  child: InteractiveViewer(
                    transformationController: _txCtrl,
                    panEnabled: true,
                    scaleEnabled: true,
                    panAxis: PanAxis.free,
                    boundaryMargin: const EdgeInsets.all(double.infinity),
                    minScale: _minScale,
                    maxScale: _maxScale,
                    child: SizedBox(
                      width: viewport.width,
                      height: viewport.height,
                      child: Image.file(
                        file,
                        fit: BoxFit.contain,
                        // NEVER set cacheWidth/cacheHeight: preserves 100% original clarity
                        filterQuality: _rawPixelFilter
                            ? FilterQuality.none
                            : FilterQuality.high,
                        isAntiAlias: true,
                        gaplessPlayback: true,
                        errorBuilder: (_, e, _) => Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.broken_image,
                                  size: 56, color: Colors.redAccent),
                              const SizedBox(height: 10),
                              Text('Cannot load image:\n$e',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white70)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 2. Top Metadata & Navigation Bar
              if (_showHud)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.85),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    padding: EdgeInsets.only(
                      top: MediaQuery.of(context).padding.top + 4,
                      left: 6,
                      right: 8,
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
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                [
                                  if (_imgWidth != null && _imgHeight != null)
                                    '$_imgWidth × $_imgHeight px',
                                  if (_fileBytes != null) _fmtSize(_fileBytes!),
                                  'Zoom $zoomPct%',
                                  if (_paths.length > 1)
                                    '${_index + 1}/${_paths.length}',
                                ].join(' • '),
                                style: const TextStyle(
                                  color: AppColors.gwenCyan,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: _rawPixelFilter
                              ? 'Sharp Raw Pixels (Active)'
                              : 'Smooth HD Filter (Tap for Raw Pixels)',
                          icon: Icon(
                            _rawPixelFilter ? Icons.grid_on : Icons.hd,
                            color: _rawPixelFilter
                                ? AppColors.gwenEmerald
                                : Colors.white,
                          ),
                          onPressed: () {
                            setState(() => _rawPixelFilter = !_rawPixelFilter);
                            AppUi.showSnack(
                              context,
                              _rawPixelFilter
                                  ? 'Raw Pixel Sharpness ON (zero blur)'
                                  : 'HD High-Quality Clarity ON',
                            );
                          },
                        ),
                        IconButton(
                          tooltip: 'Copy Image Path',
                          icon: const Icon(Icons.copy, color: Colors.white, size: 20),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _currentPath));
                            AppUi.showSnack(context, 'Path copied');
                          },
                        ),
                        IconButton(
                          tooltip: 'Full File Details & Folder',
                          icon: const Icon(Icons.info_outline,
                              color: AppColors.gwenCyan),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    FileDetailsScreen(filePath: _currentPath),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),

              // 3. Bottom Zoom In / Zoom Out / Ultra-Zoom Controls
              if (_showHud)
                Positioned(
                  bottom: MediaQuery.of(context).padding.bottom + 12,
                  left: 14,
                  right: 14,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.gwenCyan.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            if (_paths.length > 1)
                              IconButton(
                                tooltip: 'Previous Image',
                                icon: const Icon(Icons.chevron_left,
                                    color: Colors.white),
                                onPressed:
                                    _index > 0 ? () => _stepImage(-1) : null,
                              ),
                            IconButton.filledTonal(
                              tooltip: 'Zoom Out (-)',
                              icon: const Icon(Icons.zoom_out),
                              onPressed: _currentScale > _minScale
                                  ? () => _zoomByFactor(1 / 1.5, viewport)
                                  : null,
                            ),
                            OutlinedButton(
                              onPressed: _resetZoom,
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Colors.white24),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                              ),
                              child: Text(
                                '$zoomPct%\nReset',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.white),
                              ),
                            ),
                            IconButton.filled(
                              tooltip: 'Zoom In (+)',
                              icon: const Icon(Icons.zoom_in),
                              onPressed: _currentScale < _maxScale
                                  ? () => _zoomByFactor(1.6, viewport)
                                  : null,
                            ),
                            if (_paths.length > 1)
                              IconButton(
                                tooltip: 'Next Image',
                                icon: const Icon(Icons.chevron_right,
                                    color: Colors.white),
                                onPressed: _index + 1 < _paths.length
                                    ? () => _stepImage(1)
                                    : null,
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Text('1x',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.white70)),
                            Expanded(
                              child: Slider(
                                value: (math.log(_currentScale.clamp(1.0, _maxScale)) /
                                        math.log(_maxScale))
                                    .clamp(0.0, 1.0),
                                onChanged: (v) {
                                  final s = math.pow(_maxScale, v).toDouble();
                                  _zoomToScale(
                                    s,
                                    Offset(
                                      viewport.width / 2,
                                      viewport.height / 2,
                                    ),
                                  );
                                },
                              ),
                            ),
                            const Text('100x',
                                style: TextStyle(
                                    fontSize: 11, color: AppColors.gwenCyan)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
