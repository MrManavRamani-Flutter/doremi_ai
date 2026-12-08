import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_ui.dart';
import 'file_details_screen.dart';

class ContactsDialerScreen extends StatefulWidget {
  const ContactsDialerScreen({super.key});

  @override
  State<ContactsDialerScreen> createState() => _ContactsDialerScreenState();
}

class _ContactsDialerScreenState extends State<ContactsDialerScreen>
    with SingleTickerProviderStateMixin {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  late final TabController _tabController;
  final AudioPlayer _recPlayer = AudioPlayer();
  final _searchController = TextEditingController();

  List<Contact> _contacts = [];
  List<Contact> _filtered = [];
  List<Map<String, dynamic>> _callLogs = [];
  List<Map<String, dynamic>> _recordings = [];

  bool _loading = false;
  bool _loadingLogs = false;
  bool _loadingRecordings = false;
  String? _error;
  String _dialNumber = '';

  // History sub-filter: 'all', 'recorded', 'files'
  String _historyFilter = 'all';

  // Inline recording playback
  String? _playingRecPath;
  bool _isRecPlaying = false;
  Duration _recPos = Duration.zero;
  Duration _recDur = Duration.zero;

  // Background recorder status
  bool _bgRecActive = false;
  bool _bgRecPaused = false;
  String _bgRecTag = '';
  int _bgRecStartMs = 0;
  Timer? _recStatusTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadContacts();
    _loadCallLogs();
    _loadCallRecordings();
    _pollBgStatus();
    _recStatusTimer =
        Timer.periodic(const Duration(seconds: 1), (_) => _pollBgStatus());

    _recPlayer.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _isRecPlaying = s == PlayerState.playing);
    });
    _recPlayer.onPositionChanged.listen((p) {
      if (mounted) setState(() => _recPos = p);
    });
    _recPlayer.onDurationChanged.listen((d) {
      if (mounted) setState(() => _recDur = d);
    });
    _recPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _isRecPlaying = false);
    });
  }

  @override
  void dispose() {
    _recStatusTimer?.cancel();
    _recPlayer.dispose();
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pollBgStatus() async {
    try {
      final res = await _deviceChannel
          .invokeMapMethod<String, dynamic>('getBackgroundRecordingStatus');
      if (res != null && mounted) {
        final wasRec = _bgRecActive;
        final nowRec = res['isRecording'] == true;
        setState(() {
          _bgRecActive = nowRec;
          _bgRecPaused = res['isPaused'] == true;
          _bgRecTag = (res['tag'] as String?) ?? '';
          _bgRecStartMs = (res['startTimeMs'] as num?)?.toInt() ?? 0;
        });
        if (wasRec && !nowRec) {
          _loadCallRecordings();
        }
      }
    } catch (_) {}
  }

  Future<void> _startBackgroundRecording([String? tag]) async {
    await [Permission.microphone, Permission.notification].request();
    final micOk = await Permission.microphone.isGranted;
    if (!micOk) {
      if (mounted) {
        AppUi.showSnack(context, 'Microphone permission is required to record.',
            isError: true);
      }
      return;
    }
    try {
      await _deviceChannel.invokeMethod(
        'startBackgroundRecording',
        {'tag': tag ?? 'Call_Voice'},
      );
      await _pollBgStatus();
      if (mounted) {
        AppUi.showSnack(
          context,
          'Recording started! Keeps running in background even if app closes.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppUi.showSnack(context, 'Unable to start recorder: $e', isError: true);
      }
    }
  }

  Future<void> _togglePauseBackgroundRecording() async {
    await _deviceChannel.invokeMethod('pauseResumeBackgroundRecording');
    await _pollBgStatus();
  }

  Future<void> _stopBackgroundRecording() async {
    await _deviceChannel.invokeMethod('stopBackgroundRecording');
    await Future.delayed(const Duration(milliseconds: 350));
    await _pollBgStatus();
    await _loadCallRecordings();
    if (mounted) {
      AppUi.showSnack(context, 'Recording saved to RoyalPixel36_Calls folder!');
    }
  }

  Future<void> _loadCallRecordings() async {
    setState(() => _loadingRecordings = true);
    try {
      final raw = await _deviceChannel
          .invokeListMethod<dynamic>('scanCallRecordings');
      if (raw != null && mounted) {
        setState(() {
          _recordings =
              raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingRecordings = false);
  }

  Future<void> _loadCallLogs() async {
    setState(() => _loadingLogs = true);
    await Permission.phone.request();
    final prefs = await SharedPreferences.getInstance();
    final archivedRaw = prefs.getString('archived_call_logs_v1');
    final Map<String, Map<String, dynamic>> merged = {};

    if (archivedRaw != null) {
      for (final e in jsonDecode(archivedRaw) as List<dynamic>) {
        final m = Map<String, dynamic>.from(e as Map);
        m['archived'] = true;
        final key = '${m['number']}_${m['dateMs']}';
        merged[key] = m;
      }
    }

    try {
      final raw = await _deviceChannel.invokeListMethod<dynamic>('getCallLogs');
      if (raw != null) {
        for (final e in raw) {
          final m = Map<String, dynamic>.from(e as Map);
          m['archived'] = false;
          final key = '${m['number']}_${m['dateMs']}';
          merged[key] = m;
        }
      }
    } catch (_) {}

    final sorted = merged.values.toList()
      ..sort((a, b) =>
          ((b['dateMs'] as num?) ?? 0).compareTo((a['dateMs'] as num?) ?? 0));
    if (sorted.length > 500) sorted.removeRange(500, sorted.length);
    await prefs.setString('archived_call_logs_v1', jsonEncode(sorted));

    if (mounted) {
      setState(() {
        _callLogs = sorted;
        _loadingLogs = false;
      });
    }
  }

  String _normNum(String n) => n.replaceAll(RegExp(r'[^0-9]'), '');

  bool _recordingMatchesContact(
      Map<String, dynamic> rec, String name, String number) {
    final recName = (rec['name'] as String? ?? '').toLowerCase();
    final normRec = _normNum(recName);
    final normNum = _normNum(number);
    if (normNum.length >= 7 && normRec.contains(normNum.substring(normNum.length - 7))) {
      return true;
    }
    final cleanName = name.trim().toLowerCase();
    if (cleanName.length >= 3 && recName.contains(cleanName)) {
      return true;
    }
    return false;
  }

  List<Map<String, dynamic>> _recordingsForCall(
      String name, String number, int callStartMs, int durSec) {
    final callEndMs = callStartMs + (durSec * 1000);
    return _recordings.where((r) {
      if (_recordingMatchesContact(r, name, number)) return true;
      final recMod = (r['modified'] as num?)?.toInt() ?? 0;
      if (callStartMs > 0 && recMod > 0) {
        // Check if file modified near the call window (±5 minutes)
        return recMod >= (callStartMs - 120000) &&
            recMod <= (callEndMs + 300000);
      }
      return false;
    }).toList();
  }

  Future<void> _togglePlayRecording(String path) async {
    if (_playingRecPath == path && _isRecPlaying) {
      await _recPlayer.pause();
      return;
    }
    if (_playingRecPath == path && !_isRecPlaying) {
      await _recPlayer.resume();
      return;
    }
    await _recPlayer.stop();
    await _recPlayer.play(DeviceFileSource(path));
    if (mounted) setState(() => _playingRecPath = path);
  }

  Future<void> _shareRecording(String path, String name) async {
    final ok = await _deviceChannel.invokeMethod<bool>('shareFile', {
      'path': path,
      'mime': 'audio/*',
      'subject': 'Call Recording: $name',
    });
    if (ok != true && mounted) {
      AppUi.showSnack(context, 'Unable to share recording.', isError: true);
    }
  }

  String _fmtDur(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _fmtSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String _fmtDateMs(int ms) {
    if (ms <= 0) return '-';
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  void _openContactTimeline(String title, String number) {
    final norm = _normNum(number);
    final matches = _callLogs.where((c) {
      final cn = _normNum(c['number'] as String? ?? '');
      if (norm.length >= 7 && cn.length >= 7) {
        return cn.endsWith(norm.substring(norm.length - 7)) ||
            norm.endsWith(cn.substring(cn.length - 7));
      }
      return cn == norm && norm.isNotEmpty;
    }).toList();

    final contactRecs = _recordings
        .where((r) => _recordingMatchesContact(r, title, number))
        .toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          builder: (_, scrollCtrl) => Column(
            children: [
              ListTile(
                title: Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 17)),
                subtitle: Text(
                    '$number • ${matches.length} calls • ${contactRecs.length} recordings'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Start Background Rec for $title',
                      icon: Icon(
                        _bgRecActive ? Icons.stop_circle : Icons.mic,
                        color: _bgRecActive
                            ? Colors.redAccent
                            : AppColors.gwenPink,
                      ),
                      onPressed: () async {
                        if (_bgRecActive) {
                          await _stopBackgroundRecording();
                        } else {
                          await _startBackgroundRecording(
                              title != number ? title : number);
                        }
                        if (ctx.mounted) setSheet(() {});
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.call, color: AppColors.gwenEmerald),
                      onPressed: () => _callNumber(number),
                    ),
                  ],
                ),
              ),
              if (contactRecs.isNotEmpty) ...[
                const Divider(height: 1),
                Container(
                  color: AppColors.gwenPink.withValues(alpha: 0.08),
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                  width: double.infinity,
                  child: Text(
                    'Stored Call Recordings (${contactRecs.length})',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.gwenPink),
                  ),
                ),
                ...contactRecs.map((rec) => _buildRecordingTile(rec, setSheet)),
              ],
              const Divider(height: 1),
              Expanded(
                child: matches.isEmpty
                    ? const Center(
                        child: Text('No call records found for this number.'))
                    : ListView.builder(
                        controller: scrollCtrl,
                        itemCount: matches.length,
                        itemBuilder: (_, i) {
                          final m = matches[i];
                          final startMs = (m['dateMs'] as num?)?.toInt() ?? 0;
                          final durSec =
                              (m['durationSec'] as num?)?.toInt() ?? 0;
                          final start =
                              DateTime.fromMillisecondsSinceEpoch(startMs);
                          final end = DateTime.fromMillisecondsSinceEpoch(
                              startMs + durSec * 1000);
                          final isArchived = m['archived'] == true;
                          final type = m['type'] as String? ?? 'Other';
                          final linkedRecs = _recordingsForCall(
                              title, number, startMs, durSec);

                          String fmtT(DateTime d) =>
                              '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';

                          return Column(
                            children: [
                              ListTile(
                                leading: Icon(
                                  type == 'Incoming'
                                      ? Icons.call_received
                                      : type == 'Outgoing'
                                          ? Icons.call_made
                                          : Icons.call_missed,
                                  color: type == 'Missed' || type == 'Rejected'
                                      ? Colors.redAccent
                                      : AppColors.gwenCyan,
                                ),
                                title: Text(
                                  '$type • ${start.day.toString().padLeft(2, '0')}/${start.month.toString().padLeft(2, '0')}/${start.year}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  'Start: ${fmtT(start)}  →  End: ${fmtT(end)}\nDuration: ${durSec ~/ 60}m ${durSec % 60}s${linkedRecs.isNotEmpty ? ' • ${linkedRecs.length} rec linked' : ''}',
                                ),
                                isThreeLine: true,
                                trailing: isArchived
                                    ? const Chip(
                                        label: Text('Archived',
                                            style: TextStyle(fontSize: 10)),
                                      )
                                    : null,
                              ),
                              if (linkedRecs.isNotEmpty)
                                ...linkedRecs.map(
                                  (r) => Padding(
                                    padding: const EdgeInsets.only(left: 24),
                                    child: _buildRecordingTile(r, setSheet),
                                  ),
                                ),
                            ],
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

  Widget _buildRecordingTile(Map<String, dynamic> rec, [StateSetter? extraSet]) {
    final path = rec['path'] as String? ?? '';
    final name = rec['name'] as String? ?? 'Recording';
    final size = (rec['size'] as num?)?.toInt() ?? 0;
    final mod = (rec['modified'] as num?)?.toInt() ?? 0;
    final folder = rec['sourceFolder'] as String? ?? 'Recordings';
    final isCurrent = _playingRecPath == path;
    final playing = isCurrent && _isRecPlaying;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Column(
        children: [
          ListTile(
            dense: true,
            leading: IconButton.filled(
              icon: Icon(playing ? Icons.pause : Icons.play_arrow, size: 18),
              onPressed: () async {
                await _togglePlayRecording(path);
                if (extraSet != null) extraSet(() {});
              },
            ),
            title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '$folder • ${_fmtSize(size)} • ${_fmtDateMs(mod)}',
              style: const TextStyle(fontSize: 11),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Share Recording',
                  icon: const Icon(Icons.share, color: AppColors.gwenEmerald, size: 20),
                  onPressed: () => _shareRecording(path, name),
                ),
                IconButton(
                  tooltip: 'File Details & Location',
                  icon: const Icon(Icons.info_outline,
                      color: AppColors.gwenCyan, size: 20),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => FileDetailsScreen(filePath: path),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          if (isCurrent)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Row(
                children: [
                  Text(_fmtDur(_recPos), style: const TextStyle(fontSize: 10)),
                  Expanded(
                    child: Slider(
                      value: _recPos.inSeconds
                          .toDouble()
                          .clamp(0, _recDur.inSeconds.toDouble().clamp(1, 99999)),
                      max: _recDur.inSeconds.toDouble().clamp(1, 99999),
                      onChanged: (v) =>
                          _recPlayer.seek(Duration(seconds: v.round())),
                    ),
                  ),
                  Text(_fmtDur(_recDur), style: const TextStyle(fontSize: 10)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _loadContacts() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final status = await Permission.contacts.request();
    if (!status.isGranted) {
      setState(() {
        _loading = false;
        _error = 'Contacts permission required to show phone contacts.';
      });
      return;
    }
    try {
      final list = await FlutterContacts.getAll(
        properties: {ContactProperty.name, ContactProperty.phone},
      );
      setState(() {
        _contacts = list;
        _filtered = list;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Failed to load contacts: $e';
      });
    }
  }

  void _filter(String q) {
    final lower = q.toLowerCase();
    setState(() {
      _filtered = _contacts.where((c) {
        final name = (c.displayName ?? '').toLowerCase();
        final phones = c.phones.map((p) => p.number).join(' ');
        return name.contains(lower) || phones.contains(lower);
      }).toList();
    });
  }

  Future<void> _callNumber(String number) async {
    final cleaned = number.trim();
    if (cleaned.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: cleaned);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contacts, Dialer & Call Recordings'),
        actions: [
          IconButton(
            tooltip: 'Sync Call Logs & Recordings',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _loadCallLogs();
              _loadCallRecordings();
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.dialpad), text: 'Dialer'),
            Tab(icon: Icon(Icons.contacts), text: 'Contacts'),
            Tab(icon: Icon(Icons.history), text: 'History'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDialerTab(),
          _buildContactsTab(),
          _buildCallHistoryTab(),
        ],
      ),
    );
  }

  Widget _buildDialerTab() {
    const pad = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['*', '0', '#'],
    ];
    return Column(
      children: [
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _dialNumber.isEmpty ? 'Enter Number' : _dialNumber,
                style: TextStyle(
                  fontSize: _dialNumber.isEmpty ? 22 : 34,
                  fontWeight: FontWeight.bold,
                  color: _dialNumber.isEmpty ? Colors.white38 : Colors.white,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: pad
                .map(
                  (row) => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: row
                        .map(
                          (d) => Padding(
                            padding: const EdgeInsets.all(6),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.surface,
                                foregroundColor: Colors.white,
                                shape: const CircleBorder(),
                                minimumSize: const Size(70, 70),
                              ),
                              onPressed: () =>
                                  setState(() => _dialNumber += d),
                              child: Text(d,
                                  style: const TextStyle(fontSize: 24)),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.gwenEmerald,
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              ),
              onPressed: () => _callNumber(_dialNumber),
              icon: const Icon(Icons.call),
              label: const Text('Call'),
            ),
            const SizedBox(width: 16),
            IconButton(
              icon: const Icon(Icons.backspace_outlined),
              onPressed: () {
                if (_dialNumber.isNotEmpty) {
                  setState(() => _dialNumber =
                      _dialNumber.substring(0, _dialNumber.length - 1));
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildContactsTab() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadContacts,
                child: const Text('Grant & Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _searchController,
            onChanged: _filter,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search contacts...',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _filtered.length,
            itemBuilder: (context, idx) {
              final c = _filtered[idx];
              final phone =
                  c.phones.isNotEmpty ? c.phones.first.number : 'No number';
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.gwenPink.withValues(alpha: 0.25),
                  child: Text(
                    (c.displayName?.isNotEmpty == true)
                        ? c.displayName![0].toUpperCase()
                        : '?',
                  ),
                ),
                title: Text(c.displayName ?? 'Unnamed'),
                subtitle: Text(phone),
                onTap: c.phones.isNotEmpty
                    ? () => _openContactTimeline(
                        c.displayName ?? phone, phone)
                    : null,
                trailing: c.phones.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.call,
                            color: AppColors.gwenEmerald),
                        onPressed: () => _callNumber(phone),
                      )
                    : null,
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRecorderBanner() {
    final elapsedSec = _bgRecActive && _bgRecStartMs > 0
        ? ((DateTime.now().millisecondsSinceEpoch - _bgRecStartMs) / 1000)
            .clamp(0, 99999)
            .round()
        : 0;
    final elapsedStr =
        '${(elapsedSec ~/ 60).toString().padLeft(2, '0')}:${(elapsedSec % 60).toString().padLeft(2, '0')}';

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _bgRecActive ? Icons.fiber_manual_record : Icons.mic_none,
                  color: _bgRecActive ? Colors.redAccent : AppColors.gwenCyan,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _bgRecActive
                            ? '${_bgRecPaused ? 'Paused' : 'Background Recording'}: $elapsedStr ($_bgRecTag)'
                            : 'Persistent Background Audio Recorder',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const Text(
                        'Foreground service stays active even when app closes + auto-imports phone call recordings.',
                        style: TextStyle(fontSize: 11, color: Colors.white60),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (!_bgRecActive)
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.mic, size: 16),
                      label: const Text('Start Background Recording'),
                      onPressed: () => _startBackgroundRecording(),
                    ),
                  )
                else ...[
                  Expanded(
                    child: FilledButton.tonalIcon(
                      icon: Icon(_bgRecPaused ? Icons.play_arrow : Icons.pause,
                          size: 16),
                      label: Text(_bgRecPaused ? 'Resume' : 'Pause'),
                      onPressed: _togglePauseBackgroundRecording,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: Colors.redAccent),
                      icon: const Icon(Icons.stop, size: 16),
                      label: const Text('Stop & Save'),
                      onPressed: _stopBackgroundRecording,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCallHistoryTab() {
    final recordedCallsCount = _callLogs.where((c) {
      final name = c['name'] as String? ?? '';
      final number = c['number'] as String? ?? '';
      final dateMs = (c['dateMs'] as num?)?.toInt() ?? 0;
      final dur = (c['durationSec'] as num?)?.toInt() ?? 0;
      return _recordingsForCall(name, number, dateMs, dur).isNotEmpty;
    }).length;

    return Column(
      children: [
        _buildRecorderBanner(),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              ChoiceChip(
                label: Text('All Calls (${_callLogs.length})'),
                selected: _historyFilter == 'all',
                onSelected: (_) => setState(() => _historyFilter = 'all'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: Text('Recorded Calls ($recordedCallsCount)'),
                selected: _historyFilter == 'recorded',
                onSelected: (_) => setState(() => _historyFilter = 'recorded'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: Text('All Recordings (${_recordings.length})'),
                selected: _historyFilter == 'files',
                onSelected: (_) => setState(() => _historyFilter = 'files'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _historyFilter == 'files'
              ? _loadingRecordings
                  ? const Center(child: CircularProgressIndicator())
                  : _recordings.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'No stored call recordings found yet.',
                                style: TextStyle(color: Colors.white60),
                              ),
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                onPressed: _loadCallRecordings,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Rescan Recordings'),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadCallRecordings,
                          child: ListView.builder(
                            itemCount: _recordings.length,
                            itemBuilder: (_, idx) =>
                                _buildRecordingTile(_recordings[idx]),
                          ),
                        )
              : _loadingLogs
                  ? const Center(child: CircularProgressIndicator())
                  : _callLogs.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'No call history found (Grant Phone permission).',
                                style: TextStyle(color: Colors.white60),
                              ),
                              const SizedBox(height: 10),
                              FilledButton(
                                onPressed: _loadCallLogs,
                                child: const Text('Refresh'),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () async {
                            await _loadCallLogs();
                            await _loadCallRecordings();
                          },
                          child: Builder(
                            builder: (context) {
                              final visibleLogs = _historyFilter == 'recorded'
                                  ? _callLogs.where((c) {
                                      return _recordingsForCall(
                                        c['name'] as String? ?? '',
                                        c['number'] as String? ?? '',
                                        (c['dateMs'] as num?)?.toInt() ?? 0,
                                        (c['durationSec'] as num?)?.toInt() ?? 0,
                                      ).isNotEmpty;
                                    }).toList()
                                  : _callLogs;

                              if (visibleLogs.isEmpty) {
                                return const Center(
                                  child: Text('No matching recorded calls.',
                                      style: TextStyle(color: Colors.white60)),
                                );
                              }

                              return ListView.builder(
                                itemCount: visibleLogs.length,
                                itemBuilder: (context, idx) {
                                  final c = visibleLogs[idx];
                                  final name = (c['name'] as String? ?? '').isNotEmpty
                                      ? c['name'] as String
                                      : (c['number'] as String? ?? 'Unknown');
                                  final number = c['number'] as String? ?? '';
                                  final type = c['type'] as String? ?? 'Other';
                                  final durSec =
                                      (c['durationSec'] as num?)?.toInt() ?? 0;
                                  final dateMs =
                                      (c['dateMs'] as num?)?.toInt() ?? 0;
                                  final dt =
                                      DateTime.fromMillisecondsSinceEpoch(dateMs);
                                  final timeStr =
                                      '${dt.day}/${dt.month} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

                                  final icon = type == 'Incoming'
                                      ? Icons.call_received
                                      : type == 'Outgoing'
                                          ? Icons.call_made
                                          : Icons.call_missed;
                                  final color =
                                      type == 'Missed' || type == 'Rejected'
                                          ? Colors.redAccent
                                          : type == 'Incoming'
                                              ? AppColors.gwenEmerald
                                              : AppColors.gwenCyan;

                                  final isArchived = c['archived'] == true;
                                  final linked = _recordingsForCall(
                                      name, number, dateMs, durSec);

                                  return Card(
                                    margin: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 3),
                                    child: Column(
                                      children: [
                                        ListTile(
                                          leading: Icon(icon, color: color),
                                          title: Row(
                                            children: [
                                              Expanded(
                                                child: Text(name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis),
                                              ),
                                              if (linked.isNotEmpty)
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.gwenPink
                                                        .withValues(alpha: 0.2),
                                                    borderRadius:
                                                        BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    'Rec (${linked.length})',
                                                    style: const TextStyle(
                                                        fontSize: 10,
                                                        color:
                                                            AppColors.gwenPink,
                                                        fontWeight:
                                                            FontWeight.bold),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          subtitle: Text(
                                            '$type • $timeStr • ${durSec}s${isArchived ? " (Archived)" : ""}',
                                          ),
                                          onTap: () =>
                                              _openContactTimeline(name, number),
                                          trailing: IconButton(
                                            icon: const Icon(Icons.call,
                                                color: AppColors.gwenEmerald),
                                            onPressed: () => _callNumber(number),
                                          ),
                                        ),
                                        if (linked.isNotEmpty)
                                          ...linked
                                              .take(2)
                                              .map((r) => _buildRecordingTile(r)),
                                      ],
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
        ),
      ],
    );
  }
}
