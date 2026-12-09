import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../config/api_config.dart';
import '../errors/api_failure.dart';
import 'api_transport.dart';

final class ApiClient {
  ApiClient({
    ApiConfig? config,
    ApiTransport? transport,
    Duration timeout = const Duration(seconds: 30),
  }) : this._(config, transport, timeout);

  ApiClient._(this._config, this._transport, this._timeout) {
    if (_timeout <= Duration.zero) {
      throw ArgumentError('Timeout must be positive.');
    }
  }

  final ApiConfig? _config;
  final ApiTransport? _transport;
  final Duration _timeout;

  Future<Object?> request(
    ApiMethod method,
    List<String> segments, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    String? bearerToken,
  }) async {
    final config = _config;
    final transport = _transport;

    if (config == null || transport == null) {
      throw const ApiFailure(ApiErrorKind.unavailable);
    }

    // An explicit bearer is only for authentication endpoints (logout);
    // protected feature requests go through AuthenticatedApiTransport.
    if (bearerToken != null &&
        (segments.isEmpty ||
            segments.first != 'auth' ||
            !RegExp(r'^[\x21-\x7E]+$').hasMatch(bearerToken))) {
      throw const ApiFailure(ApiErrorKind.invalidRequest);
    }

    if (method == ApiMethod.get && body != null) {
      throw const ApiFailure(ApiErrorKind.invalidRequest);
    }

    final Uri uri;
    final String? encodedBody;

    try {
      uri = config.endpoint(segments, query: query);

      encodedBody = body == null ? null : jsonEncode(body);
    } on Object {
      throw const ApiFailure(ApiErrorKind.invalidRequest);
    }

    final request = ApiRequest(
      method: method,
      uri: uri,
      headers: {
        'Accept': 'application/json',
        if (encodedBody != null)
          'Content-Type': 'application/json; charset=utf-8',
        if (bearerToken != null) 'Authorization': 'Bearer $bearerToken',
      },
      body: encodedBody,
      timeout: _timeout,
    );

    final ApiResponse response;

    try {
      response = await transport.send(request).timeout(_timeout);
    } on TimeoutException {
      throw const ApiFailure(ApiErrorKind.timeout);
    } on ApiFailure {
      rethrow;
    } on Object {
      throw const ApiFailure(ApiErrorKind.transport);
    }

    final status = response.statusCode;

    if (status < 200 || status >= 300) {
      throw ApiFailure.fromStatus(
        status,
        code: _problemCode(response.body),
        payload: _decodeOrNull(response.body),
      );
    }

    if (status == 204 || status == 205) {
      return null;
    }

    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw ApiFailure(ApiErrorKind.invalidResponse, statusCode: status);
    }
  }

  /// Chat files only. Uses the same origin, protected transport and timeout
  /// as JSON requests; never accepts a supplied bearer token or external URL.
  Future<ApiResponse> chatAttachmentRequest({
    required ApiMethod method,
    String? attachmentId,
    Uint8List? multipartBytes,
    String? boundary,
  }) async {
    final config = _config;
    final transport = _transport;
    if (config == null || transport == null) {
      throw const ApiFailure(ApiErrorKind.unavailable);
    }
    final downloading = method == ApiMethod.get;
    if (downloading) {
      if (attachmentId == null || multipartBytes != null || boundary != null) {
        throw const ApiFailure(ApiErrorKind.invalidRequest);
      }
    } else if (method != ApiMethod.post || attachmentId != null ||
        multipartBytes == null || multipartBytes.length > 11 * 1024 * 1024 ||
        boundary == null || !RegExp(r'^[a-zA-Z0-9-]{1,70}$').hasMatch(boundary)) {
      throw const ApiFailure(ApiErrorKind.invalidRequest);
    }
    final Uri uri;
    try {
      uri = config.endpoint([
        'v1', 'connect-me', 'chat', 'attachments',
        if (attachmentId != null) attachmentId,
      ]);
    } on Object {
      throw const ApiFailure(ApiErrorKind.invalidRequest);
    }
    final ApiResponse response;
    try {
      response = await transport.send(ApiRequest(
        method: method,
        uri: uri,
        headers: {
          'Accept': downloading ? 'image/jpeg, image/png, image/webp, application/pdf' : 'application/json',
          if (!downloading) 'Content-Type': 'multipart/form-data; boundary=$boundary',
        },
        bodyBytes: multipartBytes,
        binaryResponse: downloading,
        timeout: _timeout,
      )).timeout(_timeout);
    } on TimeoutException {
      throw const ApiFailure(ApiErrorKind.timeout);
    } on ApiFailure {
      rethrow;
    } on Object {
      throw const ApiFailure(ApiErrorKind.transport);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiFailure.fromStatus(response.statusCode,
        code: _problemCode(response.body), payload: _decodeOrNull(response.body));
    }
    return response;
  }

  static Object? _decodeOrNull(String body) {
    try {
      return jsonDecode(body);
    } on Object {
      return null;
    }
  }

  /// Reads the `code` member of an RFC 7807 problem body; never throws.
  static String? _problemCode(String body) {
    try {
      final decoded = jsonDecode(body);

      if (decoded is Map<String, Object?>) {
        final code = decoded['code'];

        if (code is String &&
            RegExp(r'^[A-Za-z0-9_:.-]{1,64}$').hasMatch(code)) {
          return code;
        }
      }
    } on Object {
      // Not JSON; the status code alone is used.
    }

    return null;
  }
}
