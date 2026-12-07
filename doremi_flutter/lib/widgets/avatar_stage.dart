import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/backend_service.dart';
import 'smart_lady_avatar.dart';

class AvatarStage extends StatefulWidget {
  const AvatarStage({super.key});

  @override
  State<AvatarStage> createState() => _AvatarStageState();
}

class _AvatarStageState extends State<AvatarStage> with SingleTickerProviderStateMixin {
  late AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _spinController.addListener(() {
      final backend = BackendService();
      // Rotate 360 degrees smoothly through all 8D angles
      final currentAngle = _spinController.value * 2 * math.pi;
      backend.setAvatarYaw(currentAngle);
    });
    _spinController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        BackendService().setAvatarYaw(0.0);
      }
    });
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  void _trigger360Spin() {
    if (!_spinController.isAnimating) {
      _spinController.forward(from: 0.0);
    }
  }

  Color _getStateColor(String state, String outfit) {
    if (state == 'listening') return AppColors.gwenRose;
    if (state == 'thinking') return AppColors.gwenCyan;
    if (state == 'speaking') return AppColors.gwenViolet;

    switch (outfit) {
      case 'cyber':
        return const Color(0xFF06B6D4);
      case 'casual':
        return const Color(0xFFF43F5E);
      case 'celestial':
        return const Color(0xFF818CF8);
      default:
        return AppColors.gwenPink;
    }
  }

  String _getStateLabel(String state) {
    switch (state) {
      case 'listening':
        return '🔥 LISTENING...';
      case 'thinking':
        return '⚡ COMPUTING MANA...';
      case 'speaking':
        return '🔊 TRANSMITTING...';
      default:
        return '✨ 8D MODEL • READY';
    }
  }

  String _getAngleBadgeText(double yaw) {
    double deg = (yaw * 180.0 / math.pi) % 360.0;
    if (deg < 0) deg += 360.0;
    if (deg >= 337.5 || deg < 22.5) return "0° FRONT";
    if (deg >= 22.5 && deg < 67.5) return "45° 3/4 ANGLE";
    if (deg >= 67.5 && deg < 112.5) return "90° PROFILE";
    if (deg >= 112.5 && deg < 157.5) return "135° BACK-R";
    if (deg >= 157.5 && deg < 202.5) return "180° FULL BACK";
    if (deg >= 202.5 && deg < 247.5) return "225° BACK-L";
    if (deg >= 247.5 && deg < 292.5) return "270° PROFILE-L";
    return "315° 3/4 LEFT";
  }

  @override
  Widget build(BuildContext context) {
    final backend = BackendService();

    return ValueListenableBuilder<String>(
      valueListenable: backend.avatarPoseNotifier,
      builder: (context, pose, _) {
        return ValueListenableBuilder<String>(
          valueListenable: backend.outfitNotifier,
          builder: (context, outfit, _) {
            return ValueListenableBuilder<double>(
              valueListenable: backend.avatarYawNotifier,
              builder: (context, yaw, _) {
                return ValueListenableBuilder<bool>(
                  valueListenable: backend.avatarFlippedNotifier,
                  builder: (context, isFlipped, _) {
                    return ValueListenableBuilder<String>(
                      valueListenable: backend.statusMessageNotifier,
                      builder: (context, statusMessage, _) {
                        final state = backend.statsNotifier.value.state;
                        final stateColor = _getStateColor(state, outfit);
                        final isSpeaking = state == 'speaking';
                        final isListening = state == 'listening';
                        final angleBadge = _getAngleBadgeText(yaw);

                        return Container(
                          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceLight.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: stateColor.withValues(alpha: 0.38),
                              width: 1.4,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: stateColor.withValues(alpha: 0.16),
                                blurRadius: 22,
                                spreadRadius: 1,
                              ),
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // ----------------------------------------------------
                              // 1. True 8D Multi-Angle Avatar Stage & Angle Controls
                              // ----------------------------------------------------
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Live 8D Angle Badge Indicator
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    margin: const EdgeInsets.only(bottom: 4),
                                    decoration: BoxDecoration(
                                      color: stateColor.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: stateColor.withValues(alpha: 0.6), width: 0.7),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.explore_outlined, size: 9, color: stateColor),
                                        const SizedBox(width: 3),
                                        Text(
                                          "8D: $angleBadge",
                                          style: TextStyle(
                                            color: stateColor,
                                            fontSize: 8.0,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Volumetric Pedestal Stage
                                  Container(
                                    width: 110,
                                    height: 132,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      gradient: RadialGradient(
                                        colors: [
                                          stateColor.withValues(alpha: 0.28),
                                          Colors.transparent,
                                        ],
                                        radius: 0.90,
                                      ),
                                      border: Border.all(
                                        color: stateColor.withValues(alpha: 0.25),
                                        width: 1,
                                      ),
                                    ),
                                    child: SmartLadyAvatar(
                                      size: 94,
                                      pose: pose,
                                      state: state,
                                      outfit: outfit,
                                      manualYaw: yaw,
                                      isFlipped: isFlipped,
                                      onYawChanged: (newYaw) {
                                        backend.setAvatarYaw(newYaw);
                                      },
                                      onTap: () {
                                        backend.avatarPoseNotifier.value = 'waving';
                                        Future.delayed(const Duration(milliseconds: 1400), () {
                                          if (backend.avatarPoseNotifier.value == 'waving') {
                                            backend.avatarPoseNotifier.value = 'idle';
                                          }
                                        });
                                      },
                                      onDoubleTap: () {
                                        backend.triggerGadget();
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 5),

                                  // 8D Perspective Angle Jump Buttons
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: AppColors.border, width: 0.8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // 0° Front
                                        _AnglePill(
                                          label: "0°",
                                          tooltip: "Front View (0°)",
                                          onTap: () => backend.setAvatarYaw(0.0),
                                        ),
                                        const SizedBox(width: 2),
                                        // 45° 3/4 View
                                        _AnglePill(
                                          label: "45°",
                                          tooltip: "3/4 Perspective (45°)",
                                          onTap: () => backend.setAvatarYaw(math.pi / 4),
                                        ),
                                        const SizedBox(width: 2),
                                        // 90° Profile
                                        _AnglePill(
                                          label: "90°",
                                          tooltip: "Side Profile (90°)",
                                          onTap: () => backend.setAvatarYaw(math.pi / 2),
                                        ),
                                        const SizedBox(width: 2),
                                        // 180° Back
                                        _AnglePill(
                                          label: "180°",
                                          tooltip: "Full Back View (180°)",
                                          onTap: () => backend.setAvatarYaw(math.pi),
                                        ),
                                        const SizedBox(width: 3),
                                        // Mirror Flip
                                        _DirectionButton(
                                          icon: Icons.swap_horiz_rounded,
                                          tooltip: "Mirror Facing Direction",
                                          iconColor: isFlipped ? AppColors.gwenPink : AppColors.textSecondary,
                                          onTap: () => backend.toggleFlip(),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 14),

                              // ----------------------------------------------------
                              // 2. Avatar Info, Wardrobe Outfits & Status Controls
                              // ----------------------------------------------------
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Heroine Title & Live Status Pill
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(3.5),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: stateColor.withValues(alpha: 0.2),
                                            border: Border.all(color: stateColor, width: 0.8),
                                          ),
                                          child: Text("✦", style: TextStyle(color: stateColor, fontSize: 8.5)),
                                        ),
                                        const SizedBox(width: 6),
                                        const Text(
                                          "GWEN TENNYSON",
                                          style: TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                        const Spacer(),
                                        // State Pill
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                          decoration: BoxDecoration(
                                            color: stateColor.withValues(alpha: 0.18),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: stateColor.withValues(alpha: 0.7), width: 0.8),
                                          ),
                                          child: Text(
                                            _getStateLabel(state),
                                            style: TextStyle(
                                              color: stateColor,
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),

                                    // Subtitle / Status Message
                                    Text(
                                      statusMessage,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        height: 1.25,
                                      ),
                                    ),
                                    const SizedBox(height: 7),

                                    // ------------------------------------------------
                                    // 3. Multi-Outfit Wardrobe Selector Bar
                                    // ------------------------------------------------
                                    Row(
                                      children: [
                                        const Text(
                                          "OUTFIT:",
                                          style: TextStyle(
                                            color: AppColors.textMuted,
                                            fontSize: 9.0,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.6,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            child: Row(
                                              children: [
                                                _OutfitChip(
                                                  label: "Classic",
                                                  icon: "👗",
                                                  isSelected: outfit == 'collegiate',
                                                  activeColor: AppColors.gwenPink,
                                                  onTap: () => backend.setOutfit('collegiate'),
                                                ),
                                                const SizedBox(width: 4),
                                                _OutfitChip(
                                                  label: "Cyber Armor",
                                                  icon: "⚡",
                                                  isSelected: outfit == 'cyber',
                                                  activeColor: const Color(0xFF06B6D4),
                                                  onTap: () => backend.setOutfit('cyber'),
                                                ),
                                                const SizedBox(width: 4),
                                                _OutfitChip(
                                                  label: "Casual",
                                                  icon: "🧥",
                                                  isSelected: outfit == 'casual',
                                                  activeColor: const Color(0xFFF43F5E),
                                                  onTap: () => backend.setOutfit('casual'),
                                                ),
                                                const SizedBox(width: 4),
                                                _OutfitChip(
                                                  label: "Celestial",
                                                  icon: "👑",
                                                  isSelected: outfit == 'celestial',
                                                  activeColor: const Color(0xFF818CF8),
                                                  onTap: () => backend.setOutfit('celestial'),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 7),

                                    // ------------------------------------------------
                                    // 4. Equalizer Waveform & Quick Interaction Chips
                                    // ------------------------------------------------
                                    Row(
                                      children: [
                                        // Dynamic Equalizer Bars
                                        if (isSpeaking || isListening)
                                          _LiveEqualizerBars(color: stateColor)
                                        else
                                          Text(
                                            "Drag model to rotate 360° in 8D",
                                            style: TextStyle(
                                              color: AppColors.textMuted,
                                              fontSize: 9.0,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        const Spacer(),
                                        // Spin 360° Quick Action
                                        InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: _trigger360Spin,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                                            decoration: BoxDecoration(
                                              color: stateColor.withValues(alpha: 0.15),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(color: stateColor.withValues(alpha: 0.6), width: 0.8),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.rotate_right_rounded, size: 10, color: stateColor),
                                                const SizedBox(width: 2),
                                                Text("360° Spin", style: TextStyle(color: stateColor, fontSize: 9.0, fontWeight: FontWeight.bold)),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        // Wave Quick Chip
                                        InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () {
                                            backend.avatarPoseNotifier.value = 'waving';
                                            Future.delayed(const Duration(milliseconds: 1400), () {
                                              if (backend.avatarPoseNotifier.value == 'waving') {
                                                backend.avatarPoseNotifier.value = 'idle';
                                              }
                                            });
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                                            decoration: BoxDecoration(
                                              color: AppColors.surface,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(color: AppColors.border, width: 0.8),
                                            ),
                                            child: const Text("👋 Wave", style: TextStyle(color: AppColors.textSecondary, fontSize: 9.0)),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        // Mana Shield Quick Chip
                                        InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () {
                                            backend.triggerGadget();
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                                            decoration: BoxDecoration(
                                              color: AppColors.gwenPink.withValues(alpha: 0.15),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(color: AppColors.gwenPink.withValues(alpha: 0.6), width: 0.8),
                                            ),
                                            child: const Text("✨ Shield", style: TextStyle(color: AppColors.gwenPink, fontSize: 9.0, fontWeight: FontWeight.bold)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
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
  }
}

class _AnglePill extends StatelessWidget {
  final String label;
  final String tooltip;
  final VoidCallback onTap;

  const _AnglePill({
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 8.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}

class _DirectionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? iconColor;

  const _DirectionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(2.0),
          child: Icon(
            icon,
            size: 13,
            color: iconColor ?? AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _OutfitChip extends StatelessWidget {
  final String label;
  final String icon;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  const _OutfitChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withValues(alpha: 0.22) : AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? activeColor : AppColors.border,
            width: isSelected ? 1.2 : 0.8,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.30),
                    blurRadius: 8,
                    spreadRadius: 0.5,
                  )
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(icon, style: const TextStyle(fontSize: 9.0)),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? activeColor : AppColors.textSecondary,
                fontSize: 9.0,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dynamic Audio Equalizer Animation Bars
class _LiveEqualizerBars extends StatefulWidget {
  final Color color;

  const _LiveEqualizerBars({required this.color});

  @override
  State<_LiveEqualizerBars> createState() => _LiveEqualizerBarsState();
}

class _LiveEqualizerBarsState extends State<_LiveEqualizerBars>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(5, (index) {
            final phase = (index * 0.25);
            final val = math.sin((_controller.value * 2 * math.pi) + phase).abs();
            final barHeight = 4.0 + (val * 10.0);

            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              width: 2.4,
              height: barHeight,
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }
}
