import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/mobile_assistant_service.dart';
import '../services/social_vault_service.dart';
import '../services/whatsapp_vault_service.dart';
import '../theme/app_colors.dart';
import '../theme/theme_manager.dart';
import '../widgets/common_ui.dart';
import '../widgets/media_view_modes.dart';
import '../widgets/social_icons.dart';
import '../widgets/whatsapp_icon.dart';
import 'tools/app_activity_log_screen.dart';
import 'tools/calculator_screen.dart';
import 'tools/calendar_screen.dart';
import 'tools/contacts_dialer_screen.dart';
import 'tools/file_doc_reader_screen.dart';
import 'tools/folder_explorer_screen.dart';
import 'tools/issue_queue_screen.dart';
import 'tools/media_camera_screen.dart';
import 'tools/social_vault_screen.dart';
import 'tools/system_tools_screen.dart';
import 'tools/theme_studio_screen.dart';
import 'tools/trash_bin_screen.dart';
import 'tools/whatsapp_vault_screen.dart';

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
  String _settingsCat = 'All'; // All, UI, Recorder, Perms, System
  bool _bgRecActive = false;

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
    _syncBgRecorderState();
    _archiveRecentCallLogsOnStartup();
    WhatsAppVaultService().autoSyncIfEnabled();
    SocialVaultService().autoSyncIfEnabled();
  }

  Future<void> _archiveRecentCallLogsOnStartup() async {
    try {
      if (!await Permission.phone.isGranted) return;
      final prefs = await SharedPreferences.getInstance();
      final archivedRaw = prefs.getString('archived_call_logs_v1');
      final Map<String, Map<String, dynamic>> merged = {};
      if (archivedRaw != null) {
        for (final e in jsonDecode(archivedRaw) as List<dynamic>) {
          final m = Map<String, dynamic>.from(e as Map);
          m['archived'] = true;
          merged['${m['number']}_${m['dateMs']}'] = m;
        }
      }
      final raw = await _deviceChannel.invokeListMethod<dynamic>('getCallLogs');
      if (raw != null) {
        for (final e in raw) {
          final m = Map<String, dynamic>.from(e as Map);
          m['archived'] = false;
          merged['${m['number']}_${m['dateMs']}'] = m;
        }
      }
      final sorted = merged.values.toList()
        ..sort((a, b) =>
            ((b['dateMs'] as num?) ?? 0).compareTo((a['dateMs'] as num?) ?? 0));
      if (sorted.length > 500) sorted.removeRange(500, sorted.length);
      await prefs.setString('archived_call_logs_v1', jsonEncode(sorted));
    } catch (_) {}
  }

  Future<void> _syncBgRecorderState() async {
    try {
      final res = await _deviceChannel
          .invokeMapMethod<String, dynamic>('getBackgroundRecordingStatus');
      if (res != null && mounted) {
        setState(() => _bgRecActive = res['isRecording'] == true);
      }
    } catch (_) {}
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
      'Phone': await Permission.phone.isGranted,
      'Calendar': await Permission.calendarFullAccess.isGranted,
      'Notify': await Permission.notification.isGranted,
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
      Permission.phone,
      Permission.calendarFullAccess,
      Permission.notification,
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
      'sos' => const QuickAlertScreen(),
      'whatsapp' => const WhatsAppVaultScreen(),
      'social' => const SocialVaultScreen(),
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
            tooltip: _service.isListening ? 'Stop Listening' : 'Voice Command',
            icon: Icon(
              _service.isListening ? Icons.mic : Icons.mic_none,
              color: _service.isListening ? _themeMgr.current.primary : Colors.white,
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
        onDestinationSelected: (i) {
          setState(() => _tabIndex = i);
          if (i == 3) _syncBgRecorderState();
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.folder_copy), label: 'Files & Media'),
          NavigationDestination(icon: Icon(Icons.event_note), label: 'Schedule'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }

  Widget _buildHomeDashboard() {
    final radius = _themeMgr.cardRadius;
    final preset = _themeMgr.current;
    final tiles = [
      ('WhatsApp Vault', Icons.chat, WhatsAppIcon.brandGreen, const WhatsAppVaultScreen(), 'wa'),
      ('Telegram & Snap', Icons.send, TelegramIcon.brandBlue, const SocialVaultScreen(), 'social'),
      ('Contacts & Call Rec', Icons.call, AppColors.gwenEmerald, const ContactsDialerScreen(), ''),
      ('Gujarati Calendar', Icons.calendar_month, AppColors.gwenPink, const GujaratiEnglishCalendarScreen(), ''),
      ('Clock & Timer', Icons.timer, AppColors.gwenCyan, const ClockToolsScreen(), ''),
      ('Calculator', Icons.calculate, AppColors.gwenEmerald, const CalculatorScreen(), ''),
      ('Offline Translator', Icons.translate, Colors.lightBlueAccent, const OfflineTranslatorScreen(), ''),
      ('Wi-Fi & Bluetooth', Icons.wifi, AppColors.gwenCyan, const ConnectivityManagerScreen(), ''),
      ('Cleaner & Security', Icons.cleaning_services, Colors.tealAccent, const SecurityCleanerScreen(), ''),
      ('Quick Alert SOS', Icons.warning_amber, Colors.orangeAccent, const QuickAlertScreen(), ''),
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular((radius + 4).clamp(6.0, 28.0)),
            gradient: LinearGradient(
              colors: [
                preset.surface,
                preset.primary.withValues(alpha: 0.16),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: preset.primary.withValues(alpha: 0.35),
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
                      color: preset.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.health_and_safety,
                        color: preset.accent, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${_themeMgr.appName} Hub',
                            style: const TextStyle(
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
              final (title, icon, color, screen, badge) = tiles[idx];
              return Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: badge == 'wa'
                      ? const WhatsAppIcon(size: 38)
                      : badge == 'social'
                          ? const TelegramSnapBadge(size: 34)
                          : CircleAvatar(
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
              final (title, icon, color, screen, badge) = tiles[idx];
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
                      if (badge == 'wa')
                        const WhatsAppIcon(size: 30)
                      else if (badge == 'social')
                        const TelegramSnapBadge(size: 28)
                      else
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
      ('WhatsApp Vault (Permanent Backup)', 'Statuses, profile pics, stickers & all folders kept safe even after WA delete', Icons.chat, WhatsAppIcon.brandGreen, const WhatsAppVaultScreen(), 'wa'),
      ('Telegram & Snap Vault', 'Videos, images, GIFs, stickers & files from Telegram and Snapchat', Icons.send, TelegramIcon.brandBlue, const SocialVaultScreen(), 'social'),
      ('Direct Folder Explorer', 'Browse phone folders, sort by date ↑↓ & format', Icons.folder_open, AppColors.gwenCyan, const FolderExplorerScreen(), ''),
      ('Photos Only', 'JPG, PNG, WEBP, HEIC with 100x lossless zoom', Icons.photo_library, AppColors.gwenPink, const MediaCameraScreen(initialTab: 0), ''),
      ('Audio & Recordings', 'MP3, M4A, WAV, AAC, FLAC with 7 UI views', Icons.library_music, Colors.purpleAccent, const MediaCameraScreen(initialTab: 1), ''),
      ('Videos Only', 'MP4, MKV, MOV, WEBM high-res player', Icons.video_library, Colors.deepOrangeAccent, const MediaCameraScreen(initialTab: 2), ''),
      ('PDF Documents Only', 'View & read all PDF files cleanly', Icons.picture_as_pdf, Colors.redAccent, const FileDocReaderScreen(initialMode: 'pdf'), ''),
      ('ZIP & Archives Only', 'Browse & extract ZIP, RAR, 7Z archives', Icons.folder_zip, Colors.amber, const FileDocReaderScreen(initialMode: 'zip'), ''),
      ('Office & Text Docs', 'DOCX, PPTX, TXT, CSV, JSON & APK', Icons.description, AppColors.gwenCyan, const FileDocReaderScreen(initialMode: 'doc'), ''),
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: items.length,
      itemBuilder: (context, idx) {
        final (title, sub, icon, color, screen, badge) = items[idx];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: badge == 'wa'
                ? const WhatsAppIcon(size: 40)
                : badge == 'social'
                    ? const TelegramSnapBadge(size: 36)
                    : CircleAvatar(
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
    final activePreset = _themeMgr.current;
    final viewMode = MediaViewMode.values[_themeMgr.mediaViewIndex.clamp(0, 6)];
    final showAll = _settingsCat == 'All';
    final showUi = showAll || _settingsCat == 'UI';
    final showRec = showAll || _settingsCat == 'Recorder';
    final showPerms = showAll || _settingsCat == 'Perms';
    final showSys = showAll || _settingsCat == 'System';

    final settingsCats = [
      ('All', Icons.dashboard_customize),
      ('UI', Icons.palette_outlined),
      ('Recorder', Icons.mic),
      ('Perms', Icons.verified_user_outlined),
      ('System', Icons.tune),
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // 1. Flagship Settings Header Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius:
                BorderRadius.circular((_themeMgr.cardRadius + 4).clamp(6.0, 28.0)),
            gradient: LinearGradient(
              colors: [
                activePreset.surface,
                activePreset.primary.withValues(alpha: 0.16),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: activePreset.primary.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: activePreset.primary.withValues(alpha: 0.2),
                    child: Icon(Icons.settings_suggest,
                        color: activePreset.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${_themeMgr.appName} Control Center',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16)),
                        Text(
                          '${activePreset.name} • ${viewMode.label} • ${(_themeMgr.fontScale * 100).round()}% Font',
                          style: const TextStyle(
                              fontSize: 11.5, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: activePreset.accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('v2.6.0',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: activePreset.accent)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: settingsCats.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, idx) {
                    final (label, icon) = settingsCats[idx];
                    final selected = _settingsCat == label;
                    return ChoiceChip(
                      avatar: Icon(icon, size: 14),
                      label: Text(label, style: const TextStyle(fontSize: 11.5)),
                      selected: selected,
                      onSelected: (_) => setState(() => _settingsCat = label),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. UI Mode, Quick Themes & Default 7-Format View Mode
        if (showUi) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text('APPEARANCE & 7-MODE UI STYLE',
                style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.bold,
                    color: activePreset.secondary)),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Quick Theme Palette (20 Presets)',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13.5)),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.open_in_new, size: 15),
                        label: const Text('Full Studio'),
                        onPressed: () => _push(const ThemeStudioScreen()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: ThemeManager.presets.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final p = ThemeManager.presets[idx];
                        final sel = _themeMgr.themeIndex == idx;
                        return InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => _themeMgr.setThemeIndex(idx),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: sel ? p.primary : Colors.white24,
                                width: sel ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                    radius: 7, backgroundColor: p.primary),
                                const SizedBox(width: 6),
                                Text(p.name,
                                    style: const TextStyle(fontSize: 11.5)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('UI Card Style & Dashboard Mode',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Sharp (6px)',
                            style: TextStyle(fontSize: 11)),
                        selected: _themeMgr.cardRadius <= 8,
                        onSelected: (_) => _themeMgr.setCardRadius(6.0),
                      ),
                      ChoiceChip(
                        label: const Text('Rounded (14px)',
                            style: TextStyle(fontSize: 11)),
                        selected: _themeMgr.cardRadius > 8 &&
                            _themeMgr.cardRadius < 20,
                        onSelected: (_) => _themeMgr.setCardRadius(14.0),
                      ),
                      ChoiceChip(
                        label: const Text('Pill (24px)',
                            style: TextStyle(fontSize: 11)),
                        selected: _themeMgr.cardRadius >= 20,
                        onSelected: (_) => _themeMgr.setCardRadius(24.0),
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.grid_view, size: 14),
                        label: const Text('Grid Home',
                            style: TextStyle(fontSize: 11)),
                        selected: !_themeMgr.useListLayout,
                        onSelected: (_) => _themeMgr.setUseListLayout(false),
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.view_list, size: 14),
                        label: const Text('List Home',
                            style: TextStyle(fontSize: 11)),
                        selected: _themeMgr.useListLayout,
                        onSelected: (_) => _themeMgr.setUseListLayout(true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Default Media & File View Style (7 Modes)',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: MediaViewMode.values
                        .map(
                          (m) => ChoiceChip(
                            avatar: Icon(m.icon, size: 14),
                            label: Text(m.label,
                                style: const TextStyle(fontSize: 11)),
                            selected: _themeMgr.mediaViewIndex == m.index,
                            onSelected: (_) =>
                                _themeMgr.setMediaViewIndex(m.index),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 3. Background Audio / Call Recording & Widget Control
        if (showRec) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text('BACKGROUND RECORDER & CALL HISTORY',
                style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.bold,
                    color: activePreset.secondary)),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _bgRecActive
                            ? Icons.fiber_manual_record
                            : Icons.mic_none,
                        color:
                            _bgRecActive ? Colors.redAccent : AppColors.gwenCyan,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _bgRecActive
                                  ? 'Background Recording Active'
                                  : 'Persistent Audio Recorder (Foreground Service)',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13.5),
                            ),
                            const Text(
                              'Runs with notification even after closing the app; auto-links recordings in Call History.',
                              style:
                                  TextStyle(fontSize: 11, color: Colors.white60),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: _bgRecActive
                              ? FilledButton.styleFrom(
                                  backgroundColor: Colors.redAccent)
                              : null,
                          icon: Icon(_bgRecActive ? Icons.stop : Icons.mic,
                              size: 16),
                          label: Text(_bgRecActive
                              ? 'Stop & Save'
                              : 'Start Bg Rec'),
                          onPressed: () async {
                            if (_bgRecActive) {
                              await _deviceChannel
                                  .invokeMethod('stopBackgroundRecording');
                            } else {
                              await [
                                Permission.microphone,
                                Permission.notification
                              ].request();
                              await _deviceChannel.invokeMethod(
                                  'startBackgroundRecording',
                                  {'tag': 'BgAudio'});
                            }
                            await _syncBgRecorderState();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.history, size: 16),
                          label: const Text('Call History'),
                          onPressed: () =>
                              _push(const ContactsDialerScreen()),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (showPerms) ...[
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
                            label: Text(e.key,
                                style: const TextStyle(fontSize: 12)),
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
        ],

        if (showSys) ...[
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
        ],
        Center(
          child: Text('${_themeMgr.appName} v2.6.0 (Build 34)',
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
