import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';

class NoteItem {
  final String id;
  final String text;
  final DateTime? reminderTime;
  bool isDone;
  bool reminderTriggered;

  NoteItem({
    required this.id,
    required this.text,
    this.reminderTime,
    this.isDone = false,
    this.reminderTriggered = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'reminderTime': reminderTime?.toIso8601String(),
        'isDone': isDone,
        'reminderTriggered': reminderTriggered,
      };

  factory NoteItem.fromJson(Map<String, dynamic> json) => NoteItem(
        id: json['id'] as String,
        text: json['text'] as String,
        reminderTime: json['reminderTime'] != null
            ? DateTime.tryParse(json['reminderTime'] as String)
            : null,
        isDone: json['isDone'] as bool? ?? false,
        reminderTriggered: json['reminderTriggered'] as bool? ?? false,
      );
}

class AlarmItem {
  final String id;
  final int hour;
  final int minute;
  final String label;
  bool enabled;

  AlarmItem({
    required this.id,
    required this.hour,
    required this.minute,
    required this.label,
    this.enabled = true,
  });

  String get formattedTime {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'hour': hour,
        'minute': minute,
        'label': label,
        'enabled': enabled,
      };

  factory AlarmItem.fromJson(Map<String, dynamic> json) => AlarmItem(
        id: json['id'] as String,
        hour: json['hour'] as int,
        minute: json['minute'] as int,
        label: json['label'] as String? ?? 'Wake up!',
        enabled: json['enabled'] as bool? ?? true,
      );
}

class PendingCommand {
  final String id;
  final String rawText;
  final String actionType;
  final String summary;
  final Map<String, dynamic> payload;
  String status; // 'pending', 'executed', 'rejected'
  final DateTime timestamp;

  PendingCommand({
    required this.id,
    required this.rawText,
    required this.actionType,
    required this.summary,
    this.payload = const {},
    this.status = 'pending',
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

class DiagnosticResult {
  final String name;
  final bool passed;
  final String detail;

  DiagnosticResult({
    required this.name,
    required this.passed,
    required this.detail,
  });
}

class MobileAssistantService extends ChangeNotifier {
  static final MobileAssistantService _instance =
      MobileAssistantService._internal();
  factory MobileAssistantService() => _instance;
  MobileAssistantService._internal();

  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final Battery _battery = Battery();
  final SpeechToText _speech = SpeechToText();

  bool isListening = false;
  String lastSpokenCommand = '';
  bool requireCommandConfirmation = true;
  PendingCommand? pendingCommand;
  final List<PendingCommand> commandHistory = [];
  void Function(String toolKey)? onOpenTool;

  static const Map<String, String> voiceClips = {
    'Good Morning (Female)':
        'voices/universfield-female-voice-good-morning-242169.mp3',
    'Are You Ready?': 'voices/freesound_community-are-you-ready-90703.mp3',
    'Yeah Boy! (Success)': 'voices/universfield-yeah-boy-114748.mp3',
    'Doing! (Action)': 'voices/freesound_community-doing-107656.mp3',
    'Fire! (Urgent Alert)': 'voices/universfield-male-shouting-fire-259681.mp3',
    'Child No 1': 'voices/universfield-child-voice-no-02-242246.mp3',
    'Child No 2': 'voices/universfield-child-voice-no-243751.mp3',
    'Ehhh': 'voices/freesound_community-ehhhmp3-14559.mp3',
    'Girl Scream': 'voices/freesound_community-girl-scream-83987.mp3',
    'Evil Cartoon Laugh':
        'voices/freesound_community-funny-evil-cartoon-voice-with-laugh-14623.mp3',
    'Hysterical Laugh':
        'voices/applehillstudios-male-hysterical-laugh-645471.mp3',
  };

  bool _initialized = false;
  bool isMuted = false;
  bool isSpeaking = false;
  bool isAlarmRinging = false;
  String? activeAlarmLabel;
  String? lastAlertMessage;

  int batteryLevel = 0;
  BatteryState batteryState = BatteryState.unknown;
  bool lowBatteryAlertEnabled = true;
  int lowBatteryThreshold = 20;
  int periodicBatteryMinutes = 30;
  bool periodicBatteryEnabled = true;

  static const _widgetChannel =
      MethodChannel('com.doremi.doremi_flutter/widget');
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  List<NoteItem> notes = [];
  List<NoteItem> deletedNotes = [];
  List<AlarmItem> alarms = [];
  List<AlarmItem> deletedAlarms = [];
  List<DiagnosticResult> diagnostics = [];
  bool isRunningDiagnostics = false;

  Timer? _tickTimer;
  Timer? _alarmLoopTimer;
  DateTime? _lastBatteryNotifyTime;
  bool _lowBatteryNotified = false;
  bool _fullBatteryNotified = false;
  int? _lastTriggeredMinuteKey;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    await _tts.setLanguage('en-IN');
    await _tts.setPitch(1.03);
    await _tts.setSpeechRate(0.46);
    await _tts.setVolume(1.0);
    await _selectNaturalVoice();

    _tts.setStartHandler(() {
      isSpeaking = true;
      notifyListeners();
    });
    _tts.setCompletionHandler(() {
      isSpeaking = false;
      notifyListeners();
    });
    _tts.setCancelHandler(() {
      isSpeaking = false;
      notifyListeners();
    });

    await _loadData();
    await refreshBattery();
    _lastBatteryNotifyTime = DateTime.now();

    _battery.onBatteryStateChanged.listen((state) {
      batteryState = state;
      refreshBattery();
    });

    _tickTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _checkSchedule();
    });
  }

  Future<void> _selectNaturalVoice() async {
    try {
      final voices = await _tts.getVoices;
      if (voices is List) {
        Map<String, String>? bestVoice;
        // Known Google TTS female voice identifiers on Android
        const femaleHints = [
          'ene',
          'ena',
          'enc',
          'sfg',
          'tpf',
          'iol',
          'iog',
          'female',
          'woman',
        ];
        for (final v in voices) {
          if (v is Map) {
            final name = (v['name'] ?? '').toString().toLowerCase();
            final locale = (v['locale'] ?? '').toString().toLowerCase();
            final isFemale = femaleHints.any((h) => name.contains(h));
            if (locale.startsWith('en-in') && isFemale) {
              bestVoice = {
                'name': v['name'].toString(),
                'locale': v['locale'].toString(),
              };
              break;
            }
            if (bestVoice == null && locale.startsWith('en') && isFemale) {
              bestVoice = {
                'name': v['name'].toString(),
                'locale': v['locale'].toString(),
              };
            }
          }
        }
        if (bestVoice != null) {
          await _tts.setVoice(bestVoice);
        }
      }
    } catch (_) {}
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    isMuted = prefs.getBool('isMuted') ?? false;
    lowBatteryAlertEnabled = prefs.getBool('lowBatteryAlertEnabled') ?? true;
    lowBatteryThreshold = prefs.getInt('lowBatteryThreshold') ?? 20;
    periodicBatteryEnabled = prefs.getBool('periodicBatteryEnabled') ?? true;
    periodicBatteryMinutes = prefs.getInt('periodicBatteryMinutes') ?? 30;

    final notesRaw = prefs.getString('notes');
    if (notesRaw != null) {
      final list = jsonDecode(notesRaw) as List<dynamic>;
      notes = list
          .map((e) => NoteItem.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final delNotesRaw = prefs.getString('deletedNotes');
    if (delNotesRaw != null) {
      final list = jsonDecode(delNotesRaw) as List<dynamic>;
      deletedNotes = list
          .map((e) => NoteItem.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final alarmsRaw = prefs.getString('alarms');
    if (alarmsRaw != null) {
      final list = jsonDecode(alarmsRaw) as List<dynamic>;
      alarms = list
          .map((e) => AlarmItem.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final delAlarmsRaw = prefs.getString('deletedAlarms');
    if (delAlarmsRaw != null) {
      final list = jsonDecode(delAlarmsRaw) as List<dynamic>;
      deletedAlarms = list
          .map((e) => AlarmItem.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    notifyListeners();
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isMuted', isMuted);
    await prefs.setBool('lowBatteryAlertEnabled', lowBatteryAlertEnabled);
    await prefs.setInt('lowBatteryThreshold', lowBatteryThreshold);
    await prefs.setBool('periodicBatteryEnabled', periodicBatteryEnabled);
    await prefs.setInt('periodicBatteryMinutes', periodicBatteryMinutes);
    await prefs.setString(
        'notes', jsonEncode(notes.map((e) => e.toJson()).toList()));
    await prefs.setString(
        'deletedNotes', jsonEncode(deletedNotes.map((e) => e.toJson()).toList()));
    await prefs.setString(
        'alarms', jsonEncode(alarms.map((e) => e.toJson()).toList()));
    await prefs.setString(
        'deletedAlarms', jsonEncode(deletedAlarms.map((e) => e.toJson()).toList()));
  }

  Future<void> refreshHomeWidget() async {
    try {
      await _widgetChannel.invokeMethod('refreshWidget');
    } catch (_) {}
  }

  Future<void> toggleListening() async {
    if (isListening) {
      await _speech.stop();
      isListening = false;
      notifyListeners();
      return;
    }

    final available = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          isListening = false;
          notifyListeners();
        }
      },
      onError: (_) {
        isListening = false;
        notifyListeners();
      },
    );

    if (!available) {
      await speak('Microphone permission is required to listen.');
      return;
    }

    isListening = true;
    lastSpokenCommand = '';
    notifyListeners();

    await _speech.listen(
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.confirmation,
      ),
      onResult: (result) {
        lastSpokenCommand = result.recognizedWords;
        notifyListeners();
        if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
          isListening = false;
          notifyListeners();
          processVoiceCommand(result.recognizedWords.trim());
        }
      },
    );
  }

  Future<void> setRequireConfirmation(bool value) async {
    requireCommandConfirmation = value;
    notifyListeners();
  }

  Future<void> confirmPendingCommand() async {
    final cmd = pendingCommand;
    if (cmd == null) return;
    pendingCommand = null;
    cmd.status = 'executed';
    commandHistory.insert(0, cmd);
    notifyListeners();
    await _executeCommand(cmd);
  }

  Future<void> rejectPendingCommand() async {
    final cmd = pendingCommand;
    if (cmd == null) return;
    pendingCommand = null;
    cmd.status = 'rejected';
    commandHistory.insert(0, cmd);
    await _stopAllAudio();
    notifyListeners();
  }

  Future<void> _executeCommand(PendingCommand cmd) async {
    switch (cmd.actionType) {
      case 'battery':
        await announceBatteryNow();
        break;
      case 'check':
        await runDiagnostics();
        break;
      case 'note':
        final text = cmd.payload['text'] as String? ?? cmd.rawText;
        await addNote(text);
        await playVoiceClip('voices/doremi_note_saved.mp3');
        break;
      case 'alarm':
        final h = cmd.payload['hour'] as int?;
        final m = cmd.payload['minute'] as int?;
        if (h != null && m != null) {
          await addAlarm(h, m, 'Voice Alarm');
          await speak(
              'Alarm set for ${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}');
        } else {
          triggerVoiceAlarm('Voice Alarm');
        }
        break;
      case 'open_tool':
        final toolKey = cmd.payload['tool'] as String? ?? '';
        if (toolKey.isNotEmpty) {
          onOpenTool?.call(toolKey);
          await speak('Opening $toolKey');
        }
        break;
    }
  }

  Future<void> processVoiceCommand(String spoken) async {
    final cmd = spoken.toLowerCase().trim();

    if (cmd.contains('stop') || cmd.contains('mute') || cmd.contains('chup')) {
      if (pendingCommand != null) {
        await rejectPendingCommand();
      }
      await stopVoice();
      return;
    }

    if (pendingCommand != null) {
      if (cmd == 'no' ||
          cmd.contains('cancel') ||
          cmd.contains('reject') ||
          cmd.contains('mat karo')) {
        await rejectPendingCommand();
        return;
      }
      if (cmd == 'yes' ||
          cmd == 'ok' ||
          cmd.contains('confirm') ||
          cmd.contains('haan')) {
        await confirmPendingCommand();
        return;
      }
    }

    PendingCommand? parsed;
    if (cmd.contains('battery') || cmd.contains('charging')) {
      parsed = PendingCommand(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        rawText: spoken,
        actionType: 'battery',
        summary: 'Check & announce battery level',
      );
    } else if (cmd.contains('check') ||
        cmd.contains('diagnostic') ||
        cmd.contains('health') ||
        cmd.contains('device')) {
      parsed = PendingCommand(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        rawText: spoken,
        actionType: 'check',
        summary: 'Run full device health check',
      );
    } else if (cmd.contains('note') ||
        cmd.contains('remind') ||
        cmd.contains('yaad')) {
      final cleaned = spoken
          .replaceFirst(
              RegExp(r'^(add note|note|remind me|remind)\s*',
                  caseSensitive: false),
              '')
          .trim();
      final noteText = cleaned.isEmpty ? spoken : cleaned;
      parsed = PendingCommand(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        rawText: spoken,
        actionType: 'note',
        summary: 'Save note: "$noteText"',
        payload: {'text': noteText},
      );
    } else if (cmd.contains('alarm') || cmd.contains('wake')) {
      final match = RegExp(r'(\d{1,2})[:\s](\d{2})').firstMatch(cmd);
      if (match != null) {
        final h = int.tryParse(match.group(1)!) ?? 7;
        final m = int.tryParse(match.group(2)!) ?? 0;
        if (h >= 0 && h <= 23 && m >= 0 && m <= 59) {
          parsed = PendingCommand(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            rawText: spoken,
            actionType: 'alarm',
            summary:
                'Set alarm for ${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}',
            payload: {'hour': h, 'minute': m},
          );
        }
      }
      parsed ??= PendingCommand(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        rawText: spoken,
        actionType: 'alarm',
        summary: 'Trigger voice alarm',
      );
    } else {
      const toolRoutes = <String, List<String>>{
        'calculator': ['calculator', 'calc', 'hisab'],
        'calendar': ['calendar', 'gujarati', 'tithi', 'date'],
        'contacts': ['contact', 'dialer', 'call', 'phone'],
        'connectivity': ['wifi', 'internet', 'bluetooth'],
        'photos': ['photo', 'camera', 'gallery', 'hidden', 'pic'],
        'music': ['music', 'song', 'audio', 'player'],
        'files': ['file', 'pdf', 'doc', 'ppt', 'zip', 'read'],
        'cleaner': ['cleaner', 'security', 'storage', 'clean', 'cache'],
        'clock': ['clock', 'timer', 'stopwatch'],
        'translator': ['translate', 'translator', 'meaning'],
        'sos': ['sos', 'alert', 'flash', 'torch'],
      };
      for (final entry in toolRoutes.entries) {
        if (entry.value.any((kw) => cmd.contains(kw))) {
          parsed = PendingCommand(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            rawText: spoken,
            actionType: 'open_tool',
            summary: 'Open ${entry.key} tool',
            payload: {'tool': entry.key},
          );
          break;
        }
      }
    }

    if (parsed == null) {
      await speak('Command not recognized: $spoken');
      return;
    }

    if (requireCommandConfirmation) {
      pendingCommand = parsed;
      notifyListeners();
      await speak('Confirm: ${parsed.summary}. Tap Confirm or Reject.');
    } else {
      parsed.status = 'executed';
      commandHistory.insert(0, parsed);
      notifyListeners();
      await _executeCommand(parsed);
    }
  }

  Future<void> _stopAllAudio() async {
    await _audioPlayer.stop();
    await _tts.stop();
    isSpeaking = false;
  }

  Future<void> playVoiceClip(String assetPath) async {
    if (isMuted) return;
    await _stopAllAudio();
    await _audioPlayer.play(AssetSource(assetPath));
  }

  Future<void> speak(String text) async {
    lastAlertMessage = text;
    notifyListeners();
    if (isMuted) return;
    await _stopAllAudio();
    await _tts.speak(text);
  }

  Future<void> stopVoice() async {
    isAlarmRinging = false;
    activeAlarmLabel = null;
    _alarmLoopTimer?.cancel();
    _alarmLoopTimer = null;
    await _audioPlayer.stop();
    await _tts.stop();
    isSpeaking = false;
    notifyListeners();
  }

  Future<void> toggleMute() async {
    isMuted = !isMuted;
    if (isMuted) {
      await _audioPlayer.stop();
      await _tts.stop();
      isSpeaking = false;
    }
    await _saveData();
    notifyListeners();
  }

  Future<void> refreshBattery() async {
    try {
      batteryLevel = await _battery.batteryLevel;
      batteryState = await _battery.batteryState;
      refreshHomeWidget();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> announceBatteryNow() async {
    await refreshBattery();
    if (batteryLevel <= lowBatteryThreshold) {
      await playVoiceClip('voices/doremi_battery_low.mp3');
    } else {
      await playVoiceClip('voices/doremi_battery_ok.mp3');
    }
  }

  void _checkSchedule() async {
    final now = DateTime.now();

    // 1. Check Alarms
    final minuteKey = now.year * 100000000 +
        now.month * 1000000 +
        now.day * 10000 +
        now.hour * 100 +
        now.minute;
    if (_lastTriggeredMinuteKey != minuteKey) {
      for (final alarm in alarms) {
        if (alarm.enabled &&
            alarm.hour == now.hour &&
            alarm.minute == now.minute) {
          _lastTriggeredMinuteKey = minuteKey;
          triggerVoiceAlarm(alarm.label);
          break;
        }
      }
    }

    // 2. Check Note Reminders
    bool notesChanged = false;
    for (final note in notes) {
      if (!note.isDone &&
          !note.reminderTriggered &&
          note.reminderTime != null &&
          !now.isBefore(note.reminderTime!)) {
        note.reminderTriggered = true;
        notesChanged = true;
        await speak('Reminder: ${note.text}');
      }
    }
    if (notesChanged) {
      await _saveData();
      notifyListeners();
    }

    // 3. Check Battery Alerts
    await refreshBattery();
    if (lowBatteryAlertEnabled &&
        batteryLevel <= lowBatteryThreshold &&
        batteryState != BatteryState.charging &&
        !_lowBatteryNotified) {
      _lowBatteryNotified = true;
      await playVoiceClip('voices/doremi_battery_low.mp3');
    } else if (batteryLevel > lowBatteryThreshold + 5) {
      _lowBatteryNotified = false;
    }

    if (batteryLevel == 100 &&
        batteryState == BatteryState.full &&
        !_fullBatteryNotified) {
      _fullBatteryNotified = true;
      await playVoiceClip('voices/doremi_battery_ok.mp3');
    } else if (batteryLevel < 98) {
      _fullBatteryNotified = false;
    }

    if (periodicBatteryEnabled) {
      if (_lastBatteryNotifyTime != null &&
          now.difference(_lastBatteryNotifyTime!).inMinutes >=
              periodicBatteryMinutes) {
        _lastBatteryNotifyTime = now;
        await playVoiceClip('voices/doremi_battery_ok.mp3');
      }
    }
  }

  void triggerVoiceAlarm(String label) {
    isAlarmRinging = true;
    activeAlarmLabel = label;
    notifyListeners();

    playVoiceClip('voices/doremi_alarm.mp3');

    _alarmLoopTimer?.cancel();
    _alarmLoopTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!isAlarmRinging) {
        _alarmLoopTimer?.cancel();
        return;
      }
      if (!isMuted) {
        playVoiceClip('voices/doremi_alarm.mp3');
      }
    });
  }

  Future<void> addNote(String text, {DateTime? reminderTime}) async {
    notes.insert(
      0,
      NoteItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        text: text,
        reminderTime: reminderTime,
      ),
    );
    await _saveData();
    notifyListeners();
  }

  Future<void> toggleNoteDone(String id) async {
    final idx = notes.indexWhere((n) => n.id == id);
    if (idx != -1) {
      notes[idx].isDone = !notes[idx].isDone;
      await _saveData();
      notifyListeners();
    }
  }

  Future<void> editNote(String id, String newText, {DateTime? reminderTime}) async {
    final idx = notes.indexWhere((n) => n.id == id);
    if (idx != -1) {
      notes[idx] = NoteItem(
        id: id,
        text: newText,
        reminderTime: reminderTime,
        isDone: notes[idx].isDone,
        reminderTriggered: false,
      );
      await _saveData();
      notifyListeners();
    }
  }

  Future<void> deleteNote(String id) async {
    final idx = notes.indexWhere((n) => n.id == id);
    if (idx != -1) {
      final removed = notes.removeAt(idx);
      deletedNotes.insert(0, removed);
      if (deletedNotes.length > 25) deletedNotes.removeLast();
      await _saveData();
      notifyListeners();
    }
  }

  Future<void> restoreNote(String id) async {
    final idx = deletedNotes.indexWhere((n) => n.id == id);
    if (idx != -1) {
      final restored = deletedNotes.removeAt(idx);
      notes.insert(0, restored);
      await _saveData();
      notifyListeners();
    }
  }

  Future<void> _syncNativeAlarm(AlarmItem alarm) async {
    try {
      if (alarm.enabled) {
        await _widgetChannel.invokeMethod('scheduleNativeAlarm', {
          'id': alarm.id,
          'hour': alarm.hour,
          'minute': alarm.minute,
          'label': alarm.label,
        });
      } else {
        await _widgetChannel.invokeMethod('cancelNativeAlarm', {'id': alarm.id});
      }
    } catch (_) {}
  }

  Future<void> _cancelNativeAlarm(String id) async {
    try {
      await _widgetChannel.invokeMethod('cancelNativeAlarm', {'id': id});
    } catch (_) {}
  }

  Future<void> addAlarm(int hour, int minute, String label) async {
    final alarm = AlarmItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      hour: hour,
      minute: minute,
      label: label.isEmpty ? 'Wake up!' : label,
    );
    alarms.add(alarm);
    await _syncNativeAlarm(alarm);
    await _saveData();
    notifyListeners();
  }

  Future<void> editAlarm(String id, int hour, int minute, String label) async {
    final idx = alarms.indexWhere((a) => a.id == id);
    if (idx != -1) {
      alarms[idx] = AlarmItem(
        id: id,
        hour: hour,
        minute: minute,
        label: label.isEmpty ? 'Wake up!' : label,
        enabled: alarms[idx].enabled,
      );
      await _syncNativeAlarm(alarms[idx]);
      await _saveData();
      notifyListeners();
    }
  }

  Future<void> toggleAlarm(String id) async {
    final idx = alarms.indexWhere((a) => a.id == id);
    if (idx != -1) {
      alarms[idx].enabled = !alarms[idx].enabled;
      await _syncNativeAlarm(alarms[idx]);
      await _saveData();
      notifyListeners();
    }
  }

  Future<void> deleteAlarm(String id) async {
    final idx = alarms.indexWhere((a) => a.id == id);
    if (idx != -1) {
      final removed = alarms.removeAt(idx);
      await _cancelNativeAlarm(removed.id);
      deletedAlarms.insert(0, removed);
      if (deletedAlarms.length > 25) deletedAlarms.removeLast();
      await _saveData();
      notifyListeners();
    }
  }

  Future<void> restoreAlarm(String id) async {
    final idx = deletedAlarms.indexWhere((a) => a.id == id);
    if (idx != -1) {
      final restored = deletedAlarms.removeAt(idx);
      alarms.add(restored);
      await _syncNativeAlarm(restored);
      await _saveData();
      notifyListeners();
    }
  }

  Future<void> permanentDeleteNote(String id) async {
    deletedNotes.removeWhere((n) => n.id == id);
    await _saveData();
    notifyListeners();
  }

  Future<void> permanentDeleteAlarm(String id) async {
    deletedAlarms.removeWhere((a) => a.id == id);
    await _saveData();
    notifyListeners();
  }

  Future<void> emptyAlarmsAndNotesTrash() async {
    deletedNotes.clear();
    deletedAlarms.clear();
    await _saveData();
    notifyListeners();
  }

  Future<void> updateBatterySettings({
    bool? lowAlert,
    int? threshold,
    bool? periodicAlert,
    int? intervalMinutes,
  }) async {
    if (lowAlert != null) lowBatteryAlertEnabled = lowAlert;
    if (threshold != null) lowBatteryThreshold = threshold;
    if (periodicAlert != null) periodicBatteryEnabled = periodicAlert;
    if (intervalMinutes != null) periodicBatteryMinutes = intervalMinutes;
    await _saveData();
    notifyListeners();
  }

  Future<void> runDiagnostics() async {
    isRunningDiagnostics = true;
    diagnostics = [];
    notifyListeners();

    final results = <DiagnosticResult>[];

    // 1. Battery
    try {
      final lvl = await _battery.batteryLevel;
      final st = await _battery.batteryState;
      results.add(DiagnosticResult(
        name: 'Battery & Charging',
        passed: lvl >= 0,
        detail: '$lvl% (${st.name})',
      ));
    } catch (e) {
      results.add(DiagnosticResult(
        name: 'Battery & Charging',
        passed: false,
        detail: 'Error: $e',
      ));
    }

    // 2. Connectivity
    try {
      final conn = await Connectivity().checkConnectivity();
      final active = conn.where((c) => c != ConnectivityResult.none).toList();
      results.add(DiagnosticResult(
        name: 'Network & Wi-Fi',
        passed: active.isNotEmpty,
        detail: active.isEmpty
            ? 'Offline'
            : active.map((e) => e.name).join(', '),
      ));
    } catch (e) {
      results.add(DiagnosticResult(
        name: 'Network & Wi-Fi',
        passed: false,
        detail: 'Error: $e',
      ));
    }

    // 3. Accelerometer
    try {
      final event = await accelerometerEventStream()
          .first
          .timeout(const Duration(seconds: 2));
      results.add(DiagnosticResult(
        name: 'Accelerometer Sensor',
        passed: true,
        detail:
            'OK (x:${event.x.toStringAsFixed(1)}, y:${event.y.toStringAsFixed(1)}, z:${event.z.toStringAsFixed(1)})',
      ));
    } catch (_) {
      results.add(DiagnosticResult(
        name: 'Accelerometer Sensor',
        passed: false,
        detail: 'No sensor event received',
      ));
    }

    // 4. Gyroscope
    try {
      final event = await gyroscopeEventStream()
          .first
          .timeout(const Duration(seconds: 2));
      results.add(DiagnosticResult(
        name: 'Gyroscope Sensor',
        passed: true,
        detail:
            'OK (x:${event.x.toStringAsFixed(2)}, y:${event.y.toStringAsFixed(2)})',
      ));
    } catch (_) {
      results.add(DiagnosticResult(
        name: 'Gyroscope Sensor',
        passed: false,
        detail: 'No sensor event received',
      ));
    }

    // 5. TTS Voice Engine
    try {
      final langs = await _tts.getLanguages;
      results.add(DiagnosticResult(
        name: 'Voice / TTS Engine',
        passed: langs != null,
        detail: isMuted ? 'Ready (Currently Muted)' : 'Ready & Active',
      ));
    } catch (e) {
      results.add(DiagnosticResult(
        name: 'Voice / TTS Engine',
        passed: false,
        detail: 'Error: $e',
      ));
    }

    // 6. Deep Hardware, RAM, Camera, Sensors & Storage Audit
    try {
      final hw = await _deviceChannel
          .invokeMapMethod<String, dynamic>('getDeepHardwareDiagnostics');
      if (hw != null) {
        final totalRam = hw['totalRamMb'] ?? 0;
        final availRam = hw['availRamMb'] ?? 0;
        final lowMem = hw['lowMemory'] == true;
        results.add(DiagnosticResult(
          name: 'RAM & Memory Health',
          passed: !lowMem,
          detail: '${availRam}MB free / ${totalRam}MB total${lowMem ? " (Low Memory!)" : ""}',
        ));

        final temp = hw['batteryTempC'] ?? 0.0;
        final volt = hw['batteryVoltageMv'] ?? 0;
        final healthOk = hw['batteryHealthOk'] == true;
        results.add(DiagnosticResult(
          name: 'Battery Hardware',
          passed: healthOk && (temp as num) < 45,
          detail: '$temp°C | ${volt}mV | Health: ${healthOk ? "Good" : "Check"}',
        ));

        final camCount = hw['cameraCount'] ?? 0;
        final hasFlash = hw['hasFlash'] == true;
        results.add(DiagnosticResult(
          name: 'Camera & Flashlight',
          passed: (camCount as num) > 0,
          detail: '$camCount cameras detected | Flash: ${hasFlash ? "OK" : "Missing"}',
        ));

        final sensorsOk = hw['hasAccel'] == true &&
            hw['hasGyro'] == true &&
            hw['hasMag'] == true &&
            hw['hasProx'] == true &&
            hw['hasLight'] == true;
        results.add(DiagnosticResult(
          name: 'All Hardware Sensors',
          passed: sensorsOk,
          detail: 'Accel:${hw['hasAccel']} Gyro:${hw['hasGyro']} Mag:${hw['hasMag']} Prox:${hw['hasProx']} Light:${hw['hasLight']}',
        ));

        results.add(DiagnosticResult(
          name: 'Mic & Haptic Vibrator',
          passed: hw['hasMic'] == true && hw['hasVibrator'] == true,
          detail: 'Mic: ${hw['hasMic'] == true ? "OK" : "Issue"} | Vibrator: ${hw['hasVibrator'] == true ? "OK" : "Issue"}',
        ));
      }
    } catch (_) {}

    // 7. Local Storage
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('_diag_test', 'ok');
      final val = prefs.getString('_diag_test');
      results.add(DiagnosticResult(
        name: 'Permanent Local Storage',
        passed: val == 'ok',
        detail: val == 'ok' ? 'Read/Write OK' : 'Failed',
      ));
    } catch (e) {
      results.add(DiagnosticResult(
        name: 'Permanent Local Storage',
        passed: false,
        detail: 'Error: $e',
      ));
    }

    diagnostics = results;
    isRunningDiagnostics = false;
    notifyListeners();

    await playVoiceClip('voices/doremi_check_done.mp3');
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _alarmLoopTimer?.cancel();
    super.dispose();
  }
}

