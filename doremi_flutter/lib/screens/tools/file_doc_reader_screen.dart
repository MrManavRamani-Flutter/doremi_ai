import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xml/xml.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_manager.dart';
import '../../widgets/common_ui.dart';
import '../../widgets/media_view_modes.dart';
import 'file_details_screen.dart';
import 'image_viewer_screen.dart';

class FileDocReaderScreen extends StatefulWidget {
  final String initialMode; // 'all', 'pdf', 'doc', 'ppt', 'zip'
  final String? initialFilePath;
  const FileDocReaderScreen({
    super.key,
    this.initialMode = 'all',
    this.initialFilePath,
  });

  @override
  State<FileDocReaderScreen> createState() => _FileDocReaderScreenState();
}

class _FileDocReaderScreenState extends State<FileDocReaderScreen> {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  final ThemeManager _themeMgr = ThemeManager();
  late MediaViewMode _viewMode;

  @override
  void initState() {
    super.initState();
    _viewMode = MediaViewMode.values[_themeMgr.mediaViewIndex.clamp(0, 6)];
    if (widget.initialFilePath != null) {
      final path = widget.initialFilePath!;
      final name = File(path).uri.pathSegments.last;
      WidgetsBinding.instance.addPostFrameCallback((_) => _openFile(path, name));
    } else {
      _loadCachedAndAutoScan();
    }
  }

  List<String> get _visibleFormatTabs {
    switch (widget.initialMode) {
      case 'pdf':
        return const ['PDF'];
      case 'zip':
        return const ['ZIP'];
      case 'doc':
        return const ['DOC', 'PPT', 'TXT/CSV'];
      default:
        return _formats;
    }
  }

  String get _headerTitle {
    if (_fileName != null) return _fileName!;
    switch (widget.initialMode) {
      case 'pdf':
        return 'PDF Documents Only';
      case 'zip':
        return 'ZIP & Archives Only';
      case 'doc':
        return 'Office & Text Docs';
      default:
        return 'File, ZIP & Document Reader';
    }
  }

  String? _filePath;
  String? _fileName;
  String _fileType = '';
  bool _loading = false;
  String? _error;

  // Text / DOCX / PPTX content
  List<String> _pagesText = [];
  // ZIP entries
  List<ArchiveFile> _zipEntries = [];
  // PDF pages
  int _pdfPageCount = 0;
  int _pdfCurrentPage = 0;
  Uint8List? _pdfPageImage;

  // Scanned files list
  List<Map<String, dynamic>> _scannedFiles = [];
  bool _scanning = false;
  String _sortOrder = 'date_desc'; // date_desc, date_asc, name_asc, size_desc

  static const _formats = ['All', 'PDF', 'DOC', 'PPT', 'ZIP', 'TXT/CSV', 'Other'];

  List<Map<String, dynamic>> _applySort(List<Map<String, dynamic>> list) {
    final copy = List<Map<String, dynamic>>.from(list);
    copy.sort((a, b) {
      if (_sortOrder == 'date_desc') {
        return ((b['modified'] as num?) ?? 0).compareTo((a['modified'] as num?) ?? 0);
      } else if (_sortOrder == 'date_asc') {
        return ((a['modified'] as num?) ?? 0).compareTo((b['modified'] as num?) ?? 0);
      } else if (_sortOrder == 'size_desc') {
        return ((b['size'] as num?) ?? 0).compareTo((a['size'] as num?) ?? 0);
      }
      return (a['name'] as String)
          .toLowerCase()
          .compareTo((b['name'] as String).toLowerCase());
    });
    return copy;
  }

  String _formatBucket(String name) {
    final l = name.toLowerCase();
    if (l.endsWith('.pdf')) return 'PDF';
    if (l.endsWith('.doc') || l.endsWith('.docx')) return 'DOC';
    if (l.endsWith('.ppt') || l.endsWith('.pptx')) return 'PPT';
    if (l.endsWith('.zip') || l.endsWith('.rar')) return 'ZIP';
    if (l.endsWith('.txt') || l.endsWith('.csv') || l.endsWith('.json') || l.endsWith('.log') || l.endsWith('.md')) {
      return 'TXT/CSV';
    }
    return 'Other';
  }

  Future<void> _loadCachedAndAutoScan() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('cached_doc_files_v2');
    if (raw != null && mounted) {
      try {
        final decoded = (jsonDecode(raw) as List<dynamic>)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .where((f) => File(f['path'] as String).existsSync())
            .toList();
        setState(() => _scannedFiles = decoded);
      } catch (_) {}
    }
    final last = prefs.getInt('last_autoscan_docs_ms') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    final allFiles =
        await _deviceChannel.invokeMethod<bool>('hasAllFilesPermission') ?? false;
    if (allFiles && (_scannedFiles.isEmpty || now - last > 90000)) {
      await _scanPhoneFiles(silent: true);
      await prefs.setInt('last_autoscan_docs_ms', now);
    }
  }

  Future<void> _scanPhoneFiles({bool silent = false}) async {
    if (!mounted) return;
    setState(() => _scanning = true);
    try {
      final res = await _deviceChannel.invokeListMethod<dynamic>(
        'scanPhoneFiles',
        {
          'extensions': [
            'pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx',
            'zip', 'rar', '7z', 'txt', 'csv', 'json', 'md', 'xml', 'html', 'log', 'apk',
          ],
        },
      );
      if (res != null && mounted) {
        final list =
            res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        setState(() => _scannedFiles = list);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_doc_files_v2', jsonEncode(list));
        if (mounted && !silent) {
          AppUi.showSnack(context, 'Found ${_scannedFiles.length} files on phone');
        }
      }
    } catch (e) {
      if (mounted && !silent) {
        AppUi.showSnack(context, 'Scan failed: $e', isError: true);
      }
    }
    if (mounted) setState(() => _scanning = false);
  }

  Future<void> _pickFile() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || files.first.path == null) return;
    final path = files.first.path!;
    final name = files.first.name;
    await _openFile(path, name);
  }

  Future<void> _openFile(String path, String name, {String? zipPassword}) async {
    setState(() {
      _filePath = path;
      _fileName = name;
      _loading = true;
      _error = null;
      _pagesText = [];
      _zipEntries = [];
      _pdfPageCount = 0;
      _pdfPageImage = null;
    });

    final lower = name.toLowerCase();
    if (lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.gif')) {
      setState(() => _loading = false);
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => ImageViewerScreen(imagePath: path),
          ),
        );
      }
      return;
    }
    try {
      if (lower.endsWith('.pdf')) {
        _fileType = 'pdf';
        final count = await _deviceChannel.invokeMethod<int>(
              'getPdfPageCount',
              {'path': path},
            ) ??
            0;
        _pdfPageCount = count;
        _pdfCurrentPage = 0;
        if (count > 0) {
          await _loadPdfPage(0);
        }
      } else if (lower.endsWith('.zip')) {
        _fileType = 'zip';
        final bytes = await File(path).readAsBytes();
        final archive = ZipDecoder().decodeBytes(bytes, password: zipPassword);
        _zipEntries = archive.files;
      } else if (lower.endsWith('.docx')) {
        _fileType = 'doc';
        final bytes = await File(path).readAsBytes();
        final archive = ZipDecoder().decodeBytes(bytes);
        final docXml = archive.findFile('word/document.xml');
        if (docXml != null) {
          final xmlStr = utf8.decode(docXml.content as List<int>);
          final doc = XmlDocument.parse(xmlStr);
          final paragraphs = doc
              .findAllElements('w:p')
              .map((p) => p.findAllElements('w:t').map((t) => t.innerText).join())
              .where((line) => line.trim().isNotEmpty)
              .join('\n\n');
          _pagesText = [paragraphs.isEmpty ? '(Empty DOCX document)' : paragraphs];
        } else {
          _pagesText = ['Could not locate word/document.xml'];
        }
      } else if (lower.endsWith('.pptx')) {
        _fileType = 'ppt';
        final bytes = await File(path).readAsBytes();
        final archive = ZipDecoder().decodeBytes(bytes);
        final slides = archive.files
            .where((f) =>
                f.name.startsWith('ppt/slides/slide') && f.name.endsWith('.xml'))
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        for (int i = 0; i < slides.length; i++) {
          final xmlStr = utf8.decode(slides[i].content as List<int>);
          final doc = XmlDocument.parse(xmlStr);
          final text = doc
              .findAllElements('a:t')
              .map((t) => t.innerText)
              .join(' ')
              .trim();
          _pagesText.add('Slide ${i + 1}:\n\n${text.isEmpty ? "(No text)" : text}');
        }
        if (_pagesText.isEmpty) _pagesText = ['No slides found in PPTX.'];
      } else {
        _fileType = 'text';
        final raw = await File(path).readAsString();
        _pagesText = [raw];
      }
    } catch (e) {
      if (lower.endsWith('.zip') && zipPassword == null) {
        _loading = false;
        if (mounted) _promptZipPassword(path, name);
        return;
      }
      _error = 'Unable to open file: $e';
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _promptZipPassword(String path, String name) async {
    final ctrl = TextEditingController();
    final pass = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Password Required (ZIP)'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          decoration: const InputDecoration(
            hintText: 'Enter ZIP password',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: const Text('Unlock')),
        ],
      ),
    );
    if (pass != null && pass.isNotEmpty) {
      await _openFile(path, name, zipPassword: pass);
    }
  }

  Future<void> _loadPdfPage(int page) async {
    if (_filePath == null) return;
    final bytes = await _deviceChannel.invokeMethod<Uint8List>(
      'renderPdfPage',
      {'path': _filePath, 'page': page},
    );
    if (mounted) {
      setState(() {
        _pdfCurrentPage = page;
        _pdfPageImage = bytes;
      });
    }
  }

  Future<void> _extractZipToFolder() async {
    if (_filePath == null || _zipEntries.isEmpty) return;
    final parent = File(_filePath!).parent.path;
    final outDir = Directory('$parent/${_fileName!.replaceAll('.zip', '')}_extracted');
    if (!await outDir.exists()) await outDir.create(recursive: true);

    int count = 0;
    for (final entry in _zipEntries) {
      if (entry.isFile) {
        final outFile = File('${outDir.path}/${entry.name}');
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(entry.content as List<int>);
        count++;
      }
    }
    if (!mounted) return;
    AppUi.showSnack(context, 'Extracted $count files to ${outDir.path}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: Text(_headerTitle),
        actions: [
          if (_filePath != null)
            IconButton(
              tooltip: 'Close File',
              icon: const Icon(Icons.close),
              onPressed: () => setState(() {
                _filePath = null;
                _fileName = null;
                _error = null;
              }),
            ),
          IconButton(
            tooltip: 'Open File',
            icon: const Icon(Icons.folder_open),
            onPressed: _pickFile,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 14),
                        if (_filePath != null)
                          FilledButton.icon(
                            onPressed: () => _deviceChannel.invokeMethod(
                              'openWithSystemApp',
                              {'path': _filePath, 'mime': '*/*'},
                            ),
                            icon: const Icon(Icons.open_in_new),
                            label: const Text('Open with Phone App'),
                          ),
                      ],
                    ),
                  ),
                )
              : _filePath == null
                  ? Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: _scanning ? null : _scanPhoneFiles,
                                  icon: _scanning
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2),
                                        )
                                      : const Icon(Icons.radar),
                                  label: Text(_scanning
                                      ? 'Scanning...'
                                      : 'Scan All Files'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              OutlinedButton.icon(
                                onPressed: _pickFile,
                                icon: const Icon(Icons.file_open),
                                label: const Text('Pick File'),
                              ),
                            ],
                          ),
                        ),
                        if (_scannedFiles.isEmpty)
                          Expanded(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  _scanning
                                      ? 'Auto-scanning PDF, ZIP, DOCX, PPTX, TXT & APK files...'
                                      : 'Auto-scan ready. Tap "Scan All Files" or grant All Files Access in System Settings.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white60),
                                ),
                              ),
                            ),
                          )
                        else
                          Expanded(
                            child: DefaultTabController(
                              length: _visibleFormatTabs.length,
                              child: Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 14),
                                    child: Builder(builder: (context) {
                                      final totalMb = (_scannedFiles.fold<num>(
                                                  0,
                                                  (s, f) => s + ((f['size'] as num?) ?? 0)) /
                                              (1024 * 1024))
                                          .toStringAsFixed(1);
                                      return Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'Analyzed ${_scannedFiles.length} files • Total $totalMb MB',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.gwenEmerald,
                                              fontWeight: FontWeight.w600),
                                        ),
                                      );
                                    }),
                                  ),
                                  if (_visibleFormatTabs.length > 1)
                                    TabBar(
                                      isScrollable: true,
                                      tabs: _visibleFormatTabs.map((fmt) {
                                        final count = fmt == 'All'
                                            ? _scannedFiles.length
                                            : _scannedFiles
                                                .where((f) =>
                                                    _formatBucket(f['name'] as String) ==
                                                    fmt)
                                                .length;
                                        return Tab(text: '$fmt ($count)');
                                      }).toList(),
                                    ),
                                  SizedBox(
                                    height: 38,
                                    child: ListView(
                                      scrollDirection: Axis.horizontal,
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                      children: [
                                        ChoiceChip(
                                          label: const Text('Date ↓ Newest', style: TextStyle(fontSize: 11)),
                                          selected: _sortOrder == 'date_desc',
                                          onSelected: (_) => setState(() => _sortOrder = 'date_desc'),
                                        ),
                                        const SizedBox(width: 6),
                                        ChoiceChip(
                                          label: const Text('Date ↑ Oldest', style: TextStyle(fontSize: 11)),
                                          selected: _sortOrder == 'date_asc',
                                          onSelected: (_) => setState(() => _sortOrder = 'date_asc'),
                                        ),
                                        const SizedBox(width: 6),
                                        ChoiceChip(
                                          label: const Text('Name A→Z', style: TextStyle(fontSize: 11)),
                                          selected: _sortOrder == 'name_asc',
                                          onSelected: (_) => setState(() => _sortOrder = 'name_asc'),
                                        ),
                                        const SizedBox(width: 6),
                                        ChoiceChip(
                                          label: const Text('Size ↓', style: TextStyle(fontSize: 11)),
                                          selected: _sortOrder == 'size_desc',
                                          onSelected: (_) => setState(() => _sortOrder = 'size_desc'),
                                        ),
                                      ],
                                    ),
                                  ),
                                  MediaViewModeBar(
                                    current: _viewMode,
                                    onChanged: (m) {
                                      setState(() => _viewMode = m);
                                      _themeMgr.setMediaViewIndex(m.index);
                                    },
                                  ),
                                  Expanded(
                                    child: TabBarView(
                                      children: _visibleFormatTabs.map((fmt) {
                                        final visible = _applySort(fmt == 'All'
                                            ? _scannedFiles
                                            : _scannedFiles
                                                .where((f) =>
                                                    _formatBucket(f['name'] as String) ==
                                                    fmt)
                                                .toList());
                                        if (visible.isEmpty) {
                                          return Center(
                                            child: Text('No $fmt files found',
                                                style: const TextStyle(
                                                    color: Colors.white54)),
                                          );
                                        }
                                        return MultiModeItemsView<Map<String, dynamic>>(
                                          items: visible,
                                          mode: _viewMode,
                                          getName: (f) => f['name'] as String,
                                          getPath: (f) => f['path'] as String,
                                          getFormat: (f) {
                                            final n = f['name'] as String;
                                            final dot = n.lastIndexOf('.');
                                            return dot >= 0
                                                ? n.substring(dot + 1).toUpperCase()
                                                : 'FILE';
                                          },
                                          getSize: (f) => ((f['size'] as num?) ?? 0).toInt(),
                                          getModifiedMs: (f) => ((f['modified'] as num?) ?? 0).toInt(),
                                          onTap: (f, _) => _openFile(
                                              f['path'] as String, f['name'] as String),
                                          onShare: (f) {
                                            _deviceChannel.invokeMethod('shareFile', {
                                              'path': f['path'],
                                              'mime': '*/*',
                                              'subject': f['name'],
                                            });
                                          },
                                          onDetails: (f) {
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) => FileDetailsScreen(
                                                    filePath: f['path'] as String),
                                              ),
                                            );
                                          },
                                          leadingBuilder: (f, _, isGrid) {
                                            final lower = (f['name'] as String).toLowerCase();
                                            final icon = lower.endsWith('.zip') ||
                                                    lower.endsWith('.rar') ||
                                                    lower.endsWith('.7z')
                                                ? Icons.folder_zip
                                                : lower.endsWith('.pdf')
                                                    ? Icons.picture_as_pdf
                                                    : lower.endsWith('.apk')
                                                        ? Icons.android
                                                        : Icons.description;
                                            final color = lower.endsWith('.pdf')
                                                ? Colors.redAccent
                                                : lower.endsWith('.zip')
                                                    ? Colors.amber
                                                    : AppColors.gwenCyan;
                                            return Container(
                                              color: color.withValues(alpha: 0.14),
                                              alignment: Alignment.center,
                                              child: Icon(icon,
                                                  color: color, size: isGrid ? 36 : 22),
                                            );
                                          },
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    )
                  : _buildReaderBody(),
    );
  }

  Widget _buildReaderBody() {
    if (_fileType == 'pdf') {
      return Column(
        children: [
          Expanded(
            child: _pdfPageImage == null
                ? const Center(child: Text('No PDF page rendered'))
                : InteractiveViewer(
                    child: Center(child: Image.memory(_pdfPageImage!)),
                  ),
          ),
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _pdfCurrentPage > 0
                      ? () => _loadPdfPage(_pdfCurrentPage - 1)
                      : null,
                ),
                Text('Page ${_pdfCurrentPage + 1} / $_pdfPageCount'),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _pdfCurrentPage + 1 < _pdfPageCount
                      ? () => _loadPdfPage(_pdfCurrentPage + 1)
                      : null,
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (_fileType == 'zip') {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(child: Text('${_zipEntries.length} items inside ZIP')),
                FilledButton.icon(
                  onPressed: _extractZipToFolder,
                  icon: const Icon(Icons.unarchive),
                  label: const Text('Extract All'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _zipEntries.length,
              itemBuilder: (context, idx) {
                final e = _zipEntries[idx];
                return ListTile(
                  leading: Icon(
                    e.isFile ? Icons.insert_drive_file : Icons.folder,
                    color: AppColors.gwenCyan,
                  ),
                  title: Text(e.name),
                  subtitle: Text(e.isFile ? '${e.size} bytes' : 'Directory'),
                );
              },
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_fileType == 'text')
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.lock_open_outlined, size: 18),
              label: const Text('Decode Encrypted / Base64 / Hex'),
              onPressed: () {
                if (_pagesText.isEmpty) return;
                final raw = _pagesText.first.trim();
                String? decoded;
                try {
                  decoded = utf8.decode(base64Decode(raw));
                } catch (_) {
                  try {
                    final hexClean = raw.replaceAll(RegExp(r'\s+'), '');
                    if (hexClean.length % 2 == 0) {
                      final bytes = [
                        for (int i = 0; i < hexClean.length; i += 2)
                          int.parse(hexClean.substring(i, i + 2), radix: 16)
                      ];
                      decoded = utf8.decode(bytes);
                    }
                  } catch (_) {}
                }
                if (decoded != null && decoded.isNotEmpty) {
                  setState(() => _pagesText = [decoded!]);
                  AppUi.showSnack(context, 'Decoded successfully!');
                } else {
                  AppUi.showSnack(
                      context, 'Content is not valid Base64 or Hex.',
                      isError: true);
                }
              },
            ),
          ),
        ..._pagesText.map(
          (page) => Card(
            color: AppColors.surface,
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SelectableText(
                page,
                style: const TextStyle(fontSize: 15, height: 1.5),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
