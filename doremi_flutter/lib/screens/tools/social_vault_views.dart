part of "social_vault_screen.dart";

extension _SocialVaultViewsExt on _SocialVaultScreenState {
  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _brandIcon(58),
            const SizedBox(height: 16),
            Text(
              _vault.isSyncing ? 'Syncing $_appName...' : 'No $_appName Files Yet',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _isSnap
                  ? 'Tap Sync to back up all Snapchat videos and photos found on your phone (DCIM, Xender, Instagram, Restored & Screenshots).'
                  : 'Tap Sync to back up all Telegram videos, images, GIFs, stickers, audio and downloads.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: Colors.white60),
            ),
            const SizedBox(height: 18),
            if (!_vault.isSyncing)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: _accentFg,
                    ),
                    onPressed: _vault.hasAllFiles
                        ? _vault.startSync
                        : _vault.openAllFilesSettings,
                    icon: Icon(_vault.hasAllFiles ? Icons.sync : Icons.lock_open),
                    label: Text(_vault.hasAllFiles
                        ? 'Backup $_appName'
                        : 'Grant Access'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _showSourcesDialog,
                    icon: const Icon(Icons.folder_outlined),
                    label: const Text('Paths'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemsView(List<SocialVaultItem> items) {
    if (items.isEmpty) {
      return const Center(
        child: Text('No items match your search.',
            style: TextStyle(color: Colors.white54)),
      );
    }

    if (_viewStyle == _SocialViewStyle.list) {
      return ListView.separated(
        cacheExtent: 250,
        addAutomaticKeepAlives: false,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (_, idx) => _buildListTile(items[idx], items),
      );
    }

    final cols = _viewStyle == _SocialViewStyle.grid4 ? 4 : 3;
    return GridView.builder(
      cacheExtent: 250,
      addAutomaticKeepAlives: false,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
        childAspectRatio: 0.94,
      ),
      itemBuilder: (_, idx) => _buildGridTile(items[idx], items),
    );
  }

  Widget _buildGridTile(SocialVaultItem item, List<SocialVaultItem> visible) {
    final selected = _selectedIds.contains(item.id);
    final isVid = item.isVideo || (item.isGif && item.ext != 'gif');
    return RepaintBoundary(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openItem(item, visible),
        onLongPress: () => _toggleSelect(item.id),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: _themeMgr.current.surface,
            border: selected
                ? Border.all(color: _accent, width: 2.5)
                : !item.sourceExists
                    ? Border.all(
                        color: Colors.amber.withValues(alpha: 0.65), width: 1.2)
                    : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildThumbnail(item, size: 120),
              if (isVid)
                const Center(
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: Colors.black54,
                    child: Icon(Icons.play_arrow_rounded,
                        color: Colors.white, size: 22),
                  ),
                ),
              if (item.isGif || item.isSticker)
                Positioned(
                  bottom: 4,
                  right: 4,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      item.isGif ? 'GIF' : 'STK',
                      style: const TextStyle(
                        fontSize: 8.5,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              if (!item.sourceExists)
                Positioned(
                  top: 4,
                  left: 4,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: const Text(
                      'Kept',
                      style: TextStyle(
                        fontSize: 8.5,
                        color: Colors.amber,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              if (selected)
                Positioned(
                  top: 4,
                  right: 4,
                  child: CircleAvatar(
                    radius: 10,
                    backgroundColor: _accent,
                    child: Icon(Icons.check, size: 13, color: _accentFg),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListTile(SocialVaultItem item, List<SocialVaultItem> visible) {
    final selected = _selectedIds.contains(item.id);
    return Container(
      decoration: BoxDecoration(
        color: selected
            ? _accent.withValues(alpha: 0.14)
            : _themeMgr.current.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: _buildThumbnail(item, size: 46),
        ),
        title: Text(
          item.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${item.sourceLabel} • ${SocialVaultService.formatBytes(item.size)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: Colors.white54),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.more_vert, size: 19, color: Colors.white54),
          onPressed: () => _showItemDetailsSheet(item, visible),
        ),
        onTap: () => _openItem(item, visible),
        onLongPress: () => _toggleSelect(item.id),
      ),
    );
  }

  Widget _buildThumbnail(SocialVaultItem item, {required double size}) {
    if (item.isVideo || (item.isGif && item.ext != 'gif')) {
      return VaultVideoThumbnail(
        vaultPath: item.vaultPath,
        size: size,
        fallback: _fallbackIcon(item, size),
      );
    }
    if (item.isRasterPreviewable) {
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final targetPx = (size * dpr).round().clamp(160, 400);
      final useContain = item.isSticker;
      return Container(
        width: size,
        height: size,
        color: useContain ? const Color(0xFF1F242D) : null,
        padding: useContain ? EdgeInsets.all(size > 80 ? 8 : 3) : EdgeInsets.zero,
        alignment: Alignment.center,
        child: Image.file(
          File(item.vaultPath),
          width: useContain ? null : size,
          height: useContain ? null : size,
          fit: useContain ? BoxFit.contain : BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          cacheWidth: item.ext == 'gif' ? null : targetPx,
          errorBuilder: (_, _, _) => _fallbackIcon(item, size),
        ),
      );
    }
    return _fallbackIcon(item, size);
  }

  Widget _fallbackIcon(SocialVaultItem item, double size) {
    final (icon, color) = switch (item.primaryCategory) {
      SocialMediaCategory.videos => (Icons.videocam, Colors.deepOrangeAccent),
      SocialMediaCategory.gifs => (Icons.gif_box, Colors.pinkAccent),
      SocialMediaCategory.stickers => (Icons.sticky_note_2, Colors.amber),
      SocialMediaCategory.audio => (Icons.audiotrack, Colors.purpleAccent),
      SocialMediaCategory.documents => (Icons.description, AppColors.gwenCyan),
      _ => (Icons.insert_drive_file, Colors.white70),
    };
    return Container(
      width: size,
      height: size,
      color: color.withValues(alpha: 0.14),
      alignment: Alignment.center,
      child: Icon(icon, color: color, size: size > 80 ? 30 : 22),
    );
  }

  Widget _buildAudioMiniPlayer() {
    final item = _playingAudio!;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: _themeMgr.current.surface,
        border: Border(top: BorderSide(color: _accent)),
      ),
      child: SafeArea(
        top: false,
        child: ValueListenableBuilder<Duration>(
          valueListenable: _audioPos,
          builder: (_, pos, _) => ValueListenableBuilder<Duration>(
            valueListenable: _audioDur,
            builder: (_, dur, _) {
              final maxMs = dur.inMilliseconds.clamp(1, 99999999);
              final posMs = pos.inMilliseconds.clamp(0, maxMs);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(Icons.audiotrack, color: _accent, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${_fmtDur(pos)} / ${_fmtDur(dur)}',
                              style: const TextStyle(
                                  fontSize: 10.5, color: Colors.white60),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                            _isAudioPlaying ? Icons.pause : Icons.play_arrow),
                        onPressed: () => _playAudio(item),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () async {
                          await _audioPlayer.stop();
                          if (mounted) {
                            _refresh(() {
                              _playingAudio = null;
                              _isAudioPlaying = false;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 16,
                    child: Slider(
                      value: posMs.toDouble(),
                      max: maxMs.toDouble(),
                      activeColor: _accent,
                      onChanged: (v) =>
                          _audioPlayer.seek(Duration(milliseconds: v.round())),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  String _fmtDur(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
