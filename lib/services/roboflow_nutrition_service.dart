import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/indian_meal_result.dart';
import '../utils/app_logger.dart';
import '../utils/security_utils.dart';

part 'roboflow_nutrition_helpers.dart';

class RoboflowNutritionService {
  RoboflowNutritionService._();

  static final RoboflowNutritionService instance = RoboflowNutritionService._();

  // Configurable backend URL. Defaults to local Express proxy backend or Cloud Run endpoint.
  static String backendUrl = 'http://127.0.0.1:3000/analyze-meal';

  @visibleForTesting
  static http.Client? httpClientForTesting;

  /// Analyzes image bytes (supports Web, Android, iOS, Windows).
  Future<IndianMealResult> analyzeMealBytes(
    Uint8List imageBytes, {
    String filename = 'meal.jpg',
    double confidenceThreshold = 0.5,
  }) async {
    final candidateUrls = <String>{
      backendUrl,
      if (backendUrl.contains('127.0.0.1'))
        backendUrl.replaceFirst('127.0.0.1', '10.0.2.2'),
      if (backendUrl.contains('localhost'))
        backendUrl.replaceFirst('localhost', '10.0.2.2'),
    }.toList();

    for (final targetUrl in candidateUrls) {
      try {
        final uri = Uri.parse(targetUrl);
        final request = http.MultipartRequest('POST', uri)
          ..files.add(
            http.MultipartFile.fromBytes(
              'image',
              imageBytes,
              filename: filename,
            ),
          );

        final streamedResponse =
            await (httpClientForTesting != null
                    ? httpClientForTesting!.send(request)
                    : request.send())
                .timeout(const Duration(seconds: 25));
        final response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final result = IndianMealResult.fromMap(data);

          if (result.items.isNotEmpty) {
            final filteredItems = result.items
                .where(
                  (item) => (item.confidence ?? 1.0) >= confidenceThreshold,
                )
                .toList();

            if (filteredItems.length != result.items.length) {
              return IndianMealResult(
                success: result.success,
                totals: result.totals,
                items: filteredItems,
                scaleReference: result.scaleReference,
                referenceObject: result.referenceObject,
                disclaimer: result.disclaimer,
                error: result.error,
              );
            }
          }

          return result;
        }

        AppLogger.warn(
          'RoboflowNutritionService',
          'Backend returned non-200 status; falling back',
          context: {'url': targetUrl, 'statusCode': response.statusCode},
        );
      } catch (error) {
        AppLogger.warn(
          'RoboflowNutritionService',
          'Backend request failed; trying next endpoint',
          context: {'url': targetUrl},
          error: error,
        );
      }
    }

    return _analyzeWithDirectAIVision(imageBytes);
  }

  /// Analyzes meal description in text format with optional portion in grams.
  Future<IndianMealResult> analyzeMealText(
    String foodText, {
    double? portionGrams,
  }) async {
    final sanitizedFood = SecurityUtils.sanitizeInput(foodText);
    final sanitizedGrams = portionGrams != null
        ? SecurityUtils.sanitizeNumeric(portionGrams)
        : null;
    final apiKey = SecurityUtils.geminiApiKey;

    if (apiKey.isEmpty) {
      AppLogger.info(
        'RoboflowNutritionService',
        'GEMINI_API_KEY not configured; using local portion estimate',
      );
      return buildOfflineMealTextEstimate(sanitizedFood, sanitizedGrams);
    }

    const candidateModels = [
      'gemini-2.5-flash',
      'gemini-1.5-flash',
      'gemini-2.0-flash',
    ];
    final promptText = buildMealTextPrompt(sanitizedFood, sanitizedGrams);

    for (final model in candidateModels) {
      final result = await _postGeminiMealPrompt(
        model: model,
        apiKey: apiKey,
        parts: [
          {'text': promptText},
        ],
      );
      if (result == null) {
        continue;
      }
      if (!result.isFood || !result.success) {
        return result;
      }
      if (result.items.isNotEmpty || result.totals.totalCaloriesKcal > 0) {
        return result;
      }
    }

    return buildOfflineMealTextEstimate(sanitizedFood, sanitizedGrams);
  }

  Future<IndianMealResult> _analyzeWithDirectAIVision(
    Uint8List imageBytes,
  ) async {
    final apiKey = SecurityUtils.geminiApiKey;
    if (apiKey.isEmpty) {
      AppLogger.warn(
        'RoboflowNutritionService',
        'Direct AI vision skipped because GEMINI_API_KEY is not configured',
      );
      return const IndianMealResult(
        success: false,
        isFood: false,
        totals: IndianMealTotals(
          totalCaloriesKcal: 0,
          totalProteinG: 0,
          totalCarbsG: 0,
          totalFatG: 0,
        ),
        items: [],
        error:
            'Meal image AI is not configured. Start the backend server or pass GEMINI_API_KEY, or use text entry below.',
      );
    }

    const candidateModels = [
      'gemini-2.5-flash',
      'gemini-1.5-flash',
      'gemini-2.0-flash',
    ];

    for (final model in candidateModels) {
      final result = await _postGeminiMealPrompt(
        model: model,
        apiKey: apiKey,
        parts: [
          {'text': mealImageVisionPrompt},
          {
            'inlineData': {
              'mimeType': 'image/jpeg',
              'data': base64Encode(imageBytes),
            },
          },
        ],
      );
      if (result != null &&
          (result.items.isNotEmpty || result.totals.totalCaloriesKcal > 0)) {
        return result;
      }
    }

    return const IndianMealResult(
      success: false,
      isFood: false,
      totals: IndianMealTotals(
        totalCaloriesKcal: 0,
        totalProteinG: 0,
        totalCarbsG: 0,
        totalFatG: 0,
      ),
      items: [],
      error:
          'Unable to detect food in this image. Please take a clear, well-lit photo of your meal or use the text entry option.',
    );
  }

  Future<IndianMealResult?> _postGeminiMealPrompt({
    required String model,
    required String apiKey,
    required List<Map<String, dynamic>> parts,
  }) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
    );
    try {
      final body = jsonEncode({
        'contents': [
          {'parts': parts},
        ],
        'generationConfig': {
          'temperature': 0.2,
          'responseMimeType': 'application/json',
        },
      });
      final headers = {
        'Content-Type': 'application/json',
        'x-goog-api-key': apiKey,
      };
      final response =
          await (httpClientForTesting != null
                  ? httpClientForTesting!.post(
                      uri,
                      headers: headers,
                      body: body,
                    )
                  : http.post(uri, headers: headers, body: body))
              .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return parseGeminiMealResponse(response.body);
      }
    } catch (error) {
      AppLogger.warn(
        'RoboflowNutritionService',
        'Gemini meal request failed; trying next model',
        context: {'model': model},
        error: error,
      );
    }
    return null;
  }
}
