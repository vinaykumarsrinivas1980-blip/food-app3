part of 'activity_details_screen.dart';

class _HourlyBarChart extends StatelessWidget {
  const _HourlyBarChart({required this.values});

  final List<int> values;

  @override
  Widget build(BuildContext context) {
    final maxValue = values.fold<int>(0, (max, value) {
      return value > max ? value : max;
    });
    final safeMax = maxValue <= 0 ? 1.0 : maxValue.toDouble();
    const minHeight = 6.0;
    const maxHeight = 110.0;
    final labelStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: const Color(0xFF8A8580),
      fontSize: 9,
      fontWeight: FontWeight.w600,
    );

    return SizedBox(
      height: 160,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(values.length, (index) {
                  final value = values[index].toDouble();
                  final height =
                      minHeight + (value / safeMax) * (maxHeight - minHeight);
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: SizedBox(
                      width: 24,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SizedBox(
                            height: 14,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                value.toInt().toString(),
                                style: labelStyle,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: 12,
                            height: height,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF6A1B),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const _HourAxisLabels(),
        ],
      ),
    );
  }
}

class _HourAxisLabels extends StatelessWidget {
  const _HourAxisLabels();

  @override
  Widget build(BuildContext context) {
    const labels = ['12am', '4am', '8am', '12pm', '4pm', '8pm', '11pm'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: labels
          .map(
            (label) => Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: const Color(0xFF8A8580)),
            ),
          )
          .toList(),
    );
  }
}
