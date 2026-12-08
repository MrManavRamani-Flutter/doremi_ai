import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/mobile_assistant_service.dart';
import '../theme/app_colors.dart';
import '../widgets/common_ui.dart';
import 'tools/accounts_vault_screen.dart';
import 'tools/calculator_screen.dart';
import 'tools/calendar_screen.dart';
import 'tools/contacts_dialer_screen.dart';
import 'tools/file_doc_reader_screen.dart';
import 'tools/media_camera_screen.dart';
import 'tools/system_tools_screen.dart';
import 'tools/tools_hub_screen.dart';

class MobileAssistantScreen extends StatefulWidget {
  const MobileAssistantScreen({super.key});

  @override
  State<MobileAssistantScreen> createState() => _MobileAssistantScreenState();
}

class _MobileAssistantScreenState extends State<MobileAssistantScreen> {
  static const _widgetChannel =
      MethodChannel('com.doremi.doremi_flutter/widget');
  final MobileAssistantService _service = MobileAssistantService();
  int _tabIndex = 3;

  @override
  void initState() {
    super.initState();
    _service.onOpenTool = _openToolByKey;
    _service.initialize().then((_) => _initWidgetChannel());
    _service.addListener(_onUpdate);
  }

  void _openToolByKey(String key) {
    if (!mounted) return;
    final Widget? screen = switch (key) {
      'calculator' => const CalculatorScreen(),
      'calendar' => const GujaratiEnglishCalendarScreen(),
      'contacts' => const ContactsDialerScreen(),
      'connectivity' => const ConnectivityManagerScreen(),
      'photos' => const MediaCameraScreen(initialTab: 0),
      'music' => const MediaCameraScreen(initialTab: 1),
      'files' => const FileDocReaderScreen(initialMode: 'all'),
      'cleaner' => const SecurityCleanerScreen(),
      'clock' => const ClockToolsScreen(),
      'translator' => const OfflineTranslatorScreen(),
      'vault' => const AccountsVaultScreen(),
      'sos' => const QuickAlertScreen(),
      _ => null,
    };
    if (screen != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    }
  }

  Future<void> _grantAllPermissions() async {
    final statuses = await [
      Permission.microphone,
      Permission.camera,
      Permission.contacts,
      Permission.photos,
      Permission.audio,
      Permission.bluetoothConnect,
    ].request();
    final granted = statuses.values.where((s) => s.isGranted).length;
    if (!mounted) return;
    AppUi.showSnack(
      context,
      'Granted $granted / ${statuses.length} permissions!',
      actionLabel: 'All Files',
      onAction: () {
        const MethodChannel('com.doremi.doremi_flutter/device')
            .invokeMethod('openSystemPanel', {'panel': 'all_files'});
      },
    );
  }

  Future<void> _initWidgetChannel() async {
    _widgetChannel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction' && call.arguments is String) {
        _handleWidgetAction(call.arguments as String);
      }
    });
    try {
      final initial = await _widgetChannel.invokeMethod<String>('getInitialAction');
      if (initial != null) {
        _handleWidgetAction(initial);
      }
    } catch (_) {}
  }

  void _handleWidgetAction(String action) {
    if (action == 'speak') {
      _service.toggleListening();
    } else if (action == 'battery') {
      setState(() => _tabIndex = 2);
      _service.announceBatteryNow();
    } else if (action == 'check') {
      setState(() => _tabIndex = 3);
      _service.runDiagnostics();
    }
  }

  @override
  void dispose() {
    _service.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _showAlarmDialog({AlarmItem? existing}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: existing != null
          ? TimeOfDay(hour: existing.hour, minute: existing.minute)
          : TimeOfDay.now(),
    );
    if (picked == null || !mounted) return;

    final labelController = TextEditingController(
        text: existing?.label ?? 'Good morning! Time to wake up!');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Alarm Label' : 'Edit Alarm'),
        content: TextField(
          controller: labelController,
          decoration: const InputDecoration(
            hintText: 'What should Doremi say?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(existing == null ? 'Set Alarm' : 'Save'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      if (existing == null) {
        await _service.addAlarm(
          picked.hour,
          picked.minute,
          labelController.text.trim(),
        );
        if (mounted) AppUi.showSnack(context, 'Alarm added!');
      } else {
        await _service.editAlarm(
          existing.id,
          picked.hour,
          picked.minute,
          labelController.text.trim(),
        );
        if (mounted) AppUi.showSnack(context, 'Alarm updated!');
      }
    }
  }

  Future<void> _showNoteDialog({NoteItem? existing}) async {
    final noteController = TextEditingController(text: existing?.text ?? '');
    DateTime? reminderTime = existing?.reminderTime;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add Note & Reminder' : 'Edit Note'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: noteController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Write your note...',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      reminderTime == null
                          ? 'No reminder set'
                          : 'Remind at: ${reminderTime!.hour.toString().padLeft(2, '0')}:${reminderTime!.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: ctx,
                        initialTime: reminderTime != null
                            ? TimeOfDay.fromDateTime(reminderTime!)
                            : TimeOfDay.now(),
                      );
                      if (t != null) {
                        final now = DateTime.now();
                        var dt = DateTime(
                            now.year, now.month, now.day, t.hour, t.minute);
                        if (dt.isBefore(now)) {
                          dt = dt.add(const Duration(days: 1));
                        }
                        setDialogState(() => reminderTime = dt);
                      }
                    },
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text('Set Time'),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final text = noteController.text.trim();
                if (text.isNotEmpty) {
                  if (existing == null) {
                    await _service.addNote(text, reminderTime: reminderTime);
                    if (mounted) AppUi.showSnack(context, 'Note saved!');
                  } else {
                    await _service.editNote(existing.id, text,
                        reminderTime: reminderTime);
                    if (mounted) AppUi.showSnack(context, 'Note updated!');
                  }
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: Row(
          children: [
            const Text(
              'Doremi OS',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.gwenEmerald.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${_service.batteryLevel}%',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gwenEmerald,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Accounts & Passwords',
            icon: const Icon(Icons.key_outlined, color: AppColors.gwenCyan),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AccountsVaultScreen()),
            ),
          ),
          IconButton(
            tooltip: _service.isListening ? 'Stop Listening' : 'Speak to Doremi',
            icon: Icon(
              _service.isListening ? Icons.mic : Icons.mic_none,
              color: _service.isListening ? AppColors.gwenPink : Colors.white,
            ),
            onPressed: _service.toggleListening,
          ),
          IconButton(
            tooltip: _service.isMuted ? 'Unmute Voice' : 'Mute Voice',
            icon: Icon(
              _service.isMuted ? Icons.volume_off : Icons.volume_up,
              color: _service.isMuted ? Colors.redAccent : AppColors.gwenCyan,
            ),
            onPressed: _service.toggleMute,
          ),
          if (_service.isSpeaking || _service.isAlarmRinging)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                ),
                onPressed: _service.stopVoice,
                icon: const Icon(Icons.stop_circle_outlined, size: 18),
                label: const Text('STOP'),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (_service.isListening || _service.lastSpokenCommand.isNotEmpty)
            Container(
              width: double.infinity,
              color: AppColors.surface,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    _service.isListening ? Icons.graphic_eq : Icons.record_voice_over,
                    size: 18,
                    color: AppColors.gwenCyan,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _service.isListening
                          ? (_service.lastSpokenCommand.isEmpty
                              ? 'Listening... Say "Battery", "Check device", "Note ...", or "Alarm 7:30"'
                              : _service.lastSpokenCommand)
                          : 'Heard: "${_service.lastSpokenCommand}"',
                      style: const TextStyle(fontSize: 12, color: Colors.white70),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          if (_service.pendingCommand != null)
            Container(
              width: double.infinity,
              color: AppColors.surface,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.help_outline, color: AppColors.gwenCyan),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Confirm Command?',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Text(
                          _service.pendingCommand!.summary,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _service.rejectPendingCommand,
                    style:
                        TextButton.styleFrom(foregroundColor: Colors.redAccent),
                    child: const Text('Reject'),
                  ),
                  const SizedBox(width: 4),
                  FilledButton(
                    onPressed: _service.confirmPendingCommand,
                    child: const Text('Confirm'),
                  ),
                ],
              ),
            ),
          if (_service.isAlarmRinging)
            Container(
              width: double.infinity,
              color: Colors.redAccent.withValues(alpha: 0.9),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.alarm_on, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'ALARM: ${_service.activeAlarmLabel ?? "Wake up!"}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: _service.stopVoice,
                    child: const Text('STOP'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                _buildAlarmsTab(),
                _buildNotesTab(),
                _buildBatteryTab(),
                ToolsHubScreen(service: _service),
                _buildSettingsTab(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _tabIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () => _showAlarmDialog(),
              icon: const Icon(Icons.add_alarm),
              label: const Text('Add Alarm'),
            )
          : _tabIndex == 1
              ? FloatingActionButton.extended(
                  onPressed: () => _showNoteDialog(),
                  icon: const Icon(Icons.note_add),
                  label: const Text('Add Note'),
                )
              : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.alarm),
            label: 'Alarms',
          ),
          NavigationDestination(
            icon: Icon(Icons.note_alt_outlined),
            label: 'Notes',
          ),
          NavigationDestination(
            icon: Icon(Icons.battery_charging_full),
            label: 'Battery',
          ),
          NavigationDestination(
            icon: Icon(Icons.apps_outlined),
            label: 'Tools',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _buildAlarmsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: AppColors.surface,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(Icons.record_voice_over, color: AppColors.gwenPink),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Voice Alarm wakes you up by speaking your label until you tap STOP or Mute.',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      _service.triggerVoiceAlarm('Test wake up alarm!'),
                  child: const Text('Test'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_service.alarms.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(
              child: Text(
                'No alarms set yet.\nTap "Add Alarm" to create a voice alarm.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
            ),
          )
        else
          ..._service.alarms.map(
            (alarm) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                onTap: () => _showAlarmDialog(existing: alarm),
                title: Text(
                  alarm.formattedTime,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text('${alarm.label} (Tap to edit)'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: alarm.enabled,
                      onChanged: (_) => _service.toggleAlarm(alarm.id),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.redAccent),
                      onPressed: () async {
                        final ok = await AppUi.confirmDialog(
                          context,
                          title: 'Delete Alarm?',
                          message: 'Delete alarm at ${alarm.formattedTime}?',
                          confirmText: 'Delete',
                          isDestructive: true,
                        );
                        if (!ok || !mounted) return;
                        await _service.deleteAlarm(alarm.id);
                        if (!mounted) return;
                        AppUi.showSnack(
                          context,
                          'Alarm deleted',
                          actionLabel: 'Restore',
                          onAction: () => _service.restoreAlarm(alarm.id),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (_service.deletedAlarms.isNotEmpty) ...[
          const SizedBox(height: 12),
          ExpansionTile(
            title: Text(
              'Recently Deleted Alarms (${_service.deletedAlarms.length})',
              style: const TextStyle(fontSize: 14, color: Colors.white70),
            ),
            children: _service.deletedAlarms
                .map(
                  (a) => ListTile(
                    dense: true,
                    title: Text('${a.formattedTime} — ${a.label}'),
                    trailing: TextButton(
                      onPressed: () {
                        _service.restoreAlarm(a.id);
                        AppUi.showSnack(context, 'Alarm restored!');
                      },
                      child: const Text('Restore'),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 16),
        const Text(
          'Real Voice Clips (Tap to Play)',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: MobileAssistantService.voiceClips.entries
              .map(
                (entry) => ActionChip(
                  avatar: const Icon(Icons.play_arrow, size: 18),
                  label: Text(entry.key),
                  onPressed: () => _service.playVoiceClip(entry.value),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildNotesTab() {
    if (_service.notes.isEmpty && _service.deletedNotes.isEmpty) {
      return const Center(
        child: Text(
          'No notes yet.\nTap "Add Note" to save a note or reminder.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white60),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_service.notes.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'No active notes.',
                style: TextStyle(color: Colors.white60),
              ),
            ),
          ),
        ..._service.notes.map((note) {
          final rem = note.reminderTime;
          final remText = rem == null
              ? 'Tap to edit • No reminder'
              : 'Reminder: ${rem.hour.toString().padLeft(2, '0')}:${rem.minute.toString().padLeft(2, '0')}';

          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              onTap: () => _showNoteDialog(existing: note),
              leading: Checkbox(
                value: note.isDone,
                onChanged: (_) => _service.toggleNoteDone(note.id),
              ),
              title: Text(
                note.text,
                style: TextStyle(
                  decoration: note.isDone ? TextDecoration.lineThrough : null,
                ),
              ),
              subtitle: Text(remText),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Speak Note',
                    icon: const Icon(Icons.volume_up_outlined),
                    onPressed: () => _service.speak('Note: ${note.text}'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: Colors.redAccent),
                    onPressed: () async {
                      final ok = await AppUi.confirmDialog(
                        context,
                        title: 'Delete Note?',
                        message: 'Move "${note.text}" to Trash?',
                        confirmText: 'Delete',
                        isDestructive: true,
                      );
                      if (!ok || !mounted) return;
                      await _service.deleteNote(note.id);
                      if (!mounted) return;
                      AppUi.showSnack(
                        context,
                        'Note deleted',
                        actionLabel: 'Restore',
                        onAction: () => _service.restoreNote(note.id),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        }),
        if (_service.deletedNotes.isNotEmpty)
          ExpansionTile(
            title: Text(
              'Recently Deleted Notes (${_service.deletedNotes.length})',
              style: const TextStyle(fontSize: 14, color: Colors.white70),
            ),
            children: _service.deletedNotes
                .map(
                  (n) => ListTile(
                    dense: true,
                    title: Text(n.text, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: TextButton(
                      onPressed: () {
                        _service.restoreNote(n.id);
                        AppUi.showSnack(context, 'Note restored!');
                      },
                      child: const Text('Restore'),
                    ),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  Widget _buildBatteryTab() {
    final isCharging = _service.batteryState == BatteryState.charging ||
        _service.batteryState == BatteryState.full;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: AppColors.surface,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Icon(
                  isCharging
                      ? Icons.battery_charging_full
                      : Icons.battery_std,
                  size: 56,
                  color: _service.batteryLevel <= 20
                      ? Colors.redAccent
                      : AppColors.gwenEmerald,
                ),
                const SizedBox(height: 8),
                Text(
                  '${_service.batteryLevel}%',
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Status: ${_service.batteryState.name.toUpperCase()}',
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _service.announceBatteryNow,
                  icon: const Icon(Icons.campaign_outlined),
                  label: const Text('Announce Battery Now'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: AppColors.surface,
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Low Battery Voice Alert'),
                subtitle: Text(
                    'Notify when battery drops to ${_service.lowBatteryThreshold}%'),
                value: _service.lowBatteryAlertEnabled,
                onChanged: (v) => _service.updateBatterySettings(lowAlert: v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Periodic Battery Update'),
                subtitle: Text(
                    'Notify every ${_service.periodicBatteryMinutes} minutes'),
                value: _service.periodicBatteryEnabled,
                onChanged: (v) =>
                    _service.updateBatterySettings(periodicAlert: v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pinWidgetToHomeScreen() async {
    try {
      final ok = await _widgetChannel.invokeMethod<bool>('pinWidget') ?? false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok
              ? 'Widget request sent! Confirm on your Home Screen.'
              : 'Long-press Home Screen -> Widgets -> Doremi AI Assistant.'),
        ),
      );
    } catch (_) {}
  }

  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.admin_panel_settings_outlined,
                color: AppColors.gwenEmerald),
            title: const Text('Grant All Phone Permissions'),
            subtitle: const Text('Mic, Camera, Contacts, Media, Bluetooth & Files'),
            trailing: FilledButton(
              onPressed: _grantAllPermissions,
              child: const Text('Grant'),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: AppColors.surface,
          child: ListTile(
            leading: const Icon(Icons.widgets_outlined, color: AppColors.gwenPink),
            title: const Text('Add Widget to Home Screen'),
            subtitle: const Text('Pin Doremi Speak, Battery & Check widget'),
            trailing: FilledButton(
              onPressed: _pinWidgetToHomeScreen,
              child: const Text('Add'),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: AppColors.surface,
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Require Command Confirmation'),
                subtitle: const Text('Ask Confirm / Reject before executing'),
                value: _service.requireCommandConfirmation,
                onChanged: _service.setRequireConfirmation,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Mute All Voices'),
                subtitle: const Text('Silence alarms, reminders & battery alerts'),
                value: _service.isMuted,
                onChanged: (_) => _service.toggleMute(),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.record_voice_over, color: AppColors.gwenCyan),
                title: const Text('Test Doremi Voice'),
                trailing: TextButton(
                  onPressed: () =>
                      _service.playVoiceClip('voices/doremi_check_done.mp3'),
                  child: const Text('Play'),
                ),
              ),
            ],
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
                Text(
                  'Low Battery Alert Threshold: ${_service.lowBatteryThreshold}%',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Slider(
                  value: _service.lowBatteryThreshold.toDouble(),
                  min: 10,
                  max: 40,
                  divisions: 6,
                  label: '${_service.lowBatteryThreshold}%',
                  onChanged: (v) =>
                      _service.updateBatterySettings(threshold: v.round()),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Periodic Battery Check Interval',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [15, 30, 60]
                      .map(
                        (mins) => ChoiceChip(
                          label: Text('$mins min'),
                          selected: _service.periodicBatteryMinutes == mins,
                          onSelected: (_) => _service.updateBatterySettings(
                              intervalMinutes: mins),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text(
            'Doremi OS v4.0.0+17',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

