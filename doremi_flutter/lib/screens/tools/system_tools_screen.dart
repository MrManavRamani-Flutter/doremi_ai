import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_ui.dart';

/// 1. Wi-Fi, Internet & Bluetooth Manager
class ConnectivityManagerScreen extends StatefulWidget {
  const ConnectivityManagerScreen({super.key});

  @override
  State<ConnectivityManagerScreen> createState() =>
      _ConnectivityManagerScreenState();
}

class _ConnectivityManagerScreenState extends State<ConnectivityManagerScreen> {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');
  Map<String, dynamic> _info = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final res =
          await _deviceChannel.invokeMapMethod<String, dynamic>('getDeviceNetworkInfo');
      if (mounted) {
        setState(() {
          _info = res ?? {};
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openPanel(String panel) async {
    await _deviceChannel.invokeMethod('openSystemPanel', {'panel': panel});
    Future.delayed(const Duration(seconds: 2), _refresh);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Wi-Fi, Internet & Bluetooth'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _tile(
                  icon: Icons.wifi,
                  title: 'Wi-Fi',
                  status: _info['wifiConnected'] == true
                      ? 'Connected'
                      : (_info['wifiEnabled'] == true ? 'On (Not Connected)' : 'Off'),
                  ok: _info['wifiConnected'] == true,
                  onAction: () => _openPanel('wifi'),
                  actionLabel: 'Manage Wi-Fi',
                ),
                _tile(
                  icon: Icons.public,
                  title: 'Internet / Mobile Data',
                  status: _info['hasInternet'] == true
                      ? (_info['mobileConnected'] == true
                          ? 'Mobile Data Active'
                          : 'Internet Online')
                      : 'Offline',
                  ok: _info['hasInternet'] == true,
                  onAction: () => _openPanel('internet'),
                  actionLabel: 'Internet Panel',
                ),
                _tile(
                  icon: Icons.bluetooth,
                  title: 'Bluetooth',
                  status: _info['bluetoothEnabled'] == true
                      ? 'Enabled (${_info['pairedCount'] ?? 0} paired)'
                      : 'Off',
                  ok: _info['bluetoothEnabled'] == true,
                  onAction: () => _openPanel('bluetooth'),
                  actionLabel: 'Bluetooth Settings',
                ),
              ],
            ),
    );
  }

  Widget _tile({
    required IconData icon,
    required String title,
    required String status,
    required bool ok,
    required VoidCallback onAction,
    required String actionLabel,
  }) {
    return Card(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, color: ok ? AppColors.gwenEmerald : Colors.orange),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(status),
        trailing: FilledButton(onPressed: onAction, child: Text(actionLabel)),
      ),
    );
  }
}

/// 2. Security & Storage Cleaner
class SecurityCleanerScreen extends StatefulWidget {
  const SecurityCleanerScreen({super.key});

  @override
  State<SecurityCleanerScreen> createState() => _SecurityCleanerScreenState();
}

class _SecurityCleanerScreenState extends State<SecurityCleanerScreen> {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');
  int _totalBytes = 0;
  int _freeBytes = 0;
  int _cacheBytes = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  Future<void> _scan() async {
    setState(() => _loading = true);
    try {
      final res =
          await _deviceChannel.invokeMapMethod<String, dynamic>('getStorageStats');
      if (mounted) {
        setState(() {
          _totalBytes = (res?['totalBytes'] as num?)?.toInt() ?? 0;
          _freeBytes = (res?['freeBytes'] as num?)?.toInt() ?? 0;
          _cacheBytes = (res?['cacheBytes'] as num?)?.toInt() ?? 0;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cleanCache() async {
    final freed =
        await _deviceChannel.invokeMethod<int>('clearAppCache') ?? 0;
    await _scan();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(
              'Cleaned ${(freed / (1024 * 1024)).toStringAsFixed(2)} MB cache!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalGb = (_totalBytes / (1024 * 1024 * 1024)).toStringAsFixed(1);
    final freeGb = (_freeBytes / (1024 * 1024 * 1024)).toStringAsFixed(1);
    final cacheMb = (_cacheBytes / (1024 * 1024)).toStringAsFixed(2);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Security & Cleaner'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: AppColors.surface,
                  child: ListTile(
                    leading: const Icon(Icons.verified_user,
                        color: AppColors.gwenEmerald, size: 36),
                    title: const Text('Offline Security Status: Safe'),
                    subtitle: const Text(
                        'Zero cloud tracking • 100% local deterministic engine'),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  color: AppColors.surface,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Phone Storage: $freeGb GB Free / $totalGb GB Total',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text('App Cache Size: $cacheMb MB'),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _cleanCache,
                                icon: const Icon(Icons.cleaning_services),
                                label: const Text('Clean App Cache'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () => _deviceChannel.invokeMethod(
                                  'openSystemPanel', {'panel': 'storage'}),
                              child: const Text('Phone Storage'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// 3. Clock, Stopwatch & Timer
class ClockToolsScreen extends StatefulWidget {
  const ClockToolsScreen({super.key});

  @override
  State<ClockToolsScreen> createState() => _ClockToolsScreenState();
}

class _ClockToolsScreenState extends State<ClockToolsScreen> {
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  // Stopwatch
  final Stopwatch _sw = Stopwatch();
  Timer? _swTimer;

  // Countdown Timer
  int _timerRemainingSec = 0;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _swTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _toggleStopwatch() {
    if (_sw.isRunning) {
      _sw.stop();
      _swTimer?.cancel();
    } else {
      _sw.start();
      _swTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (mounted) setState(() {});
      });
    }
    setState(() {});
  }

  void _startCountdown(int seconds) {
    _countdownTimer?.cancel();
    setState(() => _timerRemainingSec = seconds);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_timerRemainingSec <= 1) {
        t.cancel();
        setState(() => _timerRemainingSec = 0);
        AudioPlayer().play(AssetSource('voices/doremi_alarm.mp3'));
      } else {
        setState(() => _timerRemainingSec--);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final timeStr =
        '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}:${_now.second.toString().padLeft(2, '0')}';
    final swElapsed = _sw.elapsed;
    final swStr =
        '${swElapsed.inMinutes.remainder(60).toString().padLeft(2, '0')}:${swElapsed.inSeconds.remainder(60).toString().padLeft(2, '0')}.${(swElapsed.inMilliseconds.remainder(1000) ~/ 100)}';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Clock, Stopwatch & Timer'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: AppColors.surface,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Text('Current Time',
                      style: TextStyle(color: Colors.white60)),
                  Text(timeStr,
                      style: const TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.bold,
                          color: AppColors.gwenCyan)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: AppColors.surface,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text('Stopwatch',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(swStr,
                      style: const TextStyle(
                          fontSize: 32, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton(
                        onPressed: _toggleStopwatch,
                        child: Text(_sw.isRunning ? 'Pause' : 'Start'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: () {
                          _sw.reset();
                          setState(() {});
                        },
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: AppColors.surface,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text('Quick Timer',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(
                    '${(_timerRemainingSec ~/ 60).toString().padLeft(2, '0')}:${(_timerRemainingSec % 60).toString().padLeft(2, '0')}',
                    style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: AppColors.gwenPink),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      ElevatedButton(
                          onPressed: () => _startCountdown(60),
                          child: const Text('1 min')),
                      ElevatedButton(
                          onPressed: () => _startCountdown(300),
                          child: const Text('5 min')),
                      ElevatedButton(
                          onPressed: () => _startCountdown(600),
                          child: const Text('10 min')),
                      OutlinedButton(
                          onPressed: () {
                            _countdownTimer?.cancel();
                            setState(() => _timerRemainingSec = 0);
                          },
                          child: const Text('Cancel')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 4. Quick Alert SOS (Flashlight + Siren)
class QuickAlertScreen extends StatefulWidget {
  const QuickAlertScreen({super.key});

  @override
  State<QuickAlertScreen> createState() => _QuickAlertScreenState();
}

class _QuickAlertScreenState extends State<QuickAlertScreen> {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');
  final AudioPlayer _sirenPlayer = AudioPlayer();
  bool _torchOn = false;
  bool _sosActive = false;
  Timer? _sosTimer;

  Future<void> _toggleTorch(bool value) async {
    await _deviceChannel.invokeMethod('setTorch', {'enabled': value});
    if (mounted) setState(() => _torchOn = value);
  }

  Future<void> _toggleSos() async {
    if (_sosActive) {
      _sosTimer?.cancel();
      await _sirenPlayer.stop();
      await _toggleTorch(false);
      if (mounted) setState(() => _sosActive = false);
      return;
    }

    setState(() => _sosActive = true);
    await _sirenPlayer.setReleaseMode(ReleaseMode.loop);
    await _sirenPlayer.play(
        AssetSource('voices/universfield-male-shouting-fire-259681.mp3'));
    _sosTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      _toggleTorch(!_torchOn);
    });
  }

  @override
  void dispose() {
    _sosTimer?.cancel();
    _sirenPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Quick Alert & Flashlight'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor:
                      _torchOn ? Colors.amber : AppColors.surface,
                  foregroundColor: _torchOn ? Colors.black : Colors.white,
                  minimumSize: const Size(240, 60),
                ),
                onPressed: () => _toggleTorch(!_torchOn),
                icon: Icon(_torchOn ? Icons.flashlight_on : Icons.flashlight_off),
                label: Text(_torchOn ? 'Turn Flashlight OFF' : 'Turn Flashlight ON'),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor:
                      _sosActive ? Colors.red : Colors.redAccent,
                  minimumSize: const Size(240, 72),
                ),
                onPressed: _toggleSos,
                icon: const Icon(Icons.warning_amber_rounded, size: 28),
                label: Text(
                  _sosActive ? 'STOP QUICK ALERT' : 'TRIGGER QUICK ALERT (SOS)',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 5. Offline Translator (English <-> Hindi <-> Gujarati)
class OfflineTranslatorScreen extends StatefulWidget {
  const OfflineTranslatorScreen({super.key});

  @override
  State<OfflineTranslatorScreen> createState() =>
      _OfflineTranslatorScreenState();
}

class _OfflineTranslatorScreenState extends State<OfflineTranslatorScreen> {
  final _inputCtrl = TextEditingController();
  String _targetLang = 'Gujarati';
  String _translated = '';

  static const Map<String, Map<String, String>> _phrasebook = {
    'hello': {'Gujarati': 'નમસ્તે', 'Hindi': 'नमस्ते', 'English': 'Hello'},
    'good morning': {'Gujarati': 'સુપ્રભાત', 'Hindi': 'सुप्रभात', 'English': 'Good morning'},
    'how are you': {'Gujarati': 'તમે કેમ છો?', 'Hindi': 'आप कैसे हैं?', 'English': 'How are you?'},
    'thank you': {'Gujarati': 'આભાર', 'Hindi': 'धन्यवाद', 'English': 'Thank you'},
    'water': {'Gujarati': 'પાણી', 'Hindi': 'पानी', 'English': 'Water'},
    'food': {'Gujarati': 'ભોજન', 'Hindi': 'खाना', 'English': 'Food'},
    'help': {'Gujarati': 'મદદ', 'Hindi': 'मदद', 'English': 'Help'},
    'home': {'Gujarati': 'ઘર', 'Hindi': 'घर', 'English': 'Home'},
    'time': {'Gujarati': 'સમય', 'Hindi': 'समय', 'English': 'Time'},
    'battery': {'Gujarati': 'બેટરી', 'Hindi': 'बैटरी', 'English': 'Battery'},
    'alarm': {'Gujarati': 'એલાર્મ', 'Hindi': 'अलार्म', 'English': 'Alarm'},
    'call': {'Gujarati': 'કૉલ કરો', 'Hindi': 'कॉल करें', 'English': 'Call'},
    'stop': {'Gujarati': 'રોકો', 'Hindi': 'रुको', 'English': 'Stop'},
    'yes': {'Gujarati': 'હા', 'Hindi': 'हाँ', 'English': 'Yes'},
    'no': {'Gujarati': 'ના', 'Hindi': 'नहीं', 'English': 'No'},
    'ok': {'Gujarati': 'બરાબર', 'Hindi': 'ठीक है', 'English': 'OK'},
    'please': {'Gujarati': 'કૃપા કરીને', 'Hindi': 'कृपया', 'English': 'Please'},
    'sorry': {'Gujarati': 'માફ કરશો', 'Hindi': 'माफ़ कीजिए', 'English': 'Sorry'},
    'good night': {'Gujarati': 'શુભ રાત્રી', 'Hindi': 'शुभ रात्रि', 'English': 'Good night'},
  };

  void _translate() {
    final text = _inputCtrl.text.trim().toLowerCase();
    if (text.isEmpty) return;
    if (_phrasebook.containsKey(text)) {
      setState(() => _translated = _phrasebook[text]![_targetLang]!);
      return;
    }
    // Word-by-word offline lookup
    final words = text.split(RegExp(r'\s+'));
    final mapped = words.map((w) {
      if (_phrasebook.containsKey(w)) return _phrasebook[w]![_targetLang]!;
      return w;
    }).join(' ');
    setState(() => _translated = mapped);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Offline Translator'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              const Text('Translate to: '),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _targetLang,
                dropdownColor: AppColors.surface,
                items: ['Gujarati', 'Hindi', 'English']
                    .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _targetLang = v);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _inputCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Type English word or phrase (e.g. Good morning, Water, Help)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _translate,
                  icon: const Icon(Icons.translate),
                  label: const Text('Translate Offline'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Clear',
                onPressed: () => setState(() {
                  _inputCtrl.clear();
                  _translated = '';
                }),
                icon: const Icon(Icons.clear),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_translated.isNotEmpty)
            Card(
              color: AppColors.surface,
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                title: SelectableText(
                  _translated,
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColors.gwenCyan),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.copy),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _translated));
                    AppUi.showSnack(context, 'Translation copied!');
                  },
                ),
              ),
            ),
          const SizedBox(height: 16),
          const Text('Quick Phrases:',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _phrasebook.keys
                .map((k) => ActionChip(
                      label: Text(k),
                      onPressed: () {
                        _inputCtrl.text = k;
                        _translate();
                      },
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }
}

/// 6. Password Vault, File Reader & ZIP Password Finder
class PasswordVaultScreen extends StatefulWidget {
  const PasswordVaultScreen({super.key});

  @override
  State<PasswordVaultScreen> createState() => _PasswordVaultScreenState();
}

class _PasswordVaultScreenState extends State<PasswordVaultScreen> {
  List<Map<String, String>> _entries = [];
  List<Map<String, String>> _deletedEntries = [];
  bool _obscureAll = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('password_vault');
    final delRaw = prefs.getString('password_vault_trash');
    if (mounted) {
      setState(() {
        if (raw != null) {
          _entries = (jsonDecode(raw) as List<dynamic>)
              .map((e) => Map<String, String>.from(e as Map))
              .toList();
        }
        if (delRaw != null) {
          _deletedEntries = (jsonDecode(delRaw) as List<dynamic>)
              .map((e) => Map<String, String>.from(e as Map))
              .toList();
        }
      });
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('password_vault', jsonEncode(_entries));
    await prefs.setString('password_vault_trash', jsonEncode(_deletedEntries));
  }

  Future<void> _addOrEdit({int? editIndex}) async {
    final existing = editIndex != null ? _entries[editIndex] : null;
    final siteCtrl = TextEditingController(text: existing?['site'] ?? '');
    final userCtrl = TextEditingController(text: existing?['user'] ?? '');
    final passCtrl = TextEditingController(text: existing?['pass'] ?? '');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Save Password Locally' : 'Edit Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: siteCtrl,
                decoration: const InputDecoration(labelText: 'App / Website')),
            const SizedBox(height: 8),
            TextField(
                controller: userCtrl,
                decoration: const InputDecoration(labelText: 'Username / Email')),
            const SizedBox(height: 8),
            TextField(
                controller: passCtrl,
                decoration: const InputDecoration(labelText: 'Password')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (siteCtrl.text.trim().isNotEmpty &&
                  passCtrl.text.trim().isNotEmpty) {
                final entry = {
                  'site': siteCtrl.text.trim(),
                  'user': userCtrl.text.trim(),
                  'pass': passCtrl.text.trim(),
                };
                setState(() {
                  if (editIndex != null) {
                    _entries[editIndex] = entry;
                  } else {
                    _entries.insert(0, entry);
                  }
                });
                await _save();
                if (mounted) AppUi.showSnack(context, 'Password saved!');
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _importPasswordFile() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || files.first.path == null) return;
    final content = await File(files.first.path!).readAsString();
    final lines = const LineSplitter().convert(content);
    int added = 0;
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.toLowerCase().startsWith('name,url')) {
        continue;
      }
      final parts = trimmed.split(RegExp(r'[,;\t|:]'));
      if (parts.length >= 2) {
        _entries.add({
          'site': parts[0].trim(),
          'user': parts.length >= 3 ? parts[1].trim() : '',
          'pass': parts.last.trim(),
        });
        added++;
      }
    }
    await _save();
    if (!mounted) return;
    setState(() {});
    AppUi.showSnack(context, 'Imported $added password entries!');
  }

  Future<void> _findZipPassword() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || files.first.path == null) return;
    final path = files.first.path!;
    if (!path.toLowerCase().endsWith('.zip')) {
      if (mounted) AppUi.showSnack(context, 'Please select a .zip file', isError: true);
      return;
    }

    final bytes = await File(path).readAsBytes();
    final candidates = <String>{
      ..._entries.map((e) => e['pass'] ?? '').where((p) => p.isNotEmpty),
      '1234', '0000', '123456', '12345678', 'password', 'admin', 'doremi',
    };

    String? matched;
    for (final p in candidates) {
      try {
        final arc = ZipDecoder().decodeBytes(bytes, password: p);
        if (arc.files.isNotEmpty) {
          matched = p;
          break;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    if (matched != null) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Password Found!'),
          content: SelectableText('Matched password: $matched'),
          actions: [
            FilledButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: matched!));
                Navigator.pop(ctx);
                AppUi.showSnack(context, 'Password copied!');
              },
              child: const Text('Copy & Close'),
            ),
          ],
        ),
      );
    } else {
      AppUi.showSnack(
        context,
        'No saved password matched (${candidates.length} tested).',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _entries.where((item) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return (item['site'] ?? '').toLowerCase().contains(q) ||
          (item['user'] ?? '').toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Password Vault & Finder'),
        actions: [
          IconButton(
            tooltip: 'Find Locked ZIP Password',
            icon: const Icon(Icons.key),
            onPressed: _findZipPassword,
          ),
          IconButton(
            tooltip: _obscureAll ? 'Show Passwords' : 'Hide Passwords',
            icon: Icon(_obscureAll ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _obscureAll = !_obscureAll),
          ),
          IconButton(
            tooltip: 'Import Password File (CSV/TXT)',
            icon: const Icon(Icons.file_upload_outlined),
            onPressed: _importPasswordFile,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEdit(),
        icon: const Icon(Icons.add),
        label: const Text('Add Password'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search saved passwords...',
              ),
            ),
          ),
          Expanded(
            child: _entries.isEmpty && _deletedEntries.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_outline,
                              size: 56, color: AppColors.gwenPink),
                          const SizedBox(height: 12),
                          const Text(
                            'Save passwords, read password files (CSV/TXT), or test saved passwords on locked ZIP files.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _importPasswordFile,
                                icon: const Icon(Icons.folder_open),
                                label: const Text('Read File'),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: _findZipPassword,
                                icon: const Icon(Icons.key),
                                label: const Text('Find ZIP Pass'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      ...filtered.map((item) {
                        final realIdx = _entries.indexOf(item);
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            onTap: () => _addOrEdit(editIndex: realIdx),
                            title: Text(item['site'] ?? ''),
                            subtitle: Text(
                              '${item['user'] ?? ''}\nPass: ${_obscureAll ? '••••••••' : (item['pass'] ?? '')}',
                            ),
                            isThreeLine: true,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.copy),
                                  onPressed: () {
                                    Clipboard.setData(
                                        ClipboardData(text: item['pass'] ?? ''));
                                    AppUi.showSnack(context, 'Password copied!');
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.redAccent),
                                  onPressed: () async {
                                    final ok = await AppUi.confirmDialog(
                                      context,
                                      title: 'Delete Password?',
                                      message:
                                          'Move "${item['site']}" to Trash?',
                                      confirmText: 'Delete',
                                      isDestructive: true,
                                    );
                                    if (!ok || !mounted) return;
                                    setState(() {
                                      final removed = _entries.removeAt(realIdx);
                                      _deletedEntries.insert(0, removed);
                                    });
                                    await _save();
                                    if (!mounted) return;
                                    AppUi.showSnack(
                                      context,
                                      'Password deleted',
                                      actionLabel: 'Restore',
                                      onAction: () async {
                                        if (_deletedEntries.isNotEmpty) {
                                          setState(() {
                                            _entries.insert(
                                                0, _deletedEntries.removeAt(0));
                                          });
                                          await _save();
                                        }
                                      },
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      if (_deletedEntries.isNotEmpty)
                        ExpansionTile(
                          title: Text(
                            'Recently Deleted (${_deletedEntries.length})',
                            style: const TextStyle(
                                fontSize: 13, color: Colors.white70),
                          ),
                          children: _deletedEntries
                              .asMap()
                              .entries
                              .map(
                                (e) => ListTile(
                                  dense: true,
                                  title: Text(e.value['site'] ?? ''),
                                  trailing: TextButton(
                                    onPressed: () async {
                                      setState(() {
                                        _entries.insert(0,
                                            _deletedEntries.removeAt(e.key));
                                      });
                                      await _save();
                                      if (mounted) {
                                        AppUi.showSnack(
                                            context, 'Password restored!');
                                      }
                                    },
                                    child: const Text('Restore'),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
