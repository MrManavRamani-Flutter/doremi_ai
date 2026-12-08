import 'dart:io';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

enum MediaViewMode {
  grid2('2-Col Grid', Icons.grid_view),
  grid3('3-Col Grid', Icons.view_module),
  grid4('4-Col Grid', Icons.apps),
  listCompact('Compact List', Icons.view_list),
  detailedCard('Detailed Cards', Icons.view_agenda),
  timelineDate('Date Timeline', Icons.calendar_view_day),
  folderGroup('By Folder', Icons.folder_copy);

  final String label;
  final IconData icon;
  const MediaViewMode(this.label, this.icon);
}

class MediaViewModeBar extends StatelessWidget {
  final MediaViewMode current;
  final ValueChanged<MediaViewMode> onChanged;

  const MediaViewModeBar({
    super.key,
    required this.current,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: MediaViewMode.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, idx) {
          final mode = MediaViewMode.values[idx];
          final active = mode == current;
          return ChoiceChip(
            avatar: Icon(
              mode.icon,
              size: 14,
              color: active ? Colors.white : AppColors.gwenCyan,
            ),
            label: Text(mode.label, style: const TextStyle(fontSize: 11)),
            selected: active,
            onSelected: (_) => onChanged(mode),
          );
        },
      ),
    );
  }
}

class MultiModeItemsView<T> extends StatelessWidget {
  final List<T> items;
  final MediaViewMode mode;
  final String Function(T item) getName;
  final String Function(T item) getPath;
  final String Function(T item) getFormat;
  final int Function(T item) getSize;
  final int Function(T item) getModifiedMs;
  final Widget Function(T item, int index, bool isGrid) leadingBuilder;
  final Widget? Function(T item, int index)? trailingBuilder;
  final void Function(T item, int index) onTap;
  final void Function(T item, int index)? onLongPress;
  final void Function(T item)? onShare;
  final void Function(T item)? onDetails;
  final bool Function(T item)? isHighlighted;

  const MultiModeItemsView({
    super.key,
    required this.items,
    required this.mode,
    required this.getName,
    required this.getPath,
    required this.getFormat,
    required this.getSize,
    required this.getModifiedMs,
    required this.leadingBuilder,
    required this.onTap,
    this.trailingBuilder,
    this.onLongPress,
    this.onShare,
    this.onDetails,
    this.isHighlighted,
  });

  String _fmtDate(int ms) {
    if (ms <= 0) return 'Unknown date';
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return 'Today';
    }
    final yest = now.subtract(const Duration(days: 1));
    if (dt.year == yest.year && dt.month == yest.month && dt.day == yest.day) {
      return 'Yesterday';
    }
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  String _fmtDateTime(int ms) {
    if (ms <= 0) return '-';
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  String _fmtSize(int bytes) {
    if (bytes <= 0) return '-';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String _parentFolder(String path) {
    try {
      final parent = File(path).parent.path;
      final segs = parent.split('/').where((s) => s.isNotEmpty).toList();
      return segs.isEmpty ? 'Storage' : segs.last;
    } catch (_) {
      return 'Storage';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (mode == MediaViewMode.grid2 ||
        mode == MediaViewMode.grid3 ||
        mode == MediaViewMode.grid4) {
      final cols = mode == MediaViewMode.grid2
          ? 2
          : mode == MediaViewMode.grid3
              ? 3
              : 4;
      final aspect = mode == MediaViewMode.grid2
          ? 0.88
          : mode == MediaViewMode.grid3
              ? 0.92
              : 0.95;

      return GridView.builder(
        padding: const EdgeInsets.all(10),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: aspect,
        ),
        itemCount: items.length,
        itemBuilder: (context, idx) {
          final item = items[idx];
          final name = getName(item);
          final fmt = getFormat(item);
          final highlighted = isHighlighted?.call(item) == true;
          return GestureDetector(
            onTap: () => onTap(item, idx),
            onLongPress: onLongPress != null ? () => onLongPress!(item, idx) : null,
            child: Container(
              decoration: BoxDecoration(
                color: highlighted
                    ? AppColors.gwenPink.withValues(alpha: 0.16)
                    : Theme.of(context).cardTheme.color,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: highlighted
                      ? AppColors.gwenPink
                      : Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: leadingBuilder(item, idx, true),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(6, 12, 6, 5),
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(10)),
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.85),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: cols >= 4 ? 9.5 : 11,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (cols <= 3 && fmt.isNotEmpty)
                            Text(
                              '$fmt • ${_fmtSize(getSize(item))}',
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 9.5,
                                color: AppColors.gwenCyan,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (fmt.isNotEmpty)
                    Positioned(
                      top: 4,
                      left: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          fmt,
                          style: const TextStyle(
                              fontSize: 9,
                              color: AppColors.gwenCyan,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  if (onDetails != null)
                    Positioned(
                      top: 3,
                      right: 3,
                      child: InkWell(
                        onTap: () => onDetails!(item),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(Icons.info_outline,
                              size: 13, color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    }

    if (mode == MediaViewMode.detailedCard) {
      return ListView.builder(
        padding: const EdgeInsets.all(10),
        itemCount: items.length,
        itemBuilder: (context, idx) {
          final item = items[idx];
          final name = getName(item);
          final path = getPath(item);
          final fmt = getFormat(item);
          final size = getSize(item);
          final mod = getModifiedMs(item);
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onTap(item, idx),
              onLongPress:
                  onLongPress != null ? () => onLongPress!(item, idx) : null,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: leadingBuilder(item, idx, false),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5)),
                              const SizedBox(height: 2),
                              Text(
                                '${fmt.isEmpty ? 'FILE' : fmt} • ${_fmtSize(size)} • ${_fmtDateTime(mod)}',
                                style: const TextStyle(
                                    fontSize: 11, color: AppColors.gwenCyan),
                              ),
                              Text(
                                'Folder: ${_parentFolder(path)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 10.5, color: Colors.white54),
                              ),
                            ],
                          ),
                        ),
                        if (onShare != null)
                          IconButton(
                            tooltip: 'Share',
                            icon: const Icon(Icons.share,
                                size: 19, color: AppColors.gwenEmerald),
                            onPressed: () => onShare!(item),
                          ),
                        if (onDetails != null)
                          IconButton(
                            tooltip: 'Details',
                            icon: const Icon(Icons.info_outline,
                                size: 19, color: AppColors.gwenCyan),
                            onPressed: () => onDetails!(item),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    if (mode == MediaViewMode.timelineDate || mode == MediaViewMode.folderGroup) {
      final groups = <String, List<MapEntry<int, T>>>{};
      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        final key = mode == MediaViewMode.timelineDate
            ? _fmtDate(getModifiedMs(item))
            : _parentFolder(getPath(item));
        groups.putIfAbsent(key, () => []).add(MapEntry(i, item));
      }
      final flatRows = <dynamic>[];
      for (final g in groups.entries) {
        flatRows.add('${g.key} (${g.value.length})');
        flatRows.addAll(g.value);
      }

      return ListView.builder(
        itemCount: flatRows.length,
        itemBuilder: (context, rowIdx) {
          final row = flatRows[rowIdx];
          if (row is String) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              color: Colors.white.withValues(alpha: 0.05),
              child: Text(
                row,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gwenPink,
                ),
              ),
            );
          }
          final entry = row as MapEntry<int, T>;
          return _buildCompactTile(context, entry.value, entry.key);
        },
      );
    }

    // Default: MediaViewMode.listCompact
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, idx) => _buildCompactTile(context, items[idx], idx),
    );
  }

  Widget _buildCompactTile(BuildContext context, T item, int idx) {
    final name = getName(item);
    final fmt = getFormat(item);
    final size = getSize(item);
    final mod = getModifiedMs(item);
    final highlighted = isHighlighted?.call(item) == true;
    final customTrailing = trailingBuilder?.call(item, idx);

    return ListTile(
      tileColor:
          highlighted ? AppColors.gwenPink.withValues(alpha: 0.16) : null,
      leading: SizedBox(
        width: 44,
        height: 44,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: leadingBuilder(item, idx, false),
        ),
      ),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${fmt.isEmpty ? 'FOLDER' : fmt} • ${_fmtSize(size)} • ${_fmtDateTime(mod)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11, color: Colors.white60),
      ),
      trailing: customTrailing ??
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onShare != null)
                IconButton(
                  tooltip: 'Share',
                  icon: const Icon(Icons.share,
                      size: 18, color: AppColors.gwenEmerald),
                  onPressed: () => onShare!(item),
                ),
              if (onDetails != null)
                IconButton(
                  tooltip: 'Details',
                  icon: const Icon(Icons.info_outline,
                      size: 18, color: AppColors.gwenCyan),
                  onPressed: () => onDetails!(item),
                ),
            ],
          ),
      onTap: () => onTap(item, idx),
      onLongPress: onLongPress != null ? () => onLongPress!(item, idx) : null,
    );
  }
}

