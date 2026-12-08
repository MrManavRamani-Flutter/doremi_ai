import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    'good afternoon': {'Gujarati': 'શુભ બપોર', 'Hindi': 'शुभ दोपहर', 'English': 'Good afternoon'},
    'good evening': {'Gujarati': 'શુભ સાંજ', 'Hindi': 'शुभ संध्या', 'English': 'Good evening'},
    'good night': {'Gujarati': 'શુભ રાત્રી', 'Hindi': 'शुभ रात्रि', 'English': 'Good night'},
    'how are you': {'Gujarati': 'તમે કેમ છો?', 'Hindi': 'आप कैसे हैं?', 'English': 'How are you?'},
    'i am fine': {'Gujarati': 'હું મજામાં છું', 'Hindi': 'मैं ठीक हूँ', 'English': 'I am fine'},
    'thank you': {'Gujarati': 'આભાર', 'Hindi': 'धन्यवाद', 'English': 'Thank you'},
    'welcome': {'Gujarati': 'સ્વાગત છે', 'Hindi': 'स्वागत है', 'English': 'Welcome'},
    'what is your name': {'Gujarati': 'તમારું નામ શું છે?', 'Hindi': 'आपका नाम क्या है?', 'English': 'What is your name?'},
    'where are you': {'Gujarati': 'તમે ક્યાં છો?', 'Hindi': 'आप कहाँ हैं?', 'English': 'Where are you?'},
    'i need help': {'Gujarati': 'મને મદદ જોઈએ છે', 'Hindi': 'मुझे मदद चाहिए', 'English': 'I need help'},
    'call me': {'Gujarati': 'મને કૉલ કરો', 'Hindi': 'मुझे कॉल करें', 'English': 'Call me'},
    'open settings': {'Gujarati': 'સેટિંગ્સ ખોલો', 'Hindi': 'सेटिंग्स खोलें', 'English': 'Open settings'},
    'set alarm': {'Gujarati': 'એલાર્મ સેટ કરો', 'Hindi': 'अलार्म सेट करें', 'English': 'Set alarm'},
    'no internet': {'Gujarati': 'ઇન્ટરનેટ નથી', 'Hindi': 'इंटरनेट नहीं है', 'English': 'No internet'},
    'water': {'Gujarati': 'પાણી', 'Hindi': 'पानी', 'English': 'Water'},
    'food': {'Gujarati': 'ભોજન', 'Hindi': 'खाना', 'English': 'Food'},
    'help': {'Gujarati': 'મદદ', 'Hindi': 'मदद', 'English': 'Help'},
    'home': {'Gujarati': 'ઘર', 'Hindi': 'घर', 'English': 'Home'},
    'time': {'Gujarati': 'સમય', 'Hindi': 'समय', 'English': 'Time'},
    'today': {'Gujarati': 'આજે', 'Hindi': 'आज', 'English': 'Today'},
    'tomorrow': {'Gujarati': 'આવતીકાલે', 'Hindi': 'कल', 'English': 'Tomorrow'},
    'battery': {'Gujarati': 'બેટરી', 'Hindi': 'बैटरी', 'English': 'Battery'},
    'alarm': {'Gujarati': 'એલાર્મ', 'Hindi': 'अलार्म', 'English': 'Alarm'},
    'call': {'Gujarati': 'કૉલ કરો', 'Hindi': 'कॉल करें', 'English': 'Call'},
    'stop': {'Gujarati': 'રોકો', 'Hindi': 'रुको', 'English': 'Stop'},
    'start': {'Gujarati': 'શરૂ કરો', 'Hindi': 'शुरू करें', 'English': 'Start'},
    'yes': {'Gujarati': 'હા', 'Hindi': 'हाँ', 'English': 'Yes'},
    'no': {'Gujarati': 'ના', 'Hindi': 'नहीं', 'English': 'No'},
    'ok': {'Gujarati': 'બરાબર', 'Hindi': 'ठीक है', 'English': 'OK'},
    'please': {'Gujarati': 'કૃપા કરીને', 'Hindi': 'कृपया', 'English': 'Please'},
    'sorry': {'Gujarati': 'માફ કરશો', 'Hindi': 'माफ़ कीजिए', 'English': 'Sorry'},
    'my': {'Gujarati': 'મારું', 'Hindi': 'मेरा', 'English': 'My'},
    'your': {'Gujarati': 'તમારું', 'Hindi': 'आपका', 'English': 'Your'},
    'name': {'Gujarati': 'નામ', 'Hindi': 'नाम', 'English': 'Name'},
    'phone': {'Gujarati': 'ફોન', 'Hindi': 'फ़ोन', 'English': 'Phone'},
    'file': {'Gujarati': 'ફાઇલ', 'Hindi': 'फ़ाइल', 'English': 'File'},
    'folder': {'Gujarati': 'ફોલ્ડર', 'Hindi': 'फ़ोल्डर', 'English': 'Folder'},
    'photo': {'Gujarati': 'ફોટો', 'Hindi': 'फ़ोटो', 'English': 'Photo'},
    'video': {'Gujarati': 'વિડિઓ', 'Hindi': 'वीडियो', 'English': 'Video'},
    'music': {'Gujarati': 'સંગીત', 'Hindi': 'संगीत', 'English': 'Music'},
  };

  void _translate() {
    final text = _inputCtrl.text.trim().toLowerCase();
    if (text.isEmpty) return;
    if (_phrasebook.containsKey(text)) {
      setState(() => _translated = _phrasebook[text]![_targetLang]!);
      return;
    }
    // Phrase-first + word-by-word 100% offline lookup
    var result = text;
    final sortedKeys = _phrasebook.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final key in sortedKeys) {
      if (key.contains(' ') && result.contains(key)) {
        result = result.replaceAll(key, _phrasebook[key]![_targetLang]!);
      }
    }
    final words = result.split(RegExp(r'\s+'));
    final mapped = words.map((w) {
      final clean = w.replaceAll(RegExp(r'[^\w]'), '');
      if (_phrasebook.containsKey(clean)) return _phrasebook[clean]![_targetLang]!;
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
