import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/domain/entities/traveler.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/traveler_connection.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/connection_request.dart';

void main() {
  final traveler = Traveler(
    id: 'traveler-test-id',
    displayName: 'Test Traveler',
  );

  ConnectionRequest request(
    ConnectionRequestDirection direction,
    ConnectionRequestStatus status,
  ) {
    return ConnectionRequest(
      id: 'request-test-id',
      traveler: traveler,
      direction: direction,
      status: status,
    );
  }

  group('TravelerConnection', () {
    test('preserves connection and traveler identity', () {
      final connectedAt = DateTime.utc(2026, 12, 1);

      final connection = TravelerConnection(
        id: 'connection-test-id',
        traveler: traveler,
        connectedAt: connectedAt,
      );

      expect(connection.id, 'connection-test-id');
      expect(connection.traveler, same(traveler));
      expect(connection.connectedAt, connectedAt);
    });

    test('does not fabricate connection timestamp', () {
      final connection = TravelerConnection(
        id: 'connection-test-id',
        traveler: traveler,
      );

      expect(connection.connectedAt, isNull);
    });
  });

  group('ConnectionRequest', () {
    test('received pending request permits accept and decline', () {
      final item = request(
        ConnectionRequestDirection.received,
        ConnectionRequestStatus.pending,
      );

      expect(item.isPending, isTrue);
      expect(item.isReceived, isTrue);
      expect(item.canAccept, isTrue);
      expect(item.canDecline, isTrue);
      expect(item.canCancel, isFalse);
    });

    test('sent pending request permits cancellation only', () {
      final item = request(
        ConnectionRequestDirection.sent,
        ConnectionRequestStatus.pending,
      );

      expect(item.isSent, isTrue);
      expect(item.canAccept, isFalse);
      expect(item.canDecline, isFalse);
      expect(item.canCancel, isTrue);
    });

    for (final status in [
      ConnectionRequestStatus.accepted,
      ConnectionRequestStatus.declined,
      ConnectionRequestStatus.cancelled,
      ConnectionRequestStatus.unknown,
    ]) {
      test('$status does not permit pending request actions', () {
        for (final direction in ConnectionRequestDirection.values) {
          final item = request(direction, status);

          expect(item.isPending, isFalse);
          expect(item.canAccept, isFalse);
          expect(item.canDecline, isFalse);
          expect(item.canCancel, isFalse);
        }
      });
    }

    test('does not fabricate missing request information', () {
      final item = request(
        ConnectionRequestDirection.received,
        ConnectionRequestStatus.pending,
      );

      expect(item.createdAt, isNull);
      expect(item.respondedAt, isNull);
      expect(item.message, isNull);
    });
  });
}
