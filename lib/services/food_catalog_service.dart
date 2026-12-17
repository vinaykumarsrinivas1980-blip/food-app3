import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../data/food_catalog_seed.dart';
import '../models/food_item.dart';
import '../utils/app_logger.dart';

class FoodCatalogService {
  FoodCatalogService({List<FoodItem>? catalog, bool isBroadCatalog = false})
    : _catalog = List<FoodItem>.from(
        catalog ?? (isBroadCatalog ? broadSeed : foodCatalogSeed),
      ),
      _usesDefaultSeed = catalog == null && !isBroadCatalog,
      _isBroadCatalog = isBroadCatalog;

  factory FoodCatalogService.broad() =>
      FoodCatalogService(isBroadCatalog: true);

  final List<FoodItem> _catalog;
  final bool _usesDefaultSeed;
  final bool _isBroadCatalog;
  static List<FoodItem>? _extendedCache;
  static Future<void>? _extendedLoadFuture;
  static List<FoodItem>? _broadCache;
  static Future<void>? _broadLoadFuture;
  bool _extendedMerged = false;
  bool _broadMerged = false;

  /// Synchronous snapshot of preloaded Theseus fallback items, if loaded.
  static List<FoodItem> get broadSeed =>
      List<FoodItem>.unmodifiable(_broadCache ?? const []);

  /// Overrides the cached broad catalog in unit tests.
  static void setBroadCacheForTesting(List<FoodItem>? items) {
    _broadCache = items == null ? null : List<FoodItem>.unmodifiable(items);
    _broadLoadFuture = null;
  }

  /// Preloads the Theseus fallback JSON catalog into memory for synchronous access.
  static Future<void> preloadBroadCatalog() async {
    if (_broadCache == null) {
      _broadLoadFuture ??= _readBroadAsset();
      await _broadLoadFuture;
    }
  }

  /// Loads the Theseus fallback JSON catalog asset once and merges it into this service.
  Future<void> loadBroadCatalog() async {
    if (!_isBroadCatalog || _broadMerged) {
      return;
    }

    await preloadBroadCatalog();
    _mergeItems(_broadCache);
    _broadMerged = true;
  }

  /// Loads the extended CSV-derived JSON catalog asset once and merges it into this service.
  Future<void> loadExtendedCatalog() async {
    if (!_usesDefaultSeed || _extendedMerged) {
      return;
    }

    if (_extendedCache == null) {
      _extendedLoadFuture ??= _readExtendedAsset();
      await _extendedLoadFuture;
    }

    _mergeItems(_extendedCache);
    _extendedMerged = true;
  }

  void _mergeItems(List<FoodItem>? items) {
    if (items == null || items.isEmpty) {
      return;
    }
    final existingIds = _catalog.map((item) => item.id).toSet();
    for (final item in items) {
      if (existingIds.add(item.id)) {
        _catalog.add(item);
      }
    }
  }

  static Future<void> _readBroadAsset() async {
    try {
      final raw = await rootBundle.loadString(
        'assets/data/theseus_food_catalog.json',
      );
      _broadCache = parseFoodJsonList(raw, sourceName: 'Theseus food catalog');
    } catch (error) {
      AppLogger.warn(
        'FoodCatalogService',
        'Theseus food catalog asset unavailable; continuing without broad fallback',
        error: error,
      );
      _broadCache = const [];
    }
  }

  static Future<void> _readExtendedAsset() async {
    try {
      final raw = await rootBundle.loadString(
        'assets/data/food_catalog_extended.json',
      );
      _extendedCache = parseFoodJsonList(
        raw,
        sourceName: 'extended JSON food catalog',
      );
    } catch (error) {
      AppLogger.warn(
        'FoodCatalogService',
        'Extended food catalog asset unavailable; using curated core catalog',
        error: error,
      );
      _extendedCache = const [];
    }
  }

  /// Parses a JSON array string of [FoodItem] maps, skipping malformed entries defensively.
  static List<FoodItem> parseFoodJsonList(
    String rawJson, {
    required String sourceName,
  }) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! List) {
      AppLogger.warn(
        'FoodCatalogService',
        'Expected JSON array for $sourceName',
      );
      return const [];
    }

    final parsed = <FoodItem>[];
    var skipped = 0;
    for (final entry in decoded) {
      if (entry is! Map) {
        skipped += 1;
        continue;
      }
      try {
        parsed.add(FoodItem.fromMap(Map<String, dynamic>.from(entry)));
      } catch (error) {
        skipped += 1;
        AppLogger.warn(
          'FoodCatalogService',
          'Skipped malformed entry in $sourceName',
          error: error,
        );
      }
    }

    AppLogger.info(
      'FoodCatalogService',
      'Loaded $sourceName',
      context: {'count': parsed.length, if (skipped > 0) 'skipped': skipped},
    );
    return List<FoodItem>.unmodifiable(parsed);
  }

  List<FoodItem> get foods => List<FoodItem>.unmodifiable(_catalog);

  int get totalFoods => _catalog.length;

  int get indianFoodCount => _catalog.where((food) => food.isIndian).length;

  double get indianFoodRatio {
    if (_catalog.isEmpty) {
      return 0;
    }
    return indianFoodCount / _catalog.length;
  }

  Map<FoodCategory, int> categoryCounts() {
    final counts = <FoodCategory, int>{};
    for (final food in _catalog) {
      counts.update(food.category, (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  List<FoodItem> search({
    String query = '',
    FoodCategory? category,
    bool indianOnly = false,
    bool vegetarianOnly = false,
    bool veganOnly = false,
    String? region,
    int limit = 30,
  }) {
    final normalizedQuery = FoodItem.normalizeSearchText(query);
    final normalizedRegion = FoodItem.normalizeSearchText(region ?? '');

    final matches = _catalog
        .where((food) {
          if (category != null && food.category != category) {
            return false;
          }
          if (indianOnly && !food.isIndian) {
            return false;
          }
          if (vegetarianOnly && !food.isVegetarian) {
            return false;
          }
          if (veganOnly && !food.isVegan) {
            return false;
          }
          if (normalizedRegion.isNotEmpty) {
            final itemRegion = FoodItem.normalizeSearchText(food.region ?? '');
            if (!itemRegion.contains(normalizedRegion)) {
              return false;
            }
          }
          return food.matchesQuery(normalizedQuery);
        })
        .toList(growable: false);

    matches.sort(
      (left, right) => _compareFoods(
        left: left,
        right: right,
        normalizedQuery: normalizedQuery,
      ),
    );

    if (limit <= 0 || matches.length <= limit) {
      return matches;
    }
    return matches.take(limit).toList(growable: false);
  }

  List<FoodItem> featuredIndianFoods({int limit = 20}) {
    return search(indianOnly: true, limit: limit);
  }

  int _compareFoods({
    required FoodItem left,
    required FoodItem right,
    required String normalizedQuery,
  }) {
    final scoreDifference =
        _scoreFood(right, normalizedQuery) - _scoreFood(left, normalizedQuery);
    if (scoreDifference != 0) {
      return scoreDifference;
    }

    final calorieDifference = left.calories.compareTo(right.calories);
    if (calorieDifference != 0) {
      return calorieDifference;
    }

    return left.name.compareTo(right.name);
  }

  int _scoreFood(FoodItem food, String normalizedQuery) {
    var score = food.isIndian ? 15 : 0;
    if (normalizedQuery.isEmpty) {
      return score;
    }

    final normalizedName = FoodItem.normalizeSearchText(food.name);
    if (normalizedName == normalizedQuery) {
      score += 100;
    } else if (normalizedName.startsWith(normalizedQuery)) {
      score += 70;
    } else if (food.matchesQuery(normalizedQuery)) {
      score += 40;
    }

    final aliasHit = food.aliases.any(
      (alias) => FoodItem.normalizeSearchText(alias).contains(normalizedQuery),
    );
    if (aliasHit) {
      score += 20;
    }

    return score;
  }
}
