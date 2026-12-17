import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:health/services/calz_ai_coach_service.dart';
import 'package:health/services/esp32_health_band_service.dart';
import 'package:health/services/food_catalog_service.dart';
import 'package:health/services/food_log_service.dart';
import 'package:health/services/food_service.dart';
import 'package:health/services/roboflow_nutrition_service.dart';
import 'package:health/services/steps_service.dart';
import 'package:health/utils/security_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SecurityUtils.setRuntimeGeminiApiKey(null);
  });

  tearDown(() {
    ESP32HealthBandService.instance.stopSimulator();
    RoboflowNutritionService.httpClientForTesting = null;
    SecurityUtils.setRuntimeGeminiApiKey(null);
  });

  group('StepsService storage & telemetry coverage', () {
    test(
      'loads stored totals, calibrates, updates band steps, and computes hourly fallback',
      () async {
        final now = DateTime.now();
        final yesterday = now.subtract(const Duration(days: 1));
        String fmt(DateTime d) =>
            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

        final todayKey = fmt(now);
        final yesterdayKey = fmt(yesterday);

        SharedPreferences.setMockInitialValues({
          'steps_baseline': 1000,
          'steps_baseline_date': todayKey,
          'steps_last_value': 2500,
          'steps_hourly_date': todayKey,
          'steps_hourly': List<int>.filled(24, 50).join(','),
          'steps_hourly_$yesterdayKey': List<int>.filled(24, 40).join(','),
          'steps_calibration_factor': 1.1,
          'steps_daily_totals': jsonEncode({
            todayKey: 1650,
            yesterdayKey: 2600,
            'invalid-date': 999,
          }),
        });

        final steps = StepsService.instance;
        await steps.loadStoredStateForTesting();
        expect(steps.currentSnapshot.stepsToday, greaterThan(0));
        expect(steps.currentHourlyActivity.stepsPerHour, hasLength(24));

        await steps.processStepSampleForTesting(steps: 2900, timestamp: now);
        await steps.processStepSampleForTesting(steps: 500, timestamp: now);
        expect(steps.currentSnapshot.stepsToday, 0);

        await steps.setCalibrationFactor(1.2);
        expect(steps.calibrationFactor, closeTo(1.2, 0.001));

        final weekly = steps.currentWeeklySnapshot;
        expect(weekly.dailySteps, hasLength(7));
        expect(weekly.monthlyHistory, hasLength(30));

        final todayHourly = await steps.getHourlyActivityForDate(now);
        expect(todayHourly, hasLength(24));

        final yesterdayHourly = await steps.getHourlyActivityForDate(yesterday);
        expect(yesterdayHourly, hasLength(24));
        expect(yesterdayHourly.fold<int>(0, (a, b) => a + b), greaterThan(0));

        final emptyDay = await steps.getHourlyActivityForDate(
          now.subtract(const Duration(days: 10)),
        );
        expect(emptyDay.every((v) => v == 0), isTrue);

        final emitted = <int>[];
        final sub = steps.stepsStream.listen(
          (snap) => emitted.add(snap.stepsToday),
        );
        steps.updateBandSteps(4321);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(emitted, contains(4321));
        await sub.cancel();
      },
    );
  });

  group('ESP32HealthBandService simulator & disconnect', () {
    test(
      'toggles simulator, streams telemetry, and disconnects cleanly',
      () async {
        final band = ESP32HealthBandService.instance;
        final snapshots = <HealthBandData>[];
        final sub = band.dataStream.listen(snapshots.add);

        band.toggleSimulator();
        expect(band.currentData.isSimulating, isTrue);
        expect(band.currentData.isConnected, isTrue);

        await Future<void>.delayed(const Duration(milliseconds: 1150));
        expect(snapshots.length, greaterThanOrEqualTo(2));

        band.toggleSimulator();
        expect(band.currentData.isSimulating, isFalse);

        await band.disconnect();
        expect(band.currentData.isConnected, isFalse);
        expect(band.currentData.deviceName, 'Disconnected');
        await sub.cancel();
      },
    );
  });

  group('FoodLogService persistence & macro totals', () {
    test(
      'adds, summarizes, filters by date, and removes meal entries',
      () async {
        final service = FoodLogService.instance;
        await service.addEntry(
          name: '<b>Idli Sambar</b>',
          calories: 320,
          proteinG: 10,
          carbsG: 58,
          fatG: 5,
          portionGrams: 250,
          itemsSummary: '3 idlis + sambar',
          imageBytes: Uint8List.fromList([1, 2, 3, 4]),
        );

        expect(service.getTodayCalories(), greaterThanOrEqualTo(320));
        final macros = service.getTodayMacros();
        expect(macros['calories'], greaterThanOrEqualTo(320));
        expect(macros['protein'], greaterThanOrEqualTo(10));

        final added = service.currentEntries.firstWhere(
          (entry) => entry.name == 'bIdli Sambar/b',
        );
        expect(added.photoBase64, isNotNull);

        await service.addEntry(name: 'Simple Rice', calories: 200);
        final macrosWithDerived = service.getMacrosForDate(DateTime.now());
        expect(macrosWithDerived['protein'], greaterThan(0));
        expect(service.getEntriesForDate(DateTime(2020, 1, 1)), isEmpty);
        expect(service.getCaloriesForDate(DateTime(2020, 1, 1)), 0);

        await service.removeEntry(added.id);
        expect(
          service.currentEntries.any((entry) => entry.id == added.id),
          isFalse,
        );

        SharedPreferences.setMockInitialValues({
          'food_log_entries': jsonEncode([
            {
              'id': 'legacy-1',
              'timestamp': DateTime.now().toIso8601String(),
              'name': 'Legacy Dosa',
              'calories': 250,
              'photoBase64': List.filled(100500, 'A').join(),
            },
          ]),
        });
        await service.resetAndReloadForTesting();
        expect(service.currentEntries.first.photoBase64, isNull);

        await service.addEntry(
          name: 'Bad Path Meal',
          calories: 180,
          photoPath: 'nonexistent-meal-photo.jpg',
        );
        await service.addEntry(
          name: 'Oversized Binary',
          calories: 210,
          imageBytes: Uint8List(35000),
        );
      },
    );
  });

  group('RoboflowNutritionService offline fallbacks', () {
    test(
      'returns friendly error for analyzeMealBytes when backend and Gemini key are unavailable',
      () async {
        final previousUrl = RoboflowNutritionService.backendUrl;
        RoboflowNutritionService.backendUrl = 'http://127.0.0.1:1/analyze-meal';
        addTearDown(() => RoboflowNutritionService.backendUrl = previousUrl);

        final result = await RoboflowNutritionService.instance.analyzeMealBytes(
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
        );

        expect(result.success, isFalse);
        expect(result.error, contains('Meal image AI is not configured'));

        var callCount = 0;
        RoboflowNutritionService.httpClientForTesting = MockClient((
          request,
        ) async {
          callCount++;
          if (callCount == 1) {
            return http.Response('backend error', 500);
          }
          if (request.url.host.contains('googleapis.com')) {
            return http.Response(
              jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {
                          'text': jsonEncode({
                            'success': true,
                            'is_food': true,
                            'totals': {
                              'total_calories_kcal': 240,
                              'total_protein_g': 9,
                              'total_carbs_g': 38,
                              'total_fat_g': 4,
                            },
                            'items': [
                              {
                                'name': 'Idli Gemini',
                                'confidence': 0.9,
                                'estimated_weight_g': 140,
                                'calories_kcal': 240,
                                'protein_g': 9,
                                'carbs_g': 38,
                                'fat_g': 4,
                              },
                            ],
                          }),
                        },
                      ],
                    },
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'is_food': true,
              'totals': {
                'total_calories_kcal': 250,
                'total_protein_g': 8,
                'total_carbs_g': 42,
                'total_fat_g': 5,
              },
              'items': [
                {
                  'name': 'Idli',
                  'confidence': 0.92,
                  'estimated_weight_g': 120,
                  'calories_kcal': 180,
                  'protein_g': 6,
                  'carbs_g': 35,
                  'fat_g': 2,
                },
                {
                  'name': 'LowConfidence',
                  'confidence': 0.2,
                  'estimated_weight_g': 50,
                  'calories_kcal': 70,
                  'protein_g': 2,
                  'carbs_g': 7,
                  'fat_g': 3,
                },
              ],
            }),
            200,
          );
        });

        RoboflowNutritionService.backendUrl =
            'http://localhost:3000/analyze-meal';

        final okResult = await RoboflowNutritionService.instance
            .analyzeMealBytes(
              Uint8List.fromList([1, 2, 3]),
              confidenceThreshold: 0.5,
            );
        expect(okResult.success, isTrue);
        expect(okResult.items.map((e) => e.name), ['Idli']);

        SecurityUtils.setRuntimeGeminiApiKey('mock-gemini-key');
        final geminiTextResult = await RoboflowNutritionService.instance
            .analyzeMealText('idli', portionGrams: 140);
        expect(geminiTextResult.success, isTrue);
        expect(geminiTextResult.items.first.name, 'Idli Gemini');
      },
    );

    test(
      'estimates offline meal text with input sanitization and parses Gemini helper responses',
      () async {
        final result = await RoboflowNutritionService.instance.analyzeMealText(
          '<script>masala dosa</script>',
          portionGrams: 200,
        );

        expect(result.success, isTrue);
        expect(result.totals.totalCaloriesKcal, greaterThan(0));

        final prompt = buildMealTextPrompt('idli', 150);
        expect(prompt, contains('150 grams'));

        final parsed = parseGeminiMealResponse(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text':
                          '{"is_food":true,"success":true,"totals":{"total_calories_kcal":220,"total_protein_g":8,"total_carbs_g":40,"total_fat_g":3},"items":[{"name":"Idli","estimated_weight_g":150,"calories_kcal":220,"protein_g":8,"carbs_g":40,"fat_g":3}]}',
                    },
                  ],
                },
              },
            ],
          }),
        );
        expect(parsed?.success, isTrue);
        expect(parsed?.items.first.name, 'Idli');
        expect(parseGeminiMealResponse('{"candidates":[]}'), isNull);
      },
    );
  });

  group('FoodAnalysisModels & FoodCatalogService & CalzAICoachService', () {
    test(
      'covers FoodPrediction, FoodAnalysisResult, and FoodServiceException helpers',
      () {
        const ex = FoodServiceException(
          FoodServiceErrorType.remoteApiError,
          'Timeout',
        );
        expect(ex.toString(), contains('Timeout'));
        expect(FoodExpertType.basicFood.label, 'Basic Food AI');
        expect(FoodExpertType.dish.label, 'Dish AI');
        expect(FoodExpertType.hybrid.label, 'Vision AI');

        const pred = FoodPrediction(
          label: 'idli',
          formattedName: 'Idli',
          confidence: 0.9,
          expert: FoodExpertType.basicFood,
          supportingExperts: [FoodExpertType.basicFood, FoodExpertType.dish],
        );
        expect(pred.displayName, 'Idli');
        expect(pred.displayCalories, 250.0);
        expect(pred.hasCatalogMatch, isFalse);
        expect(pred.isTrustedCatalogMatch, isFalse);
        expect(pred.isHybridAgreement, isTrue);

        final copied = pred.copyWith(fallbackCalories: 140);
        expect(copied.displayCalories, 140.0);

        const rejected = FoodAnalysisResult(
          foodName: 'Blur',
          calories: 0,
          rawCategory: 'blur',
          catalogMatched: false,
          primaryExpert: FoodExpertType.hybrid,
          mergeReason: 'Low confidence',
          confidence: 0.1,
        );
        expect(rejected.shouldReject, isTrue);
        expect(rejected.isTrustedCatalogMatch, isFalse);
        expect(rejected.isLowConfidence, isTrue);
      },
    );

    test(
      'covers FoodCatalogService categoryCounts, region/vegan filters, and featuredIndianFoods',
      () {
        final catalog = FoodCatalogService();
        final counts = catalog.categoryCounts();
        expect(counts, isNotEmpty);
        expect(catalog.featuredIndianFoods(limit: 5), hasLength(5));
        final veganSouth = catalog.search(
          veganOnly: true,
          region: 'South',
          limit: 10,
        );
        expect(veganSouth.every((item) => item.isVegan), isTrue);
      },
    );

    test(
      'covers CalzAICoachService offline responses across query topics',
      () async {
        final coach = CalzAICoachService.instance;
        final summary = await coach.generateDailyHealthSummary();
        final proteinReply = await coach.answerUserQuestion(
          'Best protein breakfast?',
        );
        final weightReply = await coach.answerUserQuestion(
          'How to lose weight?',
        );
        final waterReply = await coach.answerUserQuestion(
          'Water hydration goal?',
        );
        final stepReply = await coach.answerUserQuestion(
          'How many steps today?',
        );
        expect(summary, isNotEmpty);
        expect(proteinReply, isNotEmpty);
        expect(weightReply, isNotEmpty);
        expect(waterReply, isNotEmpty);
        expect(stepReply, isNotEmpty);
      },
    );

    test('covers FoodService parser edge cases and alternative ranking', () {
      final foodService = FoodService();
      final multiGemini = foodService.buildGeminiResultFromPayload({
        'foodName': 'Masala Dosa',
        'confidence': 0.91,
        'estimatedCalories': 320,
        'summary': 'Crisp dosa with potato filling.',
        'candidates': [
          {'name': 'Masala Dosa', 'confidence': 0.91, 'estimatedCalories': 320},
          {'name': 'Idli', 'confidence': 0.45, 'estimatedCalories': 140},
        ],
      });
      expect(multiGemini.alternatives, isNotEmpty);

      final visionMulti = foodService.buildFoodVisionResultFromPayload({
        'predictions': [
          {
            'label': 'Samosa',
            'confidence': 0.85,
            'nutrition': {'cal': 250},
          },
          {
            'label': 'Pakora',
            'confidence': 0.41,
            'nutrition': {'cal': 180},
          },
        ],
      });
      expect(visionMulti.alternatives, isNotEmpty);
      expect(visionMulti.foodName, isNotEmpty);
    });
  });
}
