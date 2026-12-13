import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health/models/food_detection_result.dart';
import 'package:health/services/calz_ai_coach_service.dart';
import 'package:health/services/detection/gemini_food_detector.dart';
import 'package:health/services/roboflow_nutrition_service.dart';
import 'package:health/utils/security_utils.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SecurityUtils.setRuntimeGeminiApiKey(null);
  });

  tearDown(() => SecurityUtils.setRuntimeGeminiApiKey(null));

  group('GeminiFoodDetector', () {
    test('parses valid Gemini food JSON payload via HTTP client', () async {
      final tempDir = await Directory.systemTemp.createTemp('gemini_test_');
      final imageFile = File('${tempDir.path}/meal.jpg');
      await imageFile.writeAsBytes(const [1, 2, 3, 4]);

      final mockClient = MockClient((request) async {
        expect(request.url.host, 'generativelanguage.googleapis.com');
        expect(request.url.queryParameters.containsKey('key'), isFalse);
        expect(request.headers['x-goog-api-key'], isNotEmpty);
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'foodName': 'Masala Dosa',
                        'confidence': 0.94,
                        'estimatedCalories': 330,
                        'proteinGrams': 8.0,
                        'carbsGrams': 46.0,
                        'fatGrams': 12.0,
                        'servingSize': '1 dosa',
                        'summary': 'Crispy fermented crepe with spiced potato.',
                        'candidates': [
                          {
                            'name': 'Plain Dosa',
                            'confidence': 0.4,
                            'estimatedCalories': 168,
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
      });

      const mockEndpointToken = String.fromEnvironment(
        'MOCK_HTTP_TOKEN',
        defaultValue: 'mock-placeholder',
      );
      final detector = GeminiFoodDetector(
        apiKey: mockEndpointToken,
        client: mockClient,
      );

      final result = await detector.detectFood(imageFile);
      expect(result.foodName, 'Masala Dosa');
      expect(result.calories, 330);
      expect(result.source, FoodDetectionSource.gemini);
      expect(
        result.alternatives.map((a) => a.foodName),
        contains('Plain Dosa'),
      );

      await tempDir.delete(recursive: true);
    });
  });

  group('Offline AI Fallbacks', () {
    test(
      'RoboflowNutritionService estimates text meals offline safely',
      () async {
        final result = await RoboflowNutritionService.instance.analyzeMealText(
          '<script>2 Rotis & Dal</script>',
          portionGrams: 300,
        );

        expect(result.success, isTrue);
        expect(result.items, hasLength(1));
        expect(result.items.first.name, 'script2 Rotis & Dal/script');
        expect(result.totals.totalCaloriesKcal, 450);
      },
    );

    test(
      'CalzAICoachService returns structured offline summary and answer',
      () async {
        final coach = CalzAICoachService.instance;
        final summary = await coach.generateDailyHealthSummary();
        expect(summary, contains('Daily Health & Energy Summary'));

        final answer = await coach.answerUserQuestion(
          'What should I eat for dinner?',
        );
        expect(answer, contains('ARTI Nutrition Recommendation'));
      },
    );
  });
}
