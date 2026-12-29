import "dart:collection";
import "package:flutter/material.dart";
import "package:flutter/services.dart";

class VaultMediaDescriptor {
  final String id;
  final String name;
  final String vaultPath;
  final String ext;
  final int size;
  final String folderLabel;
  final bool sourceExists;

  const VaultMediaDescriptor({
    required this.id,
    required this.name,
    required this.vaultPath,
    required this.ext,
    required this.size,
    required this.folderLabel,
    required this.sourceExists,
  });

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

/// Concurrency-limited (max 2) + cancel-on-dispose + memory-cached video frame
/// thumbnail widget backed by MainActivity's disk-cached `getVideoThumbnail`.
class VaultVideoThumbnail extends StatefulWidget {
  final String vaultPath;
  final double size;
  final Widget fallback;

  const VaultVideoThumbnail({
    super.key,
    required this.vaultPath,
    required this.size,
    required this.fallback,
  });

  @override
  State<VaultVideoThumbnail> createState() => _VaultVideoThumbnailState();
}

class _ThumbJob {
  final String path;
  final void Function(Uint8List? bytes) onDone;
  bool cancelled = false;
  _ThumbJob(this.path, this.onDone);
}

class _VaultVideoThumbnailState extends State<VaultVideoThumbnail> {
  static const _deviceChannel = MethodChannel('com.doremi.doremi_flutter/device');
  static final Map<String, Uint8List?> _memCache = {};
  static const int _maxMemEntries = 220;
  static const int _maxConcurrent = 2;
  static final Queue<_ThumbJob> _queue = Queue<_ThumbJob>();
  static int _active = 0;

  Uint8List? _bytes;
  bool _loaded = false;
  _ThumbJob? _job;

  @override
  void initState() {
    super.initState();
    _scheduleLoad();
  }

  @override
  void didUpdateWidget(covariant VaultVideoThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vaultPath != widget.vaultPath) {
      _job?.cancelled = true;
      _bytes = null;
      _loaded = false;
      _scheduleLoad();
    }
  }

  @override
  void dispose() {
    _job?.cancelled = true;
    super.dispose();
  }

  void _scheduleLoad() {
    final path = widget.vaultPath;
    if (_memCache.containsKey(path)) {
      _bytes = _memCache[path];
      _loaded = true;
      return;
    }
    final job = _ThumbJob(path, (data) {
      if (!mounted || widget.vaultPath != path) return;
      setState(() {
        _bytes = data;
        _loaded = true;
      });
    });
    _job = job;
    _queue.addLast(job);
    _pumpQueue();
  }

  static void _pumpQueue() {
    while (_active < _maxConcurrent && _queue.isNotEmpty) {
      final next = _queue.removeFirst();
      if (next.cancelled) continue;
      if (_memCache.containsKey(next.path)) {
        next.onDone(_memCache[next.path]);
        continue;
      }
      _active++;
      _deviceChannel
          .invokeMethod<Uint8List>('getVideoThumbnail', {'path': next.path})
          .then((data) {
        if (_memCache.length >= _maxMemEntries) {
          _memCache.remove(_memCache.keys.first);
        }
        _memCache[next.path] = data;
        if (!next.cancelled) next.onDone(data);
      }).catchError((_) {
        if (!next.cancelled) next.onDone(null);
      }).whenComplete(() {
        _active--;
        _pumpQueue();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loaded && _bytes != null && _bytes!.isNotEmpty) {
      return Image.memory(
        _bytes!,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => widget.fallback,
      );
    }
    return Container(
      width: widget.size,
      height: widget.size,
      color: Colors.black38,
      alignment: Alignment.center,
      child: widget.fallback,
    );
  }
}

