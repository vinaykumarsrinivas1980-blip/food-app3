part of 'food_service.dart';

FoodAnalysisResult _selectBestAnalysisResultImpl({
  required FoodAnalysisResult apiResult,
  required FoodAnalysisResult localResult,
}) {
  if (_shouldPreferLocalResult(
    apiResult: apiResult,
    localResult: localResult,
  )) {
    return localResult;
  }
  return apiResult;
}

bool _shouldPreferLocalResult({
  required FoodAnalysisResult apiResult,
  required FoodAnalysisResult localResult,
}) {
  final apiConfidence = apiResult.confidence ?? 0.0;
  final localConfidence = localResult.confidence ?? 0.0;

  if (apiResult.shouldReject && !localResult.shouldReject) {
    return true;
  }

  if (localResult.catalogMatched && !apiResult.catalogMatched) {
    if (localConfidence >= 0.45) {
      return true;
    }
    if (_isStrongBasicFoodResult(localResult) && localConfidence >= 0.35) {
      return true;
    }
  }

  if (localResult.catalogMatched &&
      !localResult.fallbackCatalogMatch &&
      apiResult.fallbackCatalogMatch &&
      !_sameResolvedFood(apiResult.foodName, localResult.foodName) &&
      localConfidence >= 0.35) {
    return true;
  }

  if (_isStrongBasicFoodResult(localResult) &&
      !_sameResolvedFood(apiResult.foodName, localResult.foodName) &&
      localConfidence >= apiConfidence + 0.08) {
    return true;
  }

  if (localResult.catalogMatched &&
      apiResult.catalogMatched &&
      !_sameResolvedFood(apiResult.foodName, localResult.foodName) &&
      localConfidence >= 0.75 &&
      apiConfidence < 0.7) {
    return true;
  }

  return false;
}

bool _isFallbackCatalogItem(FoodItem? item) {
  return item?.tags.contains('theseus_fallback') ?? false;
}

bool _sameResolvedFood(String left, String right) {
  return FoodItem.normalizeSearchText(left) ==
      FoodItem.normalizeSearchText(right);
}

bool _isStrongBasicFoodResult(FoodAnalysisResult result) {
  return result.primaryExpert == FoodExpertType.basicFood &&
      _highSignalBasicLabels.contains(
        FoodItem.normalizeSearchText(result.rawCategory),
      );
}

const Set<String> _highSignalBasicLabels = {'banana', 'apple', 'coffee'};
