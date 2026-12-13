/// Typed application exception hierarchy for structured error handling.
sealed class AppException implements Exception {
  const AppException(this.message, {this.code, this.cause});

  final String message;
  final String? code;
  final Object? cause;

  @override
  String toString() =>
      code == null ? '$runtimeType: $message' : '$runtimeType($code): $message';
}

/// Network connectivity failure (DNS, socket, TLS, unreachable host).
class NetworkAppException extends AppException {
  const NetworkAppException([
    super.message = 'Network unavailable. Check your internet connection.',
    Object? cause,
  ]) : super(code: 'NETWORK_ERROR', cause: cause);
}

/// Request or upstream operation exceeded its timeout budget.
class TimeoutAppException extends AppException {
  const TimeoutAppException([
    super.message = 'The request timed out. Please try again.',
    Object? cause,
  ]) : super(code: 'TIMEOUT_ERROR', cause: cause);
}

/// Client-side or server-side input/payload validation failure.
class ValidationAppException extends AppException {
  const ValidationAppException(super.message, {super.cause})
    : super(code: 'VALIDATION_ERROR');
}

/// Upstream HTTP or AI provider error with optional status code.
class ApiAppException extends AppException {
  const ApiAppException(super.message, {this.statusCode, super.cause})
    : super(code: 'API_ERROR');

  final int? statusCode;
}

/// Missing or invalid runtime environment configuration.
class ConfigurationAppException extends AppException {
  const ConfigurationAppException(super.message, {super.cause})
    : super(code: 'CONFIG_ERROR');
}
