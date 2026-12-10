import '../config/api_config.dart';
import '../errors/api_failure.dart';
import '../network/api_transport.dart';
import 'session_store.dart';

final class AuthenticatedApiTransport implements ApiTransport {
  AuthenticatedApiTransport(this._config, this._session, this._inner);

  final ApiConfig _config;
  final SessionStore _session;
  final ApiTransport _inner;

  void _validateTarget(Uri uri) {
    final origin = _config.origin;

    if (uri.scheme != 'https' ||
        uri.host != origin.host ||
        uri.port != origin.port ||
        uri.authority.contains('@') ||
        uri.hasFragment) {
      throw const ApiFailure(ApiErrorKind.invalidRequest);
    }

    final segments = uri.pathSegments;

    if (segments.length < 2 ||
        segments.first != 'api' ||
        segments[1].toLowerCase() == 'auth') {
      throw const ApiFailure(ApiErrorKind.invalidRequest);
    }

    try {
      final expected = _config.endpoint(segments.skip(1).toList());

      if (expected.path != uri.path) {
        throw const FormatException('Invalid API path.');
      }
    } on FormatException {
      throw const ApiFailure(ApiErrorKind.invalidRequest);
    }
  }

  bool _isCurrent(int generation, String token) {
    return _session.generation == generation &&
        _session.accessTokenForRequest() == token;
  }

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    _validateTarget(request.uri);

    if (request.headers.keys.any(
      (name) => name.toLowerCase() == 'authorization',
    )) {
      throw const ApiFailure(ApiErrorKind.invalidRequest);
    }

    // Renews an expired access token first when the session allows it.
    final token = await _session.freshAccessToken();
    final generation = _session.generation;

    if (token == null) {
      throw const ApiFailure(ApiErrorKind.unauthorized);
    }

    final authorizedRequest = ApiRequest(
      method: request.method,
      uri: request.uri,
      headers: {...request.headers, 'Authorization': 'Bearer $token'},
      body: request.body,
      bodyBytes: request.bodyBytes,
      binaryResponse: request.binaryResponse,
      timeout: request.timeout,
    );

    final ApiResponse response;

    try {
      response = await _inner.send(authorizedRequest);
    } on Object {
      if (!_isCurrent(generation, token)) {
        throw const ApiFailure(ApiErrorKind.unauthorized);
      }

      rethrow;
    }

    // Reject any result belonging to a cleared,
    // expired or replaced session.
    if (!_isCurrent(generation, token)) {
      throw const ApiFailure(ApiErrorKind.unauthorized);
    }

    // No automatic refresh or request replay.
    if (response.statusCode == 401) {
      _session.clear();
    }

    return response;
  }
}
