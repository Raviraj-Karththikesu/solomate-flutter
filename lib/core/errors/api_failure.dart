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
  const ApiFailure(this.kind, {this.statusCode});

  final ApiErrorKind kind;
  final int? statusCode;

  factory ApiFailure.fromStatus(int status) {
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

    return ApiFailure(kind, statusCode: status);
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
