import 'package:flutter/material.dart';
import 'common_ui.dart';

class VaultTrashEntry {
  final String id;
  final String name;
  final String sourceLabel;
  final String ext;
  final int size;
  final int deletedAtMs;

  const VaultTrashEntry({
    required this.id,
    required this.name,
    required this.sourceLabel,
    required this.ext,
    required this.size,
    required this.deletedAtMs,
  });

  factory VaultTrashEntry.fromMap(Map<String, dynamic> m) => VaultTrashEntry(
        id: m['id']?.toString() ?? '',
        name: m['name']?.toString() ?? '',
        sourceLabel: m['sourceLabel']?.toString() ?? '',
        ext: (m['ext']?.toString() ?? '').toLowerCase(),
        size: (m['size'] as num?)?.toInt() ?? 0,
        deletedAtMs: (m['deletedAtMs'] as num?)?.toInt() ?? 0,
      );
}

String _fmtBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

String _fmtAgo(int ms) {
  if (ms <= 0) return '';
  final diff = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inHours < 1) return '${diff.inMinutes}m ago';
  if (diff.inDays < 1) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}

/// Reusable 30-day soft-delete Vault Trash modal sheet for WhatsApp, Telegram & Snapchat.
Future<void> showVaultTrashSheet(
  BuildContext context, {
  required String vaultTitle,
  required Color accentColor,
  required Future<List<VaultTrashEntry>> Function() loadTrash,
  required Future<int> Function(List<String> ids) onRestore,
  required Future<({int deletedCount, int freedBytes})> Function(List<String>? ids) onEmpty,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => _VaultTrashSheetBody(
      vaultTitle: vaultTitle,
      accentColor: accentColor,
      loadTrash: loadTrash,
      onRestore: onRestore,
      onEmpty: onEmpty,
    ),
  );
}

class _VaultTrashSheetBody extends StatefulWidget {
  final String vaultTitle;
  final Color accentColor;
  final Future<List<VaultTrashEntry>> Function() loadTrash;
  final Future<int> Function(List<String> ids) onRestore;
  final Future<({int deletedCount, int freedBytes})> Function(List<String>? ids) onEmpty;

  const _VaultTrashSheetBody({
    required this.vaultTitle,
    required this.accentColor,
    required this.loadTrash,
    required this.onRestore,
    required this.onEmpty,
  });

  @override
  State<_VaultTrashSheetBody> createState() => _VaultTrashSheetBodyState();
}

class _VaultTrashSheetBodyState extends State<_VaultTrashSheetBody> {
  List<VaultTrashEntry> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    final list = await widget.loadTrash();
    if (mounted) {
      setState(() {
        _items = list;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalBytes = _items.fold<int>(0, (s, e) => s + e.size);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.restore_from_trash, color: widget.accentColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.vaultTitle} Trash',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'Auto-clears after 30 days • ${_items.length} items (${_fmtBytes(totalBytes)})',
                          style: const TextStyle(fontSize: 11.5, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                  if (_items.isNotEmpty)
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                      onPressed: () async {
                        final ok = await AppUi.confirmDialog(
                          context,
                          title: 'Empty Trash?',
                          message:
                              'Permanently delete ${_items.length} item(s) (${_fmtBytes(totalBytes)})? This cannot be undone.',
                          confirmText: 'Empty',
                          isDestructive: true,
                        );
                        if (!ok || !mounted) return;
                        final res = await widget.onEmpty(null);
                        if (!context.mounted) return;
                        AppUi.showSnack(
                          context,
                          'Permanently deleted ${res.deletedCount} item(s) • Freed ${_fmtBytes(res.freedBytes)}',
                        );
                        await _reload();
                      },
                      child: const Text('Empty'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(
                      'Trash is empty. Deleted items stay recoverable here for 30 days.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: Colors.white54),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, idx) {
                      final entry = _items[idx];
                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                        title: Text(
                          entry.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${_fmtBytes(entry.size)} • Deleted ${_fmtAgo(entry.deletedAtMs)}',
                          style: const TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Restore',
                              icon: Icon(Icons.restore, color: widget.accentColor, size: 20),
                              onPressed: () async {
                                await widget.onRestore([entry.id]);
                                if (!context.mounted) return;
                                AppUi.showSnack(context, 'Restored ${entry.name}');
                                await _reload();
                              },
                            ),
                            IconButton(
                              tooltip: 'Delete Permanently',
                              icon: const Icon(Icons.delete_forever,
                                  color: Colors.redAccent, size: 20),
                              onPressed: () async {
                                final ok = await AppUi.confirmDialog(
                                  context,
                                  title: 'Delete Permanently?',
                                  message: 'Remove "${entry.name}" forever?',
                                  confirmText: 'Delete',
                                  isDestructive: true,
                                );
                                if (!ok || !mounted) return;
                                await widget.onEmpty([entry.id]);
                                await _reload();
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

