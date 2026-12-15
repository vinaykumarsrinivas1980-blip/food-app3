import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class NutritionBarStrip extends StatelessWidget {
  const NutritionBarStrip({
    super.key,
    required this.scrollController,
    required this.days,
    required this.dayCalories,
    required this.highestValue,
    required this.selectedIndex,
    required this.onSelectDay,
  });

  final ScrollController scrollController;
  final List<DateTime> days;
  final List<double> dayCalories;
  final double highestValue;
  final int selectedIndex;
  final ValueChanged<int> onSelectDay;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 165,
      child: SingleChildScrollView(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(30, (index) {
            final cal = dayCalories[index];
            final heightFactor = highestValue > 0
                ? (cal / highestValue).clamp(0.05, 1.0)
                : 0.05;
            final isSelected = index == selectedIndex;
            final isToday = index == 29;
            final dayDate = days[index];
            final dayLabel = isToday
                ? 'Today'
                : '${dayDate.day}/${dayDate.month}';

            return GestureDetector(
              onTap: () => onSelectDay(index),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: SizedBox(
                  width: 32,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (isSelected)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF111111),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${cal.round()}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        )
                      else
                        const SizedBox(height: 14),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: isSelected ? 18 : 12,
                        height: 100 * heightFactor,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: isSelected
                                ? const [Color(0xFFFF6A1B), Color(0xFFFFB37A)]
                                : const [Color(0xFFE2DDD5), Color(0xFFF4F1EC)],
                          ),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: const Color(
                                      0xFFFF6A1B,
                                    ).withValues(alpha: 0.4),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : [],
                        ),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          dayLabel,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: (isToday || isSelected)
                                ? const Color(0xFFFF6A1B)
                                : const Color(0xFF8C867E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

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
