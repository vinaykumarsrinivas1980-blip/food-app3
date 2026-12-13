import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class MacroIndicatorRow extends StatelessWidget {
  const MacroIndicatorRow({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    required this.percent,
  });

  final String label;
  final String value;
  final Color color;
  final double percent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF444444),
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}

class MacroDonutPainter extends CustomPainter {
  MacroDonutPainter({
    required this.proteinRatio,
    required this.carbsRatio,
    required this.fatRatio,
  });

  final double proteinRatio;
  final double carbsRatio;
  final double fatRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 8;
    const strokeWidth = 12.0;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    double startAngle = -math.pi / 2;

    final segments = [
      (carbsRatio, const Color(0xFFFF8A4C)),
      (proteinRatio, const Color(0xFF10B981)),
      (fatRatio, const Color(0xFFF59E0B)),
    ];

    for (final (ratio, color) in segments) {
      final sweep = 2 * math.pi * ratio;
      paint.color = color;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep - 0.08,
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant MacroDonutPainter oldDelegate) =>
      oldDelegate.proteinRatio != proteinRatio ||
      oldDelegate.carbsRatio != carbsRatio ||
      oldDelegate.fatRatio != fatRatio;
}
