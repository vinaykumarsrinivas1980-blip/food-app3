import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/utils/app_exception.dart';
import 'package:health/utils/app_logger.dart';
import 'package:health/utils/error_formatter.dart' as app_errors;
import 'package:health/utils/error_reporter.dart';
import 'package:health/utils/security_utils.dart';

void main() {
  group('SecurityUtils', () {
    tearDown(() => SecurityUtils.setRuntimeGeminiApiKey(null));

    test('sanitizes HTML angle brackets and control characters', () {
      const raw = '  <script>alert(1)</script>Paneer\x00 Tikka\x07  ';
      expect(
        SecurityUtils.sanitizeInput(raw),
        'scriptalert(1)/scriptPaneer Tikka',
      );
      expect(SecurityUtils.sanitizeInput(null), isEmpty);
      expect(SecurityUtils.sanitizeInput('   '), isEmpty);
    });

    test('clamps invalid or extreme numeric values', () {
      expect(SecurityUtils.sanitizeNumeric(null), 0.0);
      expect(SecurityUtils.sanitizeNumeric(double.nan), 0.0);
      expect(SecurityUtils.sanitizeNumeric(double.infinity), 0.0);
      expect(SecurityUtils.sanitizeNumeric(-5), 0.0);
      expect(SecurityUtils.sanitizeNumeric(250000), 100000.0);
      expect(SecurityUtils.sanitizeNumeric(420.5), 420.5);
    });

    test('supports runtime Gemini key override without static secrets', () {
      expect(SecurityUtils.hasGeminiApiKey, isFalse);
      SecurityUtils.setRuntimeGeminiApiKey('  test-key-123  ');
      expect(SecurityUtils.hasGeminiApiKey, isTrue);
      expect(SecurityUtils.geminiApiKey, 'test-key-123');
    });
  });

  group('AppLogger', () {
    tearDown(() => AppLogger.sink = null);

    test('emits structured JSON and redacts API keys', () {
      final captured = <String>[];
      AppLogger.sink = captured.add;

      AppLogger.warn(
        'TestLogger',
        'Request failed for https://example.test?key=secret_token_999',
        error: Exception('Bad key AIzaSyDummyKey1234567890123456'),
      );

      expect(captured, hasLength(1));
      final parsed = jsonDecode(captured.single) as Map<String, dynamic>;
      expect(parsed['level'], 'warn');
      expect(parsed['logger'], 'TestLogger');
      expect(parsed['message'], contains('key=[REDACTED]'));
      expect(parsed['message'], isNot(contains('secret_token_999')));
      expect(parsed['error'], contains('[REDACTED_KEY]'));
      expect(parsed['error'], isNot(contains('AIzaSyDummyKey')));
    });
  });

  group('ErrorFormatter', () {
    setUp(() => AppLogger.sink = (_) {});
    tearDown(() => AppLogger.sink = null);

    test('maps common network and parsing exceptions to friendly text', () {
      expect(
        app_errors.ErrorFormatter.toUserMessage(TimeoutException('slow')),
        contains('timed out'),
      );
      expect(
        app_errors.ErrorFormatter.toUserMessage(
          const SocketException('offline'),
        ),
        contains('Network unavailable'),
      );
      expect(
        app_errors.ErrorFormatter.toUserMessage(
          const FormatException('bad json'),
        ),
        contains('unexpected data format'),
      );
      expect(
        app_errors.ErrorFormatter.toUserMessage(Exception('Invalid password')),
        'Invalid password',
      );
      expect(
        app_errors.ErrorFormatter.toUserMessage(
          const ApiAppException('Backend busy', statusCode: 503),
        ),
        'Backend busy',
      );
      expect(
        app_errors.ErrorFormatter.toUserMessage(const NetworkAppException()),
        contains('Network unavailable'),
      );
      expect(
        app_errors.ErrorFormatter.toUserMessage(
          const ValidationAppException('Invalid weight'),
        ),
        'Invalid weight',
      );
    });
  });

  group('ErrorReporter', () {
    tearDown(() {
      AppLogger.sink = null;
      ErrorReporter.resetForTesting();
    });

    test('logs Flutter and platform errors with structured redaction', () {
      final captured = <String>[];
      AppLogger.sink = captured.add;

      ErrorReporter.reportFlutterError(
        FlutterErrorDetails(
          exception: StateError('Boom key=secret_123'),
          library: 'widgets library',
        ),
        forwardToPresent: false,
      );
      final handled = ErrorReporter.reportPlatformError(
        ArgumentError('Bad AIzaSyDummyKey1234567890123456'),
        StackTrace.current,
      );

      expect(handled, isTrue);
      expect(ErrorReporter.capturedErrorCount, 2);
      expect(captured, hasLength(2));
      expect(captured[0], contains('key=[REDACTED]'));
      expect(captured[1], contains('[REDACTED_KEY]'));
    });
  });
}
