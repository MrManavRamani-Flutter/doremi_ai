part of "whatsapp_vault_screen.dart";

extension _WaVaultItemsExt on _WhatsAppVaultScreenState {
  Widget _buildItemsView(List<WhatsAppVaultItem> items) {
    if (items.isEmpty) {
      return const Center(
        child: Text(
          'No items match this filter.',
          style: TextStyle(color: Colors.white60),
        ),
      );
    }

    if (_viewStyle == _WaViewStyle.list) {
      return ListView.builder(
        cacheExtent: 250,
        addAutomaticKeepAlives: false,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
        itemCount: items.length,
        itemBuilder: (_, idx) => _buildListTile(items[idx], items),
      );
    }

    final cols = _viewStyle == _WaViewStyle.grid4 ? 4 : 3;
    return GridView.builder(
      cacheExtent: 250,
      addAutomaticKeepAlives: false,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 20),
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (_, idx) => _buildGridTile(items[idx], items),
    );
  }

  Widget _buildGridTile(
    WhatsAppVaultItem item,
    List<WhatsAppVaultItem> visible,
  ) {
    final selected = _selectedIds.contains(item.id);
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
              ? Border.all(color: WhatsAppIcon.brandGreen, width: 2.4)
              : !item.sourceExists
                  ? Border.all(
                      color: Colors.amber.withValues(alpha: 0.65), width: 1.2)
                  : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildThumbnail(item, size: 160),
            if (item.isVideo) ...[
              const Center(
                child: CircleAvatar(
                  radius: 17,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.play_arrow_rounded,
                      color: Colors.white, size: 22),
                ),
              ),
              Positioned(
                top: 4,
                right: selected ? 28 : 4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: const Text(
                    'VIDEO',
                    style: TextStyle(
                      fontSize: 8.5,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ],
            if (!item.sourceExists)
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.amber, width: 0.8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shield, size: 10, color: Colors.amber),
                      SizedBox(width: 2),
                      Text(
                        'Kept',
                        style: TextStyle(
                          fontSize: 9,
                          color: Colors.amber,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (selected)
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  decoration: const BoxDecoration(
                    color: WhatsAppIcon.brandGreen,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(2),
                  child: const Icon(Icons.check, size: 14, color: Colors.black),
                ),
              ),
            if (!item.isImage)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  color: Colors.black.withValues(alpha: 0.65),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                  child: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildListTile(
    WhatsAppVaultItem item,
    List<WhatsAppVaultItem> visible,
  ) {
    final selected = _selectedIds.contains(item.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      color: selected
          ? WhatsAppIcon.brandGreen.withValues(alpha: 0.16)
          : null,
      child: ListTile(
        leading: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _buildThumbnail(item, size: 46),
            ),
            if (selected)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: WhatsAppIcon.brandGreen.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.check, color: Colors.black),
                ),
              ),
          ],
        ),
        title: Text(
          item.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        subtitle: Row(
          children: [
            Flexible(
              child: Text(
                '${item.parentFolderName} • ${WhatsAppVaultService.formatBytes(item.size)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11),
              ),
            ),
            if (!item.sourceExists) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Kept safe',
                  style: TextStyle(
                    fontSize: 9.5,
                    color: Colors.amber,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            if (item.detectedFromMagic) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.gwenCyan.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item.ext.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 9.5,
                    color: AppColors.gwenCyan,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.more_vert, size: 20),
          onPressed: () => _showItemDetailsSheet(item, visible),
        ),
        onTap: () => _openItem(item, visible),
        onLongPress: () => _toggleSelect(item.id),
      ),
    );
  }

  Widget _buildThumbnail(WhatsAppVaultItem item, {required double size}) {
    if (item.isVideo) {
      return VaultVideoThumbnail(
        vaultPath: item.vaultPath,
        size: size,
        fallback: _fallbackIconBox(item, size),
      );
    }
    if (item.isImage) {
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final targetPx = (size * dpr).round().clamp(160, 420);
      final isSticker = _isStickerItem(item);
      final isSmallThumb = item.isInThumbs || item.isInStickerThumbs;
      final useContain = isSticker || isSmallThumb;
      return Container(
        width: size,
        height: size,
        color: isSticker
            ? const Color(0xFF1F242D)
            : isSmallThumb
                ? Colors.black26
                : null,
        padding: isSticker ? EdgeInsets.all(size > 80 ? 8 : 3) : EdgeInsets.zero,
        alignment: Alignment.center,
        child: Image.file(
          File(item.vaultPath),
          width: useContain ? null : size,
          height: useContain ? null : size,
          fit: useContain ? BoxFit.contain : BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          cacheWidth: item.ext == 'gif' ? null : targetPx,
          errorBuilder: (_, _, _) => _fallbackIconBox(item, size),
        ),
      );
    }
    return _fallbackIconBox(item, size);
  }

  Widget _fallbackIconBox(WhatsAppVaultItem item, double size) {
    final (icon, color) = switch (item.primaryCategory) {
      WaVaultCategory.statuses => (Icons.amp_stories, WhatsAppIcon.brandGreen),
      WaVaultCategory.profilePics => (Icons.account_circle, AppColors.gwenCyan),
      WaVaultCategory.stickers => (Icons.sticky_note_2, Colors.amber),
      WaVaultCategory.thumbs => (Icons.photo_size_select_actual, Colors.lightBlueAccent),
      WaVaultCategory.shared => (Icons.folder_copy, Colors.orangeAccent),
      WaVaultCategory.videos => (Icons.videocam, Colors.deepOrangeAccent),
      WaVaultCategory.audio => (Icons.audiotrack, Colors.purpleAccent),
      WaVaultCategory.documents => (Icons.description, AppColors.gwenCyan),
      WaVaultCategory.backups => (Icons.backup, Colors.tealAccent),
      _ => (Icons.insert_drive_file, Colors.white70),
    };
    return Container(
      width: size,
      height: size,
      color: color.withValues(alpha: 0.14),
      alignment: Alignment.center,
      child: Icon(icon, color: color, size: size > 80 ? 36 : 24),
    );
  }

  Widget _buildAudioMiniPlayer() {
    final item = _playingAudio!;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: _themeMgr.current.surface,
        border: const Border(top: BorderSide(color: WhatsAppIcon.brandGreen)),
      ),
      child: SafeArea(
        top: false,
        child: ValueListenableBuilder<Duration>(
          valueListenable: _audioPos,
          builder: (_, pos, _) => ValueListenableBuilder<Duration>(
            valueListenable: _audioDur,
            builder: (_, dur, _) {
              final totalMs = dur.inMilliseconds.clamp(1, 99999999);
              final posMs = pos.inMilliseconds.clamp(0, totalMs);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.audiotrack,
                          color: WhatsAppIcon.brandGreen, size: 22),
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
                        onPressed: () => _playAudioItem(item),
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
                      max: totalMs.toDouble(),
                      activeColor: WhatsAppIcon.brandGreen,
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
