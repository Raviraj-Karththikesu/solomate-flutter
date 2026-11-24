enum ApiMethod { get, post, put, patch, delete }

final class ApiRequest {
  ApiRequest({
    required this.method,
    required this.uri,
    required Map<String, String> headers,
    this.body,
    this.timeout = const Duration(seconds: 30),
  }) : headers = Map.unmodifiable(headers);

  final ApiMethod method;
  final Uri uri;
  final Map<String, String> headers;
  final String? body;
  final Duration timeout;
}

final class ApiResponse {
  const ApiResponse({required this.statusCode, required this.body});

  final int statusCode;
  final String body;
}

abstract interface class ApiTransport {
  // Implementations must use normal TLS validation.
  // Redirect following and automatic retries are forbidden.
  // Transport cancellation and resource disposal belong
  // to the concrete platform-compatible implementation.
  Future<ApiResponse> send(ApiRequest request);
}
