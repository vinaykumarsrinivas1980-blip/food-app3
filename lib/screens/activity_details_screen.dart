// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../app_routes.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/dashboard_tab_controller.dart';
import '../services/steps_service.dart';
import '../utils/error_formatter.dart';
import 'home_screen.dart';

part 'activity_details_cards.dart';
part 'activity_details_charts.dart';
part 'activity_details_hourly_chart.dart';

class ActivityDetailsScreen extends StatelessWidget {
  const ActivityDetailsScreen({super.key, this.authService});

  final AuthService? authService;

  AuthService get _authService => authService ?? AuthService();

  static const List<BoxShadow> _softCardShadow = [
    BoxShadow(color: Color(0x12000000), blurRadius: 22, offset: Offset(0, 10)),
  ];

  Future<void> _promptStepGoal(
    BuildContext context, {
    required int? currentGoal,
  }) async {
    final uid = AuthService.currentSessionOrNull?.uid;
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _StepGoalDialog(
        initialGoal: currentGoal,
        onInvalidInput: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Enter a valid step goal.')),
          );
        },
      ),
    );

    if (result == null || uid == null) {
      return;
    }

    try {
      await AuthService().updateStepsGoal(uid: uid, stepsGoal: result);
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Step goal updated to $result.')),
        );
    } catch (error, stackTrace) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              ErrorFormatter.toUserMessage(
                error,
                context: 'ActivityDetailsScreen._promptStepGoal',
                fallback: 'Unable to update step goal.',
                stackTrace: stackTrace,
              ),
            ),
          ),
        );
    }
  }

  Future<void> _signOut(BuildContext context) async {
    await _authService.signOut();
    if (!context.mounted) {
      return;
    }

    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.splash, (route) => false);
  }

  void _showSettingsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('About'),
                  subtitle: const Text('Health Tracker app information'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    showDialog<void>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('About Health Tracker'),
                        content: const Text(
                          'Health Tracker helps you stay on top of your goals, '
                          'daily activity, and progress.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            child: const Text('Close'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.logout_rounded),
                  title: const Text('Logout'),
                  subtitle: const Text('Sign out of this account'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _signOut(context);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showCalibrationSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => const _CalibrationSheet(),
    );
  }

  void _jumpToTab(BuildContext context, int index) {
    DashboardTabController.setIndex(index);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _openFoodLog(BuildContext context) {
    DashboardTabController.setIndex(2);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.currentSessionOrNull;
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Please sign in to view your activity.')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F1EC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF4F1EC),
        elevation: 0,
        title: const Text('Activity details'),
      ),
      body: StreamBuilder<UserProfile?>(
        stream: _authService.watchUserProfile(user.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final profile = snapshot.data;
          return StreamBuilder<StepsSnapshot>(
            stream: StepsService.instance.stepsStream,
            builder: (context, stepsSnapshot) {
              final stepsData = stepsSnapshot.data;
              final stepsToday = stepsData?.status == StepsStatus.live
                  ? (stepsData?.stepsToday ?? 0)
                  : 0;
              final status = stepsData?.status ?? StepsStatus.unavailable;
              final showStatus =
                  stepsSnapshot.hasData && status != StepsStatus.live;

              return StreamBuilder<HourlyActivitySnapshot>(
                stream: StepsService.instance.hourlyStream,
                builder: (context, hourlySnapshot) {
                  final values =
                      hourlySnapshot.data?.stepsPerHour ??
                      List<int>.filled(24, 0);
                  final hourlyTotal = values.fold<int>(
                    0,
                    (sum, value) => sum + value,
                  );
                  final totalSteps = stepsToday > 0 ? stepsToday : hourlyTotal;
                  final maxValue = values.fold<int>(
                    0,
                    (max, value) => value > max ? value : max,
                  );
                  final peakIndex = values.indexOf(maxValue);
                  final peakLabel = maxValue == 0
                      ? '0 steps'
                      : '${_hourLabel(peakIndex)} - $maxValue steps';

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                    children: [
                      if (showStatus) _StepsStatusBanner(status: status),
                      if (showStatus) const SizedBox(height: 14),
                      _GoalCard(
                        goal: profile?.stepsGoal,
                        onEdit: () => _promptStepGoal(
                          context,
                          currentGoal: profile?.stepsGoal,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _CalibrationCard(
                        factor: StepsService.instance.calibrationFactor,
                        onCalibrate: () => _showCalibrationSheet(context),
                        onReset: StepsService.instance.calibrationFactor == 1.0
                            ? null
                            : () => StepsService.instance.setCalibrationFactor(
                                1.0,
                              ),
                      ),
                      const SizedBox(height: 18),
                      _SummaryStrip(
                        totalSteps: totalSteps,
                        peakHourLabel: peakLabel,
                      ),
                      const SizedBox(height: 18),
                      _HourlyActivityCard(values: values),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
      bottomNavigationBar: DashboardNavigationBar(
        currentIndex: 1,
        onHomeTap: () => _jumpToTab(context, 0),
        onFavoritesTap: () => _jumpToTab(context, 1),
        onScanTap: () => _openFoodLog(context),
        onStatsTap: () => _jumpToTab(context, 3),
        onSettingsTap: () => _showSettingsSheet(context),
      ),
    );
  }

  String _hourLabel(int index) {
    if (index == 0) {
      return '12 AM';
    }
    if (index < 12) {
      return '$index AM';
    }
    if (index == 12) {
      return '12 PM';
    }
    return '${index - 12} PM';
  }
}

class _StepGoalDialog extends StatefulWidget {
  const _StepGoalDialog({
    required this.initialGoal,
    required this.onInvalidInput,
  });

  final int? initialGoal;
  final VoidCallback onInvalidInput;

  @override
  State<_StepGoalDialog> createState() => _StepGoalDialogState();
}

class _StepGoalDialogState extends State<_StepGoalDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialGoal == null ? '' : widget.initialGoal.toString(),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Step goal'),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Daily step goal',
          hintText: 'Enter step goal',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final parsed = int.tryParse(_controller.text.trim());
            if (parsed == null || parsed < 0) {
              Navigator.of(context).pop();
              widget.onInvalidInput();
              return;
            }
            Navigator.of(context).pop(parsed);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
