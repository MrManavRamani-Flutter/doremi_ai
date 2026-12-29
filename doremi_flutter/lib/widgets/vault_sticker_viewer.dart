import "dart:io";
import "package:flutter/material.dart";
import "vault_video_thumbnail.dart";

enum _StickerBg { checkerboard, dark, light }

/// Dedicated Sticker & GIF preview viewer with checkerboard/dark/light background,
/// swipe pagination, pinch-to-zoom, animated WebP/GIF playback, share & delete.
class VaultStickerViewerScreen extends StatefulWidget {
  final List<VaultMediaDescriptor> items;
  final int initialIndex;
  final String title;
  final Color accentColor;
  final void Function(VaultMediaDescriptor item) onShare;
  final void Function(VaultMediaDescriptor item) onExternal;
  final Future<bool> Function(VaultMediaDescriptor item) onDelete;

  const VaultStickerViewerScreen({
    super.key,
    required this.items,
    required this.initialIndex,
    this.title = 'Sticker Preview',
    this.accentColor = const Color(0xFF25D366),
    required this.onShare,
    required this.onExternal,
    required this.onDelete,
  });

  @override
  State<VaultStickerViewerScreen> createState() =>
      _VaultStickerViewerScreenState();
}

class _VaultStickerViewerScreenState extends State<VaultStickerViewerScreen> {
  late final PageController _pageCtrl;
  late List<VaultMediaDescriptor> _items;
  late int _index;
  _StickerBg _bg = _StickerBg.checkerboard;

  VaultMediaDescriptor get _current => _items[_index];

  @override
  void initState() {
    super.initState();
    _items = List<VaultMediaDescriptor>.from(widget.items);
    _index = widget.initialIndex.clamp(0, _items.length - 1);
    _pageCtrl = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _cycleBg() {
    setState(() {
      _bg = _StickerBg.values[(_bg.index + 1) % _StickerBg.values.length];
    });
  }

  Widget _buildStage(VaultMediaDescriptor item) {
    final bgColor = switch (_bg) {
      _StickerBg.dark => const Color(0xFF0E1117),
      _StickerBg.light => const Color(0xFFF5F6F8),
      _StickerBg.checkerboard => const Color(0xFF1F242D),
    };

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_bg == _StickerBg.checkerboard)
            const CustomPaint(painter: _CheckerboardPainter()),
          InteractiveViewer(
            minScale: 0.8,
            maxScale: 6.0,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Image.file(
                  File(item.vaultPath),
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, _, _) => const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.broken_image_outlined,
                          size: 48, color: Colors.white54),
                      SizedBox(height: 8),
                      Text(
                        'Cannot preview this file',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = _current;
    final bgLabel = switch (_bg) {
      _StickerBg.checkerboard => 'Grid',
      _StickerBg.dark => 'Dark',
      _StickerBg.light => 'Light',
    };

    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Text(
              '${_index + 1} / ${_items.length} • ${VaultMediaDescriptor.formatBytes(item.size)} • ${item.ext.toUpperCase()}',
              style: const TextStyle(fontSize: 11, color: Colors.white60),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Background: $bgLabel',
            icon: Icon(
              _bg == _StickerBg.light
                  ? Icons.light_mode
                  : _bg == _StickerBg.dark
                      ? Icons.dark_mode
                      : Icons.grid_4x4,
            ),
            onPressed: _cycleBg,
          ),
          IconButton(
            tooltip: 'Open externally',
            icon: const Icon(Icons.open_in_new),
            onPressed: () => widget.onExternal(item),
          ),
          IconButton(
            tooltip: 'Share',
            icon: const Icon(Icons.share),
            onPressed: () => widget.onShare(item),
          ),
          IconButton(
            tooltip: 'Delete from Vault',
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            onPressed: () async {
              final deleted = await widget.onDelete(item);
              if (deleted && context.mounted) {
                Navigator.of(context).pop(true);
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageCtrl,
              itemCount: _items.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, idx) => _buildStage(_items[idx]),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (!item.sourceExists)
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Kept safe • Removed from app',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Colors.amber,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      Text(
                        item.folderLabel,
                        style: const TextStyle(
                            fontSize: 11.5, color: Colors.white60),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.palette_outlined, size: 17),
                        label: Text('BG: $bgLabel'),
                        onPressed: _cycleBg,
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: widget.accentColor,
                          foregroundColor: Colors.black,
                        ),
                        icon: const Icon(Icons.share, size: 17),
                        label: const Text('Share'),
                        onPressed: () => widget.onShare(item),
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

class _CheckerboardPainter extends CustomPainter {
  const _CheckerboardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 18.0;
    final dark = Paint()..color = const Color(0xFF1E232B);
    final light = Paint()..color = const Color(0xFF2B313C);
    canvas.drawRect(Offset.zero & size, dark);
    final rows = (size.height / cell).ceil();
    final cols = (size.width / cell).ceil();
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        if ((r + c) % 2 == 0) {
          canvas.drawRect(Rect.fromLTWH(c * cell, r * cell, cell, cell), light);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Original-resolution hardware video player with smooth 1x–8x pinch/double-tap
/// zoom, landscape rotation, speed, mute, loop, ±10s seek, and codec fallback.
