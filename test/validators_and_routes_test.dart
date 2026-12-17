import 'package:flutter_test/flutter_test.dart';
import 'package:health/app_routes.dart';
import 'package:health/models/food_item.dart';
import 'package:health/utils/validators.dart';

void main() {
  group('Validators', () {
    test('validates and normalizes emails and 10-digit phone numbers', () {
      expect(Validators.isValidEmail('user@example.com'), isTrue);
      expect(Validators.isValidEmail('bad-email'), isFalse);
      expect(Validators.isTenDigitPhone('9876543210'), isTrue);
      expect(Validators.isTenDigitPhone('12345'), isFalse);
      expect(
        Validators.normalizeIdentifier(' 9876543210 '),
        '9876543210@phone.health',
      );
      expect(
        Validators.normalizeIdentifier(' user@example.com '),
        'user@example.com',
      );

      expect(
        Validators.validateEmailOrPhone(''),
        'Enter email or 10-digit number.',
      );
      expect(
        Validators.validateEmailOrPhone('invalid'),
        'Enter a valid email or 10-digit number.',
      );
      expect(Validators.validateEmailOrPhone('9876543210'), isNull);
      expect(Validators.validateEmailOrPhone('a@b.co'), isNull);
    });

    test('validates passwords and positive numbers', () {
      expect(Validators.validateEmail(''), 'Enter your email.');
      expect(Validators.validateEmail('nope'), 'Enter a valid email address.');
      expect(Validators.validateEmail('a@b.com'), isNull);

      expect(Validators.validateRequiredPassword(''), 'Enter your password.');
      expect(Validators.validateRequiredPassword('secret'), isNull);
      expect(
        Validators.validateNewPassword('123'),
        'Use at least 6 characters.',
      );
      expect(Validators.validateNewPassword('123456'), isNull);
      expect(
        Validators.validatePasswordMatch('abc', 'def'),
        'Passwords do not match.',
      );
      expect(Validators.validatePasswordMatch('abc', 'abc'), isNull);

      expect(
        Validators.validatePositiveNumber(
          '',
          label: 'age',
          allowDecimal: false,
        ),
        'Enter your age.',
      );
      expect(
        Validators.validatePositiveNumber(
          'abc',
          label: 'age',
          allowDecimal: false,
        ),
        'Enter a valid age.',
      );
      expect(
        Validators.validatePositiveNumber(
          '0',
          label: 'weight',
          allowDecimal: true,
        ),
        'weight must be greater than 0.',
      );
      expect(
        Validators.validatePositiveNumber(
          '72.5',
          label: 'weight',
          allowDecimal: true,
        ),
        isNull,
      );
    });
  });

  group('AppRoutes & FoodItem helpers', () {
    test('defines unique named routes', () {
      final routes = <String>[
        AppRoutes.splash,
        AppRoutes.welcome,
        AppRoutes.login,
        AppRoutes.signUp,
        AppRoutes.accountRecovery,
        AppRoutes.home,
        AppRoutes.activity,
        AppRoutes.activityDetails,
        AppRoutes.foodLog,
        AppRoutes.stats,
        AppRoutes.healthBand,
      ];
      expect(routes.toSet(), hasLength(routes.length));
    });

    test('normalizes search text and category storage values', () {
      expect(
        FoodItem.normalizeSearchText('Paneer-Tikka (200g)!'),
        'paneer tikka 200g',
      );
      expect(FoodCategoryX.fromStorage('BREAKFAST'), FoodCategory.breakfast);
      expect(FoodCategoryX.fromStorage('unknown'), FoodCategory.snack);

      const item = FoodItem(
        id: 'dal_tadka',
        name: 'Dal Tadka',
        category: FoodCategory.curry,
        serving: '1 bowl',
        calories: 240,
        proteinGrams: 11,
        carbsGrams: 28,
        fatGrams: 8,
        region: 'North India',
        tags: ['lentils'],
        aliases: ['yellow dal'],
      );
      expect(item.matchesQuery('yellow lentils'), isTrue);
      expect(item.matchesQuery('pizza'), isFalse);
    });
  });
}
