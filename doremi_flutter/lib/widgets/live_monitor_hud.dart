import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../models/system_stats.dart';
import '../services/backend_service.dart';

class LiveMonitorHud extends StatelessWidget {
  const LiveMonitorHud({super.key});

  @override
  Widget build(BuildContext context) {
    final backend = BackendService();

    return ValueListenableBuilder<SystemStats>(
      valueListenable: backend.statsNotifier,
      builder: (context, stats, _) {
        final isSmartLady = stats.activeVoice == "smart_lady" || stats.activeVoice.isEmpty;

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.surfaceLight.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderCyan.withValues(alpha: 0.25), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // CPU Metric with Holographic Arc
              _HolographicStatItem(
                icon: Icons.memory_rounded,
                label: "CPU",
                value: "${stats.cpuPercent.toStringAsFixed(0)}%",
                percent: (stats.cpuPercent / 100.0).clamp(0.0, 1.0),
                color: stats.cpuPercent > 70 ? AppColors.rose : AppColors.gwenCyan,
              ),

              // RAM Metric with Holographic Arc
              _HolographicStatItem(
                icon: Icons.storage_rounded,
                label: "RAM",
                value: "${stats.ramPercent.toStringAsFixed(0)}%",
                percent: (stats.ramPercent / 100.0).clamp(0.0, 1.0),
                color: stats.ramPercent > 80 ? AppColors.rose : AppColors.gwenViolet,
              ),

              // Battery Metric with Holographic Arc
              _HolographicStatItem(
                icon: stats.isCharging ? Icons.battery_charging_full_rounded : Icons.battery_std_rounded,
                label: "BATT",
                value: "${stats.batteryPercent}%",
                percent: (stats.batteryPercent / 100.0).clamp(0.0, 1.0),
                color: stats.batteryPercent < 20 ? AppColors.rose : AppColors.gwenEmerald,
              ),

              // Voice Preset Toggle Badge
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  final newVoice = isSmartLady ? "doremi_sweet" : "smart_lady";
                  backend.setVoice(newVoice);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: (isSmartLady ? AppColors.gwenPink : AppColors.gwenViolet).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: (isSmartLady ? AppColors.gwenPink : AppColors.gwenViolet).withValues(alpha: 0.6),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isSmartLady ? "⚡" : "🌸",
                        style: const TextStyle(fontSize: 10),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isSmartLady ? "AURA HD" : "GENTLE",
                        style: TextStyle(
                          color: isSmartLady ? AppColors.gwenPink : AppColors.gwenViolet,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Language Selector Badge
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  final nextLang = stats.activeLanguage == "hi"
                      ? "gu"
                      : stats.activeLanguage == "gu"
                          ? "en"
                          : "hi";
                  backend.setLanguage(nextLang);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.gwenCyan.withValues(alpha: 0.5), width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.gwenCyan,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        stats.activeLanguage.toUpperCase(),
                        style: const TextStyle(
                          color: AppColors.gwenCyan,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HolographicStatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final double percent;
  final Color color;

  const _HolographicStatItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.percent,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Mini Holographic Circular Ring
        SizedBox(
          width: 19,
          height: 19,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircularProgressIndicator(
                value: percent,
                strokeWidth: 2.2,
                backgroundColor: color.withValues(alpha: 0.15),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
              Icon(icon, size: 9.5, color: color),
            ],
          ),
        ),
        const SizedBox(width: 5),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 8.0,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
