import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health/models/food_detection_result.dart';
import 'package:health/services/food_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('FoodService HTTP integration', () {
    test(
      'analyzeImage resolves backend predictions into trusted catalog match',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'food_service_test_',
        );
        final imageFile = File('${tempDir.path}/dish.jpg');
        await imageFile.writeAsBytes(const [1, 2, 3, 4]);

        final mockClient = MockClient((request) async {
          expect(request.url.path, endsWith('/predict'));
          return http.Response(
            jsonEncode({
              'predictions': [
                {
                  'label': 'Butter Chicken',
                  'confidence': 95.0,
                  'nutrition': {'cal': 390},
                },
              ],
            }),
            200,
          );
        });

        final service = FoodService(
          client: mockClient,
          foodVisionApiBaseUrl: 'http://127.0.0.1:8000',
          geminiApiKey: '',
        );

        final analysis = await service.analyzeImage(imageFile.path);
        expect(analysis.foodName, 'Butter Chicken');
        expect(analysis.primaryExpert, FoodExpertType.hybrid);
        expect(analysis.catalogMatched, isTrue);

        await tempDir.delete(recursive: true);
      },
    );

    test(
      'detectFood maps Gemini detection into trusted catalog item',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'food_detect_test_',
        );
        final imageFile = File('${tempDir.path}/dosa.jpg');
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
                          'foodName': 'Idli',
                          'confidence': 0.94,
                          'estimatedCalories': 120,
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
        final service = FoodService(
          client: mockClient,
          geminiApiKey: mockEndpointToken,
        );

        final detected = await service.detectFood(imageFile.path);
        expect(detected.foodName, 'Idli');
        expect(detected.source, FoodDetectionSource.gemini);
        expect(detected.catalogMatch, isNotNull);

        await tempDir.delete(recursive: true);
      },
    );

    test(
      'analyzeImage throws FoodServiceException when all backends fail',
      () async {
        final mockClient = MockClient((_) async => http.Response('error', 503));
        final service = FoodService(
          client: mockClient,
          foodVisionApiBaseUrl: 'http://127.0.0.1:8000',
          geminiApiKey: '',
        );

        await expectLater(
          () => service.analyzeImage('nonexistent.jpg'),
          throwsA(isA<FoodServiceException>()),
        );
      },
    );
  });
}
