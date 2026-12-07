import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../widgets/header_bar.dart';
import '../widgets/avatar_stage.dart';
import '../widgets/live_monitor_hud.dart';
import '../widgets/chat_feed.dart';
import '../widgets/input_dock.dart';
import '../screens/settings_dialog.dart';
import '../services/backend_service.dart';

class DeskboardScreen extends StatefulWidget {
  const DeskboardScreen({super.key});

  @override
  State<DeskboardScreen> createState() => _DeskboardScreenState();
}

class _DeskboardScreenState extends State<DeskboardScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _borderAnimationController;

  @override
  void initState() {
    super.initState();
    BackendService().connect();

    _borderAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
  }

  @override
  void dispose() {
    _borderAnimationController.dispose();
    super.dispose();
  }

  void _showSettings() {
    showDialog(
      context: context,
      builder: (context) => const SettingsDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AnimatedBuilder(
        animation: _borderAnimationController,
        builder: (context, child) {
          final angle = _borderAnimationController.value * 2 * math.pi;

          return Container(
            margin: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: SweepGradient(
                center: Alignment.center,
                startAngle: 0.0,
                endAngle: 2 * math.pi,
                transform: GradientRotation(angle),
                colors: const [
                  AppColors.gwenPink,
                  AppColors.gwenCyan,
                  AppColors.gwenViolet,
                  AppColors.gwenEmerald,
                  AppColors.gwenPink,
                ],
                stops: const [0.0, 0.28, 0.55, 0.82, 1.0],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.gwenPink.withValues(alpha: 0.28),
                  blurRadius: 22,
                  spreadRadius: 2,
                ),
                BoxShadow(
                  color: AppColors.gwenCyan.withValues(alpha: 0.22),
                  blurRadius: 32,
                  spreadRadius: 1,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.75),
                  blurRadius: 36,
                  spreadRadius: 10,
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(1.8), // Border thickness
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20.2),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.94),
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.65),
                        radius: 1.2,
                        colors: [
                          AppColors.gwenPink.withValues(alpha: 0.08),
                          AppColors.surface.withValues(alpha: 0.96),
                        ],
                      ),
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          );
        },
        child: Column(
          children: [
            // 1. Top Header Bar with Swift Native Controls
            HeaderBar(onOpenSettings: _showSettings),

            // 2. Gwen Tennyson Animated Avatar Stage with Mana Aura
            const AvatarStage(),

            // 3. Holographic Hardware & Engine Telemetry HUD
            const LiveMonitorHud(),

            // 4. Conversation Feed
            const Expanded(
              child: ChatFeed(),
            ),

            // 5. Text & Voice Input Dock
            const InputDock(),
          ],
        ),
      ),
    );
  }
}
