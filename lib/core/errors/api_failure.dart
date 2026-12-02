enum ApiErrorKind {
  unavailable,
  invalidRequest,
  timeout,
  transport,
  validation,
  unauthorized,
  forbidden,
  notFound,
  conflict,
  rateLimited,
  server,
  rejected,
  invalidResponse,
}

final class ApiFailure implements Exception {
  const ApiFailure(this.kind, {this.statusCode, this.code, this.payload});

  final ApiErrorKind kind;
  final int? statusCode;

  /// The decoded JSON body of the failed response, when it had one. Some
  /// endpoints answer a rejected request with a useful result (a route
  /// estimate whose itinerary does not fit the dates).
  final Object? payload;

  /// Machine-readable problem code from the server (for example
  /// `ACTIVE_REQUEST_EXISTS`), when the response carried one.
  final String? code;

  factory ApiFailure.fromStatus(int status, {String? code, Object? payload}) {
    final kind = switch (status) {
      400 || 422 => ApiErrorKind.validation,
      401 => ApiErrorKind.unauthorized,
      403 => ApiErrorKind.forbidden,
      404 => ApiErrorKind.notFound,
      408 => ApiErrorKind.timeout,
      409 => ApiErrorKind.conflict,
      429 => ApiErrorKind.rateLimited,
      >= 500 && <= 599 => ApiErrorKind.server,
      _ => ApiErrorKind.rejected,
    };

    return ApiFailure(kind, statusCode: status, code: code, payload: payload);
  }

  String get userMessage => switch (kind) {
    ApiErrorKind.unavailable => 'This service is unavailable.',
    ApiErrorKind.invalidRequest => 'The request could not be prepared.',
    ApiErrorKind.timeout => 'The request timed out.',
    ApiErrorKind.transport => 'Unable to connect to the service.',
    ApiErrorKind.validation => 'Please check the submitted information.',
    ApiErrorKind.unauthorized => 'Authentication is required.',
    ApiErrorKind.forbidden => 'You do not have permission for this action.',
    ApiErrorKind.notFound => 'The requested information was not found.',
    ApiErrorKind.conflict => 'The information has changed. Please try again.',
    ApiErrorKind.rateLimited => 'Too many requests. Please try again later.',
    ApiErrorKind.server => 'The service encountered a problem.',
    ApiErrorKind.rejected => 'The request could not be completed.',
    ApiErrorKind.invalidResponse =>
      'The service returned an unexpected response.',
  };

  @override
  String toString() => 'ApiFailure(${kind.name}, status: $statusCode)';
}
