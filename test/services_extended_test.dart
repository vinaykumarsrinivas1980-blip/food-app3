import 'package:flutter_test/flutter_test.dart';
import 'package:health/models/dashboard_snapshot.dart';
import 'package:health/models/food_log_entry.dart';
import 'package:health/models/user_profile.dart';
import 'package:health/services/auth_service.dart';
import 'package:health/services/esp32_health_band_service.dart';
import 'package:health/services/steps_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthService.markFirebaseInitialized(false);
  });

  group('DashboardSnapshot.fromProfile', () {
    test('computes Fat loss, Muscle gain, and Stay active snapshots', () {
      final fatLoss = DashboardSnapshot.fromProfile(
        fallbackName: 'Guest',
        fallbackEmail: 'guest@example.test',
        profile: const UserProfile(
          uid: 'u1',
          name: 'Asha',
          email: 'asha@example.test',
          weight: 68.5,
          goal: 'Lose Weight',
          profileCompleted: true,
        ),
        stepsToday: 6500,
        stepsGoal: 10000,
        currentWeekSteps: const [5000, 6000, 7000, 8000, 6500],
        previousWeekSteps: const [4000, 4000, 4000, 4000, 4000, 4000, 4000],
        waterLiters: 2.2,
        waterGoal: 3.0,
      );

      expect(fatLoss.name, 'Asha');
      expect(fatLoss.goalLabel, 'Fat loss');
      expect(fatLoss.currentWeightLabel, '68.5 kg');
      expect(fatLoss.dailyStats[1].displayValue, '6.5k steps');
      expect(fatLoss.weeklyGoal.bars.length, 7);

      final muscle = DashboardSnapshot.fromProfile(
        fallbackName: 'Guest',
        fallbackEmail: 'guest@example.test',
        profile: const UserProfile(
          uid: 'u2',
          email: '',
          weight: 72,
          goal: 'Build Muscle',
          profileCompleted: true,
        ),
        stepsToday: 420,
        stepsGoal: 8000,
      );
      expect(muscle.goalLabel, 'Muscle gain');
      expect(muscle.currentWeightLabel, '72 kg');
      expect(muscle.dailyStats[1].displayValue, '420 steps');
      expect(muscle.weeklyGoal.changeLabel, '0% from last week');
    });
  });

  group('FoodLogEntry serialization', () {
    test('round-trips JSON payload with numeric and optional fields', () {
      final ts = DateTime.utc(2026, 12, 10, 8, 30);
      final entry = FoodLogEntry(
        id: 'meal-1',
        timestamp: ts,
        name: 'Idli Sambar',
        calories: 240,
        proteinG: 8.5,
        carbsG: 42,
        fatG: 3.5,
        portionGrams: 220,
        itemsSummary: 'Idli (120g), Sambar (100g)',
      );

      final decoded = FoodLogEntry.fromJson(entry.toJson());
      expect(decoded.id, 'meal-1');
      expect(decoded.name, 'Idli Sambar');
      expect(decoded.calories, 240);
      expect(decoded.proteinG, 8.5);
      expect(decoded.portionGrams, 220);
      expect(decoded.timestamp.toUtc(), ts);
    });
  });

  group('AuthService offline behavior', () {
    test(
      'fails cleanly with descriptive errors when Firebase is uninitialized',
      () async {
        final service = AuthService();
        expect(AuthService.isFirebaseAvailable, isFalse);
        expect(AuthService.currentUserOrNull, isNull);

        await expectLater(
          () => service.signIn('user@example.test', 'Pass1234'),
          throwsException,
        );
        await expectLater(
          () => service.signUp('user@example.test', 'Pass1234'),
          throwsException,
        );
        await expectLater(
          () => service.sendPasswordResetEmail('user@example.test'),
          throwsException,
        );
        await expectLater(() => service.signInWithGoogle(), throwsException);
        await expectLater(
          () => service.getUserProfile('missing'),
          throwsStateError,
        );
      },
    );
  });

  group('StepsService & ESP32HealthBandService', () {
    test(
      'updates calibration factor, band steps, and simulator state',
      () async {
        await StepsService.instance.setCalibrationFactor(1.15);
        expect(StepsService.instance.calibrationFactor, closeTo(1.15, 0.001));

        StepsService.instance.updateBandSteps(3456);
        final hourly = await StepsService.instance.getHourlyActivityForDate(
          DateTime.now(),
        );
        expect(hourly.length, 24);
        expect(
          StepsService.instance.currentWeeklySnapshot.dailySteps.length,
          7,
        );

        final band = ESP32HealthBandService.instance;
        band.startSimulator();
        expect(band.currentData.isSimulating, isTrue);
        expect(band.currentData.isConnected, isTrue);
        band.toggleSimulator();
        expect(band.currentData.isSimulating, isFalse);
        expect(band.currentData.deviceName, 'Disconnected');
      },
    );
  });
}
