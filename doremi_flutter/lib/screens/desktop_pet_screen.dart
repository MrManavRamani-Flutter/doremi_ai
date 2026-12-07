import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/backend_service.dart';
import '../services/native_bridge.dart';
import '../services/roam_service.dart';
import '../widgets/smart_lady_avatar.dart';

class DesktopPetScreen extends StatefulWidget {
  const DesktopPetScreen({super.key});

  @override
  State<DesktopPetScreen> createState() => _DesktopPetScreenState();
}

class _DesktopPetScreenState extends State<DesktopPetScreen> {
  final _roamService = AutonomousRoamService();
  bool _isHovering = false;

  @override
  void initState() {
    super.initState();
    BackendService().connect();
    // Start autonomous screen roaming engine
    _roamService.start();
  }

  @override
  void dispose() {
    _roamService.stop();
    super.dispose();
  }

  Color _getStateColor(String state) {
    switch (state) {
      case 'listening':
        return AppColors.rose;
      case 'thinking':
        return AppColors.amber;
      case 'speaking':
        return AppColors.secondary;
      default:
        return AppColors.emerald;
    }
  }

  @override
  Widget build(BuildContext context) {
    final backend = BackendService();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: MouseRegion(
        onEnter: (_) => setState(() => _isHovering = true),
        onExit: (_) => setState(() => _isHovering = false),
        child: ValueListenableBuilder<String>(
          valueListenable: backend.avatarPoseNotifier,
          builder: (context, pose, _) {
            return ValueListenableBuilder<String>(
              valueListenable: backend.statusMessageNotifier,
              builder: (context, statusMessage, _) {
                final state = backend.statsNotifier.value.state;
                final stateColor = _getStateColor(state);

                return ValueListenableBuilder<String>(
                  valueListenable: backend.outfitNotifier,
                  builder: (context, outfit, _) {
                    return ValueListenableBuilder<double>(
                      valueListenable: backend.avatarYawNotifier,
                      builder: (context, yaw, _) {
                        return ValueListenableBuilder<bool>(
                          valueListenable: _roamService.isFacingLeftNotifier,
                          builder: (context, isFacingLeft, _) {
                            return ValueListenableBuilder<bool>(
                              valueListenable: _roamService.isRoamingEnabledNotifier,
                              builder: (context, isRoamingEnabled, _) {
                                return LayoutBuilder(
                                  builder: (context, constraints) {
                                    return Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.center,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                      // 1. Live Floating Speech Bubble (Above DoreMi's head)
                                      AnimatedOpacity(
                                        opacity: statusMessage.isNotEmpty ? 1.0 : 0.0,
                                        duration: const Duration(milliseconds: 220),
                                        child: Container(
                                          constraints: const BoxConstraints(maxWidth: 190),
                                          margin: const EdgeInsets.only(bottom: 4),
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF0F172A).withValues(alpha: 0.94),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: stateColor, width: 1.4),
                                            boxShadow: [
                                              BoxShadow(
                                                color: stateColor.withValues(alpha: 0.35),
                                                blurRadius: 10,
                                                spreadRadius: 1,
                                              ),
                                            ],
                                          ),
                                          child: Text(
                                            statusMessage,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.bold,
                                              height: 1.2,
                                            ),
                                          ),
                                        ),
                                      ),

                                      // 2. Pure Frameless Full-Body Smart Lady AI Avatar (8D Volumetric Living Model)
                                      SizedBox(
                                        width: 175,
                                        height: 235,
                                        child: SmartLadyAvatar(
                                          pose: pose,
                                          state: state,
                                          outfit: outfit,
                                          manualYaw: yaw,
                                          onYawChanged: (newYaw) => backend.setAvatarYaw(newYaw),
                                          isMovingLeft: isFacingLeft,
                                          onTap: () {
                                            backend.avatarPoseNotifier.value = 'waving';
                                            Future.delayed(const Duration(milliseconds: 1400), () {
                                              if (mounted && backend.avatarPoseNotifier.value == 'waving') {
                                                backend.avatarPoseNotifier.value = 'idle';
                                              }
                                            });
                                          },
                                          onDoubleTap: () {
                                            backend.triggerGadget();
                                          },
                                        ),
                                      ),

                              // 3. Ultra-Minimal Floating Controls (Appears on gentle hover)
                              AnimatedOpacity(
                                opacity: _isHovering ? 1.0 : 0.45,
                                duration: const Duration(milliseconds: 200),
                                child: Container(
                                  margin: const EdgeInsets.only(top: 2),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0F172A).withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppColors.border.withValues(alpha: 0.6),
                                      width: 0.8,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x33000000),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Mic Button
                                      _MiniActionButton(
                                        icon: state == 'listening' ? Icons.mic : Icons.mic_none_rounded,
                                        color: state == 'listening' ? AppColors.rose : AppColors.emerald,
                                        tooltip: "Speak (Mic)",
                                        onTap: () => backend.toggleMic(),
                                      ),
                                      const SizedBox(width: 6),

                                      // Roam Toggle Button (Autonomous screen walking)
                                      _MiniActionButton(
                                        icon: isRoamingEnabled ? Icons.pets_rounded : Icons.pause_circle_outline_rounded,
                                        color: isRoamingEnabled ? AppColors.amber : AppColors.textMuted,
                                        tooltip: isRoamingEnabled ? "Auto Roam: ON (Click to Pause)" : "Auto Roam: PAUSED (Click to Walk)",
                                        onTap: () => _roamService.toggleRoaming(),
                                      ),
                                      const SizedBox(width: 6),

                                      // Open Full Studio Deskboard
                                      _MiniActionButton(
                                        icon: Icons.dashboard_customize_rounded,
                                        color: AppColors.primary,
                                        tooltip: "Open Full Studio Deskboard",
                                        onTap: () => NativeBridge.expandToStudio(),
                                      ),
                                      const SizedBox(width: 6),

                                      // Quit App
                                      _MiniActionButton(
                                        icon: Icons.power_settings_new_rounded,
                                        color: AppColors.textMuted,
                                        tooltip: "Quit Doremi",
                                        onTap: () => NativeBridge.terminateApp(),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
                  },
                );
                  },
                );
                  },
                );
                  },
                );
                  },
                );
                  },
                ),
        ),
      );
  }
}

class _MiniActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const _MiniActionButton({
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
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(4.0),
            child: Icon(icon, size: 13.5, color: color),
          ),
        ),
      ),
    );
  }
}
