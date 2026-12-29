import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Crisp vector Telegram icon (sky-blue rounded badge + white paper plane).
class TelegramIcon extends StatelessWidget {
  final double size;
  static const Color brandBlue = Color(0xFF26A5E4);
  static const Color brandDarkBlue = Color(0xFF1A84BC);

  const TelegramIcon({super.key, this.size = 28});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _TelegramIconPainter()),
    );
  }
}

class _TelegramIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final rect = Rect.fromLTWH((size.width - s) / 2, (size.height - s) / 2, s, s);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.24));
    final bg = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF37B5F1), Color(0xFF1884C0)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect);
    canvas.drawRRect(rrect, bg);

    final cx = size.width / 2;
    final cy = size.height / 2;
    final p = s * 0.30;

    // Outer paper plane silhouette
    final plane = Path()
      ..moveTo(cx + p * 0.92, cy - p * 0.72)
      ..lineTo(cx - p * 1.02, cy + p * 0.02)
      ..lineTo(cx - p * 0.22, cy + p * 0.30)
      ..lineTo(cx + p * 0.56, cy - p * 0.34)
      ..lineTo(cx - p * 0.02, cy + p * 0.44)
      ..lineTo(cx + p * 0.58, cy + p * 0.88)
      ..close();
    canvas.drawPath(plane, Paint()..color = Colors.white);

    // Lower fold shadow
    final fold = Path()
      ..moveTo(cx - p * 0.22, cy + p * 0.30)
      ..lineTo(cx - p * 0.06, cy + p * 0.84)
      ..lineTo(cx + p * 0.20, cy + p * 0.60)
      ..lineTo(cx - p * 0.02, cy + p * 0.44)
      ..close();
    canvas.drawPath(fold, Paint()..color = const Color(0xFFD0ECFB));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Crisp vector Snapchat icon (signature yellow badge + white ghost with dark outline).
class SnapchatIcon extends StatelessWidget {
  final double size;
  static const Color brandYellow = Color(0xFFFFFC00);
  static const Color brandAccent = Color(0xFFF5D800);

  const SnapchatIcon({super.key, this.size = 28});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _SnapchatIconPainter()),
    );
  }
}

class _SnapchatIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final rect = Rect.fromLTWH((size.width - s) / 2, (size.height - s) / 2, s, s);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.24));
    canvas.drawRRect(rrect, Paint()..color = SnapchatIcon.brandYellow);

    final cx = size.width / 2;
    final cy = size.height / 2;
    final g = s * 0.31;

    final ghost = Path()
      // Top head arch
      ..moveTo(cx, cy - g * 0.92)
      ..cubicTo(cx + g * 0.56, cy - g * 0.92, cx + g * 0.64, cy - g * 0.38,
          cx + g * 0.60, cy - g * 0.02)
      // Right little arm
      ..cubicTo(cx + g * 0.78, cy - g * 0.04, cx + g * 0.88, cy + g * 0.08,
          cx + g * 0.74, cy + g * 0.16)
      ..cubicTo(cx + g * 0.64, cy + g * 0.22, cx + g * 0.58, cy + g * 0.26,
          cx + g * 0.64, cy + g * 0.38)
      // Right flared hem
      ..cubicTo(cx + g * 0.76, cy + g * 0.56, cx + g * 0.94, cy + g * 0.62,
          cx + g * 0.86, cy + g * 0.74)
      ..cubicTo(cx + g * 0.72, cy + g * 0.80, cx + g * 0.50, cy + g * 0.72,
          cx + g * 0.38, cy + g * 0.84)
      // Bottom wave
      ..cubicTo(cx + g * 0.24, cy + g * 0.96, cx - g * 0.24, cy + g * 0.96,
          cx - g * 0.38, cy + g * 0.84)
      ..cubicTo(cx - g * 0.50, cy + g * 0.72, cx - g * 0.72, cy + g * 0.80,
          cx - g * 0.86, cy + g * 0.74)
      // Left flared hem
      ..cubicTo(cx - g * 0.94, cy + g * 0.62, cx - g * 0.76, cy + g * 0.56,
          cx - g * 0.64, cy + g * 0.38)
      ..cubicTo(cx - g * 0.58, cy + g * 0.26, cx - g * 0.64, cy + g * 0.22,
          cx - g * 0.74, cy + g * 0.16)
      // Left little arm
      ..cubicTo(cx - g * 0.88, cy + g * 0.08, cx - g * 0.78, cy - g * 0.04,
          cx - g * 0.60, cy - g * 0.02)
      ..cubicTo(cx - g * 0.64, cy - g * 0.38, cx - g * 0.56, cy - g * 0.92,
          cx, cy - g * 0.92)
      ..close();

    canvas.drawPath(ghost, Paint()..color = Colors.white);
    canvas.drawPath(
      ghost,
      Paint()
        ..color = const Color(0xFF1A1A1A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.055).clamp(1.2, 4.0)
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Compact dual badge showing both Telegram and Snapchat icons side-by-side.
class TelegramSnapBadge extends StatelessWidget {
  final double size;
  const TelegramSnapBadge({super.key, this.size = 34});

  @override
  Widget build(BuildContext context) {
    final single = size * 0.72;
    return SizedBox(
      width: size * 1.18,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 0,
            top: 0,
            child: TelegramIcon(size: single),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(single * 0.28),
                border: Border.all(color: Colors.black, width: 1.5),
              ),
              child: SnapchatIcon(size: single),
            ),
          ),
        ],
      ),
    );
  }
}

