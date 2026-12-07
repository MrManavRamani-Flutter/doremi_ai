import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../models/system_stats.dart';
import '../services/backend_service.dart';
import '../services/native_bridge.dart';

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({super.key});

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  Map<String, dynamic> macSystemInfo = {};

  @override
  void initState() {
    super.initState();
    _loadMacInfo();
  }

  Future<void> _loadMacInfo() async {
    final info = await NativeBridge.getSystemInfo();
    if (mounted) {
      setState(() {
        macSystemInfo = info;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final backend = BackendService();

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 400),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.borderGlow, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: AppColors.borderGlow.withValues(alpha: 0.2),
              blurRadius: 24,
              spreadRadius: 4,
            ),
          ],
        ),
        child: ValueListenableBuilder<SystemStats>(
          valueListenable: backend.statsNotifier,
          builder: (context, stats, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    const Text("⚙️", style: TextStyle(fontSize: 18)),
                    const SizedBox(width: 8),
                    const Text(
                      "Doremi AI Studio Settings",
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Voice Character Preset
                const Text(
                  "आवाज़ मॉडल (Voice Character)",
                  style: TextStyle(color: AppColors.primary, fontSize: 11.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _PresetButton(
                      title: "👩‍💼 Smart Lady AI",
                      isSelected: stats.activeVoice == "smart_lady" || stats.activeVoice.isEmpty,
                      color: AppColors.primary,
                      onTap: () => backend.setVoice("smart_lady"),
                    ),
                    const SizedBox(width: 8),
                    _PresetButton(
                      title: "🌸 Gentle Lady",
                      isSelected: stats.activeVoice == "doremi_sweet",
                      color: AppColors.secondary,
                      onTap: () => backend.setVoice("doremi_sweet"),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Language
                const Text(
                  "भाषा (Language)",
                  style: TextStyle(color: AppColors.emerald, fontSize: 11.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _LangButton(
                      label: "हिंदी",
                      sub: "Hindi",
                      isSelected: stats.activeLanguage == "hi",
                      onTap: () => backend.setLanguage("hi"),
                    ),
                    const SizedBox(width: 6),
                    _LangButton(
                      label: "ગુજરાતી",
                      sub: "Gujarati",
                      isSelected: stats.activeLanguage == "gu",
                      onTap: () => backend.setLanguage("gu"),
                    ),
                    const SizedBox(width: 6),
                    _LangButton(
                      label: "English",
                      sub: "Global",
                      isSelected: stats.activeLanguage == "en",
                      onTap: () => backend.setLanguage("en"),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Swift Native Mac System Info
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "🍎 Mac System Diagnostics",
                        style: TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "• OS: ${macSystemInfo['osVersion'] ?? 'macOS Sequoia'}",
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 10),
                      ),
                      Text(
                        "• Host: ${macSystemInfo['hostName'] ?? 'Apple Silicon Mac'}",
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 10),
                      ),
                      Text(
                        "• Physical Memory: ${macSystemInfo['physicalMemoryMB'] ?? 8192} MB",
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Close Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.cardLight,
                      foregroundColor: AppColors.textPrimary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text("Done", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PresetButton extends StatelessWidget {
  final String title;
  final bool isSelected;
  final Color color;
  final VoidCallback onTap;

  const _PresetButton({
    required this.title,
    required this.isSelected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.2) : AppColors.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? color : AppColors.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Text(
            title,
            style: TextStyle(
              color: isSelected ? color : AppColors.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}

class _LangButton extends StatelessWidget {
  final String label;
  final String sub;
  final bool isSelected;
  final VoidCallback onTap;

  const _LangButton({
    required this.label,
    required this.sub,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.emerald.withValues(alpha: 0.2) : AppColors.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? AppColors.emerald : AppColors.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? AppColors.emerald : AppColors.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                sub,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 8.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
