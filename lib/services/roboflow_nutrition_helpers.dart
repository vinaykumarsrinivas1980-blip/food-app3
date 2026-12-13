part of 'roboflow_nutrition_service.dart';

String buildMealTextPrompt(String sanitizedFood, double? sanitizedGrams) {
  final weightStr = sanitizedGrams != null && sanitizedGrams > 0
      ? 'The user specified a total portion weight of ${sanitizedGrams.toInt()} grams.'
      : 'The user did not specify exact weight, estimate a typical serving weight in grams.';

  return '''
The user ate the following meal: "$sanitizedFood".
$weightStr
Calculate accurate calories and macronutrients (protein, carbs, fat in grams) for this specified food and weight.
Respond STRICTLY with a valid JSON object adhering to this schema:
{
  "success": true,
  "totals": {
    "total_calories_kcal": 350.0,
    "total_protein_g": 15.0,
    "total_carbs_g": 45.0,
    "total_fat_g": 10.0
  },
  "items": [
    {
      "name": "Food item name",
      "estimated_weight_g": 250.0,
      "calories_kcal": 350.0,
      "protein_g": 15.0,
      "carbs_g": 45.0,
      "fat_g": 10.0,
      "category": "Custom Entry",
      "notes": "Text description entry"
    }
  ],
  "disclaimer": "AI text estimated portion & nutrition."
}
''';
}

const String mealImageVisionPrompt = '''
Carefully inspect this image as an AI nutritional assistant.
Step 1: Check if the image contains edible food, cooked dishes, fruits, vegetables, snacks, or drinks.
If the image DOES NOT contain food (for example, if it shows people, faces, crowds, selfies, clothing, buildings, animals, cars, paper/documents, electronic devices, furniture, or non-food objects):
You MUST respond STRICTLY in JSON:
{
  "is_food": false,
  "success": false,
  "error": "No food detected in this image. Please take or upload a clear photo of your meal or food dish."
}

Step 2: If the image DOES contain genuine edible food:
Identify all visible food items, estimate reasonable portion weights in grams, calories, and macronutrients (protein, carbs, fat in grams).
Respond STRICTLY with valid JSON:
{
  "is_food": true,
  "success": true,
  "totals": {
    "total_calories_kcal": 420.0,
    "total_protein_g": 22.0,
    "total_carbs_g": 54.0,
    "total_fat_g": 12.0
  },
  "items": [
    {
      "name": "Food item name",
      "estimated_weight_g": 250.0,
      "calories_kcal": 420.0,
      "protein_g": 22.0,
      "carbs_g": 54.0,
      "fat_g": 12.0,
      "category": "Main Dish",
      "notes": "Estimated portion"
    }
  ],
  "disclaimer": "AI Vision estimated portion & nutrition."
}
''';

IndianMealResult? parseGeminiMealResponse(String responseBody) {
  final body = jsonDecode(responseBody) as Map<String, dynamic>;
  final candidates = body['candidates'] as List?;
  if (candidates == null || candidates.isEmpty) {
    return null;
  }
  final content = candidates[0]['content'] as Map?;
  final parts = content?['parts'] as List?;
  if (parts == null || parts.isEmpty) {
    return null;
  }
  final text = parts[0]['text'] as String?;
  if (text == null || text.trim().isEmpty) {
    return null;
  }
  final start = text.indexOf('{');
  final end = text.lastIndexOf('}');
  if (start == -1 || end <= start) {
    return null;
  }
  final jsonPayload =
      jsonDecode(text.substring(start, end + 1)) as Map<String, dynamic>;
  return IndianMealResult.fromMap(jsonPayload);
}

IndianMealResult buildOfflineMealTextEstimate(
  String sanitizedFood,
  double? sanitizedGrams,
) {
  final double weight = (sanitizedGrams != null && sanitizedGrams > 0)
      ? sanitizedGrams
      : 200.0;
  final double estimatedCals = (weight * 1.5).roundToDouble();
  final double estimatedProtein = (weight * 0.06).roundToDouble();
  final double estimatedCarbs = (weight * 0.20).roundToDouble();
  final double estimatedFat = (weight * 0.05).roundToDouble();

  return IndianMealResult(
    success: true,
    totals: IndianMealTotals(
      totalCaloriesKcal: estimatedCals,
      totalProteinG: estimatedProtein,
      totalCarbsG: estimatedCarbs,
      totalFatG: estimatedFat,
    ),
    items: [
      IndianMealItem(
        name: sanitizedFood.isNotEmpty ? sanitizedFood : 'Manual Meal Entry',
        portionGrams: weight,
        caloriesKcal: estimatedCals,
        proteinG: estimatedProtein,
        carbG: estimatedCarbs,
        fatG: estimatedFat,
        category: 'Manual Entry',
        notes: 'Estimated based on $weight g portion',
      ),
    ],
    disclaimer: 'Portion & nutrition calculated from text entry.',
  );
}
