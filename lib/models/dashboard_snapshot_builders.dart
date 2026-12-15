part of 'dashboard_snapshot.dart';

List<OverviewTileSnapshot> _buildOverviewTiles(
  List<DailyStatSnapshot> dailyStats,
  WeeklyGoalSnapshot weeklyGoal, {
  required int stepsGoal,
}) {
  return [
    OverviewTileSnapshot(
      kind: OverviewTileKind.activity,
      title: 'Activity',
      value: dailyStats[1].displayValue,
      detail: 'Goal ${_formatNumber(stepsGoal)}',
    ),
    OverviewTileSnapshot(
      kind: OverviewTileKind.hydration,
      title: 'Water',
      value: dailyStats[2].displayValue,
      detail: dailyStats[2].targetLabel,
    ),
    OverviewTileSnapshot(
      kind: OverviewTileKind.calories,
      title: 'Calories',
      value: dailyStats[0].displayValue,
      detail: dailyStats[0].targetLabel,
    ),
    OverviewTileSnapshot(
      kind: OverviewTileKind.weeklyGoal,
      title: 'Weekly goal',
      value: weeklyGoal.completionLabel,
      detail: weeklyGoal.changeLabel,
    ),
  ];
}

List<DailyStatSnapshot> _buildDailyStats({
  int? stepsToday,
  int stepsGoal = 0,
  double waterLiters = 0,
  double waterGoal = 0,
}) {
  final resolvedSteps = stepsToday ?? 0;
  final stepDisplay = _formatSteps(resolvedSteps);
  final stepProgress = (stepsToday == null || stepsGoal <= 0)
      ? 0.0
      : (resolvedSteps / stepsGoal).clamp(0.0, 1.0);
  return [
    const DailyStatSnapshot(
      label: 'Calories consumed',
      displayValue: '0 kcal',
      targetLabel: 'Goal 0 kcal',
      progress: 0.0,
    ),
    DailyStatSnapshot(
      label: 'Steps',
      displayValue: stepDisplay,
      targetLabel: 'Goal ${_formatNumber(stepsGoal)}',
      progress: stepProgress,
    ),
    DailyStatSnapshot(
      label: 'Water intake',
      displayValue: '${waterLiters.toStringAsFixed(1)} L',
      targetLabel: 'Goal ${waterGoal.toStringAsFixed(1)} L',
      progress: 0.0,
    ),
    const DailyStatSnapshot(
      label: 'Sleep',
      displayValue: '0 h',
      targetLabel: 'Goal 0 h',
      progress: 0.0,
    ),
  ];
}

WeeklyGoalSnapshot _buildWeeklyGoal({
  required int stepsGoal,
  List<int>? currentWeekSteps,
  List<int>? previousWeekSteps,
}) {
  final current = _normalizeWeekSteps(currentWeekSteps);
  final previous = _normalizeWeekSteps(previousWeekSteps);
  final currentTotal = current.fold<int>(0, (sum, value) => sum + value);
  final previousTotal = previous.fold<int>(0, (sum, value) => sum + value);
  final completion = stepsGoal <= 0
      ? 0
      : ((currentTotal / (stepsGoal * 7)) * 100).clamp(0, 999).round();

  return WeeklyGoalSnapshot(
    dateRangeLabel: _formatWeekRange(DateTime.now()),
    completionLabel: '$completion%',
    changeLabel: _formatWeeklyChange(currentTotal, previousTotal),
    bars: List<GoalBarSnapshot>.generate(
      7,
      (index) => GoalBarSnapshot(
        dayLabel: _weekdayLabel(index),
        displayValue: _formatBarSteps(current[index]),
        amount: current[index].toDouble(),
      ),
    ),
  );
}

String _formatSteps(int steps) {
  if (steps >= 1000) {
    return '${(steps / 1000).toStringAsFixed(1)}k steps';
  }
  return '$steps steps';
}

List<int> _normalizeWeekSteps(List<int>? values) {
  if (values == null || values.isEmpty) {
    return List<int>.filled(7, 0);
  }
  if (values.length == 7) {
    return List<int>.from(values, growable: false);
  }
  final normalized = List<int>.filled(7, 0);
  final start = values.length > 7 ? values.length - 7 : 0;
  final slice = values.sublist(start);
  final offset = 7 - slice.length;
  for (var i = 0; i < slice.length; i++) {
    normalized[offset + i] = slice[i];
  }
  return normalized;
}

String _formatBarSteps(int steps) {
  if (steps >= 1000) {
    return '${(steps / 1000).toStringAsFixed(1)}k';
  }
  return steps.toString();
}

String _formatWeeklyChange(int currentTotal, int previousTotal) {
  if (currentTotal == 0 && previousTotal == 0) {
    return '0% from last week';
  }
  if (previousTotal <= 0) {
    return '+100% from last week';
  }
  final delta = ((currentTotal - previousTotal) / previousTotal) * 100;
  final rounded = delta.round();
  final sign = rounded > 0 ? '+' : '';
  return '$sign$rounded% from last week';
}

String _weekdayLabel(int index) {
  const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return labels[index];
}

String _formatNumber(int value) {
  final text = value.toString();
  if (text.length <= 3) return text;
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final position = text.length - i;
    buffer.write(text[i]);
    if (position > 1 && position % 3 == 1) {
      buffer.write(',');
    }
  }
  return buffer.toString();
}

String _goalLabel(String? goal) {
  switch (goal) {
    case 'Lose Weight':
      return 'Fat loss';
    case 'Build Muscle':
      return 'Muscle gain';
    default:
      return 'Stay active';
  }
}

String _goalSummary(String goalLabel) {
  switch (goalLabel) {
    case 'Fat loss':
      return 'Tight calorie control with higher movement and smart recovery.';
    case 'Muscle gain':
      return 'Push strength, fuel recovery, and keep training volume high.';
    default:
      return 'Build a balanced routine with movement, hydration, and sleep.';
  }
}

String _formatWeight(double weight) {
  final wholeNumber = weight == weight.roundToDouble();
  return '${wholeNumber ? weight.toStringAsFixed(0) : weight.toStringAsFixed(1)} kg';
}

String _formatWeekRange(DateTime now) {
  final monday = now.subtract(Duration(days: now.weekday - 1));
  final sunday = monday.add(const Duration(days: 6));
  return '${_monthLabel(monday.month)} ${monday.day} - ${_monthLabel(sunday.month)} ${sunday.day}';
}

String _monthLabel(int month) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return months[month - 1];
}
