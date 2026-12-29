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
import 'tools/deep_media_screen.dart';
import 'tools/file_doc_reader_screen.dart';
import 'tools/folder_explorer_screen.dart';
import 'tools/issue_queue_screen.dart';
import 'tools/media_camera_screen.dart';
import 'tools/social_vault_screen.dart';
import 'tools/system_tools_screen.dart';
import 'tools/theme_studio_screen.dart';
import 'tools/trash_bin_screen.dart';
import 'tools/whatsapp_vault_screen.dart';

part "shell/schedule_tab_part.dart";
part "shell/settings_tab_part.dart";


class OmniOsShell extends StatefulWidget {
  const OmniOsShell({super.key});

  @override
  State<OmniOsShell> createState() => _OmniOsShellState();
}

class _OmniOsShellState extends State<OmniOsShell> {
  void _refresh([VoidCallback? fn]) => setState(fn ?? () {});

  static const _widgetChannel =
      MethodChannel('com.doremi.doremi_flutter/widget');
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  final MobileAssistantService _service = MobileAssistantService();
  final ThemeManager _themeMgr = ThemeManager();
  final WhatsAppVaultService _waVault = WhatsAppVaultService();
  final SocialVaultService _socialVault = SocialVaultService();
  int _tabIndex = 0;
  String _settingsCat = 'All'; // All, Vaults, UI, Recorder, Perms, System
  bool _bgRecActive = false;
  bool _showDiagDetails = false;

  Map<String, bool> _permStatus = {};
  bool _hasAllFiles = false;

  @override
  void initState() {
    super.initState();
    _service.onOpenTool = _openToolByKey;
    _service.initialize().then((_) => _initWidgetChannel());
    _service.addListener(_onUpdate);
    _themeMgr.addListener(_onUpdate);
    _waVault.addListener(_onUpdate);
    _socialVault.addListener(_onUpdate);
    _checkPermissions();
    _syncBgRecorderState();
    _archiveRecentCallLogsOnStartup();
    _waVault.autoSyncIfEnabled();
    _socialVault.autoSyncIfEnabled();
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
    _waVault.removeListener(_onUpdate);
    _socialVault.removeListener(_onUpdate);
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
      'telegram' => const TelegramVaultScreen(),
      'snapchat' => const SnapchatVaultScreen(),
      'deep_media' => const DeepMediaScreen(),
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
          if (missingCount > 0 && (_tabIndex == 0 || _tabIndex == 3))
            Container(
              margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.shield_outlined,
                      color: Colors.amber, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$missingCount permission${missingCount == 1 ? '' : 's'} pending for full backup',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.amber.withValues(alpha: 0.22),
                      foregroundColor: Colors.amber,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _grantAllPermissions,
                    child: const Text('Grant', style: TextStyle(fontSize: 12)),
                  ),
                ],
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
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.folder_copy_outlined),
            selectedIcon: Icon(Icons.folder_copy),
            label: 'Vaults & Media',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note),
            label: 'Schedule',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text, {Color? color}) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.15,
            fontWeight: FontWeight.bold,
            color: color ?? _themeMgr.current.secondary,
          ),
        ),
      );

  Widget _buildVaultRow({
    required Widget icon,
    required String title,
    required String subtitle,
    required int keptSafe,
    required bool syncing,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      leading: icon,
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
      ),
      subtitle: Text(
        syncing ? 'Syncing...' : subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.5, color: Colors.white54),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (syncing)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: accent),
            )
          else if (keptSafe > 0)
            Container(
              margin: const EdgeInsets.only(right: 4),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$keptSafe safe',
                style: const TextStyle(
                  fontSize: 10,
                  color: Colors.amber,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
        ],
      ),
      onTap: onTap,
    );
  }

  Widget _buildSocialVaultsGroup() {
    int tgCount = 0;
    int tgBytes = 0;
    int tgSafe = 0;
    int snapCount = 0;
    int snapBytes = 0;
    int snapSafe = 0;
    for (final item in _socialVault.items) {
      if (item.isSnapchat) {
        snapCount++;
        snapBytes += item.size;
        if (!item.sourceExists) snapSafe++;
      } else {
        tgCount++;
        tgBytes += item.size;
        if (!item.sourceExists) tgSafe++;
      }
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          _buildVaultRow(
            icon: const WhatsAppIcon(size: 36),
            title: 'WhatsApp Vault',
            subtitle:
                '${_waVault.items.length} files • ${WhatsAppVaultService.formatBytes(_waVault.totalBytes)}',
            keptSafe: _waVault.removedFromWaCount,
            syncing: _waVault.isSyncing,
            accent: WhatsAppIcon.brandGreen,
            onTap: () => _push(const WhatsAppVaultScreen()),
          ),
          const Divider(height: 1, indent: 64),
          _buildVaultRow(
            icon: const TelegramIcon(size: 36),
            title: 'Telegram Vault',
            subtitle:
                '$tgCount files • ${SocialVaultService.formatBytes(tgBytes)}',
            keptSafe: tgSafe,
            syncing: _socialVault.isSyncing,
            accent: TelegramIcon.brandBlue,
            onTap: () => _push(const TelegramVaultScreen()),
          ),
          const Divider(height: 1, indent: 64),
          _buildVaultRow(
            icon: const SnapchatIcon(size: 36),
            title: 'Snapchat Vault',
            subtitle:
                '$snapCount files • ${SocialVaultService.formatBytes(snapBytes)}',
            keptSafe: snapSafe,
            syncing: _socialVault.isSyncing,
            accent: const Color(0xFFFFDE00),
            onTap: () => _push(const SnapchatVaultScreen()),
          ),
        ],
      ),
    );
  }

  Widget _buildHomeDashboard() {
    final radius = _themeMgr.cardRadius;
    final preset = _themeMgr.current;
    final tools = [
      ('Contacts & Calls', Icons.call, AppColors.gwenEmerald, const ContactsDialerScreen()),
      ('Gujarati Calendar', Icons.calendar_month, AppColors.gwenPink, const GujaratiEnglishCalendarScreen()),
      ('Clock & Timer', Icons.timer, AppColors.gwenCyan, const ClockToolsScreen()),
      ('Calculator', Icons.calculate, AppColors.gwenEmerald, const CalculatorScreen()),
      ('Translator', Icons.translate, Colors.lightBlueAccent, const OfflineTranslatorScreen()),
      ('Wi-Fi & BT', Icons.wifi, AppColors.gwenCyan, const ConnectivityManagerScreen()),
      ('Cleaner & Sec', Icons.cleaning_services, Colors.tealAccent, const SecurityCleanerScreen()),
      ('Quick SOS', Icons.warning_amber, Colors.orangeAccent, const QuickAlertScreen()),
    ];

    final passedCount = _service.diagnostics.where((d) => d.passed).length;
    final totalDiag = _service.diagnostics.length;
    final totalVaultFiles = _waVault.items.length + _socialVault.items.length;
    final totalVaultBytes = _waVault.totalBytes + _socialVault.totalBytes;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        // 1. Compact Status Hero Card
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
              color: preset.primary.withValues(alpha: 0.32),
              width: 1.1,
            ),
          ),
          padding: const EdgeInsets.all(15),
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
                        color: preset.accent, size: 26),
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
                          totalVaultFiles > 0
                              ? '$totalVaultFiles files protected (${WhatsAppVaultService.formatBytes(totalVaultBytes)})'
                              : 'Battery ${_service.batteryLevel}% (${_service.batteryState.name})',
                          style: const TextStyle(
                              fontSize: 11.5, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _service.isRunningDiagnostics
                        ? null
                        : () {
                            setState(() => _showDiagDetails = true);
                            _service.runDiagnostics();
                          },
                    icon: const Icon(Icons.radar, size: 15),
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
                    minHeight: 4.5,
                    backgroundColor: Colors.white12,
                  ),
                ),
              if (totalDiag > 0) ...[
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () =>
                      setState(() => _showDiagDetails = !_showDiagDetails),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Icon(
                          passedCount == totalDiag
                              ? Icons.check_circle
                              : Icons.error_outline,
                          size: 15,
                          color: passedCount == totalDiag
                              ? AppColors.gwenEmerald
                              : Colors.amber,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$passedCount/$totalDiag hardware checks healthy',
                          style: const TextStyle(
                              fontSize: 11.5, color: Colors.white70),
                        ),
                        const Spacer(),
                        Icon(
                          _showDiagDetails
                              ? Icons.expand_less
                              : Icons.expand_more,
                          size: 18,
                          color: Colors.white54,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showDiagDetails)
                  ..._service.diagnostics.map(
                    (d) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        d.passed ? Icons.check_circle : Icons.error,
                        size: 16,
                        color:
                            d.passed ? AppColors.gwenEmerald : Colors.redAccent,
                      ),
                      title: Text(d.name, style: const TextStyle(fontSize: 12.5)),
                      subtitle:
                          Text(d.detail, style: const TextStyle(fontSize: 10.5)),
                    ),
                  ),
              ],
            ],
          ),
        ),

        // 2. Clean Grouped Social Vaults (WhatsApp, Telegram, Snapchat separate!)
        _sectionLabel('SOCIAL VAULTS'),
        _buildSocialVaultsGroup(),

        // 3. Quick Utilities
        _sectionLabel('QUICK UTILITIES'),
        if (_themeMgr.useListLayout)
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tools.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final (title, icon, color, screen) = tools[idx];
              return Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.16),
                    child: Icon(icon, color: color, size: 21),
                  ),
                  title: Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13.5)),
                  trailing: const Icon(Icons.chevron_right, size: 19),
                  onTap: () => _push(screen),
                ),
              );
            },
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tools.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.15,
            ),
            itemBuilder: (context, idx) {
              final (title, icon, color, screen) = tools[idx];
              return InkWell(
                onTap: () => _push(screen),
                borderRadius: BorderRadius.circular(radius),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: _themeMgr.current.surface,
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.06)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, color: color, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 12.5),
                        ),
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
    final radius = _themeMgr.cardRadius;
    final mediaQuick = [
      ('Photos', Icons.photo_library, AppColors.gwenPink, const MediaCameraScreen(initialTab: 0)),
      ('Videos', Icons.video_library, Colors.deepOrangeAccent, const MediaCameraScreen(initialTab: 2)),
      ('Audio', Icons.library_music, Colors.purpleAccent, const MediaCameraScreen(initialTab: 1)),
    ];
    final docItems = [
      ('Direct Folder Explorer', 'Browse phone folders, sort by date ↑↓ & format', Icons.folder_open, AppColors.gwenCyan, const FolderExplorerScreen()),
      ('PDF Documents', 'View & read all PDF files cleanly', Icons.picture_as_pdf, Colors.redAccent, const FileDocReaderScreen(initialMode: 'pdf')),
      ('ZIP & Archives', 'Browse & extract ZIP, RAR, 7Z & Snapchat exports', Icons.folder_zip, Colors.amber, const FileDocReaderScreen(initialMode: 'zip')),
      ('Office & Text Docs', 'DOCX, PPTX, TXT, CSV, JSON & APK', Icons.description, AppColors.gwenCyan, const FileDocReaderScreen(initialMode: 'doc')),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        _sectionLabel('SOCIAL VAULTS'),
        _buildSocialVaultsGroup(),

        _sectionLabel('HIDDEN & EXTRA STORAGE', color: AppColors.gwenCyan),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.gwenCyan.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.radar, color: AppColors.gwenCyan, size: 22),
            ),
            title: const Text(
              'Hidden & Extra Media',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
            ),
            subtitle: const Text(
              'Recyclers, thumbnails, Instagram, Xender, Albums & extra folders — separate from social vaults',
              style: TextStyle(fontSize: 11.5, color: Colors.white60),
            ),
            trailing:
                const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
            onTap: () => _push(const DeepMediaScreen()),
          ),
        ),

        _sectionLabel('PHONE MEDIA'),
        Row(
          children: [
            for (int i = 0; i < mediaQuick.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(radius),
                  onTap: () => _push(mediaQuick[i].$4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: _themeMgr.current.surface,
                      borderRadius: BorderRadius.circular(radius),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(mediaQuick[i].$2,
                            color: mediaQuick[i].$3, size: 28),
                        const SizedBox(height: 6),
                        Text(
                          mediaQuick[i].$1,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),

        _sectionLabel('FILES & DOCUMENTS'),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (int i = 0; i < docItems.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: docItems[i].$4.withValues(alpha: 0.16),
                    child: Icon(docItems[i].$3, color: docItems[i].$4, size: 20),
                  ),
                  title: Text(docItems[i].$1,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: Text(docItems[i].$2,
                      style: const TextStyle(fontSize: 11.5)),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: () => _push(docItems[i].$5),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

}
