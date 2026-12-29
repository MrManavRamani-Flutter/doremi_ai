part of "social_vault_screen.dart";

extension _SocialVaultDialogsExt on _SocialVaultScreenState {
  void _showItemDetailsSheet(
    SocialVaultItem item,
    List<SocialVaultItem> visible,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _themeMgr.current.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: _buildThumbnail(item, size: 54),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          !item.sourceExists
                              ? 'Safe in App • Removed from $_appName'
                              : item.sourceLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: !item.sourceExists ? Colors.amber : _accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _detailRow('Type', item.primaryCategory.label),
              _detailRow('Folder', item.sourceLabel),
              _detailRow('Size', SocialVaultService.formatBytes(item.size)),
              _detailRow('Format', item.ext.isEmpty ? 'FILE' : '.${item.ext.toUpperCase()}'),
              _detailRow('Modified', SocialVaultService.formatDateTime(item.sourceModifiedMs)),
              _detailRow('Saved', SocialVaultService.formatDateTime(item.savedAtMs)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: _accentFg,
                    ),
                    icon: const Icon(Icons.open_in_new, size: 17),
                    label: const Text('Open'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openItem(item, visible);
                    },
                  ),
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.share, size: 17),
                    label: const Text('Share'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _vault.shareItem(item);
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.info_outline, size: 17),
                    label: const Text('Info'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              FileDetailsScreen(filePath: item.vaultPath),
                        ),
                      );
                    },
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: BorderSide(
                          color: Colors.redAccent.withValues(alpha: 0.6)),
                    ),
                    icon: const Icon(Icons.delete_outline, size: 17),
                    label: const Text('Delete'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _confirmDeleteItems([item]);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 72,
              child: Text(k,
                  style: const TextStyle(fontSize: 12, color: Colors.white54)),
            ),
            Expanded(child: Text(v, style: const TextStyle(fontSize: 12))),
          ],
        ),
      );

  Future<void> _showSourcesDialog() async {
    await _vault.refreshSourcesAndStatus();
    if (!mounted) return;
    final targetApp = _isSnap ? 'snapchat' : 'telegram';
    final found = _vault.sources
        .where((s) => s.app == targetApp && s.exists)
        .toList();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            _brandIcon(24),
            const SizedBox(width: 10),
            Expanded(
              child: Text('$_appName Folder Paths',
                  style: const TextStyle(fontSize: 16)),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (found.isEmpty)
                Text(
                  'No $_appName folders detected yet. Grant All Files Access and sync.',
                  style: const TextStyle(fontSize: 12.5, color: Colors.white70),
                )
              else
                ...found.map(
                  (s) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${s.label} (${s.itemCount} items)',
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        SelectableText(
                          s.path,
                          style: const TextStyle(
                              fontSize: 10.5,
                              color: Colors.white60,
                              fontFamily: 'monospace'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_isSnap) ...[
                const Divider(height: 18),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _accent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'All on-phone Snapchat files (Xender backup, DCIM, Instagram, Restored & Screenshots) are auto-synced here.\n\nFor cloud-only Memories: Snapchat → Memories → Export → Camera Roll, then tap Sync.',
                    style: TextStyle(fontSize: 11.5, color: Colors.white70),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (_isSnap)
            TextButton.icon(
              icon: const Icon(Icons.folder_zip, size: 16),
              label: const Text('Open ZIP'),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        const FileDocReaderScreen(initialMode: 'zip'),
                  ),
                );
              },
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: _accentFg,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _vault.startSync(targetApp: _appKey);
            },
            child: const Text('Sync Now'),
          ),
        ],
      ),
    );
  }

}
