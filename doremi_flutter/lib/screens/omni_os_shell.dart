import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/mobile_assistant_service.dart';
import '../theme/app_colors.dart';
import '../theme/theme_manager.dart';
import '../widgets/common_ui.dart';
import 'tools/accounts_vault_screen.dart';
import 'tools/app_activity_log_screen.dart';
import 'tools/calculator_screen.dart';
import 'tools/calendar_screen.dart';
import 'tools/contacts_dialer_screen.dart';
import 'tools/file_doc_reader_screen.dart';
import 'tools/folder_explorer_screen.dart';
import 'tools/issue_queue_screen.dart';
import 'tools/media_camera_screen.dart';
import 'tools/system_tools_screen.dart';
import 'tools/theme_studio_screen.dart';
import 'tools/trash_bin_screen.dart';

class OmniOsShell extends StatefulWidget {
  const OmniOsShell({super.key});

  @override
  State<OmniOsShell> createState() => _OmniOsShellState();
}

class _OmniOsShellState extends State<OmniOsShell> {
  static const _widgetChannel =
      MethodChannel('com.doremi.doremi_flutter/widget');
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  final MobileAssistantService _service = MobileAssistantService();
  final ThemeManager _themeMgr = ThemeManager();
  int _tabIndex = 0;

  Map<String, bool> _permStatus = {};
  bool _hasAllFiles = false;

  @override
  void initState() {
    super.initState();
    _service.onOpenTool = _openToolByKey;
    _service.initialize().then((_) => _initWidgetChannel());
    _service.addListener(_onUpdate);
    _themeMgr.addListener(_onUpdate);
    _checkPermissions();
  }

  @override
  void dispose() {
    _service.removeListener(_onUpdate);
    _themeMgr.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _checkPermissions() async {
    final map = <String, bool>{
      'Photos': await Permission.photos.isGranted,
      'Videos': await Permission.videos.isGranted,
      'Audio': await Permission.audio.isGranted,
      'Mic': await Permission.microphone.isGranted,
      'Camera': await Permission.camera.isGranted,
      'Contacts': await Permission.contacts.isGranted,
      'Calendar': await Permission.calendarFullAccess.isGranted,
    };
    bool allFiles = false;
    try {
      allFiles =
          await _deviceChannel.invokeMethod<bool>('hasAllFilesPermission') ??
              false;
    } catch (_) {}
    if (mounted) {
      setState(() {
        _permStatus = map;
        _hasAllFiles = allFiles;
      });
    }
  }

  Future<void> _grantAllPermissions() async {
    final statuses = await [
      Permission.photos,
      Permission.videos,
      Permission.audio,
      Permission.microphone,
      Permission.camera,
      Permission.contacts,
      Permission.calendarFullAccess,
      Permission.bluetoothConnect,
    ].request();
    await _checkPermissions();
    final permDenied = statuses.values.any((s) => s.isPermanentlyDenied);
    if (permDenied && mounted) {
      final open = await AppUi.confirmDialog(
        context,
        title: 'Some Permissions Blocked',
        message:
            'One or more permissions are permanently denied. Open App Settings -> Permissions to enable them.',
        confirmText: 'Open Settings',
      );
      if (open) await openAppSettings();
      await _checkPermissions();
    }
    if (!_hasAllFiles && mounted) {
      final open = await AppUi.confirmDialog(
        context,
        title: 'Enable All Files Access',
        message:
            'To scan hidden folders, ZIPs, PDFs, and password files, turn ON "Allow access to manage all files" on the next screen.',
        confirmText: 'Open Settings',
      );
      if (open) {
        await _deviceChannel.invokeMethod('openSystemPanel', {'panel': 'all_files'});
        Future.delayed(const Duration(seconds: 2), _checkPermissions);
      }
    }
  }

  Future<void> _initWidgetChannel() async {
    _widgetChannel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction' && call.arguments is String) {
        _handleWidgetAction(call.arguments as String);
      }
    });
    try {
      final initial =
          await _widgetChannel.invokeMethod<String>('getInitialAction');
      if (initial != null) _handleWidgetAction(initial);
    } catch (_) {}
  }

  void _handleWidgetAction(String action) {
    if (action == 'speak') {
      _service.toggleListening();
    } else if (action == 'battery') {
      setState(() => _tabIndex = 3);
      _service.announceBatteryNow();
    } else if (action == 'check') {
      setState(() => _tabIndex = 0);
      _service.runDiagnostics();
    }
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
      'videos' => const MediaCameraScreen(initialTab: 2),
      'files' => const FileDocReaderScreen(initialMode: 'all'),
      'folders' => const FolderExplorerScreen(),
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

  void _push(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final missingCount =
        _permStatus.values.where((v) => !v).length + (_hasAllFiles ? 0 : 1);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: Text(_themeMgr.appName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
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
            tooltip: 'Theme & Font Studio',
            icon: const Icon(Icons.palette_outlined, color: AppColors.gwenPink),
            onPressed: () => _push(const ThemeStudioScreen()),
          ),
          IconButton(
            tooltip: 'Trash / Recycle Bin',
            icon: const Icon(Icons.delete_sweep_outlined, color: Colors.amber),
            onPressed: () => _push(TrashBinScreen(service: _service)),
          ),
          IconButton(
            tooltip: 'Accounts & Passwords',
            icon: const Icon(Icons.key_outlined, color: AppColors.gwenCyan),
            onPressed: () => _push(const AccountsVaultScreen()),
          ),
          IconButton(
            tooltip: _service.isListening ? 'Stop Listening' : 'Voice Command',
            icon: Icon(
              _service.isListening ? Icons.mic : Icons.mic_none,
              color: _service.isListening ? AppColors.gwenPink : Colors.white,
            ),
            onPressed: _service.toggleListening,
          ),
          if (_service.isSpeaking || _service.isAlarmRinging)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                onPressed: _service.stopVoice,
                child: const Text('STOP'),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (missingCount > 0)
            Material(
              color: Colors.amber.withValues(alpha: 0.14),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: Colors.amber, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$missingCount permissions needed for full phone scanning',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    TextButton(
                      onPressed: _grantAllPermissions,
                      child: const Text('Grant Now'),
                    ),
                  ],
                ),
              ),
            ),
          if (_service.pendingCommand != null)
            Container(
              color: AppColors.surface,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.help_outline, color: AppColors.gwenCyan),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Confirm: ${_service.pendingCommand!.summary}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  TextButton(
                    onPressed: _service.rejectPendingCommand,
                    style:
                        TextButton.styleFrom(foregroundColor: Colors.redAccent),
                    child: const Text('Reject'),
                  ),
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
              color: Colors.redAccent,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.alarm_on, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'ALARM: ${_service.activeAlarmLabel ?? "Wake up!"}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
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
                _buildHomeDashboard(),
                _buildMediaFilesHub(),
                _buildScheduleTab(),
                _buildSystemTab(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.folder_copy), label: 'Files & Media'),
          NavigationDestination(icon: Icon(Icons.event_note), label: 'Schedule'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'System'),
        ],
      ),
    );
  }

  Widget _buildHomeDashboard() {
    final radius = _themeMgr.cardRadius;
    final tiles = [
      ('Files & Folders', Icons.folder_open, AppColors.gwenCyan, const FolderExplorerScreen()),
      ('Wi-Fi & BT', Icons.wifi, AppColors.gwenCyan, const ConnectivityManagerScreen()),
      ('Contacts & Dialer', Icons.call, AppColors.gwenEmerald, const ContactsDialerScreen()),
      ('Calculator', Icons.calculate, AppColors.gwenEmerald, const CalculatorScreen()),
      ('Gujarati Calendar', Icons.calendar_month, AppColors.gwenPink, const GujaratiEnglishCalendarScreen()),
      ('Clock & Timer', Icons.timer, AppColors.gwenCyan, const ClockToolsScreen()),
      ('Translator', Icons.translate, Colors.lightBlueAccent, const OfflineTranslatorScreen()),
      ('Cleaner & Sec', Icons.cleaning_services, Colors.tealAccent, const SecurityCleanerScreen()),
      ('Quick Alert SOS', Icons.warning_amber, Colors.orangeAccent, const QuickAlertScreen()),
      ('App Activity Logs', Icons.history_toggle_off, Colors.amber, const AppActivityLogScreen()),
      ('Accounts & Vault', Icons.key, AppColors.gwenPink, const AccountsVaultScreen()),
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular((radius + 4).clamp(6.0, 28.0)),
            gradient: const LinearGradient(
              colors: [Color(0xFF1F233A), Color(0xFF161828)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: AppColors.gwenCyan.withValues(alpha: 0.35),
              width: 1.2,
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.gwenEmerald.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.health_and_safety,
                        color: AppColors.gwenEmerald, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${_themeMgr.appName} Control',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16)),
                        Text(
                          _service.diagnostics.isEmpty
                              ? 'Battery ${_service.batteryLevel}% (${_service.batteryState.name})'
                              : '${_service.diagnostics.where((d) => d.passed).length}/${_service.diagnostics.length} hardware checks healthy',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _service.isRunningDiagnostics
                        ? null
                        : _service.runDiagnostics,
                    icon: const Icon(Icons.radar, size: 16),
                    label: Text(_service.isRunningDiagnostics ? '...' : 'Scan'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_service.isRunningDiagnostics)
                const LinearProgressIndicator(minHeight: 4)
              else
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (_service.batteryLevel / 100.0).clamp(0.0, 1.0),
                    minHeight: 5,
                    backgroundColor: Colors.white12,
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _push(TrashBinScreen(service: _service)),
                      icon: const Icon(Icons.delete_sweep_outlined,
                          size: 16, color: Colors.amber),
                      label: const Text('Trash / Restore',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _service.toggleListening,
                      icon: const Icon(Icons.mic,
                          size: 16, color: AppColors.gwenPink),
                      label: const Text('Voice Cmd',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_service.diagnostics.isNotEmpty)
          ..._service.diagnostics.map(
            (d) => ListTile(
              dense: true,
              leading: Icon(
                d.passed ? Icons.check_circle : Icons.error,
                size: 18,
                color: d.passed ? AppColors.gwenEmerald : Colors.redAccent,
              ),
              title: Text(d.name, style: const TextStyle(fontSize: 13)),
              subtitle: Text(d.detail, style: const TextStyle(fontSize: 11)),
            ),
          ),
        const SizedBox(height: 12),
        if (_themeMgr.useListLayout)
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tiles.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final (title, icon, color, screen) = tiles[idx];
              return Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.16),
                    child: Icon(icon, color: color, size: 22),
                  ),
                  title: Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 14)),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: () => _push(screen),
                ),
              );
            },
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tiles.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.7,
            ),
            itemBuilder: (context, idx) {
              final (title, icon, color, screen) = tiles[idx];
              return InkWell(
                onTap: () => _push(screen),
                borderRadius: BorderRadius.circular(radius),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _themeMgr.current.surface,
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(color: color.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(icon, color: color, size: 26),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(title,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13)),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildMediaFilesHub() {
    final items = [
      ('Direct File & Folder Explorer', 'Browse every folder, sort by date ↑↓ & filter format', Icons.folder_open, AppColors.gwenCyan, const FolderExplorerScreen()),
      ('Photos & Hidden Scanner', 'Scan camera, gallery & hidden folders', Icons.photo_library, AppColors.gwenPink, const MediaCameraScreen(initialTab: 0)),
      ('Audio & Music Player', 'Scan & play all MP3, WAV, M4A files', Icons.library_music, Colors.purpleAccent, const MediaCameraScreen(initialTab: 1)),
      ('Video Player', 'Scan & play all MP4, MKV, MOV videos', Icons.video_library, Colors.deepOrangeAccent, const MediaCameraScreen(initialTab: 2)),
      ('Documents, PDF, DOCX, PPTX & ZIP', 'Read, extract & decode files', Icons.picture_as_pdf, AppColors.gwenCyan, const FileDocReaderScreen()),
      ('Saved Accounts & Password Files', 'App usernames, passwords & Q&A vault', Icons.key, AppColors.gwenEmerald, const AccountsVaultScreen()),
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: items.length,
      itemBuilder: (context, idx) {
        final (title, sub, icon, color, screen) = items[idx];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.18),
              child: Icon(icon, color: color),
            ),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(sub, style: const TextStyle(fontSize: 12)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _push(screen),
          ),
        );
      },
    );
  }

  Widget _buildScheduleTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _showAddAlarmDialog,
                icon: const Icon(Icons.add_alarm),
                label: const Text('Add Alarm'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: _showAddNoteDialog,
                icon: const Icon(Icons.note_add),
                label: const Text('Add Note'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Alarms (${_service.alarms.length})',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 6),
        if (_service.alarms.isEmpty)
          const Text('No alarms set.', style: TextStyle(color: Colors.white54))
        else
          ..._service.alarms.map((a) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(a.formattedTime,
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold)),
                  subtitle: Text(a.label),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                          value: a.enabled,
                          onChanged: (_) => _service.toggleAlarm(a.id)),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.redAccent),
                        onPressed: () async {
                          final ok = await AppUi.confirmDialog(
                            context,
                            title: 'Delete Alarm?',
                            message: 'Delete ${a.formattedTime}?',
                            confirmText: 'Delete',
                            isDestructive: true,
                          );
                          if (!ok || !mounted) return;
                          await _service.deleteAlarm(a.id);
                          if (!mounted) return;
                          AppUi.showSnack(context, 'Alarm deleted',
                              actionLabel: 'Restore',
                              onAction: () => _service.restoreAlarm(a.id));
                        },
                      ),
                    ],
                  ),
                ),
              )),
        const SizedBox(height: 16),
        Text('Notes & Reminders (${_service.notes.length})',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 6),
        if (_service.notes.isEmpty)
          const Text('No notes saved.', style: TextStyle(color: Colors.white54))
        else
          ..._service.notes.map((n) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Checkbox(
                    value: n.isDone,
                    onChanged: (_) => _service.toggleNoteDone(n.id),
                  ),
                  title: Text(n.text,
                      style: TextStyle(
                          decoration:
                              n.isDone ? TextDecoration.lineThrough : null)),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: Colors.redAccent),
                    onPressed: () async {
                      final ok = await AppUi.confirmDialog(
                        context,
                        title: 'Delete Note?',
                        message: 'Move note to Trash?',
                        confirmText: 'Delete',
                        isDestructive: true,
                      );
                      if (!ok || !mounted) return;
                      await _service.deleteNote(n.id);
                      if (!mounted) return;
                      AppUi.showSnack(context, 'Note deleted',
                          actionLabel: 'Restore',
                          onAction: () => _service.restoreNote(n.id));
                    },
                  ),
                ),
              )),
      ],
    );
  }

  Widget _buildSystemTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('Permissions Audit',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15)),
                    ),
                    FilledButton(
                      onPressed: _grantAllPermissions,
                      child: const Text('Grant All'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ..._permStatus.entries.map((e) => Chip(
                          avatar: Icon(
                            e.value ? Icons.check_circle : Icons.cancel,
                            size: 16,
                            color: e.value
                                ? AppColors.gwenEmerald
                                : Colors.redAccent,
                          ),
                          label: Text(e.key, style: const TextStyle(fontSize: 12)),
                        )),
                    Chip(
                      avatar: Icon(
                        _hasAllFiles ? Icons.check_circle : Icons.cancel,
                        size: 16,
                        color: _hasAllFiles
                            ? AppColors.gwenEmerald
                            : Colors.redAccent,
                      ),
                      label: const Text('All Files',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 6),
          child: Text('APPEARANCE & THEMES',
              style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gwenCyan)),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.palette_outlined, color: AppColors.gwenPink),
            title: const Text('Theme & Font Studio (20 Themes)'),
            subtitle: const Text('Colors, Font Families, Font Sizes & Animations'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _push(const ThemeStudioScreen()),
          ),
        ),
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 6),
          child: Text('WIDGET & QUICK ACCESS',
              style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gwenCyan)),
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.widgets_outlined, color: AppColors.gwenPink),
                title: const Text('Pin OmniOS Home Widget'),
                subtitle: const Text('Battery, Check, Stop & Voice on desktop'),
                trailing: FilledButton(
                  onPressed: () async {
                    final ok =
                        await _widgetChannel.invokeMethod<bool>('pinWidget') ??
                            false;
                    if (mounted) {
                      AppUi.showSnack(
                          context,
                          ok
                              ? 'Confirm widget on Home Screen!'
                              : 'Long press Home Screen -> Widgets -> OmniOS.');
                    }
                  },
                  child: const Text('Pin'),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.refresh, color: AppColors.gwenCyan),
                title: const Text('Refresh Live Widget Now'),
                trailing: TextButton(
                  onPressed: () async {
                    await _service.refreshHomeWidget();
                    if (mounted) AppUi.showSnack(context, 'Widget refreshed!');
                  },
                  child: const Text('Refresh'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 6),
          child: Text('VOICE & COMMAND ENGINE',
              style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gwenCyan)),
        ),
        Card(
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
                subtitle: const Text('Silence alarms, reminders & alerts'),
                value: _service.isMuted,
                onChanged: (_) => _service.toggleMute(),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.record_voice_over, color: AppColors.gwenPink),
                title: const Text('Test Neural Female Voice'),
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
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 6),
          child: Text('BATTERY & CHARGING ALERTS',
              style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gwenCyan)),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.battery_charging_full,
                      color: AppColors.gwenEmerald),
                  title: Text(
                      'Battery: ${_service.batteryLevel}% (${_service.batteryState.name})'),
                  trailing: TextButton(
                    onPressed: _service.announceBatteryNow,
                    child: const Text('Announce'),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Low Battery Voice Alert'),
                  value: _service.lowBatteryAlertEnabled,
                  onChanged: (v) =>
                      _service.updateBatterySettings(lowAlert: v),
                ),
                Text(
                  'Low Battery Threshold: ${_service.lowBatteryThreshold}%',
                  style: const TextStyle(fontSize: 13),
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
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Periodic Battery Update'),
                  value: _service.periodicBatteryEnabled,
                  onChanged: (v) =>
                      _service.updateBatterySettings(periodicAlert: v),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [15, 30, 60]
                      .map((mins) => ChoiceChip(
                            label: Text('$mins min'),
                            selected: _service.periodicBatteryMinutes == mins,
                            onSelected: (_) => _service.updateBatterySettings(
                                intervalMinutes: mins),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 6),
          child: Text('RECOVERY & LOGS',
              style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gwenCyan)),
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.delete_sweep_outlined, color: Colors.amber),
                title: const Text('Trash / Recycle Bin'),
                subtitle: const Text('Restore deleted Alarms, Notes, Accounts & Media'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(TrashBinScreen(service: _service)),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.history_toggle_off, color: AppColors.gwenCyan),
                title: const Text('App & Background Activity Logs'),
                subtitle: const Text('View which app opened & when'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(const AppActivityLogScreen()),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.bug_report_outlined, color: AppColors.gwenPink),
                title: const Text('Auto Issue Queue & Crash Logs'),
                subtitle: const Text('Runtime errors auto-queued for next update'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(const IssueQueueScreen()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text('${_themeMgr.appName} v2.3.0 (Build 31)',
              style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ),
      ],
    );
  }

  Future<void> _showAddAlarmDialog() async {
    final picked =
        await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (picked == null || !mounted) return;
    final ctrl = TextEditingController(text: 'Alarm');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Alarm'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Label'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      await _service.addAlarm(picked.hour, picked.minute, ctrl.text.trim());
    }
  }

  Future<void> _showAddNoteDialog() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Note'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Write note...'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await _service.addNote(ctrl.text.trim());
    }
  }
}
