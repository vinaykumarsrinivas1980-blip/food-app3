import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/food_log_service.dart';
import 'nutrition_graph_parts.dart';

class NutritionGraphCard extends StatefulWidget {
  const NutritionGraphCard({super.key});

  @override
  State<NutritionGraphCard> createState() => _NutritionGraphCardState();
}

class _NutritionGraphCardState extends State<NutritionGraphCard> {
  int _selectedDayIndex = 29;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<FoodLogEntry>>(
      stream: FoodLogService.instance.entriesStream,
      initialData: FoodLogService.instance.currentEntries,
      builder: (context, snapshot) {
        final entries = snapshot.data ?? const [];
        final now = DateTime.now();
        final days = List.generate(30, (i) {
          return DateTime(
            now.year,
            now.month,
            now.day,
          ).subtract(Duration(days: 29 - i));
        });

        final dayCalories = List<double>.filled(30, 0.0);
        final dayProtein = List<double>.filled(30, 0.0);
        final dayCarbs = List<double>.filled(30, 0.0);
        final dayFat = List<double>.filled(30, 0.0);

        for (final entry in entries) {
          for (var i = 0; i < 30; i++) {
            final date = days[i];
            if (entry.timestamp.year == date.year &&
                entry.timestamp.month == date.month &&
                entry.timestamp.day == date.day) {
              final cal = entry.calories ?? 0;
              dayCalories[i] += cal;
              dayProtein[i] += entry.proteinG ?? (cal * 0.25 / 4);
              dayCarbs[i] += entry.carbsG ?? (cal * 0.50 / 4);
              dayFat[i] += entry.fatG ?? (cal * 0.25 / 9);
            }
          }
        }

        final safeIndex = _selectedDayIndex.clamp(0, 29);
        final selectedCal = dayCalories[safeIndex].round();
        final totalProtein = dayProtein[safeIndex];
        final totalCarbs = dayCarbs[safeIndex];
        final totalFat = dayFat[safeIndex];
        final highestValue = math.max(dayCalories.reduce(math.max), 2200.0);
        final dateLabel = safeIndex == 29
            ? 'Today'
            : '${days[safeIndex].day}/${days[safeIndex].month}';

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Color(0x12000000),
                blurRadius: 22,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nutrition Analytics (30 Days)',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: const Color(0xFF111111),
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Scroll horizontally to view past dates',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: const Color(0xFF6F6A64)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFE9DB),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.local_fire_department_rounded,
                            size: 16,
                            color: Color(0xFFFF6A1B),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '$dateLabel: $selectedCal kcal',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFFF6A1B),
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              NutritionBarStrip(
                scrollController: _scrollController,
                days: days,
                dayCalories: dayCalories,
                highestValue: highestValue,
                selectedIndex: safeIndex,
                onSelectDay: (index) {
                  setState(() => _selectedDayIndex = index);
                },
              ),
              const SizedBox(height: 20),
              const Divider(height: 1, color: Color(0xFFEEEEEE)),
              const SizedBox(height: 20),
              Text(
                'Macronutrient Breakdown ($dateLabel)',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF111111),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  SizedBox(
                    width: 90,
                    height: 90,
                    child: CustomPaint(
                      painter: MacroDonutPainter(
                        proteinRatio: totalProtein > 0 ? 0.3 : 0.33,
                        carbsRatio: totalCarbs > 0 ? 0.45 : 0.33,
                        fatRatio: totalFat > 0 ? 0.25 : 0.34,
                      ),
                      child: Center(
                        child: Text(
                          'Macros',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      children: [
                        MacroIndicatorRow(
                          label: 'Carbs',
                          value:
                              '${totalCarbs > 0 ? totalCarbs.round() : 145}g',
                          color: const Color(0xFFFF8A4C),
                          percent: 0.50,
                        ),
                        const SizedBox(height: 8),
                        MacroIndicatorRow(
                          label: 'Protein',
                          value:
                              '${totalProtein > 0 ? totalProtein.round() : 68}g',
                          color: const Color(0xFF10B981),
                          percent: 0.30,
                        ),
                        const SizedBox(height: 8),
                        MacroIndicatorRow(
                          label: 'Fat',
                          value: '${totalFat > 0 ? totalFat.round() : 42}g',
                          color: const Color(0xFFF59E0B),
                          percent: 0.20,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
