import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app_routes.dart';
import '../models/dashboard_snapshot.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/food_log_service.dart';
import '../services/hydration_service.dart';
import '../services/steps_service.dart';
import '../services/weight_service.dart';
import '../services/workout_service.dart';
import '../utils/error_formatter.dart';
import '../widgets/calz_mascot_widget.dart';
import '../widgets/weekly_steps_graph_card.dart';
import '../widgets/health_band_card.dart';
import '../widgets/calz_ai_coach_sheet.dart';
import '../widgets/dashboard_settings_sheet.dart';
import '../widgets/gamified_badges_card.dart';
import 'food_scanner_screen.dart';

part 'home/calz_home_view.dart';
part 'home/calz_home_widgets.dart';
part 'home/calz_week_strip.dart';
part 'home/home_activity_cards.dart';
part 'home/home_hydration_sheet.dart';
part 'home/home_nav_bar.dart';
part 'home/home_profile_actions.dart';
part 'home/home_profile_dialogs.dart';
part 'home/home_profile_sheet.dart';
part 'home/home_profile_widgets.dart';
part 'home/home_progress_cards.dart';
part 'home/home_weight_chart.dart';
part 'home/home_workout_card.dart';

const List<BoxShadow> _softCardShadow = [
  BoxShadow(color: Color(0x12000000), blurRadius: 22, offset: Offset(0, 10)),
];

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.authService, this.showBottomNav = true});

  final AuthService? authService;
  final bool showBottomNav;

  AuthService get _authService => authService ?? AuthService();

  static Future<void> showHydrationSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => const _HydrationSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F8),
      body: CalzHomeScreenView(
        onSettingsTap: () =>
            showDashboardSettingsSheet(context, authService: _authService),
      ),
      floatingActionButton: showBottomNav
          ? Container(
              margin: const EdgeInsets.only(bottom: 12),
              child: FloatingActionButton.extended(
                heroTag: 'home_arti_ai_fab',
                onPressed: () => CalzAICoachSheet.show(context),
                backgroundColor: const Color(0xFFFF7A59),
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                icon: const SizedBox(
                  width: 28,
                  height: 28,
                  child: CalzMascotWidget(size: 28, showBadge: false),
                ),
                label: const Text(
                  'Ask ARTI AI',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: showBottomNav
          ? DashboardNavigationBar(
              currentIndex: 0,
              onHomeTap: () {},
              onSettingsTap: () => showDashboardSettingsSheet(
                context,
                authService: _authService,
              ),
              onFavoritesTap: () => Navigator.of(
                context,
              ).pushReplacementNamed(AppRoutes.activity),
              onScanTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const FoodScannerScreen()),
              ),
              onStatsTap: () =>
                  Navigator.of(context).pushReplacementNamed(AppRoutes.stats),
            )
          : null,
    );
  }
}

Future<void> showUserProfileSheet(
  BuildContext context, {
  UserProfile? profile,
}) async {
  final user = AuthService.currentUserOrNull;
  final effectiveProfile =
      profile ??
      (user != null ? await AuthService().getUserProfile(user.uid) : null);

  final name = (effectiveProfile?.name?.trim().isNotEmpty ?? false)
      ? effectiveProfile!.name!
      : (user?.displayName?.trim().isNotEmpty ?? false)
      ? user!.displayName!
      : (user?.email != null && user!.email!.contains('@'))
      ? user.email!.split('@').first
      : 'User';

  final email = (effectiveProfile?.email.trim().isNotEmpty ?? false)
      ? effectiveProfile!.email.trim()
      : (user?.email ?? 'No email saved.');

  final dashboard = DashboardSnapshot.fromProfile(
    fallbackName: name,
    fallbackEmail: email,
    profile: effectiveProfile,
  );

  if (!context.mounted) return;

  _DashboardHeader(
    dashboard: dashboard,
    profile: effectiveProfile,
  )._showProfileSheet(context);
}

class _HomeProfileAvatar extends StatelessWidget {
  const _HomeProfileAvatar();

  String _getInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty);
    final initials = parts.take(2).map((part) => part[0]).join();
    return initials.isEmpty ? 'U' : initials.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.currentUserOrNull;
    if (user == null) {
      return GestureDetector(
        onTap: () => showUserProfileSheet(context),
        child: Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            color: Color(0xFFF0EFEA),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.person_outline_rounded,
            color: Color(0xFFFF6A1B),
            size: 26,
          ),
        ),
      );
    }

    return StreamBuilder<UserProfile?>(
      stream: AuthService().watchUserProfile(user.uid),
      builder: (context, snapshot) {
        final profile = snapshot.data;
        final name = (profile?.name?.trim().isNotEmpty ?? false)
            ? profile!.name!
            : (user.displayName?.trim().isNotEmpty ?? false)
            ? user.displayName!
            : (user.email != null && user.email!.contains('@'))
            ? user.email!.split('@').first
            : 'User';
        final initials = _getInitials(name);

        return InkWell(
          onTap: () => showUserProfileSheet(context, profile: profile),
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              _ProfileAvatar(
                initials: initials,
                photoUrl: profile?.photoUrl,
                size: 48,
                radius: 24,
              ),
              Positioned(
                top: 2,
                right: 2,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4CAF50),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFF9F9F8),
                      width: 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
