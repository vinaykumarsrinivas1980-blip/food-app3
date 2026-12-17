part of '../home_screen.dart';

class ProgressTrackingCard extends StatelessWidget {
  const ProgressTrackingCard({super.key, required this.progress});

  final ProgressSnapshot progress;

  Future<void> _promptAddWeight(BuildContext context) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => const _AddWeightDialog(),
    );

    if (result == null || result.isEmpty) {
      return;
    }

    final parsed = double.tryParse(result);
    if (parsed == null || parsed <= 0) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Enter a valid weight.')));
      return;
    }

    await WeightService.instance.addWeight(parsed);

    final uid = AuthService.currentSessionOrNull?.uid;
    if (uid != null) {
      try {
        await AuthService().updateProfileDetails(
          uid: uid,
          weight: parsed,
          clearWeight: false,
        );
      } catch (_) {
        // Ignore profile update failures; local log is still saved.
      }
    }

    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Weight updated.')));
  }

  String _weightSummary(List<WeightEntry> entries) {
    if (entries.length < 2) {
      return '0 kg change';
    }
    final sorted = List<WeightEntry>.from(entries)
      ..sort((a, b) => a.date.compareTo(b.date));
    final delta = sorted.last.weight - sorted.first.weight;
    final formatted = delta.toStringAsFixed(1);
    return delta >= 0 ? '+$formatted kg change' : '$formatted kg change';
  }

  List<WeightPoint> _buildWeightPoints(List<WeightEntry> entries) {
    const labels = ['W1', 'W2', 'W3', 'W4', 'W5', 'Now'];
    final points = List<WeightPoint>.generate(
      labels.length,
      (index) => WeightPoint(label: labels[index], value: 0),
    );

    if (entries.isEmpty) {
      return points;
    }

    final sorted = List<WeightEntry>.from(entries)
      ..sort((a, b) => a.date.compareTo(b.date));
    final subset = sorted.length <= labels.length
        ? sorted
        : sorted.sublist(sorted.length - labels.length);
    final startIndex = labels.length - subset.length;
    for (var i = 0; i < subset.length; i++) {
      points[startIndex + i] = WeightPoint(
        label: labels[startIndex + i],
        value: subset[i].weight,
      );
    }
    return points;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<WeightLogSnapshot>(
      stream: WeightService.instance.weightStream,
      builder: (context, weightSnapshot) {
        final entries = weightSnapshot.data?.entries ?? const [];
        final weightPoints = _buildWeightPoints(entries);
        final summary = _weightSummary(entries);

        return StreamBuilder<WeeklyStepsSnapshot>(
          stream: StepsService.instance.weeklyStepsStream,
          builder: (context, stepsSnapshot) {
            final avgSteps = stepsSnapshot.data?.averageSteps ?? 0;

            return StreamBuilder<WorkoutSummary>(
              stream: WorkoutService.instance.summaryStream,
              builder: (context, workoutSnapshot) {
                final weeklySessions =
                    workoutSnapshot.data?.weeklySessions ?? 0;

                return StreamBuilder<HydrationSnapshot>(
                  stream: HydrationService.instance.hydrationStream,
                  builder: (context, hydrationSnapshot) {
                    final weeklyWater =
                        hydrationSnapshot.data?.weeklyAverageLiters ?? 0;
                    final stats = [
                      WeeklyStatSnapshot(
                        label: 'Workouts',
                        value: weeklySessions.toString(),
                        detail: 'Sessions completed',
                      ),
                      WeeklyStatSnapshot(
                        label: 'Avg steps',
                        value: avgSteps.round().toString(),
                        detail: 'Steps logged',
                      ),
                      WeeklyStatSnapshot(
                        label: 'Water',
                        value: '${weeklyWater.toStringAsFixed(1)} L',
                        detail: 'Daily average',
                      ),
                    ];

                    return Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCE6F6),
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: _softCardShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  progress.headline,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        color: const Color(0xFF111111),
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => _promptAddWeight(context),
                                icon: const Icon(Icons.add_circle_outline),
                                color: const Color(0xFF111111),
                                tooltip: 'Add weight',
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            summary,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(color: const Color(0xFF425066)),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 170,
                            child: _WeightTrendChart(points: weightPoints),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Weekly stats',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: const Color(0xFF111111),
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: stats
                                .map((stat) => _ProgressStatCard(stat: stat))
                                .toList(),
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
  }
}

class _AddWeightDialog extends StatefulWidget {
  const _AddWeightDialog();

  @override
  State<_AddWeightDialog> createState() => _AddWeightDialogState();
}

class _AddWeightDialogState extends State<_AddWeightDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add weight'),
      content: TextField(
        controller: _controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Weight (kg)',
          hintText: 'Enter today’s weight',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
