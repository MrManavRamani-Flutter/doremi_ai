import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../models/system_stats.dart';
import '../services/native_bridge.dart';
import '../services/backend_service.dart';

class HeaderBar extends StatefulWidget {
  final VoidCallback onOpenSettings;

  const HeaderBar({super.key, required this.onOpenSettings});

  @override
  State<HeaderBar> createState() => _HeaderBarState();
}

class _HeaderBarState extends State<HeaderBar> {
  bool isFloating = true;

  @override
  Widget build(BuildContext context) {
    final backend = BackendService();

    return ValueListenableBuilder<SystemStats>(
      valueListenable: backend.statsNotifier,
      builder: (context, stats, _) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
            border: Border(
              bottom: BorderSide(color: AppColors.border.withValues(alpha: 0.5), width: 1),
            ),
          ),
          child: Row(
            children: [
              // Logo Badge
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  gradient: AppColors.amberGradient,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.amber.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    )
                  ],
                ),
                child: const Text(
                  "🎀",
                  style: TextStyle(fontSize: 16),
                ),
              ),
              const SizedBox(width: 8),

              // Title and Status
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      "Doremi AI Studio",
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: stats.isConnected ? AppColors.emerald : AppColors.rose,
                            boxShadow: [
                              BoxShadow(
                                color: (stats.isConnected ? AppColors.emerald : AppColors.rose).withValues(alpha: 0.6),
                                blurRadius: 4,
                              )
                            ],
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          stats.isConnected ? "Online & Ready" : "Connecting...",
                          style: TextStyle(
                            color: stats.isConnected ? AppColors.emerald : AppColors.rose,
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Float on top toggle
              _ActionButton(
                icon: isFloating ? Icons.push_pin : Icons.push_pin_outlined,
                color: isFloating ? AppColors.amber : AppColors.textSecondary,
                tooltip: isFloating ? "Always on Top: ON" : "Always on Top: OFF",
                onTap: () async {
                  final newFloating = await NativeBridge.toggleFloating();
                  setState(() {
                    isFloating = newFloating;
                  });
                },
              ),
              const SizedBox(width: 6),

              // Clear chat button
              _ActionButton(
                icon: Icons.cleaning_services_rounded,
                color: AppColors.textSecondary,
                tooltip: "Clear Chat",
                onTap: () {
                  backend.clearChat();
                },
              ),
              // Screen Analysis action button
              _ActionButton(
                icon: Icons.screenshot_monitor_rounded,
                color: AppColors.secondary,
                tooltip: "Analyze Screen (स्क्रीन विश्लेषण)",
                onTap: () {
                  backend.analyzeScreen();
                },
              ),
              const SizedBox(width: 6),

              // Settings button
              _ActionButton(
                icon: Icons.tune_rounded,
                color: AppColors.primary,
                tooltip: "Voice & AI Settings",
                onTap: widget.onOpenSettings,
              ),
              // Pop out avatar onto desktop!
              _ActionButton(
                icon: Icons.open_in_new_rounded,
                color: AppColors.emerald,
                tooltip: "Pop Out Avatar to Desktop",
                onTap: () {
                  NativeBridge.popOutAvatar();
                },
              ),
              const SizedBox(width: 6),

              // Native Minimize
              _ActionButton(
                icon: Icons.remove_rounded,
                color: AppColors.textSecondary,
                tooltip: "Pop Out Avatar to Desktop (Minimize)",
                onTap: () {
                  NativeBridge.minimizeWindow();
                },
              ),
              const SizedBox(width: 6),

              // Native Close
              _ActionButton(
                icon: Icons.close_rounded,
                color: AppColors.rose,
                tooltip: "Close",
                onTap: () {
                  NativeBridge.closeWindow();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border, width: 0.8),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 14, color: color),
          ),
        ),
      ),
    );
  }
}
