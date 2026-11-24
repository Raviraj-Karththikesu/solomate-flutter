import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/core/realtime/realtime_config.dart';
import 'package:solomate_flutter/core/realtime/realtime_connection.dart';

void main() {
  test('constructs the inspected HTTPS chat hub URL', () {
    final config = RealtimeConfig(ApiConfig('https://localhost:7120'));

    expect(config.chatHubUri.toString(), 'https://localhost:7120/hubs/chat');

    expect(config.chatHubUri.hasQuery, isFalse);
    expect(config.chatHubUri.hasFragment, isFalse);
    expect(config.chatHubUri.userInfo, isEmpty);
  });

  test('preserves a configured secure deployment origin', () {
    final config = RealtimeConfig(ApiConfig('https://api.example.invalid'));

    expect(
      config.chatHubUri.toString(),
      'https://api.example.invalid/hubs/chat',
    );

    expect(config.chatHubUri.port, 443);
  });

  test('inherits strict HTTPS origin validation', () {
    for (final origin in [
      'http://localhost:5237',
      'https://user:password@localhost:7120',
      'https://localhost:7120/api',
      'https://localhost:7120?token=example',
      'https://localhost:7120#fragment',
    ]) {
      expect(() => RealtimeConfig(ApiConfig(origin)), throwsFormatException);
    }
  });

  test('default connection remains unavailable', () {
    const RealtimeConnection connection = DisabledRealtimeConnection();

    expect(connection.state, RealtimeConnectionState.unavailable);
  });

  test('connect fails closed without reporting success', () async {
    const RealtimeConnection connection = DisabledRealtimeConnection();

    for (var attempt = 0; attempt < 2; attempt++) {
      await expectLater(
        connection.connect(),
        throwsA(
          isA<ApiFailure>().having(
            (error) => error.kind,
            'kind',
            ApiErrorKind.unavailable,
          ),
        ),
      );

      expect(connection.state, RealtimeConnectionState.unavailable);
    }
  });

  test('disabled connection emits no false lifecycle events', () async {
    const RealtimeConnection connection = DisabledRealtimeConnection();

    await expectLater(connection.stateChanges, emitsDone);

    await connection.disconnect();
    await connection.disconnect();
    await connection.dispose();
    await connection.dispose();

    expect(connection.state, RealtimeConnectionState.unavailable);

    await expectLater(connection.connect(), throwsA(isA<ApiFailure>()));
  });
}
