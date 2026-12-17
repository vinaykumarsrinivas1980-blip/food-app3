// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../app_routes.dart';
import '../models/dashboard_snapshot.dart';
import '../models/hourly_activity_view_model.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/steps_service.dart';
import '../widgets/dashboard_settings_sheet.dart';
import '../widgets/hourly_activity_card.dart';
import '../widgets/weekly_steps_graph_card.dart';
import 'home_screen.dart';

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({
    super.key,
    this.authService,
    this.showBottomNav = true,
  });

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
        title: const Text('Activity & Workout'),
      ),
      body: user == null
          ? _buildActivityBody(profile: null, user: null)
          : StreamBuilder<UserProfile?>(
              stream: _authService.watchUserProfile(user.uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return _buildActivityBody(profile: snapshot.data, user: user);
              },
            ),
      bottomNavigationBar: showBottomNav
          ? DashboardNavigationBar(
              currentIndex: 1,
              onHomeTap: () =>
                  Navigator.of(context).pushReplacementNamed(AppRoutes.home),
              onFavoritesTap: () {},
              onScanTap: () =>
                  Navigator.of(context).pushReplacementNamed(AppRoutes.foodLog),
              onStatsTap: () =>
                  Navigator.of(context).pushReplacementNamed(AppRoutes.stats),
              onSettingsTap: () => showDashboardSettingsSheet(
                context,
                authService: _authService,
              ),
            )
          : null,
    );
  }

  Widget _buildActivityBody({
    required UserProfile? profile,
    required AuthSession? user,
  }) {
    return StreamBuilder<StepsSnapshot>(
      stream: StepsService.instance.stepsStream,
      initialData: StepsService.instance.currentSnapshot,
      builder: (context, stepsSnapshot) {
        final stepsToday = HourlyActivityViewModel.resolveStepsToday(
          stepsSnapshot.data,
        );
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
        );

        return StreamBuilder<HourlyActivitySnapshot>(
          stream: StepsService.instance.hourlyStream,
          initialData: StepsService.instance.currentHourlyActivity,
          builder: (context, hourlySnapshot) {
            final hourlyActivity =
                hourlySnapshot.data?.stepsPerHour ?? List<int>.filled(24, 0);

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
              children: [
                const WeeklyStepsGraphCard(),
                const SizedBox(height: 18),
                HourlyActivityCard(values: hourlyActivity),
                const SizedBox(height: 18),
                WorkoutSectionCard(workout: dashboard.workout),
              ],
            );
          },
        );
      },
    );
  }
}
