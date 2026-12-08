import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_ui.dart';
import 'file_doc_reader_screen.dart';
import 'media_camera_screen.dart';

class FileDetailsScreen extends StatefulWidget {
  final String filePath;
  const FileDetailsScreen({super.key, required this.filePath});

  @override
  State<FileDetailsScreen> createState() => _FileDetailsScreenState();
}

class _FileDetailsScreenState extends State<FileDetailsScreen> {
  FileStat? _stat;
  List<FileSystemEntity> _siblingFiles = [];
  String? _textPreview;
  final AudioPlayer _audioPreview = AudioPlayer();
  bool _playingAudio = false;

  @override
  void initState() {
    super.initState();
    _loadInfo();
    _audioPreview.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _playingAudio = s == PlayerState.playing);
    });
  }

  @override
  void dispose() {
    _audioPreview.dispose();
    super.dispose();
  }

  Future<void> _loadInfo() async {
    final f = File(widget.filePath);
    try {
      final st = await f.stat();
      final parent = f.parent;
      List<FileSystemEntity> siblings = [];
      if (await parent.exists()) {
        siblings = parent.listSync().take(40).toList();
      }
      String? txt;
      final lower = widget.filePath.toLowerCase();
      if (_isTextExt(lower) && st.size < 128 * 1024) {
        txt = await f.readAsString();
      }
      if (mounted) {
        setState(() {
          _stat = st;
          _siblingFiles = siblings;
          _textPreview = txt;
        });
      }
    } catch (_) {}
  }

  bool _isImageExt(String p) =>
      p.endsWith('.jpg') || p.endsWith('.jpeg') || p.endsWith('.png') ||
      p.endsWith('.webp') || p.endsWith('.gif') || p.endsWith('.heic');

  bool _isAudioExt(String p) =>
      p.endsWith('.mp3') || p.endsWith('.wav') || p.endsWith('.m4a') ||
      p.endsWith('.aac') || p.endsWith('.ogg') || p.endsWith('.flac');

  bool _isVideoExt(String p) =>
      p.endsWith('.mp4') || p.endsWith('.mkv') || p.endsWith('.mov') ||
      p.endsWith('.avi') || p.endsWith('.webm') || p.endsWith('.3gp');

  bool _isTextExt(String p) =>
      p.endsWith('.txt') || p.endsWith('.csv') || p.endsWith('.json') ||
      p.endsWith('.log') || p.endsWith('.md') || p.endsWith('.xml') || p.endsWith('.srt');

  String _detectOrigin(String path) {
    final l = path.toLowerCase();
    if (l.contains('whatsapp')) return 'WhatsApp Media / Received';
    if (l.contains('telegram')) return 'Telegram Downloads';
    if (l.contains('instagram')) return 'Instagram Saved / Cache';
    if (l.contains('dcim/camera')) return 'Phone Camera Capture';
    if (l.contains('dcim/screenshots') || l.contains('screenshot')) return 'Screen Capture / Screenshot';
    if (l.contains('screenrecord') || l.contains('movies')) return 'Screen Recording / Movies';
    if (l.contains('/download')) return 'Browser / Downloads Folder';
    if (l.contains('bluetooth') || l.contains('share') || l.contains('xender') || l.contains('midrop')) {
      return 'Device Share / Bluetooth / Transfer';
    }
    if (l.contains('.filerecycler') || l.contains('recycler') || l.contains('/.')) {
      return 'Hidden / System Folder';
    }
    if (l.contains('documents')) return 'Phone Documents';
    if (l.contains('music')) return 'Music / Audio Library';
    return 'Internal Shared Storage';
  }

  String _fmtDate(DateTime? dt) {
    if (dt == null) return 'Unknown';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}:${dt.second.toString().padLeft(2, '0')}';
  }

  String _fmtSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB ($bytes B)';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB ($bytes B)';
  }

  @override
  Widget build(BuildContext context) {
    final file = File(widget.filePath);
    final name = file.uri.pathSegments.last;
    final lower = name.toLowerCase();
    final parentPath = file.parent.path;
    final origin = _detectOrigin(widget.filePath);
    final isHidden = widget.filePath.contains('/.') || name.startsWith('.');

    // Find linked files (same base name or subtitles in same folder)
    final baseName = name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
    final linked = _siblingFiles.where((e) {
      if (e.path == widget.filePath) return false;
      final seg = e.uri.pathSegments.last;
      return seg.startsWith(baseName) || seg.toLowerCase().endsWith('.srt');
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Copy File Path',
            icon: const Icon(Icons.copy),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: widget.filePath));
              AppUi.showSnack(context, 'File path copied!');
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // 1. Built-in In-App Preview Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('In-App Preview',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 10),
                  if (_isImageExt(lower))
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: InteractiveViewer(
                        child: Image.file(file, height: 220, width: double.infinity, fit: BoxFit.contain),
                      ),
                    )
                  else if (_isAudioExt(lower))
                    Row(
                      children: [
                        IconButton.filled(
                          icon: Icon(_playingAudio ? Icons.pause : Icons.play_arrow),
                          onPressed: () async {
                            if (_playingAudio) {
                              await _audioPreview.pause();
                            } else {
                              await _audioPreview.play(DeviceFileSource(widget.filePath));
                            }
                          },
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _playingAudio ? 'Playing inside RoyalPixel 36...' : 'Tap Play to preview audio',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                      ],
                    )
                  else if (_isVideoExt(lower))
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => VideoPlayerScreen(
                            videos: [{'name': name, 'path': widget.filePath}],
                            initialIndex: 0,
                          ),
                        ));
                      },
                      icon: const Icon(Icons.play_circle),
                      label: const Text('Play Video Inside App'),
                    )
                  else if (_textPreview != null)
                    Container(
                      constraints: const BoxConstraints(maxHeight: 180),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(_textPreview!,
                            style: const TextStyle(fontSize: 12)),
                      ),
                    )
                  else
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => FileDocReaderScreen(initialFilePath: widget.filePath),
                        ));
                      },
                      icon: const Icon(Icons.visibility),
                      label: const Text('Open in Built-in Reader'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // 2. Full File Metadata & Source Origin
          Card(
            child: Column(
              children: [
                _metaRow('Source / Origin', origin, highlight: true),
                const Divider(height: 1),
                _metaRow('File Size', _stat != null ? _fmtSize(_stat!.size) : 'Loading...'),
                const Divider(height: 1),
                _metaRow('Modified Date', _fmtDate(_stat?.modified)),
                const Divider(height: 1),
                _metaRow('Hidden Status', isHidden ? 'Hidden File / Folder' : 'Visible'),
                const Divider(height: 1),
                _metaRow('Folder Location', parentPath),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      icon: const Icon(Icons.folder_open),
                      label: const Text('Go to File Folder Location'),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => FolderExplorerScreen(
                              folderPath: parentPath,
                              highlightPath: widget.filePath,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 3. Linked / Same-Folder Data
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Linked & Same-Folder Files (${linked.length})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 6),
                  if (linked.isEmpty)
                    const Text('No linked subtitle/companion files found in this folder.',
                        style: TextStyle(fontSize: 12, color: Colors.white54))
                  else
                    ...linked.map((e) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.link, color: AppColors.gwenCyan, size: 18),
                          title: Text(e.uri.pathSegments.last,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          onTap: () {
                            if (e is File) {
                              Navigator.of(context).pushReplacement(MaterialPageRoute(
                                builder: (_) => FileDetailsScreen(filePath: e.path),
                              ));
                            }
                          },
                        )),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaRow(String label, String value, {bool highlight = false}) {
    return ListTile(
      dense: true,
      title: Text(label, style: const TextStyle(fontSize: 11, color: Colors.white54)),
      subtitle: SelectableText(
        value,
        style: TextStyle(
          fontSize: 13,
          fontWeight: highlight ? FontWeight.bold : FontWeight.normal,
          color: highlight ? AppColors.gwenCyan : Colors.white,
        ),
      ),
    );
  }
}

class FolderExplorerScreen extends StatelessWidget {
  final String folderPath;
  final String? highlightPath;
  const FolderExplorerScreen({
    super.key,
    required this.folderPath,
    this.highlightPath,
  });

  @override
  Widget build(BuildContext context) {
    final dir = Directory(folderPath);
    List<FileSystemEntity> entries = [];
    try {
      entries = dir.listSync()
        ..sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
    } catch (_) {}

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(folderPath, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: entries.isEmpty
          ? const Center(child: Text('Folder is empty or requires All Files access.'))
          : ListView.builder(
              itemCount: entries.length,
              itemBuilder: (context, idx) {
                final e = entries[idx];
                final isDir = e is Directory;
                final name = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
                final isHighlighted = e.path == highlightPath;
                return ListTile(
                  tileColor: isHighlighted
                      ? AppColors.gwenPink.withValues(alpha: 0.18)
                      : null,
                  leading: Icon(
                    isDir ? Icons.folder : Icons.insert_drive_file,
                    color: isDir ? Colors.amber : AppColors.gwenCyan,
                  ),
                  title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: isHighlighted
                      ? const Text('Selected File',
                          style: TextStyle(fontSize: 11, color: AppColors.gwenPink))
                      : null,
                  onTap: () {
                    if (isDir) {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => FolderExplorerScreen(folderPath: e.path),
                      ));
                    } else {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => FileDetailsScreen(filePath: e.path),
                      ));
                    }
                  },
                );
              },
            ),
    );
  }
}

