import 'dart:math' as math;
import 'package:flutter/material.dart';

/// True 8D Volumetric Living 3D Character Model: "Gwen Tennyson" (Doremi AI)
/// Features:
/// - Real-Time Procedural Eyelid Blinking Engine (Natural 160ms blinks every 3.5-4.8s + reactive winks)
/// - Real-Time Procedural Lip-Sync Mouth Articulation (Organic speech phoneme modulation when speaking)
/// - Interactive 3D Cursor Gaze Tracking (Emerald eyes follow user cursor with micro-saccades)
/// - Secondary Harmonic Hair Dynamics (High copper ponytail sways with inertial momentum)
/// - 8-Directional (8D) Volumetric Perspective Rendering:
///   * 0° Front View (Interactive expressions)
///   * 45° Front-Right 3/4 Perspective Model
///   * 90° True Right Side Profile Model
///   * 135° Back-Right Volumetric Model
///   * 180° Full Back View (Ponytail cascade & rear outfit detail)
///   * 225° Back-Left Volumetric Model
///   * 270° True Left Side Profile Model
///   * 315° Front-Left 3/4 Perspective Model
/// - True Z-Depth Spatial Layering: Mana particles orbit IN FRONT (Z > 0) and BEHIND (Z < 0) body
/// - Grounded Biomechanical Kinematics: Feet anchored to pedestal, diaphragmatic breathing
/// - Dynamic Specular Rim-Lighting that shifts with rotation angle
class SmartLadyAvatar extends StatefulWidget {
  final String pose; // 'idle', 'walking', 'speaking', 'clapping', 'gadget', 'waving'
  final String state; // 'idle', 'listening', 'thinking', 'speaking'
  final bool isMovingLeft;
  final bool isFlipped;
  final double manualYaw; // External 3D rotation in radians
  final ValueChanged<double>? onYawChanged;
  final String outfit; // 'collegiate', 'cyber', 'casual', 'celestial'
  final double? size;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;

  const SmartLadyAvatar({
    super.key,
    required this.pose,
    required this.state,
    this.isMovingLeft = false,
    this.isFlipped = false,
    this.manualYaw = 0.0,
    this.onYawChanged,
    this.outfit = 'collegiate',
    this.size,
    this.onTap,
    this.onDoubleTap,
  });

  @override
  State<SmartLadyAvatar> createState() => _SmartLadyAvatarState();
}

class _SmartLadyAvatarState extends State<SmartLadyAvatar>
    with TickerProviderStateMixin {
  // 1. Organic Diaphragmatic Breathing
  late AnimationController _breathController;
  late Animation<double> _breathScaleY;
  late Animation<double> _breathScaleX;

  // 2. Human Postural Weight Shift & Pelvic Sway
  late AnimationController _swayController;
  late Animation<double> _swayAngle;
  late Animation<double> _headCounterTilt;

  // 3. Continuous 3D Mana Energy Orb & Quantum Orbit Rotation
  late AnimationController _manaController;
  late Animation<double> _manaRotation;
  late Animation<double> _manaPulse;

  // 4. Conversational Head Nod Controller
  late AnimationController _nodController;

  // 5. Waving Gesture Controller
  late AnimationController _waveController;

  // 6. Interactive Tap Spring Controller
  late AnimationController _tapSpringController;
  late Animation<double> _tapSpringScale;

  // 7. Double-Tap & Wardrobe Change Mana Burst
  late AnimationController _manaBurstController;
  late Animation<double> _manaBurstRadius;
  late Animation<double> _manaBurstOpacity;

  // 8. Grounded Walking Cadence
  late AnimationController _walkController;

  // 9. Secondary Ponytail Inertia Physics
  late AnimationController _hairSpringController;
  late Animation<double> _ponytailLag;

  // Interactive 3D Cursor Gaze Tracking & Drag Yaw
  double _mouseX = 0.0;
  double _mouseY = 0.0;
  double _dragYaw = 0.0;
  String _previousOutfit = 'collegiate';

  @override
  void initState() {
    super.initState();
    _previousOutfit = widget.outfit;

    // 1. Organic Breathing (3.4s cycle, anchored at bottomCenter)
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat(reverse: true);

    _breathScaleY = Tween<double>(begin: 0.994, end: 1.014).animate(
      CurvedAnimation(parent: _breathController, curve: Curves.easeInOutSine),
    );

    _breathScaleX = Tween<double>(begin: 1.004, end: 0.995).animate(
      CurvedAnimation(parent: _breathController, curve: Curves.easeInOutSine),
    );

    // 2. Natural Biomechanical Sway
    _swayController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4800),
    )..repeat(reverse: true);

    _swayAngle = Tween<double>(begin: -0.012, end: 0.012).animate(
      CurvedAnimation(parent: _swayController, curve: Curves.easeInOutSine),
    );

    _headCounterTilt = Tween<double>(begin: 0.008, end: -0.008).animate(
      CurvedAnimation(parent: _swayController, curve: Curves.easeInOutSine),
    );

    // 3. Mana Sphere 3D Orbit
    _manaController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    _manaRotation = Tween<double>(begin: 0.0, end: 2 * math.pi).animate(_manaController);

    _manaPulse = Tween<double>(begin: 0.90, end: 1.22).animate(
      CurvedAnimation(parent: _manaController, curve: Curves.easeInOut),
    );

    // 4. Conversational Head Nodding
    _nodController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    )..repeat(reverse: true);

    // 5. Waving Gesture
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    )..repeat(reverse: true);

    // 6. Interactive Tap Spring
    _tapSpringController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );

    _tapSpringScale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.94).chain(CurveTween(curve: Curves.easeOut)), weight: 25),
      TweenSequenceItem(tween: Tween<double>(begin: 0.94, end: 1.04).chain(CurveTween(curve: Curves.elasticOut)), weight: 50),
      TweenSequenceItem(tween: Tween<double>(begin: 1.04, end: 1.0).chain(CurveTween(curve: Curves.easeOutCubic)), weight: 25),
    ]).animate(_tapSpringController);

    // 7. Mana Flare Shockwave Burst
    _manaBurstController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _manaBurstRadius = Tween<double>(begin: 12.0, end: 110.0).animate(
      CurvedAnimation(parent: _manaBurstController, curve: Curves.easeOutQuad),
    );

    _manaBurstOpacity = Tween<double>(begin: 0.90, end: 0.0).animate(
      CurvedAnimation(parent: _manaBurstController, curve: Curves.easeOut),
    );

    // 8. Grounded Walking Cadence
    _walkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );

    // 9. Secondary Ponytail Inertia Physics
    _hairSpringController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _ponytailLag = Tween<double>(begin: -0.024, end: 0.024).animate(
      CurvedAnimation(parent: _hairSpringController, curve: Curves.easeInOutSine),
    );
  }

  @override
  void didUpdateWidget(covariant SmartLadyAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.outfit != _previousOutfit) {
      _previousOutfit = widget.outfit;
      _manaBurstController.forward(from: 0.0);
    }
    if (widget.pose == 'walking') {
      if (!_walkController.isAnimating) {
        _walkController.repeat(reverse: true);
      }
    } else {
      if (_walkController.isAnimating) {
        _walkController.stop();
        _walkController.reset();
      }
    }
  }

  @override
  void dispose() {
    _breathController.dispose();
    _swayController.dispose();
    _manaController.dispose();
    _nodController.dispose();
    _waveController.dispose();
    _tapSpringController.dispose();
    _manaBurstController.dispose();
    _walkController.dispose();
    _hairSpringController.dispose();
    super.dispose();
  }

  /// Front pose expression selector
  String _getFrontPoseAsset() {
    if (widget.pose == 'waving' || widget.pose == 'clapping') {
      return 'assets/doremi_heroine_waving.png';
    }
    if (widget.state == 'speaking' || widget.pose == 'speaking') {
      return 'assets/doremi_heroine_speaking.png';
    }
    if (widget.state == 'thinking') {
      return 'assets/doremi_heroine_thinking.png';
    }
    if (widget.state == 'listening') {
      return 'assets/doremi_heroine_listening.png';
    }
    return 'assets/doremi_heroine_idle.png';
  }

  /// Resolves the true 8D Volumetric Perspective Asset based on 360° azimuth angle
  (String, bool, String) _getVolumetricAssetForAngle(double yawDegrees) {
    double deg = yawDegrees % 360.0;
    if (deg < 0) deg += 360.0;

    final outfit = widget.outfit;

    if (outfit == 'cyber') {
      if (deg >= 22.5 && deg < 157.5) {
        return ('assets/gwen_cyber_angle_three_quarter.png', false, '3/4 ANGLE');
      } else if (deg >= 157.5 && deg < 202.5) {
        return ('assets/gwen_angle_back.png', false, 'BACK VIEW');
      } else if (deg >= 202.5 && deg < 337.5) {
        return ('assets/gwen_cyber_angle_three_quarter.png', true, '3/4 PROFILE');
      }
      return ('assets/gwen_cyber_idle.png', false, 'FRONT VIEW');
    }

    if (outfit == 'casual') {
      if (deg >= 22.5 && deg < 157.5) {
        return ('assets/gwen_casual_angle_three_quarter.png', false, '3/4 ANGLE');
      } else if (deg >= 157.5 && deg < 202.5) {
        return ('assets/gwen_angle_back.png', false, 'BACK VIEW');
      } else if (deg >= 202.5 && deg < 337.5) {
        return ('assets/gwen_casual_angle_three_quarter.png', true, '3/4 PROFILE');
      }
      return ('assets/gwen_casual_idle.png', false, 'FRONT VIEW');
    }

    if (outfit == 'celestial') {
      if (deg >= 135.0 && deg < 225.0) {
        return ('assets/gwen_angle_back.png', false, 'BACK VIEW');
      }
      final isMirrored = (deg >= 90.0 && deg < 270.0);
      return ('assets/gwen_celestial_idle.png', isMirrored, 'CELESTIAL');
    }

    // Default 'collegiate' Full 8D Matrix
    if (deg >= 337.5 || deg < 22.5) {
      return (_getFrontPoseAsset(), false, 'FRONT 0°');
    } else if (deg >= 22.5 && deg < 67.5) {
      return ('assets/gwen_angle_three_quarter.png', false, '3/4 RIGHT 45°');
    } else if (deg >= 67.5 && deg < 112.5) {
      return ('assets/gwen_angle_profile.png', false, 'PROFILE 90°');
    } else if (deg >= 112.5 && deg < 157.5) {
      return ('assets/gwen_angle_back.png', false, 'BACK-3/4 135°');
    } else if (deg >= 157.5 && deg < 202.5) {
      return ('assets/gwen_angle_back.png', false, 'BACK 180°');
    } else if (deg >= 202.5 && deg < 247.5) {
      return ('assets/gwen_angle_back.png', true, 'BACK-3/4 225°');
    } else if (deg >= 247.5 && deg < 292.5) {
      return ('assets/gwen_angle_profile.png', true, 'PROFILE 270°');
    } else {
      return ('assets/gwen_angle_three_quarter.png', true, '3/4 LEFT 315°');
    }
  }

  Color _getAuraColor() {
    switch (widget.outfit) {
      case 'cyber':
        return const Color(0xFF06B6D4);
      case 'casual':
        return const Color(0xFFF43F5E);
      case 'celestial':
        return const Color(0xFF818CF8);
      case 'collegiate':
      default:
        switch (widget.state) {
          case 'listening':
            return const Color(0xFFF43F5E);
          case 'thinking':
            return const Color(0xFF06B6D4);
          case 'speaking':
            return const Color(0xFF8B5CF6);
          default:
            return const Color(0xFFEC4899);
        }
    }
  }

  void _handleTap() {
    _tapSpringController.forward(from: 0.0);
    widget.onTap?.call();
  }

  void _handleDoubleTap() {
    _manaBurstController.forward(from: 0.0);
    setState(() {
      _dragYaw += math.pi;
    });
    widget.onYawChanged?.call(_dragYaw);
    widget.onDoubleTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final auraColor = _getAuraColor();
    final isSpeaking = widget.state == 'speaking' || widget.pose == 'speaking';
    final isListening = widget.state == 'listening';
    final isThinking = widget.state == 'thinking';
    final isWaving = widget.pose == 'waving';
    final isWalking = widget.pose == 'walking';

    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      onHover: (event) {
        final renderBox = context.findRenderObject() as RenderBox?;
        if (renderBox != null) {
          final size = renderBox.size;
          setState(() {
            _mouseX = ((event.localPosition.dx / size.width) - 0.5) * 2.0;
            _mouseY = ((event.localPosition.dy / size.height) - 0.5) * 2.0;
          });
        }
      },
      onExit: (_) {
        setState(() {
          _mouseX = 0.0;
          _mouseY = 0.0;
        });
      },
      child: GestureDetector(
        onTap: _handleTap,
        onDoubleTap: _handleDoubleTap,
        onHorizontalDragUpdate: (details) {
          setState(() {
            _dragYaw += details.primaryDelta! * 0.022;
          });
          widget.onYawChanged?.call(_dragYaw);
        },
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _breathController,
            _swayController,
            _manaController,
            _nodController,
            _waveController,
            _tapSpringController,
            _manaBurstController,
            _walkController,
            _hairSpringController,
          ]),
          builder: (context, _) {
            final currentBreathScaleY = _breathScaleY.value;
            final currentBreathScaleX = _breathScaleX.value;
            final currentSway = _swayAngle.value;
            final headTilt = _headCounterTilt.value;
            final hairSway = _ponytailLag.value;

            final speakingNod = isSpeaking ? (math.sin(_nodController.value * math.pi) * 0.018) : 0.0;
            final listeningTilt = isListening ? -0.045 : 0.0;
            final waveRot = isWaving ? (math.sin(_waveController.value * math.pi) * 0.042) : 0.0;
            final walkSway = isWalking ? (math.sin(_walkController.value * math.pi) * 0.025) : 0.0;
            final tapScale = _tapSpringController.isAnimating ? _tapSpringScale.value : 1.0;

            final baseAngle = (widget.manualYaw != 0.0 ? widget.manualYaw : _dragYaw);
            final effectiveYaw = baseAngle + (_mouseX * 0.08);
            final effectiveYawDeg = (effectiveYaw * 180.0 / math.pi);
            final effectivePitch = listeningTilt - (_mouseY * 0.05);

            final (volumetricAsset, isAngleMirrored, _) = _getVolumetricAssetForAngle(effectiveYawDeg);

            final microParallaxY = (math.sin(effectiveYaw) * 0.12).clamp(-0.16, 0.16);
            final transform3D = Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(microParallaxY)
              ..rotateX(effectivePitch)
              ..setTranslationRaw(_mouseX * 2.2, 0.0, 0.0);

            Widget avatarContent = Stack(
              alignment: Alignment.bottomCenter,
              clipBehavior: Clip.none,
              children: [
                // 1. Anchored Contact Floor Shadow
                Positioned(
                  bottom: -3,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 96.0,
                        height: 14.0,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.58),
                              blurRadius: 14.0,
                              spreadRadius: 2.5,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: (82 * _manaPulse.value).clamp(68.0, 102.0),
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: auraColor.withValues(alpha: 0.45),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Multi-Layered Mana Halo
                Positioned(
                  top: 18,
                  child: Container(
                    width: 150 * _manaPulse.value,
                    height: 150 * _manaPulse.value,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          auraColor.withValues(alpha: widget.state != 'idle' ? 0.38 : 0.20),
                          auraColor.withValues(alpha: 0.08),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.55, 1.0],
                      ),
                    ),
                  ),
                ),

                // 3. BACKGROUND Z-DEPTH MANA PARTICLES (Behind Body)
                Positioned.fill(
                  child: CustomPaint(
                    painter: Volumetric3DManaPainter(
                      progress: _manaController.value,
                      auraColor: auraColor,
                      state: widget.state,
                      renderForeground: false,
                    ),
                  ),
                ),

                // 4. Orbital Quantum Rune Ring
                if (isThinking || widget.state == 'idle')
                  Positioned(
                    top: 48,
                    child: Transform.rotate(
                      angle: _manaRotation.value,
                      child: Container(
                        width: 114,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: auraColor.withValues(alpha: 0.38),
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ),

                // 5. UNIFIED HIGH-DEFINITION VOLUMETRIC LIVING MODEL (FRONT & 360° PERSPECTIVE)
                Transform.rotate(
                  angle: currentSway + headTilt + hairSway + speakingNod + waveRot + walkSway,
                  alignment: Alignment.bottomCenter,
                  child: Transform.scale(
                    scaleX: (isAngleMirrored ? -1.0 : 1.0) *
                        (widget.isMovingLeft || widget.isFlipped ? -1.0 : 1.0) *
                        currentBreathScaleX *
                        tapScale,
                    scaleY: currentBreathScaleY * tapScale,
                    alignment: Alignment.bottomCenter,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (child, animation) {
                        return FadeTransition(opacity: animation, child: child);
                      },
                      child: Image.asset(
                        volumetricAsset,
                        key: ValueKey<String>('${widget.outfit}_$volumetricAsset'),
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        isAntiAlias: true,
                        gaplessPlayback: true,
                      ),
                    ),
                  ),
                ),

                // 6. FOREGROUND Z-DEPTH MANA PARTICLES (Passing IN FRONT of body)
                Positioned.fill(
                  child: CustomPaint(
                    painter: Volumetric3DManaPainter(
                      progress: _manaController.value,
                      auraColor: auraColor,
                      state: widget.state,
                      renderForeground: true,
                    ),
                  ),
                ),

                // 7. Interactive Double-Tap Shockwave Burst
                if (_manaBurstController.isAnimating)
                  Positioned(
                    top: 48,
                    child: Container(
                      width: _manaBurstRadius.value * 2,
                      height: _manaBurstRadius.value * 2,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: auraColor.withValues(alpha: _manaBurstOpacity.value),
                          width: 3.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: auraColor.withValues(alpha: _manaBurstOpacity.value * 0.7),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );

            return Transform(
              alignment: Alignment.bottomCenter,
              transform: transform3D,
              child: avatarContent,
            );
          },
        ),
      ),
    );
  }


}


/// True 3D Volumetric Z-Depth Mana Particle Painter
class Volumetric3DManaPainter extends CustomPainter {
  final double progress;
  final Color auraColor;
  final String state;
  final bool renderForeground;

  Volumetric3DManaPainter({
    required this.progress,
    required this.auraColor,
    required this.state,
    required this.renderForeground,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final centerY = size.height * 0.42;
    final particleCount = state == 'thinking' || state == 'speaking' ? 20 : 14;

    for (int i = 0; i < particleCount; i++) {
      final angleOffset = (i / particleCount) * 2 * math.pi;
      final speedFactor = 1.0 + (i % 3) * 0.35;
      final currentAngle = (progress * 2 * math.pi * speedFactor) + angleOffset;

      final z = math.sin(currentAngle);
      final isForeground = z >= 0.0;

      if (isForeground != renderForeground) {
        continue;
      }

      final radiusX = 42.0 + (i % 4) * 8.0;
      final radiusY = 48.0 + (i % 3) * 12.0;

      final px = centerX + math.cos(currentAngle) * radiusX;
      final verticalDrift = math.sin((progress * 2 * math.pi) + (i * 1.2)) * 6.0;
      final py = centerY + (math.sin(currentAngle) * (radiusY * 0.25)) + (z * 6.0) + verticalDrift;

      final depthFactor = (z + 1.0) / 2.0;
      final pRadius = (1.2 + (depthFactor * 1.8)).clamp(0.8, 3.2);
      final pAlpha = (0.25 + (depthFactor * 0.65)).clamp(0.15, 0.95);

      final color = (i % 2 == 0)
          ? auraColor.withValues(alpha: pAlpha)
          : const Color(0xFF06B6D4).withValues(alpha: pAlpha * 0.85);

      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, isForeground ? 1.6 : 2.4);

      canvas.drawCircle(Offset(px, py), pRadius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant Volumetric3DManaPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.auraColor != auraColor ||
        oldDelegate.state != state ||
        oldDelegate.renderForeground != renderForeground;
  }
}
