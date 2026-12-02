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

  /// Downloads a file from a protected endpoint as raw bytes.
  Future<Uint8List> download(
    List<String> segments, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final config = _config;
    final transport = _transport;

    if (config == null || transport == null) {
      throw const ApiFailure(ApiErrorKind.unavailable);
    }

    final Uri uri;

    try {
      uri = config.endpoint(segments);
    } on Object {
      throw const ApiFailure(ApiErrorKind.invalidRequest);
    }

    final ApiResponse response;

    try {
      response = await transport
          .send(
            ApiRequest(
              method: ApiMethod.get,
              uri: uri,
              headers: const {'Accept': '*/*'},
              binary: true,
              timeout: timeout,
            ),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const ApiFailure(ApiErrorKind.timeout);
    } on ApiFailure {
      rethrow;
    } on Object {
      throw const ApiFailure(ApiErrorKind.transport);
    }

    final status = response.statusCode;

    if (status < 200 || status >= 300) {
      throw ApiFailure.fromStatus(status);
    }

    final bytes = response.bytes;

    if (bytes == null) {
      throw ApiFailure(ApiErrorKind.invalidResponse, statusCode: status);
    }

    return bytes;
  }

  /// Uploads one file (multipart/form-data) to a protected endpoint and returns the decoded JSON.
  Future<Object?> upload(
    List<String> segments, {
    required Map<String, String> fields,
    required String fileField,
    required String fileName,
    required String contentType,
    required Uint8List bytes,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final config = _config;
    final transport = _transport;

    if (config == null || transport == null) {
      throw const ApiFailure(ApiErrorKind.unavailable);
    }

    final Uri uri;

    try {
      uri = config.endpoint(segments);
    } on Object {
      throw const ApiFailure(ApiErrorKind.invalidRequest);
    }

    final request = ApiRequest(
      method: ApiMethod.post,
      uri: uri,
      headers: const {'Accept': 'application/json'},
      multipart: ApiMultipart(
        fields: fields,
        fileField: fileField,
        fileName: fileName,
        contentType: contentType,
        bytes: bytes,
      ),
      timeout: timeout,
    );

    final ApiResponse response;

    try {
      response = await transport.send(request).timeout(timeout);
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

    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw ApiFailure(ApiErrorKind.invalidResponse, statusCode: status);
    }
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
