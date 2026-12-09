import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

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
    final outgoing = http.AbortableRequest(
      request.method.name.toUpperCase(),
      request.uri,
      abortTrigger: abortTrigger,
    );

    outgoing.followRedirects = false;
    outgoing.maxRedirects = 0;

    outgoing.headers.addAll(request.headers);

    final body = request.body;

    if (request.bodyBytes != null) {
      outgoing.bodyBytes = request.bodyBytes!;
    } else if (body != null) {
      outgoing.bodyBytes = utf8.encode(body);
    }

    final response = await _client.send(outgoing);

    final binary = request.binaryResponse &&
        response.statusCode >= 200 && response.statusCode < 300;
    final limit = binary ? 10 * 1024 * 1024 : maxResponseBytes;
    final bytes = BytesBuilder(copy: false);

    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > limit) {
        throw const FormatException('API response exceeds allowed size.');
      }

      bytes.add(chunk);
    }

    final data = bytes.takeBytes();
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
