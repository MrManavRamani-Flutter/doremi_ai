part of "whatsapp_vault_screen.dart";

extension _WaVaultSectionsExt on _WhatsAppVaultScreenState {
  Widget _buildSummaryCard() {
    final preset = _themeMgr.current;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 2),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_themeMgr.cardRadius),
        color: preset.surface,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const WhatsAppIcon(size: 38),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_vault.items.length} files stored permanently',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Android/media/com.whatsapp/WhatsApp',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: Colors.white60),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _vault.isSyncing
                      ? Colors.redAccent
                      : WhatsAppIcon.brandGreen,
                  foregroundColor:
                      _vault.isSyncing ? Colors.white : Colors.black,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () {
                  if (_vault.isSyncing) {
                    _vault.cancelSync();
                  } else {
                    _vault.startSync();
                  }
                },
                icon: Icon(
                  _vault.isSyncing ? Icons.stop : Icons.sync,
                  size: 16,
                ),
                label: Text(_vault.isSyncing ? 'Stop' : 'Sync'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _statPill(
                Icons.storage_rounded,
                WhatsAppVaultService.formatBytes(_vault.totalBytes),
                AppColors.gwenCyan,
              ),
              const SizedBox(width: 8),
              _statPill(
                Icons.shield_outlined,
                '${_vault.removedFromWaCount} kept safe',
                Colors.amber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Last: ${WhatsAppVaultService.formatDateTime(_vault.lastSyncMs)}',
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, color: Colors.white60),
                ),
              ),
            ],
          ),
          if (_vault.isSyncing) ...[
            const SizedBox(height: 10),
            const ClipRRect(
              borderRadius: BorderRadius.all(Radius.circular(4)),
              child: LinearProgressIndicator(
                minHeight: 4,
                color: WhatsAppIcon.brandGreen,
                backgroundColor: Colors.white12,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Scanned ${_vault.scanned} • New ${_vault.copied} (${WhatsAppVaultService.formatBytes(_vault.copiedBytes)}) • ${_vault.currentFolder.isEmpty ? "Preparing…" : _vault.currentFolder}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statPill(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreadcrumbBar() {
    final segs = _folderCursor.isEmpty
        ? <String>[]
        : _folderCursor.split('/').where((s) => s.isNotEmpty).toList();
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        children: [
          ActionChip(
            avatar: const Icon(Icons.home, size: 14),
            label: const Text('WhatsApp Root', style: TextStyle(fontSize: 11)),
            onPressed: () => _refresh(() => _folderCursor = ''),
          ),
          for (int i = 0; i < segs.length; i++) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 2),
              child: Icon(Icons.chevron_right, size: 16, color: Colors.white54),
            ),
            ActionChip(
              label: Text(segs[i], style: const TextStyle(fontSize: 11)),
              onPressed: () {
                _refresh(() {
                  _folderCursor = segs.take(i + 1).join('/');
                });
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const WhatsAppIcon(size: 64),
            const SizedBox(height: 16),
            Text(
              _vault.isSyncing
                  ? 'Saving WhatsApp data into app…'
                  : 'Your WhatsApp Vault is Ready',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'All folders under Android/media/com.whatsapp/WhatsApp (Statuses, Profile Pics, Stickers, Photos, Videos, Audio, Documents & Backups) will be saved permanently here.\n\nEven if deleted from WhatsApp, they stay safe in this app until you delete them.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.white70),
            ),
            const SizedBox(height: 18),
            if (!_vault.isSyncing)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: WhatsAppIcon.brandGreen,
                  foregroundColor: Colors.black,
                ),
                onPressed: _vault.hasAllFiles
                    ? _vault.startSync
                    : _vault.openAllFilesSettings,
                icon: Icon(
                  _vault.hasAllFiles ? Icons.sync : Icons.lock_open,
                ),
                label: Text(
                  _vault.hasAllFiles
                      ? 'Backup WhatsApp Now'
                      : 'Grant All Files Access',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSharedFilterBar() {
    final sharedAll =
        _vault.items.where((i) => i.isInShared).toList();
    final viewableCount = sharedAll.where((i) => i.isUseful).length;
    final rawCount = sharedAll.length - viewableCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
      child: Row(
        children: [
          FilterChip(
            avatar: Icon(
              _sharedViewableOnly ? Icons.visibility : Icons.filter_alt_off,
              size: 14,
              color: WhatsAppIcon.brandGreen,
            ),
            label: Text(
              _sharedViewableOnly
                  ? 'Viewable Media ($viewableCount)'
                  : 'All .Shared incl. raw .tmp (${sharedAll.length})',
              style: const TextStyle(fontSize: 11),
            ),
            selected: _sharedViewableOnly,
            onSelected: (v) => _refresh(() => _sharedViewableOnly = v),
          ),
          const SizedBox(width: 8),
          if (rawCount > 0)
            Expanded(
              child: Text(
                '$rawCount raw .tmp hidden',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10.5, color: Colors.white54),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCoreFoldersStatusCard() {
    final visitedByLower = <String, VisitedFolderInfo>{
      for (final vf in _vault.visitedFolders) vf.name.toLowerCase(): vf,
    };
    const meta = {
      '.Shared': ('Shared cache (.tmp & recovered media)', Icons.folder_copy),
      '.StickerThumbs': ('Sticker thumbnails', Icons.sticky_note_2),
      '.Thumbs': ('Media thumbnails', Icons.photo_size_select_actual),
      'Backups': ('WhatsApp backup files', Icons.backup),
      'Media': ('Statuses, Profile Pics, Stickers, Photos, Videos, Audio, Docs', Icons.perm_media),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                WhatsAppIcon(size: 18),
                SizedBox(width: 8),
                Text(
                  'All 5 WhatsApp Folders Status',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ...WhatsAppVaultService.coreFolderNames.map((canon) {
              final vf = visitedByLower[canon.toLowerCase()];
              final storedItems = _vault.items
                  .where((i) => i.topFolder.toLowerCase() == canon.toLowerCase())
                  .toList();
              final usefulCount = storedItems.where((i) => i.isUseful).length;
              final storedBytes =
                  storedItems.fold<int>(0, (s, e) => s + e.size);
              final (desc, icon) = meta[canon] ?? ('WhatsApp folder', Icons.folder);
              final visited = vf?.visited == true;
              final exists = vf?.exists == true;

              final badgeColor = storedItems.isNotEmpty
                  ? WhatsAppIcon.brandGreen
                  : visited
                      ? AppColors.gwenCyan
                      : Colors.white38;
              final badgeText = storedItems.isNotEmpty
                  ? '${storedItems.length} saved'
                  : visited
                      ? 'Visited (0)'
                      : (vf != null && !exists ? 'Not found' : 'Not synced');

              return ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                leading: Icon(icon, size: 19, color: badgeColor),
                title: Text(
                  vf?.actualName ?? canon,
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  storedItems.isNotEmpty
                      ? '$usefulCount useful • ${WhatsAppVaultService.formatBytes(storedBytes)} — $desc'
                      : desc,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5),
                ),
                trailing: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 10,
                      color: badgeColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                onTap: () {
                  final target = vf?.actualName ??
                      storedItems.firstOrNull?.topFolder ??
                      canon;
                  _refresh(() => _folderCursor = target);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildFolderBrowser(
    List<_FolderSummary> folders,
    List<WhatsAppVaultItem> directFiles,
  ) {
    final showCoreCard = _folderCursor.isEmpty;
    if (!showCoreCard && folders.isEmpty && directFiles.isEmpty) {
      return const Center(
        child: Text(
          'No folders or files here.',
          style: TextStyle(color: Colors.white60),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
      children: [
        if (showCoreCard) _buildCoreFoldersStatusCard(),
        if (_folderCursor.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.arrow_upward, color: AppColors.gwenCyan),
              title: const Text('Up One Folder'),
              onTap: () {
                final idx = _folderCursor.lastIndexOf('/');
                _refresh(() {
                  _folderCursor = idx <= 0 ? '' : _folderCursor.substring(0, idx);
                });
              },
            ),
          ),
        ...folders.map(
          (f) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor:
                    WhatsAppIcon.brandGreen.withValues(alpha: 0.16),
                child: Icon(
                  f.name.startsWith('.')
                      ? Icons.folder_special
                      : Icons.folder_rounded,
                  color: WhatsAppIcon.brandGreen,
                ),
              ),
              title: Text(
                f.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Row(
                children: [
                  Text(
                    '${f.count} files • ${WhatsAppVaultService.formatBytes(f.totalBytes)}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  if (f.removedCount > 0) ...[
                    const SizedBox(width: 6),
                    Text(
                      '• ${f.removedCount} kept',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.amber,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              trailing: IconButton(
                tooltip: 'Delete folder from vault',
                icon: const Icon(Icons.delete_outline,
                    size: 20, color: Colors.white54),
                onPressed: () => _confirmDeleteFolder(f),
              ),
              onTap: () => _refresh(() => _folderCursor = f.fullRelativePath),
            ),
          ),
        ),
        if (directFiles.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
            child: Text(
              'Files in this folder (${directFiles.length})',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.white60,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ...directFiles.map((item) => _buildListTile(item, directFiles)),
        ],
      ],
    );
  }

}
