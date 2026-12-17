// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../app_routes.dart';
import '../models/dashboard_snapshot.dart';
import '../models/hourly_activity_view_model.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/steps_service.dart';
import '../widgets/dashboard_settings_sheet.dart';
import 'home_screen.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key, this.authService, this.showBottomNav = true});

  final AuthService? authService;
  final bool showBottomNav;

  AuthService get _authService => authService ?? AuthService();

  @override
  Widget build(BuildContext context) {
    final user = AuthService.currentSessionOrNull;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F1EC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF4F1EC),
        elevation: 0,
        title: const Text('Stats & Progress'),
      ),
      body: user == null
          ? _buildStatsBody(profile: null, user: null)
          : StreamBuilder<UserProfile?>(
              stream: _authService.watchUserProfile(user.uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return _buildStatsBody(profile: snapshot.data, user: user);
              },
            ),
      bottomNavigationBar: showBottomNav
          ? DashboardNavigationBar(
              currentIndex: 3,
              onHomeTap: () =>
                  Navigator.of(context).pushReplacementNamed(AppRoutes.home),
              onFavoritesTap: () => Navigator.of(
                context,
              ).pushReplacementNamed(AppRoutes.activity),
              onScanTap: () =>
                  Navigator.of(context).pushReplacementNamed(AppRoutes.foodLog),
              onStatsTap: () {},
              onSettingsTap: () => showDashboardSettingsSheet(
                context,
                authService: _authService,
              ),
            )
          : null,
    );
  }

  Widget _buildStatsBody({
    required UserProfile? profile,
    required AuthSession? user,
  }) {
    return StreamBuilder<StepsSnapshot>(
      stream: StepsService.instance.stepsStream,
      initialData: StepsService.instance.currentSnapshot,
      builder: (context, stepsSnapshot) {
        final stepsData = stepsSnapshot.data;
        final stepsToday = stepsData?.status == StepsStatus.live
            ? stepsData?.stepsToday
            : null;
        return StreamBuilder<WeeklyStepsSnapshot>(
          stream: StepsService.instance.weeklyStepsStream,
          initialData: StepsService.instance.currentWeeklySnapshot,
          builder: (context, weeklyStepsSnapshot) {
            final weeklySteps = weeklyStepsSnapshot.data;
            final dashboard = DashboardSnapshot.fromProfile(
              fallbackName: HourlyActivityViewModel.resolveDisplayName(
                profile,
                userEmail: user?.email,
                hasSignedInUser: user != null,
              ),
              fallbackEmail: HourlyActivityViewModel.resolveEmailAddress(
                profile,
                userEmail: user?.email,
                hasSignedInUser: user != null,
              ),
              profile: profile,
              stepsToday: stepsToday,
              stepsGoal: profile?.stepsGoal,
              currentWeekSteps: weeklySteps?.currentWeekSteps,
              previousWeekSteps: weeklySteps?.previousWeekSteps,
            );

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
              children: [
                WeeklyGoalCard(weeklyGoal: dashboard.weeklyGoal),
                const SizedBox(height: 18),
                ProgressTrackingCard(progress: dashboard.progress),
              ],
            );
          },
        );
      },
    );
  }
}
