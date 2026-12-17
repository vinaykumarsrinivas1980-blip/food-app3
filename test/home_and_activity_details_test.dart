import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/app_routes.dart';
import 'package:health/models/dashboard_snapshot.dart';
import 'package:health/models/user_profile.dart';
import 'package:health/screens/activity_details_screen.dart';
import 'package:health/screens/activity_screen.dart';
import 'package:health/screens/food_log_card.dart';
import 'package:health/screens/food_scanner_screen.dart';
import 'package:health/screens/home_screen.dart';
import 'package:health/screens/stats_screen.dart';
import 'package:health/services/auth_service.dart';
import 'package:health/services/food_log_service.dart';
import 'package:health/services/hydration_service.dart';
import 'package:health/services/steps_service.dart';
import 'package:health/widgets/calz_ai_coach_sheet.dart';
import 'package:health/widgets/dashboard_settings_sheet.dart';
import 'package:health/widgets/gamified_badges_card.dart';
import 'package:health/widgets/nutrition_graph_card.dart';
import 'package:health/widgets/water_tracker_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AuthService.setLocalDemoEnabledForTesting(true);
    AuthService.resetLocalDemoState();
    final auth = AuthService();
    final session = await auth.signUpSession(
      'athlete@example.test',
      'Secret123!',
      displayName: 'Arti Runner',
    );
    await auth.updateUserProfile(
      uid: session!.uid,
      name: 'Arti Runner',
      age: 26,
      weight: 68.0,
      height: 174.0,
      goal: 'Stay Active',
    );
    await auth.updateStepsGoal(uid: session.uid, stepsGoal: 9000);
    await auth.updateBio(uid: session.uid, bio: 'Daily walker');
  });

  tearDown(() {
    AuthService.setLocalDemoEnabledForTesting(false);
  });

  group('ActivityDetailsScreen authenticated flows', () {
    testWidgets(
      'renders step goal, calibration sheet, settings about & logout',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            initialRoute: '/test-details',
            routes: {
              '/test-details': (_) => const ActivityDetailsScreen(),
              AppRoutes.splash: (_) =>
                  const Scaffold(body: Text('SplashTarget')),
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Activity details'), findsOneWidget);
        expect(find.text('9000 steps'), findsOneWidget);
        expect(find.text('24-hour activity'), findsOneWidget);

        await tester.tap(find.text('Edit'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(find.byType(TextField).last, '10500');
        await tester.tap(find.text('Save'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('10500 steps'), findsOneWidget);

        await tester.tap(find.text('Calibrate'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Step calibration'), findsWidgets);
        StepsService.instance.updateBandSteps(500);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        if (find.text('Start walk').evaluate().isNotEmpty) {
          await tester.tap(find.text('Start walk'));
          await tester.pump();
          StepsService.instance.updateBandSteps(600);
          await tester.pump();
          await tester.tap(find.text('Stop walk'));
          await tester.pump();
          await tester.enterText(find.byType(TextField).last, '110');
          await tester.tap(find.text('Save calibration'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        } else {
          await tester.tapAt(const Offset(10, 10));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        }

        await tester.tap(find.text('Wellness'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('About'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('About Health Tracker'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.text('Wellness'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Logout'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('SplashTarget'), findsOneWidget);
      },
    );
  });

  group('HomeScreen profile & hydration sheets', () {
    testWidgets('opens hydration sheet and updates water intake & goal', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await HydrationService.instance.setGoal(2.5);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => HomeScreen.showHydrationSheet(context),
                  child: const Text('Open Hydration'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Hydration'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Water intake'), findsOneWidget);
      await tester.tap(find.text('+0.2 L'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('+0.5 L'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('Add'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Enter a valid water amount.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '0.3');
      await tester.tap(find.text('Add'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Enter a valid water amount.'), findsNothing);

      await tester.tap(find.text('Set goal'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets(
      'opens profile sheet and updates bio, profile details, and photo options',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(home: HomeScreen(showBottomNav: false)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('AR'), findsOneWidget);
        await tester.tap(find.text('AR').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Edit profile'), findsOneWidget);
        expect(find.text('Daily walker'), findsOneWidget);

        await tester.tap(find.text('Edit bio'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(find.byType(TextField).last, 'Trail runner');
        await tester.tap(find.text('Save'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Bio updated.'), findsOneWidget);

        await tester.tap(find.text('AR').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Add profile photo'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Paste image URL'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(find.byType(TextField).last, '');
        await tester.tap(find.text('Save'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.text('AR').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Edit profile'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(
          find.byType(TextField).at(0),
          'Software Engineer',
        );
        await tester.tap(find.text('Save'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Profile updated.'), findsOneWidget);

        await tester.tap(find.text('AR').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Add profile photo'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Remove photo'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Profile photo removed.'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            routes: {
              AppRoutes.healthBand: (_) =>
                  const Scaffold(body: Text('BandControlTarget')),
            },
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => showUserProfileSheet(
                    context,
                    profile: const UserProfile(
                      uid: 'u1',
                      email: 'u1@example.test',
                      name: 'Demo User',
                      age: 30,
                      height: 175,
                      weight: 70,
                      goal: 'Stay Active',
                      profileCompleted: true,
                    ),
                  ),
                  child: const Text('Show Profile'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Show Profile'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Demo User'), findsOneWidget);
        await tester.tap(find.text('Add device / Band Control'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('BandControlTarget'), findsOneWidget);
      },
    );
  });

  group('Authenticated ActivityScreen, StatsScreen & FoodLogCard', () {
    testWidgets(
      'renders ActivityScreen and StatsScreen with active session and FoodLogCard variants',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(home: ActivityScreen(showBottomNav: false)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Activity & Workout'), findsOneWidget);

        await tester.pumpWidget(
          const MaterialApp(home: StatsScreen(showBottomNav: false)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Stats & Progress'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.add_circle_outline));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.enterText(find.byType(TextField).last, '69.4');
        await tester.tap(find.text('Save'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Weight updated.'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: RecentActivitiesCard(
                activities: const [
                  ActivitySnapshot(
                    category: 'Cardio',
                    title: 'Morning Walk',
                    metricLabel: '4,200 steps',
                    detail: '35 min brisk walk',
                  ),
                  ActivitySnapshot(
                    category: 'Recovery',
                    title: 'Evening Stretch',
                    metricLabel: '15 min',
                    detail: 'Mobility flow',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Recent activities'), findsOneWidget);
        expect(find.text('Morning Walk'), findsOneWidget);

        final validMemoryBytes = base64Encode(const <int>[
          0x89,
          0x50,
          0x4E,
          0x47,
          0x0D,
          0x0A,
          0x1A,
          0x0A,
          0x00,
          0x00,
          0x00,
          0x0D,
          0x49,
          0x48,
          0x44,
          0x52,
          0x00,
          0x00,
          0x00,
          0x01,
          0x00,
          0x00,
          0x00,
          0x01,
          0x08,
          0x06,
          0x00,
          0x00,
          0x00,
          0x1F,
          0x15,
          0xC4,
          0x89,
          0x00,
          0x00,
          0x00,
          0x0A,
          0x49,
          0x44,
          0x41,
          0x54,
          0x78,
          0x9C,
          0x63,
          0x00,
          0x01,
          0x00,
          0x00,
          0x05,
          0x00,
          0x01,
          0x0D,
          0x0A,
          0x2D,
          0xB4,
          0x00,
          0x00,
          0x00,
          0x00,
          0x49,
          0x45,
          0x4E,
          0x44,
          0xAE,
          0x42,
          0x60,
          0x82,
        ]);

        final entry = FoodLogEntry(
          id: 'card_1',
          timestamp: DateTime(2026, 12, 17, 13, 5),
          name: 'Masala Dosa with Chutney',
          calories: 340,
          proteinG: 8.5,
          carbsG: 48.0,
          fatG: 11.2,
          portionGrams: 220,
          itemsSummary: '1 crispy dosa + coconut chutney',
          photoBase64: validMemoryBytes,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListView(
                children: [
                  FoodLogCard(entry: entry),
                  FoodLogCard(
                    entry: FoodLogEntry(
                      id: 'card_2',
                      timestamp: DateTime(2026, 12, 17, 0, 15),
                      name: 'Midnight Snack',
                      photoBase64: 'invalid-base64!!!',
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Masala Dosa with Chutney'), findsOneWidget);
        expect(find.text('1:05 PM • 340 kcal'), findsOneWidget);
        expect(find.text('8.5g P'), findsOneWidget);
        expect(find.text('12:15 AM • 0 kcal'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
        await tester.pump();

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      ElevatedButton(
                        onPressed: () => showDashboardSettingsSheet(
                          context,
                          authService: AuthService(),
                        ),
                        child: const Text('OpenSettings'),
                      ),
                      const NutritionGraphCard(),
                      const WaterTrackerCard(),
                      const GamifiedBadgesCard(),
                    ],
                  ),
                ),
              ),
            ),
            onGenerateRoute: (settings) {
              if (settings.name == AppRoutes.splash) {
                return MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('LoggedOut')),
                );
              }
              return null;
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(NutritionGraphCard), findsOneWidget);
        expect(find.byType(WaterTrackerCard), findsOneWidget);
        expect(find.byType(GamifiedBadgesCard), findsOneWidget);

        await tester.ensureVisible(find.text('+200ml'));
        await tester.tap(find.text('+200ml'));
        await tester.pump();
        await tester.ensureVisible(find.text('+500ml'));
        await tester.tap(find.text('+500ml'));
        await tester.pump();

        await tester.ensureVisible(find.text('OpenSettings'));
        await tester.tap(find.text('OpenSettings'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.text('About'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('About Health Tracker'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        await tester.ensureVisible(find.text('OpenSettings'));
        await tester.tap(find.text('OpenSettings'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.text('Logout'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(AuthService.currentSessionOrNull, isNull);
      },
    );

    testWidgets(
      'exercises FoodScannerScreen text nutrition calculation and CalzAICoachSheet',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(const MaterialApp(home: FoodScannerScreen()));
        await tester.pump();
        expect(find.text('AI Meal Nutrition Scanner'), findsOneWidget);
        await tester.ensureVisible(find.text('Calculate'));
        await tester.tap(find.text('Calculate'));
        await tester.pump();
        expect(
          find.text('Please enter what food items you ate!'),
          findsOneWidget,
        );
        ScaffoldMessenger.of(
          tester.element(find.byType(FoodScannerScreen)),
        ).hideCurrentSnackBar();
        await tester.pump();
        await tester.enterText(find.byType(TextField).at(0), 'masala dosa');
        await tester.enterText(find.byType(TextField).at(1), '200');
        await tester.tap(find.text('Calculate'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Meal Nutrition Summary'), findsOneWidget);
        await tester.ensureVisible(find.text('Log Meal to Daily Food Log'));
        await tester.tap(find.text('Log Meal to Daily Food Log'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          FoodLogService.instance.currentEntries.any(
            (entry) => entry.name == 'masala dosa',
          ),
          isTrue,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => CalzAICoachSheet.show(context),
                    child: const Text('OpenCoach'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('OpenCoach'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(CalzAICoachSheet), findsOneWidget);

        await tester.enterText(
          find.byType(TextField).last,
          'How much protein today?',
        );
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      },
    );
  });
}
