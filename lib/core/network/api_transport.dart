import 'dart:typed_data';

enum ApiMethod { get, post, put, patch, delete }

final class ApiRequest {
  ApiRequest({
    required this.method,
    required this.uri,
    required Map<String, String> headers,
    this.body,
    this.bodyBytes,
    this.binaryResponse = false,
    this.timeout = const Duration(seconds: 30),
  }) : headers = Map.unmodifiable(headers);

  final ApiMethod method;
  final Uri uri;
  final Map<String, String> headers;
  final String? body;
  final Uint8List? bodyBytes;
  final bool binaryResponse;
  final Duration timeout;
}

final class ApiResponse {
  const ApiResponse({required this.statusCode, required this.body, this.bodyBytes, this.contentType});

  final int statusCode;
  final String body;
  final Uint8List? bodyBytes;
  final String? contentType;
}

abstract interface class ApiTransport {
  // Implementations must use normal TLS validation.
  // Redirect following and automatic retries are forbidden.
  // Transport cancellation and resource disposal belong
  // to the concrete platform-compatible implementation.
  Future<ApiResponse> send(ApiRequest request);
}
