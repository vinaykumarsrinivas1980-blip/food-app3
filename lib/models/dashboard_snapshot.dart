import 'dashboard_snapshot_models.dart';
import 'user_profile.dart';

export 'dashboard_snapshot_models.dart';

part 'dashboard_snapshot_builders.dart';

class DashboardSnapshot {
  const DashboardSnapshot({
    required this.name,
    required this.email,
    required this.goalLabel,
    required this.goalSummary,
    required this.currentWeightKg,
    required this.currentWeightLabel,
    required this.overviewTiles,
    required this.dailyStats,
    required this.weeklyGoal,
    required this.recentActivities,
    required this.workout,
    required this.progress,
  });

  final String name;
  final String email;
  final String goalLabel;
  final String goalSummary;
  final double currentWeightKg;
  final String currentWeightLabel;
  final List<OverviewTileSnapshot> overviewTiles;
  final List<DailyStatSnapshot> dailyStats;
  final WeeklyGoalSnapshot weeklyGoal;
  final List<ActivitySnapshot> recentActivities;
  final WorkoutSnapshot workout;
  final ProgressSnapshot progress;

  factory DashboardSnapshot.fromProfile({
    required String fallbackName,
    required String fallbackEmail,
    UserProfile? profile,
    int? stepsToday,
    int? stepsGoal,
    List<int>? currentWeekSteps,
    List<int>? previousWeekSteps,
    double waterLiters = 0,
    double waterGoal = 0,
  }) {
    final goalLabel = _goalLabel(profile?.goal);
    final currentWeightKg = profile?.weight ?? 0;
    final name = (profile?.name?.trim().isNotEmpty ?? false)
        ? profile!.name!.trim()
        : fallbackName;
    final email = (profile?.email.trim().isNotEmpty ?? false)
        ? profile!.email.trim()
        : fallbackEmail;

    final resolvedStepsGoal = stepsGoal ?? 0;
    final dailyStats = _buildDailyStats(
      stepsToday: stepsToday,
      stepsGoal: resolvedStepsGoal,
      waterLiters: waterLiters,
      waterGoal: waterGoal,
    );
    final weeklyGoal = _buildWeeklyGoal(
      stepsGoal: resolvedStepsGoal,
      currentWeekSteps: currentWeekSteps,
      previousWeekSteps: previousWeekSteps,
    );

    return DashboardSnapshot(
      name: name,
      email: email,
      goalLabel: goalLabel,
      goalSummary: _goalSummary(goalLabel),
      currentWeightKg: currentWeightKg,
      currentWeightLabel: _formatWeight(currentWeightKg),
      overviewTiles: _buildOverviewTiles(
        dailyStats,
        weeklyGoal,
        stepsGoal: resolvedStepsGoal,
      ),
      dailyStats: dailyStats,
      weeklyGoal: weeklyGoal,
      recentActivities: _buildRecentActivities(),
      workout: _buildWorkout(),
      progress: _buildProgress(),
    );
  }

  static List<ActivitySnapshot> _buildRecentActivities() {
    return const [
      ActivitySnapshot(
        category: 'Activity',
        title: 'No activity yet',
        detail: '0 recorded sessions',
        metricLabel: '0',
      ),
      ActivitySnapshot(
        category: 'Workout',
        title: 'No workout yet',
        detail: '0 recorded sessions',
        metricLabel: '0',
      ),
      ActivitySnapshot(
        category: 'Recovery',
        title: 'No recovery data',
        detail: '0 recorded sessions',
        metricLabel: '0',
      ),
    ];
  }

  static WorkoutSnapshot _buildWorkout() {
    return const WorkoutSnapshot(
      title: 'Workout',
      duration: '0 min',
      intensity: '0%',
      completedWorkouts: 0,
      exercises: ['0 exercises logged'],
      recentWorkouts: [],
    );
  }

  static ProgressSnapshot _buildProgress() {
    return const ProgressSnapshot(
      headline: 'Weight progress',
      summary: '0 kg change',
      weightPoints: [
        WeightPoint(label: 'W1', value: 0),
        WeightPoint(label: 'W2', value: 0),
        WeightPoint(label: 'W3', value: 0),
        WeightPoint(label: 'W4', value: 0),
        WeightPoint(label: 'W5', value: 0),
        WeightPoint(label: 'Now', value: 0),
      ],
      weeklyStats: [
        WeeklyStatSnapshot(
          label: 'Workouts',
          value: '0',
          detail: 'Sessions completed',
        ),
        WeeklyStatSnapshot(
          label: 'Avg steps',
          value: '0',
          detail: 'Steps logged',
        ),
        WeeklyStatSnapshot(
          label: 'Water',
          value: '0 L',
          detail: 'Daily average',
        ),
      ],
    );
  }
}
