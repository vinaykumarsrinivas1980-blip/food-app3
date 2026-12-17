import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../data/scan_food_focus_bank.dart';
import '../data/scan_food_item_seed.dart';
import '../models/food_detection_result.dart';
import '../models/food_item.dart';
import '../utils/app_logger.dart';
import '../utils/security_utils.dart';
import 'detection/food_detector.dart';
import 'detection/gemini_food_detector.dart';
import 'food_catalog_service.dart';
import '../models/food_analysis_models.dart';

export '../models/food_analysis_models.dart';

part 'food_service_helpers.dart';
part 'food_service_parsers.dart';
part 'food_service_ranking.dart';

class FoodService {
  FoodService({
    FoodCatalogService? dishCatalogService,
    FoodCatalogService? foodItemCatalogService,
    FoodCatalogService? broadCatalogService,
    http.Client? client,
    String? foodVisionApiBaseUrl,
    String? geminiApiKey,
    String? geminiModel,
    FoodDetector? cloudDetector,
  }) : _dishCatalogService = dishCatalogService ?? FoodCatalogService(),
       _foodItemCatalogService =
           foodItemCatalogService ??
           FoodCatalogService(catalog: scanFoodItemSeed),
       _broadCatalogService = broadCatalogService ?? FoodCatalogService.broad(),
       _client = client ?? http.Client(),
       _foodVisionApiBaseUrl =
           foodVisionApiBaseUrl ?? _defaultFoodVisionApiBaseUrl,
       _geminiApiKey = (geminiApiKey != null && geminiApiKey.trim().isNotEmpty)
           ? geminiApiKey.trim()
           : (_defaultGeminiApiKey.isNotEmpty
                 ? _defaultGeminiApiKey
                 : SecurityUtils.geminiApiKey),
       _geminiModel = geminiModel ?? _defaultGeminiModel,
       _cloudDetector =
           cloudDetector ??
           GeminiFoodDetector(
             apiKey: geminiApiKey,
             model: geminiModel,
             client: client,
           );

  static final FoodService instance = FoodService();
  static const String _defaultFoodVisionApiBaseUrl = String.fromEnvironment(
    'FOOD_VISION_API_BASE_URL',
    defaultValue: '',
  );
  static const bool _useLocalModelFallback = bool.fromEnvironment(
    'ENABLE_LOCAL_FOOD_MODELS',
    defaultValue: true,
  );
  static const String _defaultGeminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );
  static const String _defaultGeminiModel = 'gemini-2.5-flash';

  final FoodCatalogService _dishCatalogService;
  final FoodCatalogService _foodItemCatalogService;
  final FoodCatalogService _broadCatalogService;
  final http.Client _client;
  final String _foodVisionApiBaseUrl;
  final String _geminiApiKey;
  final String _geminiModel;
  final FoodDetector _cloudDetector;

  /// Ensures async JSON food catalogs are loaded into memory.
  Future<void> ensureCatalogsLoaded() async {
    await _broadCatalogService.loadBroadCatalog();
  }

  List<FoodItem> searchCatalog(String query) {
    final expandedQueries = expandScanFoodQueries(query);
    if (expandedQueries.isEmpty) {
      return const [];
    }

    final rankedById = <String, FoodItem>{};
    for (final searchQuery in expandedQueries.take(6)) {
      for (final item in <FoodItem>[
        ..._foodItemCatalogService.search(query: searchQuery, limit: 12),
        ..._dishCatalogService.search(query: searchQuery, limit: 20),
        ..._broadCatalogService.search(query: searchQuery, limit: 16),
      ]) {
        final current = rankedById[item.id];
        if (current == null ||
            _searchResultScore(item, expandedQueries) >
                _searchResultScore(current, expandedQueries)) {
          rankedById[item.id] = item;
        }
      }
    }

    final ranked = rankedById.values.toList(growable: false)
      ..sort(
        (left, right) => _searchResultScore(
          right,
          expandedQueries,
        ).compareTo(_searchResultScore(left, expandedQueries)),
      );
    return ranked.take(24).toList(growable: false);
  }

  static double _searchResultScore(
    FoodItem item,
    List<String> candidateQueries,
  ) {
    var maxScore = 0.0;
    for (final query in candidateQueries) {
      final normalizedQuery = FoodItem.normalizeSearchText(query);
      if (normalizedQuery.isEmpty) continue;
      final normalizedName = FoodItem.normalizeSearchText(item.name);
      if (normalizedName == normalizedQuery) {
        maxScore = math.max(maxScore, 1.0);
      } else if (normalizedName.startsWith(normalizedQuery)) {
        maxScore = math.max(maxScore, 0.85);
      } else if (normalizedName.contains(normalizedQuery)) {
        maxScore = math.max(maxScore, 0.70);
      } else {
        maxScore = math.max(maxScore, 0.50);
      }
    }
    return maxScore;
  }

  bool get _hasFoodVisionBackend => _foodVisionApiBaseUrl.trim().isNotEmpty;

  bool get _hasGeminiApi => _geminiApiKey.trim().isNotEmpty;

  /// High-level detection entrypoint returning modular [FoodDetectionResult].
  Future<FoodDetectionResult> detectFood(String imagePath) async {
    final imageFile = File(imagePath);
    if (!await imageFile.exists()) {
      throw const FoodServiceException(
        FoodServiceErrorType.invalidResponse,
        'Image file does not exist.',
      );
    }

    // Primary: Cloud AI (Gemini)
    if (_cloudDetector.isAvailable) {
      try {
        final cloudResult = await _cloudDetector.detectFood(imageFile);
        final catalogMatch = _resolveCatalogCandidate(cloudResult.foodName);
        return cloudResult.copyWith(
          catalogMatch: catalogMatch,
          foodName: catalogMatch?.name ?? cloudResult.foodName,
        );
      } catch (_) {}
    }

    throw const FoodServiceException(
      FoodServiceErrorType.remoteApiError,
      'Food recognition is unavailable.',
    );
  }

  FoodAnalysisResult buildFoodVisionResultFromPayload(
    Map<String, dynamic> payload,
  ) {
    final candidates = _buildFoodVisionPredictions(payload);
    if (candidates.isEmpty) {
      throw const FoodServiceException(
        FoodServiceErrorType.invalidResponse,
        'Could not detect food from the Food Vision AI response.',
      );
    }

    final primary = candidates.first;
    return FoodAnalysisResult(
      foodName: primary.displayName,
      calories: primary.displayCalories,
      rawCategory: primary.label,
      catalogMatched: primary.hasCatalogMatch,
      primaryExpert: FoodExpertType.hybrid,
      mergeReason: _buildFoodVisionReason(
        primary: primary,
        alternatives: candidates.skip(1),
      ),
      fallbackCatalogMatch: primary.fallbackCatalogMatch,
      confidence: primary.mergeScore ?? primary.confidence,
      alternatives: candidates.skip(1).take(4).toList(growable: false),
      basicExpertPredictions: const [],
      dishExpertPredictions: const [],
    );
  }

  FoodAnalysisResult buildGeminiResultFromPayload(
    Map<String, dynamic> payload,
  ) {
    final candidates = _buildGeminiPredictions(payload);
    if (candidates.isEmpty) {
      throw const FoodServiceException(
        FoodServiceErrorType.invalidResponse,
        'Could not detect food from the Gemini response.',
      );
    }

    final primary = candidates.first;
    final summary =
        (payload['summary'] as String?)?.trim() ??
        _buildGeminiReason(primary: primary, alternatives: candidates.skip(1));

    return FoodAnalysisResult(
      foodName: primary.displayName,
      calories: primary.displayCalories,
      rawCategory: primary.label,
      catalogMatched: primary.hasCatalogMatch,
      primaryExpert: FoodExpertType.hybrid,
      mergeReason: summary,
      fallbackCatalogMatch: primary.fallbackCatalogMatch,
      confidence: primary.mergeScore ?? primary.confidence,
      alternatives: candidates.skip(1).take(4).toList(growable: false),
      basicExpertPredictions: const [],
      dishExpertPredictions: const [],
    );
  }

  Future<FoodAnalysisResult> analyzeImage(String imagePath) async {
    FoodAnalysisResult? apiResult;
    if (_hasFoodVisionBackend) {
      try {
        apiResult = await _analyzeWithFoodVisionBackend(imagePath);
      } catch (error) {
        AppLogger.warn(
          'FoodService',
          'Food vision backend request failed',
          error: error,
        );
      }
    }

    if (apiResult == null && _hasGeminiApi) {
      try {
        apiResult = await _analyzeWithGemini(imagePath);
      } catch (error) {
        AppLogger.warn(
          'FoodService',
          'Direct Gemini image analysis failed',
          error: error,
        );
      }
    }

    FoodAnalysisResult? localResult;
    if (_useLocalModelFallback) {
      try {
        localResult = await _analyzeWithLocalModels(imagePath);
      } catch (error) {
        AppLogger.debug('FoodService', 'Local model fallback skipped: $error');
      }
    }

    if (apiResult != null && localResult != null) {
      return FoodService.selectBestAnalysisResult(
        apiResult: apiResult,
        localResult: localResult,
      );
    }

    if (localResult != null) {
      return localResult;
    }

    if (apiResult != null) {
      return apiResult;
    }

    throw const FoodServiceException(
      FoodServiceErrorType.invalidResponse,
      'Could not detect food. Please try again or search manually.',
    );
  }

  Future<FoodAnalysisResult> _analyzeWithLocalModels(String imagePath) async {
    throw const FoodServiceException(
      FoodServiceErrorType.localInferenceError,
      'Old local scanner has been removed.',
    );
  }

  static FoodAnalysisResult selectBestAnalysisResult({
    required FoodAnalysisResult apiResult,
    required FoodAnalysisResult localResult,
  }) => _selectBestAnalysisResultImpl(
    apiResult: apiResult,
    localResult: localResult,
  );
}
