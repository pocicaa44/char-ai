/// Base exception class for application-level errors in `char_ai`.
class AppException implements Exception {
  const AppException(this.message, {this.cause});

  /// Human-readable error description suitable for UI or logging.
  final String message;

  /// Optional underlying exception or error object.
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when required API settings (URL, API Key, or Model) are missing
/// or incomplete.
class MissingApiConfigException extends AppException {
  const MissingApiConfigException([
    super.message = 'API configuration is incomplete. Please configure URL, API Key, and Model in Settings.',
  ]);
}

/// Thrown when an HTTP request to the AI API fails or returns a
/// non-2xx status code.
class ApiRequestException extends AppException {
  const ApiRequestException({
    required String message,
    this.statusCode,
    this.responseBody,
    super.cause,
  }) : super(message);

  /// HTTP status code returned by the server, if a response was received.
  final int? statusCode;

  /// Raw response body returned by the server, if available.
  final String? responseBody;

  @override
  String toString() {
    final status = statusCode != null ? ' (HTTP $statusCode)' : '';
    return 'ApiRequestException$status: $message';
  }
}

/// Thrown when an active SSE streaming response is interrupted before
/// finishing cleanly.
class StreamInterruptedException extends AppException {
  const StreamInterruptedException([
    super.message = 'The AI response stream was interrupted before completion.',
  ]) : partialContent = null;

  const StreamInterruptedException.withDetails({
    String message =
        'The AI response stream was interrupted before completion.',
    this.partialContent,
    super.cause,
  }) : super(message);

  /// Partial assistant text accumulated before the stream failed, if any.
  final String? partialContent;
}
