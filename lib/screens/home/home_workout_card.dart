part of '../home_screen.dart';

class WorkoutSectionCard extends StatelessWidget {
  const WorkoutSectionCard({super.key, required this.workout});

  final WorkoutSnapshot workout;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<WorkoutSummary>(
      stream: WorkoutService.instance.summaryStream,
      builder: (context, snapshot) {
        final summary = snapshot.data;
        final displayDuration = summary == null
            ? workout.duration
            : '${summary.todayMinutes} min';
        final completedLabel = summary == null
            ? '${workout.completedWorkouts} workouts'
            : '${summary.weeklySessions} workouts';
        final intensityLabel = summary == null
            ? workout.intensity
            : summary.intensityLabel;
        final logs = summary == null ? workout.exercises : summary.recentLogs;
        final isActive = summary?.isActive ?? false;
        final activeSeconds = summary?.activeSeconds ?? 0;
        final timerLabel = isActive
            ? _formatDuration(activeSeconds)
            : 'Start Workout';

        return Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFFFF6A1B),
            borderRadius: BorderRadius.circular(30),
            boxShadow: _softCardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Workout section',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.black,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                workout.title,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Colors.black,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _WorkoutStatPill(label: 'Today', value: displayDuration),
                  _WorkoutStatPill(label: 'Completed', value: completedLabel),
                  _WorkoutStatPill(label: 'Intensity', value: intensityLabel),
                ],
              ),
              const SizedBox(height: 18),
              ...logs
                  .take(3)
                  .map(
                    (exercise) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          const Icon(Icons.bolt_rounded, color: Colors.black),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              exercise,
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(color: Colors.black),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    if (!isActive) {
                      await WorkoutService.instance.startSession();
                      if (!context.mounted) {
                        return;
                      }
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(content: Text('Workout started.')),
                        );
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF111111),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  icon: Icon(
                    isActive
                        ? Icons.timelapse_rounded
                        : Icons.play_arrow_rounded,
                  ),
                  label: Text(isActive ? timerLabel : 'Start Workout'),
                ),
              ),
              if (isActive) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await WorkoutService.instance.endSession();
                      if (!context.mounted) {
                        return;
                      }
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(
                            content: Text('Workout session saved.'),
                          ),
                        );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.black,
                      side: const BorderSide(color: Colors.black),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.stop_rounded),
                    label: const Text('End Session'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = remainder.toString().padLeft(2, '0');
    return '$mm:$ss';
  }
}

class _WorkoutStatPill extends StatelessWidget {
  const _WorkoutStatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(210),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: const Color(0xFF4D4037)),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.black,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
