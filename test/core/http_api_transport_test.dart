import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/core/network/http_api_transport.dart';

final class TestHttpClient extends http.BaseClient {
  TestHttpClient(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest) handler;

  int calls = 0;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    calls++;
    return handler(request);
  }

  @override
  void close() {
    closed = true;
  }
}

http.StreamedResponse response(String body, {int status = 200}) {
  return http.StreamedResponse(Stream.value(utf8.encode(body)), status);
}

void main() {
  final config = ApiConfig('https://localhost:7120');

  ApiRequest request({
    Uri? uri,
    Duration timeout = const Duration(seconds: 30),
  }) {
    return ApiRequest(
      method: ApiMethod.get,
      uri: uri ?? config.endpoint(['example']),
      headers: {'Accept': 'application/json'},
      timeout: timeout,
    );
  }

  test('preserves method, URI, headers and UTF-8 body', () async {
    final client = TestHttpClient((incoming) async {
      final outgoing = incoming as http.AbortableRequest;

      expect(outgoing.method, 'PATCH');
      expect(outgoing.url.path, '/api/example');
      expect(outgoing.url.port, 7120);
      expect(
        outgoing.headers['Content-Type'],
        'application/json; charset=utf-8',
      );
      expect(jsonDecode(utf8.decode(outgoing.bodyBytes)), {'name': 'SoloMate'});

      expect(outgoing.followRedirects, isFalse);
      expect(outgoing.maxRedirects, 0);

      return response('{"updated":true}');
    });

    final transport = HttpApiTransport.forTesting(config, client);

    addTearDown(transport.close);

    final api = ApiClient(config: config, transport: transport);

    final result = await api.request(
      ApiMethod.patch,
      ['example'],
      body: {'name': 'SoloMate'},
    );

    expect(result, {'updated': true});
    expect(client.calls, 1);
  });

  test('rejects untrusted origins before transport', () async {
    final client = TestHttpClient((_) async => response('{}'));

    final transport = HttpApiTransport.forTesting(config, client);

    addTearDown(transport.close);

    for (final value in [
      'https://example.invalid/api/example',
      'http://localhost:7120/api/example',
      'https://localhost:9999/api/example',
      'https://user@localhost:7120/api/example',
    ]) {
      await expectLater(
        transport.send(request(uri: Uri.parse(value))),
        throwsFormatException,
      );
    }

    expect(client.calls, 0);
  });

  test('rejects unsupported paths', () async {
    final client = TestHttpClient((_) async => response('{}'));

    final transport = HttpApiTransport.forTesting(config, client);

    addTearDown(transport.close);

    for (final path in [
      '/hubs/chat',
      '/api',
      '/api/a%2Fb',
      '/api/example#fragment',
    ]) {
      await expectLater(
        transport.send(request(uri: Uri.parse('https://localhost:7120$path'))),
        throwsFormatException,
      );
    }

    expect(client.calls, 0);
  });

  test('does not automatically follow redirect responses', () async {
    final client = TestHttpClient((incoming) async {
      expect(incoming.followRedirects, isFalse);
      expect(incoming.maxRedirects, 0);

      return http.StreamedResponse(
        const Stream.empty(),
        302,
        headers: {'location': 'https://example.invalid'},
      );
    });

    final transport = HttpApiTransport.forTesting(config, client);

    addTearDown(transport.close);

    final result = await transport.send(request());

    expect(result.statusCode, 302);
    expect(client.calls, 1);
  });

  test('signals request abortion on timeout', () async {
    final observedAbort = Completer<void>();

    final client = TestHttpClient((incoming) async {
      final outgoing = incoming as http.AbortableRequest;

      await outgoing.abortTrigger!;

      observedAbort.complete();

      throw StateError('Aborted test request.');
    });

    final transport = HttpApiTransport.forTesting(config, client);

    addTearDown(transport.close);

    await expectLater(
      transport.send(request(timeout: const Duration(milliseconds: 20))),
      throwsA(isA<TimeoutException>()),
    );

    await observedAbort.future.timeout(const Duration(seconds: 1));

    expect(client.calls, 1);
  });

  test('rejects oversized response bodies', () async {
    final client = TestHttpClient(
      (_) async => http.StreamedResponse(
        Stream.value(
          List<int>.filled(HttpApiTransport.maxResponseBytes + 1, 65),
        ),
        200,
      ),
    );

    final transport = HttpApiTransport.forTesting(config, client);

    addTearDown(transport.close);

    await expectLater(transport.send(request()), throwsFormatException);
  });

  test('rejects malformed UTF-8 response bodies', () async {
    final client = TestHttpClient(
      (_) async => http.StreamedResponse(Stream.value([255, 255]), 200),
    );

    final transport = HttpApiTransport.forTesting(config, client);

    addTearDown(transport.close);

    await expectLater(transport.send(request()), throwsFormatException);
  });

  test('close aborts pending work and rejects new requests', () async {
    final client = TestHttpClient((incoming) async {
      final outgoing = incoming as http.AbortableRequest;

      await outgoing.abortTrigger!;

      throw StateError('Closed test request.');
    });

    final transport = HttpApiTransport.forTesting(config, client);

    final pending = transport.send(request());

    final assertion = expectLater(pending, throwsStateError);

    transport.close();
    transport.close();

    await assertion;

    expect(client.closed, isTrue);

    await expectLater(transport.send(request()), throwsStateError);

    expect(client.calls, 1);
  });
}
