import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;

import '../config/api_config.dart';
import 'api_transport.dart';

final class HttpApiTransport implements ApiTransport {
  HttpApiTransport(this._config) : _client = http.Client();

  @visibleForTesting
  HttpApiTransport.forTesting(this._config, this._client);

  final ApiConfig _config;
  final http.Client _client;

  final Set<Completer<void>> _pending = {};

  static const int maxResponseBytes = 2 * 1024 * 1024;
  static const int maxDownloadBytes = 12 * 1024 * 1024;

  bool _closed = false;

  void _validateTarget(Uri uri) {
    final origin = _config.origin;

    if (uri.scheme != 'https' ||
        uri.host != origin.host ||
        uri.port != origin.port ||
        uri.authority.contains('@') ||
        uri.hasFragment) {
      throw const FormatException('Untrusted API target.');
    }

    final segments = uri.pathSegments;

    if (segments.length < 2 || segments.first != 'api') {
      throw const FormatException('Invalid API path.');
    }

    final expected = _config.endpoint(segments.skip(1).toList());

    if (expected.path != uri.path) {
      throw const FormatException('Invalid API path.');
    }
  }

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    if (_closed) {
      throw StateError('Transport is closed.');
    }

    _validateTarget(request.uri);

    if (request.timeout <= Duration.zero) {
      throw ArgumentError('Invalid request timeout.');
    }

    final abort = Completer<void>();

    _pending.add(abort);

    try {
      return await _exchange(request, abort.future).timeout(
        request.timeout,
        onTimeout: () {
          if (!abort.isCompleted) {
            abort.complete();
          }

          throw TimeoutException('Request timed out.');
        },
      );
    } on Object {
      if (!abort.isCompleted) {
        abort.complete();
      }

      rethrow;
    } finally {
      _pending.remove(abort);
    }
  }

  Future<ApiResponse> _exchange(
    ApiRequest request,
    Future<void> abortTrigger,
  ) async {
    final http.BaseRequest outgoing;
    final upload = request.multipart;

    if (upload != null) {
      // The multipart boundary and Content-Type are set by the request itself.
      final multipart = http.AbortableMultipartRequest(
        request.method.name.toUpperCase(),
        request.uri,
        abortTrigger: abortTrigger,
      );
      multipart.fields.addAll(upload.fields);
      multipart.files.add(
        http.MultipartFile.fromBytes(
          upload.fileField,
          upload.bytes,
          filename: upload.fileName,
          contentType: MediaType.parse(upload.contentType),
        ),
      );
      multipart.followRedirects = false;
      multipart.maxRedirects = 0;
      multipart.headers.addAll(request.headers);
      outgoing = multipart;
    } else {
      final plain = http.AbortableRequest(
        request.method.name.toUpperCase(),
        request.uri,
        abortTrigger: abortTrigger,
      );
      plain.followRedirects = false;
      plain.maxRedirects = 0;
      plain.headers.addAll(request.headers);

      final body = request.body;

      if (body != null) {
        plain.bodyBytes = utf8.encode(body);
      }
      outgoing = plain;
    }

    final response = await _client.send(outgoing);

    final binary = request.binaryResponse &&
        response.statusCode >= 200 && response.statusCode < 300;
    final limit = binary ? 10 * 1024 * 1024 : maxResponseBytes;
    final bytes = BytesBuilder(copy: false);

    // A packing snapshot may include multiple small photos (6 MiB request limit).
    final packingList =
        request.uri.path == '/api/v1/me/pack-checker' &&
        (request.method == ApiMethod.get || request.method == ApiMethod.put);
    final limit = response.statusCode == 200 && (request.binary || packingList)
        ? maxDownloadBytes
        : maxResponseBytes;
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > limit) {
        throw const FormatException('API response exceeds allowed size.');
      }

      bytes.add(chunk);
    }

    if (request.binary && response.statusCode == 200) {
      return ApiResponse(statusCode: 200, body: '', bytes: bytes.takeBytes());
    }

    return ApiResponse(
      statusCode: response.statusCode,
      body: binary ? '' : utf8.decode(data),
      bodyBytes: binary ? data : null,
      contentType: response.headers['content-type'],
    );
  }

  void close() {
    if (_closed) {
      return;
    }

    _closed = true;

    for (final abort in _pending) {
      if (!abort.isCompleted) {
        abort.complete();
      }
    }

    _pending.clear();
    _client.close();
  }
}
