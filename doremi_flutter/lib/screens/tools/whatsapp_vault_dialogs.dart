part of "whatsapp_vault_screen.dart";

extension _WaVaultDialogsExt on _WhatsAppVaultScreenState {
  Future<void> _showSourcesDialog() async {
    await _vault.refreshSourcesAndStatus();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Row(
            children: [
              WhatsAppIcon(size: 24),
              SizedBox(width: 10),
              Text('WhatsApp Folders', style: TextStyle(fontSize: 17)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Primary Path (Always Synced):',
                  style: TextStyle(fontSize: 12, color: AppColors.gwenCyan),
                ),
                const SizedBox(height: 4),
                const SelectableText(
                  WhatsAppVaultService.primaryWhatsAppPath,
                  style: TextStyle(fontSize: 11.5, fontFamily: 'monospace'),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include Legacy WhatsApp',
                      style: TextStyle(fontSize: 13)),
                  subtitle: const Text('/storage/emulated/0/WhatsApp',
                      style: TextStyle(fontSize: 11)),
                  value: _vault.includeLegacy,
                  onChanged: (v) async {
                    await _vault.setIncludeLegacy(v);
                    setLocal(() {});
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include WhatsApp Business',
                      style: TextStyle(fontSize: 13)),
                  subtitle: const Text('Android/media/com.whatsapp.w4b',
                      style: TextStyle(fontSize: 11)),
                  value: _vault.includeBusiness,
                  onChanged: (v) async {
                    await _vault.setIncludeBusiness(v);
                    setLocal(() {});
                  },
                ),
                const Divider(),
                const Text(
                  'Detected on this phone:',
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
                const SizedBox(height: 6),
                if (_vault.sources.isEmpty)
                  const Text('Grant All Files Access to detect folders.',
                      style: TextStyle(fontSize: 11.5, color: Colors.white54))
                else
                  ..._vault.sources.map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Icon(
                            s.exists
                                ? (s.readable
                                    ? Icons.check_circle
                                    : Icons.lock)
                                : Icons.cancel_outlined,
                            size: 16,
                            color: s.exists
                                ? (s.readable
                                    ? WhatsAppIcon.brandGreen
                                    : Colors.amber)
                                : Colors.white38,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${s.label} (${s.exists ? (s.readable ? "Ready" : "Locked") : "Not Found"})',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                _vault.startSync();
              },
              child: const Text('Sync Now'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showStorageInfoDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('App Vault Storage'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Every WhatsApp file (Statuses, Profile Pics, Stickers, Images, Videos, Audio, Docs, Databases, Backups) is copied permanently into private app storage:',
              style: TextStyle(fontSize: 12.5, color: Colors.white70),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                _vault.vaultPath.isEmpty
                    ? 'Internal App Documents/whatsapp_vault'
                    : _vault.vaultPath,
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '• Total stored files: ${_vault.items.length}\n'
              '• Total space used: ${WhatsAppVaultService.formatBytes(_vault.totalBytes)}\n'
              '• Kept after WA deletion: ${_vault.removedFromWaCount}\n'
              '• Deleted skip list: ${_vault.tombstoneCount}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showItemDetailsSheet(
    WhatsAppVaultItem item,
    List<WhatsAppVaultItem> visible,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _themeMgr.current.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final statusColor = !item.sourceExists
            ? Colors.amber
            : WhatsAppIcon.brandGreen;
        final statusLabel = item.isReplacedHistory
            ? 'Preserved old version (replaced on WhatsApp)'
            : !item.sourceExists
                ? 'Safe in App (Removed from WhatsApp)'
                : 'Synced with WhatsApp';

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildThumbnail(item, size: 52),
                    const SizedBox(width: 12),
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                fontSize: 11,
                                color: statusColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _detailRow('Category', item.primaryCategory.label),
                if (item.originalName.isNotEmpty && item.originalName != item.name)
                  _detailRow('Original File', item.originalName),
                _detailRow('WA Folder', item.folderPath.isEmpty ? 'WhatsApp Root' : item.folderPath),
                _detailRow('File Size', WhatsAppVaultService.formatBytes(item.size)),
                _detailRow(
                  'Format',
                  item.detectedFromMagic
                      ? '.${item.ext.toUpperCase()} (auto-detected from .${item.rawExt.isEmpty ? "raw" : item.rawExt})'
                      : item.ext.isEmpty
                          ? 'FILE'
                          : '.${item.ext.toUpperCase()}',
                ),
                _detailRow('WA Modified', WhatsAppVaultService.formatDateTime(item.sourceModifiedMs)),
                _detailRow('Saved in App', WhatsAppVaultService.formatDateTime(item.savedAtMs)),
                if (item.sha256.isNotEmpty)
                  _detailRow('SHA-256', '${item.sha256.substring(0, item.sha256.length.clamp(0, 16))}…'),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: WhatsAppIcon.brandGreen,
                        foregroundColor: Colors.black,
                      ),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('Open'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openItem(item, visible);
                      },
                    ),
                    FilledButton.tonalIcon(
                      icon: const Icon(Icons.share, size: 18),
                      label: const Text('Share'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _vault.shareItem(item);
                      },
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.info_outline, size: 18),
                      label: const Text('File Info'),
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
                        side: const BorderSide(color: Colors.redAccent),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Delete from Vault'),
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
        );
      },
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.white54),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

}
