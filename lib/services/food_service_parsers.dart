part of 'food_service.dart';

extension _FoodServiceParsers on FoodService {
  Future<FoodAnalysisResult> _analyzeWithFoodVisionBackend(
    String imagePath,
  ) async {
    if (!_hasFoodVisionBackend) {
      throw const FoodServiceException(
        FoodServiceErrorType.remoteApiError,
        'Food Vision AI backend URL is missing.',
      );
    }

    final imageFile = File(imagePath);
    if (!await imageFile.exists()) {
      throw const FoodServiceException(
        FoodServiceErrorType.invalidResponse,
        'Could not read the captured food image.',
      );
    }

    final uri = _buildFoodVisionPredictUri();
    final request = http.MultipartRequest('POST', uri)
      ..fields['top_k'] = '3'
      ..files.add(await http.MultipartFile.fromPath('file', imagePath));

    final streamed = await _client.send(request);
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FoodServiceException(
        FoodServiceErrorType.remoteApiError,
        'Food Vision AI backend failed (${response.statusCode}).',
      );
    }

    final payload = Map<String, dynamic>.from(
      jsonDecode(response.body) as Map<String, dynamic>? ?? const {},
    );
    return buildFoodVisionResultFromPayload(payload);
  }

  Future<FoodAnalysisResult> _analyzeWithGemini(String imagePath) async {
    if (_geminiApiKey.trim().isEmpty) {
      throw const FoodServiceException(
        FoodServiceErrorType.remoteApiError,
        'Gemini API key is missing.',
      );
    }

    final imageFile = File(imagePath);
    if (!await imageFile.exists()) {
      throw const FoodServiceException(
        FoodServiceErrorType.invalidResponse,
        'Could not read the captured food image.',
      );
    }

    final imageBytes = await imageFile.readAsBytes();
    final mimeType = _guessMimeType(imagePath);
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/'
      '$_geminiModel:generateContent',
    );

    final response = await _client.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': _geminiApiKey,
      },
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {
                'text': '''
Identify the food in this image for a health-tracking app.
Return strict JSON only with this shape:
{
  "foodName": "string",
  "confidence": 0.0,
  "estimatedCalories": 0,
  "summary": "short string",
  "candidates": [
    {"name": "string", "confidence": 0.0, "estimatedCalories": 0}
  ]
}

Rules:
- Prefer a specific visible food or dish name.
- If uncertain, still provide the best 3 candidates.
- Confidence must be between 0 and 1.
- Calories should be for the visible serving in the image.
- Do not include markdown or code fences.
''',
              },
              {
                'inlineData': {
                  'mimeType': mimeType,
                  'data': base64Encode(imageBytes),
                },
              },
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0.2,
          'responseMimeType': 'application/json',
        },
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FoodServiceException(
        FoodServiceErrorType.remoteApiError,
        'Gemini food recognition failed (${response.statusCode}).',
      );
    }

    final responseBody =
        jsonDecode(response.body) as Map<String, dynamic>? ?? const {};
    final generatedText = _extractGeminiText(responseBody);
    if (generatedText == null || generatedText.trim().isEmpty) {
      throw const FoodServiceException(
        FoodServiceErrorType.invalidResponse,
        'Gemini did not return a usable food result.',
      );
    }

    final payload = _decodeGeminiJson(generatedText);
    return buildGeminiResultFromPayload(payload);
  }

  List<FoodPrediction> _buildFoodVisionPredictions(
    Map<String, dynamic> payload,
  ) {
    final predictions = payload['predictions'];
    if (predictions is! List) {
      return const [];
    }

    final byKey = <String, FoodPrediction>{};
    for (final candidate in predictions.whereType<Map>()) {
      final rawName = (candidate['label'] as String?)?.trim();
      if (rawName == null || rawName.isEmpty) {
        continue;
      }

      final confidence = _parseGeminiConfidence(candidate['confidence']);
      final nutrition = candidate['nutrition'] is Map
          ? Map<String, dynamic>.from(candidate['nutrition'] as Map)
          : const <String, dynamic>{};
      final estimatedCalories = _parseBackendCalories(nutrition);
      final catalogMatch = _resolveCatalogCandidate(rawName);
      final fallbackCatalogMatch = _isFallbackCatalogItem(catalogMatch);

      final prediction = FoodPrediction(
        label: rawName,
        formattedName: catalogMatch?.name ?? rawName,
        confidence: confidence,
        expert: FoodExpertType.hybrid,
        catalogMatch: catalogMatch,
        fallbackCatalogMatch: fallbackCatalogMatch,
        fallbackCalories: estimatedCalories > 0 ? estimatedCalories : null,
        mergeScore: _geminiCandidateScore(
          confidence: confidence,
          hasCatalogMatch: catalogMatch != null,
          fallbackCatalogMatch: fallbackCatalogMatch,
          estimatedCalories: estimatedCalories,
        ),
        supportingExperts: const [FoodExpertType.hybrid],
      );

      final key = _predictionKey(prediction);
      final current = byKey[key];
      if (current == null ||
          (prediction.mergeScore ?? prediction.confidence) >
              (current.mergeScore ?? current.confidence)) {
        byKey[key] = prediction;
      }
    }

    final ranked = byKey.values.toList(growable: false)
      ..sort(
        (left, right) => (right.mergeScore ?? right.confidence).compareTo(
          left.mergeScore ?? left.confidence,
        ),
      );
    return ranked;
  }

  List<FoodPrediction> _buildGeminiPredictions(Map<String, dynamic> payload) {
    final primaryName = (payload['foodName'] as String?)?.trim();
    final primaryConfidence = _parseGeminiConfidence(payload['confidence']);
    final primaryCalories = _parseGeminiCalories(payload['estimatedCalories']);

    final rawCandidates = <Map<String, dynamic>>[];
    if (primaryName != null && primaryName.isNotEmpty) {
      rawCandidates.add({
        'name': primaryName,
        'confidence': primaryConfidence,
        'estimatedCalories': primaryCalories,
      });
    }

    final candidateList = payload['candidates'];
    if (candidateList is List) {
      for (final candidate in candidateList.whereType<Map>()) {
        rawCandidates.add(Map<String, dynamic>.from(candidate));
      }
    }

    final byKey = <String, FoodPrediction>{};
    for (final candidate in rawCandidates) {
      final rawName = (candidate['name'] as String?)?.trim();
      if (rawName == null || rawName.isEmpty) {
        continue;
      }

      final confidence = _parseGeminiConfidence(candidate['confidence']);
      final estimatedCalories = _parseGeminiCalories(
        candidate['estimatedCalories'],
      );
      final catalogMatch = _resolveCatalogCandidate(rawName);
      final fallbackCatalogMatch = _isFallbackCatalogItem(catalogMatch);
      final prediction = FoodPrediction(
        label: rawName,
        formattedName: catalogMatch?.name ?? rawName,
        confidence: confidence,
        expert: FoodExpertType.hybrid,
        catalogMatch: catalogMatch,
        fallbackCatalogMatch: fallbackCatalogMatch,
        fallbackCalories: estimatedCalories > 0 ? estimatedCalories : null,
        mergeScore: _geminiCandidateScore(
          confidence: confidence,
          hasCatalogMatch: catalogMatch != null,
          fallbackCatalogMatch: fallbackCatalogMatch,
          estimatedCalories: estimatedCalories,
        ),
        supportingExperts: const [FoodExpertType.hybrid],
      );

      final key = _predictionKey(prediction);
      final current = byKey[key];
      if (current == null ||
          (prediction.mergeScore ?? prediction.confidence) >
              (current.mergeScore ?? current.confidence)) {
        byKey[key] = prediction;
      }
    }

    final ranked = byKey.values.toList(growable: false)
      ..sort(
        (left, right) => (right.mergeScore ?? right.confidence).compareTo(
          left.mergeScore ?? left.confidence,
        ),
      );
    return ranked;
  }
}
