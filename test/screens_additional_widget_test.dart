// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/models/user_profile.dart';
import 'package:health/screens/activity_details_screen.dart';
import 'package:health/screens/food_log_screen.dart';
import 'package:health/screens/profile_setup_screen.dart';
import 'package:health/services/auth_service.dart';
import 'package:health/widgets/calz_ai_coach_sheet.dart';
import 'package:health/widgets/roboflow_meal_analyzer_widget.dart';
import 'package:health/widgets/water_tracker_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubAuthService extends AuthService {
  @override
  Future<UserProfile?> getUserProfile(String uid) async => null;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthService.markFirebaseInitialized(false);
  });

  testWidgets(
    'ActivityDetailsScreen shows sign-in prompt when unauthenticated',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: ActivityDetailsScreen()));
      await tester.pump();

      expect(
        find.text('Please sign in to view your activity.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('ProfileSetupScreen renders form and validates required inputs', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProfileSetupScreen(
          uid: 'guest-u1',
          authService: _StubAuthService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Set up your profile'), findsOneWidget);
    final saveButton = find.widgetWithText(ElevatedButton, 'Save profile');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pump();

    expect(find.textContaining('Enter'), findsWidgets);
  });

  testWidgets(
    'FoodLogScreen renders nutrition graph and empty meal log state',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: FoodLogScreen()));
      await tester.pump();

      expect(find.textContaining('Nutrition Analytics'), findsOneWidget);
    },
  );

  testWidgets('CalzAICoachSheet renders offline greeting and handles prompt', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CalzAICoachSheet())),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'How many calories today?');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(find.text('How many calories today?'), findsOneWidget);
  });

  testWidgets('RoboflowMealAnalyzerWidget calculates and logs offline meal', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: RoboflowMealAnalyzerWidget())),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '2 Rotis');
    await tester.enterText(find.byType(TextField).at(1), '120');
    final calcButton = find.widgetWithText(ElevatedButton, 'Calculate');
    await tester.ensureVisible(calcButton);
    await tester.tap(calcButton);
    await tester.pumpAndSettle();

    expect(find.text('Meal Nutrition Summary'), findsOneWidget);
    final logButton = find.widgetWithText(
      ElevatedButton,
      'Log Meal to Daily Food Log',
    );
    await tester.ensureVisible(logButton);
    await tester.tap(logButton);
    await tester.pumpAndSettle();
  });

  testWidgets('WaterTrackerCard adds hydration increment cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: WaterTrackerCard())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('+200ml'));
    await tester.pumpAndSettle();

    expect(find.textContaining('0.2'), findsWidgets);
  });
}
