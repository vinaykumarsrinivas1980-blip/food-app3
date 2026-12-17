import 'package:flutter_test/flutter_test.dart';
import 'package:health/services/food_catalog_service.dart';
import 'package:health/services/food_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Theseus JSON catalog asset', () {
    test(
      'loads all 237 unique Theseus fallback items with valid nutrition macros',
      () async {
        FoodCatalogService.setBroadCacheForTesting(null);
        await FoodCatalogService.preloadBroadCatalog();

        final broad = FoodCatalogService.broad();
        await broad.loadBroadCatalog();

        expect(broad.totalFoods, 237);
        final ids = broad.foods.map((item) => item.id).toSet();
        expect(ids.length, 237);
        expect(
          broad.foods.every(
            (item) =>
                item.name.isNotEmpty &&
                item.calories >= 0 &&
                item.proteinGrams >= 0 &&
                item.carbsGrams >= 0 &&
                item.fatGrams >= 0 &&
                item.tags.contains('theseus_fallback'),
          ),
          isTrue,
        );

        final foodService = FoodService();
        await foodService.ensureCatalogsLoaded();
        expect(
          foodService
              .searchCatalog('beef bourguignon')
              .any((item) => item.id == 'theseus_beef_bourguignon'),
          isTrue,
        );
      },
    );

    test('parseFoodJsonList skips malformed entries defensively', () {
      final parsed = FoodCatalogService.parseFoodJsonList(
        '[{"id":"ok_item","name":"Ok Dish","category":"snack","serving":"1 cup","calories":120,"proteinGrams":4,"carbsGrams":15,"fatGrams":5},"bad_scalar",{"id":"","name":"Broken"}]',
        sourceName: 'unit-test',
      );

      expect(parsed, hasLength(1));
      expect(parsed.first.id, 'ok_item');
      expect(
        FoodCatalogService.parseFoodJsonList(
          '{"not":"a list"}',
          sourceName: 'bad',
        ),
        isEmpty,
      );
    });
  });
}
