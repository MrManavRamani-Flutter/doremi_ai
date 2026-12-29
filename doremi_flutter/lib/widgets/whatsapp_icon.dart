import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Crisp vector WhatsApp icon (no external asset or font dependency).
class WhatsAppIcon extends StatelessWidget {
  final double size;
  final bool showBadge;
  final Color color;

  static const Color brandGreen = Color(0xFF25D366);
  static const Color brandDarkGreen = Color(0xFF128C7E);

  const WhatsAppIcon({
    super.key,
    this.size = 28,
    this.showBadge = true,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _WhatsAppIconPainter(
          showBadge: showBadge,
          glyphColor: color,
        ),
      ),
    );
  }
}

class _WhatsAppIconPainter extends CustomPainter {
  final bool showBadge;
  final Color glyphColor;

  _WhatsAppIconPainter({
    required this.showBadge,
    required this.glyphColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final cx = size.width / 2;
    final cy = size.height / 2;

    if (showBadge) {
      final rect = Rect.fromLTWH(
        (size.width - s) / 2,
        (size.height - s) / 2,
        s,
        s,
      );
      final rrect = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.24));
      final bgPaint = Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF2BE06E), Color(0xFF128C7E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect);
      canvas.drawRRect(rrect, bgPaint);
    }

    final bubbleScale = showBadge ? 0.62 : 0.88;
    final r = s * bubbleScale * 0.5;
    final bCx = cx + s * 0.015;
    final bCy = cy - s * 0.025;
    final strokeW = (s * (showBadge ? 0.07 : 0.095)).clamp(1.2, 10.0);

    final ringPaint = Paint()
      ..color = glyphColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Outer chat bubble ring with bottom-left tail
    const startAngle = 2.46; // ~141°
    const sweepAngle = 5.56; // ~318° leaving clean tail gap
    final bubbleRect = Rect.fromCircle(center: Offset(bCx, bCy), radius: r);
    final tailTipX = bCx - r * 1.06;
    final tailTipY = bCy + r * 1.02;
    final closed = Path()
      ..moveTo(
        bCx + r * math.cos(startAngle),
        bCy + r * math.sin(startAngle),
      )
      ..arcTo(bubbleRect, startAngle, sweepAngle, false)
      ..lineTo(tailTipX, tailTipY)
      ..close();
    canvas.drawPath(closed, ringPaint);

    // Classic phone handset silhouette inside the bubble
    final phonePaint = Paint()
      ..color = glyphColor
      ..style = PaintingStyle.fill;

    canvas.save();
    canvas.translate(bCx, bCy);
    final ps = r * 0.92;
    final handset = Path()
      // Top-left earpiece curve
      ..moveTo(-ps * 0.42, -ps * 0.46)
      ..quadraticBezierTo(-ps * 0.25, -ps * 0.56, -ps * 0.16, -ps * 0.36)
      ..lineTo(-ps * 0.08, -ps * 0.17)
      ..quadraticBezierTo(-ps * 0.05, -ps * 0.08, -ps * 0.14, -ps * 0.01)
      ..lineTo(-ps * 0.20, ps * 0.05)
      ..quadraticBezierTo(-ps * 0.12, ps * 0.18, ps * 0.04, ps * 0.26)
      ..lineTo(ps * 0.11, ps * 0.18)
      ..quadraticBezierTo(ps * 0.18, ps * 0.10, ps * 0.28, ps * 0.15)
      ..lineTo(ps * 0.47, ps * 0.26)
      ..quadraticBezierTo(ps * 0.58, ps * 0.34, ps * 0.49, ps * 0.49)
      ..quadraticBezierTo(ps * 0.34, ps * 0.62, ps * 0.08, ps * 0.52)
      ..quadraticBezierTo(-ps * 0.24, ps * 0.40, -ps * 0.45, ps * 0.12)
      ..quadraticBezierTo(-ps * 0.62, -ps * 0.16, -ps * 0.42, -ps * 0.46)
      ..close();
    canvas.drawPath(handset, phonePaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WhatsAppIconPainter oldDelegate) =>
      oldDelegate.showBadge != showBadge || oldDelegate.glyphColor != glyphColor;
}
