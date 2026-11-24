import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';

final class TestTransport implements ApiTransport {
  TestTransport(this.handler);

  final Future<ApiResponse> Function(ApiRequest) handler;

  int calls = 0;
  ApiRequest? lastRequest;

  @override
  Future<ApiResponse> send(ApiRequest request) {
    calls++;
    lastRequest = request;

    return handler(request);
  }
}

Matcher failureKind(ApiErrorKind kind) =>
    isA<ApiFailure>().having((error) => error.kind, 'kind', kind);

void main() {
  final config = ApiConfig('https://localhost:7120');

  test('accepts an explicit HTTPS API origin', () {
    expect(config.origin.scheme, 'https');
    expect(config.origin.host, 'localhost');
    expect(config.origin.port, 7120);
  });

  test('rejects invalid or unsafe origins', () {
    for (final value in [
      '',
      'http://localhost:5237',
      'https://user:password@localhost:7120',
      'https://localhost:7120/api',
      'https://localhost:7120?value=1',
      'https://localhost:7120#fragment',
      ' https://localhost:7120',
    ]) {
      expect(() => ApiConfig(value), throwsFormatException);
    }
  });

  test('builds fixed API paths and encodes query values', () {
    final uri = config.endpoint(
      ['v1', 'notifications'],
      query: {'search': 'a & b'},
    );

    expect(uri.path, '/api/v1/notifications');
    expect(uri.host, 'localhost');
    expect(uri.port, 7120);
    expect(uri.queryParameters['search'], 'a & b');
  });

  test('rejects unsafe path segments', () {
    final invalid = [
      <String>[],
      ['..'],
      ['.'],
      [''],
      ['a/b'],
      ['a\\b'],
      ['%2e%2e'],
      ['https://example.invalid'],
      ['a?b'],
    ];

    for (final path in invalid) {
      expect(() => config.endpoint(path), throwsFormatException);
    }
  });

  test('fails closed when configuration is unavailable', () async {
    final transport = TestTransport(
      (_) async => const ApiResponse(statusCode: 200, body: '{}'),
    );

    final client = ApiClient(transport: transport);

    await expectLater(
      client.request(ApiMethod.get, ['example']),
      throwsA(failureKind(ApiErrorKind.unavailable)),
    );

    expect(transport.calls, 0);

    await expectLater(
      ApiClient(config: config).request(ApiMethod.get, ['example']),
      throwsA(failureKind(ApiErrorKind.unavailable)),
    );
  });

  test('sends a GET and decodes a JSON response', () async {
    final transport = TestTransport(
      (_) async => const ApiResponse(statusCode: 200, body: '{"value":42}'),
    );

    final client = ApiClient(config: config, transport: transport);

    final result = await client.request(ApiMethod.get, ['example']);

    expect(result, {'value': 42});
    expect(transport.calls, 1);
    expect(transport.lastRequest!.body, isNull);
    expect(transport.lastRequest!.headers['Accept'], 'application/json');
  });

  test('encodes mutation bodies as JSON', () async {
    final transport = TestTransport(
      (_) async => const ApiResponse(statusCode: 201, body: '{"created":true}'),
    );

    final client = ApiClient(config: config, transport: transport);

    await client.request(ApiMethod.post, ['example'], body: {'value': 'test'});

    final request = transport.lastRequest!;

    expect(request.method, ApiMethod.post);
    expect(jsonDecode(request.body!), {'value': 'test'});
    expect(request.headers['Content-Type'], 'application/json; charset=utf-8');
  });

  test('rejects GET bodies before sending', () async {
    final transport = TestTransport(
      (_) async => const ApiResponse(statusCode: 200, body: '{}'),
    );

    final client = ApiClient(config: config, transport: transport);

    await expectLater(
      client.request(ApiMethod.get, ['example'], body: {'value': 1}),
      throwsA(failureKind(ApiErrorKind.invalidRequest)),
    );

    expect(transport.calls, 0);
  });

  test('handles successful no-content responses', () async {
    final client = ApiClient(
      config: config,
      transport: TestTransport(
        (_) async => const ApiResponse(statusCode: 204, body: ''),
      ),
    );

    expect(await client.request(ApiMethod.delete, ['example']), isNull);
  });

  test('rejects malformed JSON responses', () async {
    final client = ApiClient(
      config: config,
      transport: TestTransport(
        (_) async => const ApiResponse(
          statusCode: 200,
          body: '<html>Invalid response</html>',
        ),
      ),
    );

    await expectLater(
      client.request(ApiMethod.get, ['example']),
      throwsA(failureKind(ApiErrorKind.invalidResponse)),
    );
  });

  test('maps errors without exposing server details', () async {
    final cases = {
      302: ApiErrorKind.rejected,
      400: ApiErrorKind.validation,
      401: ApiErrorKind.unauthorized,
      403: ApiErrorKind.forbidden,
      404: ApiErrorKind.notFound,
      408: ApiErrorKind.timeout,
      409: ApiErrorKind.conflict,
      429: ApiErrorKind.rateLimited,
      500: ApiErrorKind.server,
      503: ApiErrorKind.server,
    };

    for (final entry in cases.entries) {
      final client = ApiClient(
        config: config,
        transport: TestTransport(
          (_) async => ApiResponse(
            statusCode: entry.key,
            body: 'private server details',
          ),
        ),
      );

      try {
        await client.request(ApiMethod.get, ['example']);

        fail('Expected an API failure.');
      } on ApiFailure catch (error) {
        expect(error.kind, entry.value);
        expect(error.statusCode, entry.key);
        expect(error.userMessage, isNot(contains('private server details')));
        expect(error.toString(), isNot(contains('private server details')));
      }
    }
  });

  test('applies timeout without automatic retry', () async {
    final pending = Completer<ApiResponse>();

    final transport = TestTransport((_) => pending.future);

    final client = ApiClient(
      config: config,
      transport: transport,
      timeout: const Duration(milliseconds: 10),
    );

    await expectLater(
      client.request(ApiMethod.post, ['example']),
      throwsA(failureKind(ApiErrorKind.timeout)),
    );

    expect(transport.calls, 1);

    pending.complete(const ApiResponse(statusCode: 200, body: '{}'));
  });

  test('sanitizes transport failures without retry', () async {
    final transport = TestTransport(
      (_) async => throw StateError('private internal details'),
    );

    final client = ApiClient(config: config, transport: transport);

    await expectLater(
      client.request(ApiMethod.get, ['example']),
      throwsA(failureKind(ApiErrorKind.transport)),
    );

    expect(transport.calls, 1);
  });
}
