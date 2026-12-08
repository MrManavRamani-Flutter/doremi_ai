import 'package:flutter/material.dart';
import '../../services/mobile_assistant_service.dart';
import '../../theme/app_colors.dart';
import 'accounts_vault_screen.dart';
import 'calculator_screen.dart';
import 'calendar_screen.dart';
import 'contacts_dialer_screen.dart';
import 'file_doc_reader_screen.dart';
import 'media_camera_screen.dart';
import 'system_tools_screen.dart';

class ToolsHubScreen extends StatelessWidget {
  final MobileAssistantService service;
  const ToolsHubScreen({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    final tools = <_ToolEntry>[
      _ToolEntry(
        title: 'Wi-Fi & Bluetooth',
        subtitle: 'Internet, Wi-Fi & BT controls',
        icon: Icons.wifi,
        color: AppColors.gwenCyan,
        onTap: () => _push(context, const ConnectivityManagerScreen()),
      ),
      _ToolEntry(
        title: 'File & ZIP Reader',
        subtitle: 'Files, ZIPs & Pass-ZIPs',
        icon: Icons.folder_zip_outlined,
        color: Colors.amber,
        onTap: () => _push(context, const FileDocReaderScreen(initialMode: 'zip')),
      ),
      _ToolEntry(
        title: 'PDF / DOC / PPT',
        subtitle: 'Offline Document Reader',
        icon: Icons.picture_as_pdf_outlined,
        color: Colors.redAccent,
        onTap: () => _push(context, const FileDocReaderScreen(initialMode: 'pdf')),
      ),
      _ToolEntry(
        title: 'Photos & Camera',
        subtitle: 'Scan all & hidden photos',
        icon: Icons.photo_camera_outlined,
        color: AppColors.gwenPink,
        onTap: () => _push(context, const MediaCameraScreen(initialTab: 0)),
      ),
      _ToolEntry(
        title: 'Audio & Music',
        subtitle: 'Scan & play all phone audio',
        icon: Icons.music_note_outlined,
        color: Colors.purpleAccent,
        onTap: () => _push(context, const MediaCameraScreen(initialTab: 1)),
      ),
      _ToolEntry(
        title: 'Video Player',
        subtitle: 'Scan & play all phone videos',
        icon: Icons.video_library_outlined,
        color: Colors.deepOrangeAccent,
        onTap: () => _push(context, const MediaCameraScreen(initialTab: 2)),
      ),
      _ToolEntry(
        title: 'Clock & Timer',
        subtitle: 'Clock, Stopwatch & Timer',
        icon: Icons.timer_outlined,
        color: AppColors.gwenCyan,
        onTap: () => _push(context, const ClockToolsScreen()),
      ),
      _ToolEntry(
        title: 'Calculator Master',
        subtitle: 'Standard & scientific math',
        icon: Icons.calculate_outlined,
        color: AppColors.gwenEmerald,
        onTap: () => _push(context, const CalculatorScreen()),
      ),
      _ToolEntry(
        title: 'Contacts & Dialer',
        subtitle: 'Phone contacts & T9 dialer',
        icon: Icons.call_outlined,
        color: AppColors.gwenEmerald,
        onTap: () => _push(context, const ContactsDialerScreen()),
      ),
      _ToolEntry(
        title: 'Gujarati + English',
        subtitle: 'Dual Vikram Samvat Calendar',
        icon: Icons.calendar_month_outlined,
        color: AppColors.gwenPink,
        onTap: () => _push(context, const GujaratiEnglishCalendarScreen()),
      ),
      _ToolEntry(
        title: 'Security & Cleaner',
        subtitle: 'Storage scan & cache clean',
        icon: Icons.cleaning_services_outlined,
        color: Colors.tealAccent,
        onTap: () => _push(context, const SecurityCleanerScreen()),
      ),
      _ToolEntry(
        title: 'Quick Alert SOS',
        subtitle: 'Flashlight & emergency siren',
        icon: Icons.warning_amber_rounded,
        color: Colors.orangeAccent,
        onTap: () => _push(context, const QuickAlertScreen()),
      ),
      _ToolEntry(
        title: 'Offline Translator',
        subtitle: 'English • Gujarati • Hindi',
        icon: Icons.translate,
        color: Colors.lightBlueAccent,
        onTap: () => _push(context, const OfflineTranslatorScreen()),
      ),
      _ToolEntry(
        title: 'Accounts & Passwords',
        subtitle: 'Find saved apps, users & PINs',
        icon: Icons.manage_accounts_outlined,
        color: Colors.pinkAccent,
        onTap: () => _push(context, const AccountsVaultScreen()),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          color: AppColors.surface,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.health_and_safety_outlined,
                    color: AppColors.gwenEmerald, size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Full Device Health Check',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        service.diagnostics.isEmpty
                            ? 'Tap Run to verify Sensors, Net, Battery & Audio'
                            : '${service.diagnostics.where((d) => d.passed).length}/${service.diagnostics.length} systems healthy',
                        style: const TextStyle(
                            fontSize: 12, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: service.isRunningDiagnostics
                      ? null
                      : service.runDiagnostics,
                  child: Text(service.isRunningDiagnostics ? '...' : 'Run'),
                ),
              ],
            ),
          ),
        ),
        if (service.diagnostics.isNotEmpty) ...[
          const SizedBox(height: 8),
          ...service.diagnostics.map(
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
        ],
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: tools.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.45,
          ),
          itemBuilder: (context, idx) {
            final t = tools[idx];
            return InkWell(
              onTap: t.onTap,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: t.color.withValues(alpha: 0.35), width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(t.icon, color: t.color, size: 28),
                    const SizedBox(height: 8),
                    Text(
                      t.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      t.subtitle,
                      style:
                          const TextStyle(fontSize: 11, color: Colors.white60),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }
}

class _ToolEntry {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  _ToolEntry({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

