import 'dart:async';
import 'dart:io';

import 'app_exception.dart';
import 'app_logger.dart';

/// Translates exceptions into safe, user-facing messages while logging details.
class ErrorFormatter {
  ErrorFormatter._();

  static String toUserMessage(
    Object error, {
    String context = 'App',
    String fallback = 'Something went wrong. Please try again.',
    StackTrace? stackTrace,
  }) {
    AppLogger.error(
      context,
      'Operation failed',
      error: error,
      stackTrace: stackTrace,
    );

    if (error is AppException) {
      return error.message;
    }
    if (error is TimeoutException) {
      return 'The request timed out. Please check your connection and try again.';
    }
    if (error is SocketException) {
      return 'Network unavailable. Check your internet connection and try again.';
    }
    if (error is FormatException) {
      return 'Received unexpected data format. Please try again.';
    }
    if (error is StateError) {
      final msg = error.message.trim();
      if (msg.isNotEmpty && !msg.contains('No element')) {
        return msg;
      }
      return fallback;
    }

    final raw = error.toString().trim();
    if (raw.startsWith('Exception: ')) {
      final stripped = raw.substring('Exception: '.length).trim();
      if (stripped.isNotEmpty && !stripped.contains('Stack')) {
        return stripped;
      }
    }
    return fallback;
  }
}
