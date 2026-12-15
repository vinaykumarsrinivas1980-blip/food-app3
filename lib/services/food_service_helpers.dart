part of 'food_service.dart';

extension _FoodServiceHelpers on FoodService {
  FoodItem? _findTrustedCatalogMatch({
    required FoodCatalogService service,
    required List<String> candidateQueries,
  }) {
    final normalizedCandidates = candidateQueries
        .map(FoodItem.normalizeSearchText)
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (normalizedCandidates.isEmpty) {
      return null;
    }

    final matchesById = <String, FoodItem>{};
    for (final query in normalizedCandidates.take(6)) {
      for (final food in service.search(query: query, limit: 12)) {
        matchesById.putIfAbsent(food.id, () => food);
      }
    }

    final trustedMatches =
        matchesById.values
            .where(
              (food) => normalizedCandidates.any(
                (candidate) => _matchesCatalogVariant(food, candidate),
              ),
            )
            .toList(growable: false)
          ..sort(_compareTrustedMatches);

    if (trustedMatches.isEmpty) {
      return null;
    }
    return trustedMatches.first;
  }

  FoodItem? _resolveCatalogCandidate(String candidateName) {
    final expandedQueries = expandScanFoodQueries(candidateName);
    if (expandedQueries.isEmpty) {
      return null;
    }

    final rankedMatches = searchCatalog(candidateName);
    final prefersFoodItems = expandedQueries
        .map(FoodItem.normalizeSearchText)
        .any(strongBasicFoodNames.contains);

    final foodItemMatch = _findTrustedCatalogMatch(
      service: _foodItemCatalogService,
      candidateQueries: expandedQueries,
    );
    final dishMatch = _findTrustedCatalogMatch(
      service: _dishCatalogService,
      candidateQueries: expandedQueries,
    );
    final broadMatch = _findTrustedCatalogMatch(
      service: _broadCatalogService,
      candidateQueries: expandedQueries,
    );

    if (prefersFoodItems) {
      return foodItemMatch ??
          dishMatch ??
          broadMatch ??
          (rankedMatches.isNotEmpty ? rankedMatches.first : null);
    }

    return dishMatch ??
        foodItemMatch ??
        broadMatch ??
        (rankedMatches.isNotEmpty ? rankedMatches.first : null);
  }

  Uri _buildFoodVisionPredictUri() {
    final base = Uri.parse(_foodVisionApiBaseUrl.trim());
    final normalizedPath = base.path.endsWith('/')
        ? '${base.path}predict'
        : '${base.path}/predict';
    return base.replace(
      path: normalizedPath,
      queryParameters: <String, String>{'top_k': '3'},
    );
  }
}

String _predictionKey(FoodPrediction prediction) {
  return FoodItem.normalizeSearchText(
    prediction.catalogMatch?.id ?? prediction.displayName,
  );
}

bool _matchesCatalogVariant(FoodItem food, String normalizedCandidate) {
  final variants = <String>{
    food.name,
    food.id.replaceAll('_', ' '),
    ...food.aliases,
  };
  return variants.any((variant) {
    final normalizedVariant = FoodItem.normalizeSearchText(variant);
    return normalizedVariant == normalizedCandidate ||
        normalizedVariant.contains(normalizedCandidate) ||
        normalizedCandidate.contains(normalizedVariant);
  });
}

int _compareTrustedMatches(FoodItem left, FoodItem right) {
  final calorieScore =
      (right.calories > 0 ? 1 : 0) - (left.calories > 0 ? 1 : 0);
  if (calorieScore != 0) {
    return calorieScore;
  }

  final nameLengthScore = left.name.length.compareTo(right.name.length);
  if (nameLengthScore != 0) {
    return nameLengthScore;
  }

  return left.name.compareTo(right.name);
}

String _guessMimeType(String imagePath) {
  final lower = imagePath.toLowerCase();
  if (lower.endsWith('.png')) {
    return 'image/png';
  }
  if (lower.endsWith('.webp')) {
    return 'image/webp';
  }
  if (lower.endsWith('.heic') || lower.endsWith('.heif')) {
    return 'image/heic';
  }
  return 'image/jpeg';
}

String? _extractGeminiText(Map<String, dynamic> responseBody) {
  final candidates = responseBody['candidates'];
  if (candidates is! List) {
    return null;
  }

  for (final candidate in candidates.whereType<Map>()) {
    final content = candidate['content'];
    if (content is! Map) {
      continue;
    }
    final parts = content['parts'];
    if (parts is! List) {
      continue;
    }
    for (final part in parts.whereType<Map>()) {
      final text = part['text'];
      if (text is String && text.trim().isNotEmpty) {
        return text;
      }
    }
  }
  return null;
}

Map<String, dynamic> _decodeGeminiJson(String text) {
  final trimmed = text.trim();
  try {
    return Map<String, dynamic>.from(
      jsonDecode(trimmed) as Map<String, dynamic>,
    );
  } catch (error) {
    AppLogger.debug(
      'FoodService',
      'Attempting bracketed JSON extraction: $error',
    );
    final start = trimmed.indexOf('{');
    final end = trimmed.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) {
      throw const FoodServiceException(
        FoodServiceErrorType.invalidResponse,
        'Gemini returned malformed food JSON.',
      );
    }
    final candidateJson = trimmed.substring(start, end + 1);
    return Map<String, dynamic>.from(
      jsonDecode(candidateJson) as Map<String, dynamic>,
    );
  }
}

double _parseGeminiConfidence(Object? value) {
  final raw = switch (value) {
    num() => value.toDouble(),
    String() => double.tryParse(value.trim()) ?? 0.0,
    _ => 0.0,
  };

  if (raw > 1.0) {
    return (raw / 100.0).clamp(0.0, 1.0);
  }
  return raw.clamp(0.0, 1.0);
}

double _parseGeminiCalories(Object? value) {
  final raw = switch (value) {
    num() => value.toDouble(),
    String() => double.tryParse(value.trim()) ?? 0.0,
    _ => 0.0,
  };
  return raw.clamp(0.0, 5000.0);
}

double _parseBackendCalories(Map<String, dynamic> nutrition) {
  return _parseGeminiCalories(
    nutrition['cal'] ?? nutrition['calories'] ?? nutrition['kcal'],
  );
}

double _geminiCandidateScore({
  required double confidence,
  required bool hasCatalogMatch,
  required bool fallbackCatalogMatch,
  required double estimatedCalories,
}) {
  var score = confidence;
  if (hasCatalogMatch && !fallbackCatalogMatch) {
    score += 0.18;
  } else if (hasCatalogMatch) {
    score += 0.08;
  }
  if (estimatedCalories > 0) {
    score += 0.04;
  }
  return score.clamp(0.0, 1.0);
}

String _buildGeminiReason({
  required FoodPrediction primary,
  required Iterable<FoodPrediction> alternatives,
}) {
  if (primary.isTrustedCatalogMatch) {
    return 'Gemini matched this photo to a trusted food in your app catalog.';
  }
  if (primary.fallbackCatalogMatch) {
    return 'Gemini matched this photo to the imported broad-food fallback catalog.';
  }
  final nextBest = alternatives.isEmpty ? null : alternatives.first.displayName;
  if (nextBest != null) {
    return 'Gemini thinks this is most likely ${primary.displayName}, with $nextBest as another possibility.';
  }
  return 'Gemini analyzed the photo and returned the strongest visible food match.';
}

String _buildFoodVisionReason({
  required FoodPrediction primary,
  required Iterable<FoodPrediction> alternatives,
}) {
  if (primary.isTrustedCatalogMatch) {
    return 'Food Vision AI matched this photo to a trusted food in your app catalog.';
  }
  if (primary.fallbackCatalogMatch) {
    return 'Food Vision AI matched this photo to the imported broad-food fallback catalog.';
  }
  final nextBest = alternatives.isEmpty ? null : alternatives.first.displayName;
  if (nextBest != null) {
    return 'Food Vision AI thinks this is most likely ${primary.displayName}, with $nextBest as another possibility.';
  }
  return 'Food Vision AI analyzed the photo and returned the strongest visible food match.';
}
