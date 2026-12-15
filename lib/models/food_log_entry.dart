class FoodLogEntry {
  const FoodLogEntry({
    required this.id,
    required this.timestamp,
    required this.name,
    this.calories,
    this.proteinG,
    this.carbsG,
    this.fatG,
    this.portionGrams,
    this.itemsSummary,
    this.photoPath,
    this.photoBase64,
  });

  final String id;
  final DateTime timestamp;
  final String name;
  final double? calories;
  final double? proteinG;
  final double? carbsG;
  final double? fatG;
  final double? portionGrams;
  final String? itemsSummary;
  final String? photoPath;
  final String? photoBase64;

  Map<String, dynamic> toJson() => {
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'name': name,
    'calories': calories,
    'proteinG': proteinG,
    'carbsG': carbsG,
    'fatG': fatG,
    'portionGrams': portionGrams,
    'itemsSummary': itemsSummary,
    'photoPath': photoPath,
    'photoBase64': photoBase64,
  };

  static FoodLogEntry fromJson(Map<String, dynamic> json) {
    return FoodLogEntry(
      id: json['id']?.toString() ?? '',
      timestamp:
          DateTime.tryParse(json['timestamp']?.toString() ?? '') ??
          DateTime.now(),
      name: json['name']?.toString() ?? '',
      calories: (json['calories'] as num?)?.toDouble(),
      proteinG: (json['proteinG'] as num?)?.toDouble(),
      carbsG: (json['carbsG'] as num?)?.toDouble(),
      fatG: (json['fatG'] as num?)?.toDouble(),
      portionGrams: (json['portionGrams'] as num?)?.toDouble(),
      itemsSummary: json['itemsSummary']?.toString(),
      photoPath: json['photoPath']?.toString(),
      photoBase64: json['photoBase64']?.toString(),
    );
  }
}
