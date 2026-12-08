import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/theme_manager.dart';
import 'omni_os_shell.dart';

class FuturisticSplashScreen extends StatefulWidget {
  const FuturisticSplashScreen({super.key});

  @override
  State<FuturisticSplashScreen> createState() => _FuturisticSplashScreenState();
}

class _FuturisticSplashScreenState extends State<FuturisticSplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _orbitCtrl;
  late final AnimationController _pulseCtrl;
  late final AnimationController _progressCtrl;

  final List<String> _bootSteps = const [
    'Booting RoyalPixel Kernel...',
    'Activating 20-Theme Engine...',
    'Verifying Sensors & Local Vault...',
    'System Online',
  ];
  int _stepIdx = 0;
  Timer? _stepTimer;

  @override
  void initState() {
    super.initState();
    _orbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..forward();

    _stepTimer = Timer.periodic(const Duration(milliseconds: 520), (t) {
      if (!mounted) return;
      if (_stepIdx < _bootSteps.length - 1) {
        setState(() => _stepIdx++);
      } else {
        t.cancel();
      }
    });

    Future.delayed(const Duration(milliseconds: 2400), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 550),
          pageBuilder: (_, _, _) => const OmniOsShell(),
          transitionsBuilder: (_, anim, _, child) => FadeTransition(
            opacity: anim,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(
                CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
              ),
              child: child,
            ),
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _orbitCtrl.dispose();
    _pulseCtrl.dispose();
    _progressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tm = ThemeManager();
    final preset = tm.current;

    return Scaffold(
      backgroundColor: preset.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: Listenable.merge([_orbitCtrl, _pulseCtrl]),
              builder: (_, _) => CustomPaint(
                painter: _SplashCosmicPainter(
                  t: _orbitCtrl.value,
                  pulse: _pulseCtrl.value,
                  primary: preset.primary,
                  secondary: preset.secondary,
                  accent: preset.accent,
                ),
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 190),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutBack,
                  builder: (_, v, child) => Opacity(
                    opacity: v.clamp(0.0, 1.0),
                    child: Transform.scale(scale: 0.8 + 0.2 * v, child: child),
                  ),
                  child: Text(
                    tm.appName,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      color: Colors.white,
                      shadows: [
                        Shadow(
                          color: preset.primary.withValues(alpha: 0.7),
                          blurRadius: 20,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    _bootSteps[_stepIdx],
                    key: ValueKey(_stepIdx),
                    style: TextStyle(
                      fontSize: 12,
                      color: preset.secondary,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: 210,
                  child: AnimatedBuilder(
                    animation: _progressCtrl,
                    builder: (_, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: _progressCtrl.value,
                        minHeight: 5,
                        backgroundColor: Colors.white12,
                        valueColor: AlwaysStoppedAnimation(preset.primary),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SplashCosmicPainter extends CustomPainter {
  final double t;
  final double pulse;
  final Color primary;
  final Color secondary;
  final Color accent;

  _SplashCosmicPainter({
    required this.t,
    required this.pulse,
    required this.primary,
    required this.secondary,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 - 40);
    final angle = t * 2 * math.pi;

    // 1. Subtle radial glow
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          primary.withValues(alpha: 0.22 + 0.1 * pulse),
          secondary.withValues(alpha: 0.08),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: 170));
    canvas.drawCircle(center, 170, glowPaint);

    // 2. Orbiting star particles
    for (int i = 0; i < 18; i++) {
      final a = angle + (i * math.pi * 2 / 18);
      final rad = 82.0 + (i % 3) * 26.0 + pulse * 6.0;
      final pt = Offset(center.dx + math.cos(a) * rad, center.dy + math.sin(a) * rad);
      final pPaint = Paint()
        ..color = (i % 2 == 0 ? secondary : accent).withValues(alpha: 0.65);
      canvas.drawCircle(pt, (i % 3 == 0) ? 2.8 : 1.6, pPaint);
    }

    // 3. Rotating dual rings
    final ring1 = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..color = secondary.withValues(alpha: 0.75);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 66),
      angle,
      math.pi * 1.35,
      false,
      ring1,
    );

    final ring2 = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = primary.withValues(alpha: 0.85);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 52),
      -angle * 1.4,
      math.pi * 1.1,
      false,
      ring2,
    );

    // 4. Center pulsing Nova Star
    final outer = 30.0 + pulse * 5.0;
    final inner = 10.0 + pulse * 2.0;
    final path = Path()
      ..moveTo(center.dx, center.dy - outer)
      ..lineTo(center.dx + inner, center.dy - inner)
      ..lineTo(center.dx + outer, center.dy)
      ..lineTo(center.dx + inner, center.dy + inner)
      ..lineTo(center.dx, center.dy + outer)
      ..lineTo(center.dx - inner, center.dy + inner)
      ..lineTo(center.dx - outer, center.dy)
      ..lineTo(center.dx - inner, center.dy - inner)
      ..close();
    canvas.drawPath(path, Paint()..color = primary);
  }

  @override
  bool shouldRepaint(covariant _SplashCosmicPainter oldDelegate) => true;
}

