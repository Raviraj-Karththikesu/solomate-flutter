import 'dart:typed_data';

enum ApiMethod { get, post, put, patch, delete }

/// One file plus text fields, sent as multipart/form-data.
final class ApiMultipart {
  const ApiMultipart({
    required this.fields,
    required this.fileField,
    required this.fileName,
    required this.contentType,
    required this.bytes,
  });

  final Map<String, String> fields;
  final String fileField;
  final String fileName;
  final String contentType;
  final Uint8List bytes;
}

final class ApiRequest {
  ApiRequest({
    required this.method,
    required this.uri,
    required Map<String, String> headers,
    this.body,
    this.multipart,
    this.binary = false,
    this.timeout = const Duration(seconds: 30),
  }) : headers = Map.unmodifiable(headers);

  final ApiMethod method;
  final Uri uri;
  final Map<String, String> headers;
  final String? body;
  final ApiMultipart? multipart;

  /// Return the response as raw bytes (a file download) instead of text.
  final bool binary;
  final Duration timeout;
}

final class ApiResponse {
  const ApiResponse({
    required this.statusCode,
    required this.body,
    this.bytes,
  });

  final int statusCode;
  final String body;

  /// The raw body, only filled for a request that asked for `binary`.
  final Uint8List? bytes;
}

abstract interface class ApiTransport {
  // Implementations must use normal TLS validation.
  // Redirect following and automatic retries are forbidden.
  // Transport cancellation and resource disposal belong
  // to the concrete platform-compatible implementation.
  Future<ApiResponse> send(ApiRequest request);
}
