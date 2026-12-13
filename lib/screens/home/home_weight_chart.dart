part of '../home_screen.dart';

class _ProgressStatCard extends StatelessWidget {
  const _ProgressStatCard({required this.stat});

  final WeeklyStatSnapshot stat;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(150),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            stat.label,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: const Color(0xFF44526A)),
          ),
          const SizedBox(height: 8),
          Text(
            stat.value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: const Color(0xFF111111),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            stat.detail,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: const Color(0xFF5E697E)),
          ),
        ],
      ),
    );
  }
}

class _WeightTrendChart extends StatelessWidget {
  const _WeightTrendChart({required this.points});

  final List<WeightPoint> points;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(150),
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(14),
      child: CustomPaint(
        painter: _WeightTrendPainter(points: points),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _WeightTrendPainter extends CustomPainter {
  const _WeightTrendPainter({required this.points});

  final List<WeightPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) {
      return;
    }

    const verticalPadding = 18.0;
    final chartRect = Rect.fromLTWH(
      0,
      verticalPadding,
      size.width,
      size.height - (verticalPadding * 2),
    );

    final minValue = points.map((point) => point.value).reduce(math.min);
    final maxValue = points.map((point) => point.value).reduce(math.max);
    final range = math.max(maxValue - minValue, 0.4);

    final gridPaint = Paint()
      ..color = const Color(0xFFBEC9DA)
      ..strokeWidth = 1;

    for (var index = 0; index < 4; index++) {
      final y = chartRect.top + (chartRect.height / 3) * index;
      canvas.drawLine(
        Offset(chartRect.left, y),
        Offset(chartRect.right, y),
        gridPaint,
      );
    }

    final linePath = Path();
    final fillPath = Path();
    final dots = <Offset>[];

    for (var index = 0; index < points.length; index++) {
      final dx =
          chartRect.left + (chartRect.width / (points.length - 1)) * index;
      final normalized = (points[index].value - minValue) / range;
      final dy = chartRect.bottom - (normalized * chartRect.height);
      final offset = Offset(dx, dy);
      dots.add(offset);

      if (index == 0) {
        linePath.moveTo(dx, dy);
        fillPath
          ..moveTo(dx, chartRect.bottom)
          ..lineTo(dx, dy);
      } else {
        linePath.lineTo(dx, dy);
        fillPath.lineTo(dx, dy);
      }
    }

    fillPath
      ..lineTo(chartRect.right, chartRect.bottom)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x55FF6A1B), Color(0x00FF6A1B)],
        ).createShader(chartRect),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = const Color(0xFFFF6A1B)
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    const labelStyle = TextStyle(
      color: Color(0xFF5B677A),
      fontSize: 11,
      fontWeight: FontWeight.w600,
    );

    for (var index = 0; index < dots.length; index++) {
      final dot = dots[index];
      canvas.drawCircle(dot, 4.5, Paint()..color = const Color(0xFFFF6A1B));
      canvas.drawCircle(dot, 2.5, Paint()..color = Colors.white);

      final textPainter = TextPainter(
        text: TextSpan(text: points[index].label, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(
        canvas,
        Offset(dot.dx - (textPainter.width / 2), chartRect.bottom + 8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WeightTrendPainter oldDelegate) {
    return oldDelegate.points != points;
  }
}
