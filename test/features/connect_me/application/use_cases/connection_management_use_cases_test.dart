import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/domain/entities/traveler.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/traveler_connection.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/connection_request.dart';
import 'package:solomate_flutter/features/connect_me/domain/repositories/connection_repository.dart';
import 'package:solomate_flutter/features/connect_me/application/use_cases/connection_management_use_cases.dart';

class FakeConnectionManagementRepository implements ConnectionRepository {
  List<TravelerConnection> connections = [];

  String? lastConnectionId;

  int getCalls = 0;
  int removeCalls = 0;

  Object? failure;

  void checkFailure() {
    final error = failure;

    if (error != null) {
      throw error;
    }
  }

  @override
  Future<List<TravelerConnection>> getConnections() async {
    getCalls++;
    checkFailure();

    return connections;
  }

  @override
  Future<void> removeConnection(String connectionId) async {
    removeCalls++;
    checkFailure();

    lastConnectionId = connectionId;

    connections.removeWhere((item) => item.id == connectionId);
  }

  @override
  Future<List<ConnectionRequest>> getReceivedRequests() async {
    throw UnimplementedError();
  }

  @override
  Future<List<ConnectionRequest>> getSentRequests() async {
    throw UnimplementedError();
  }

  @override
  Future<ConnectionRequest> sendRequest({
    required String travelerId,
    String? message,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<TravelerConnection> acceptRequest(String requestId) async {
    throw UnimplementedError();
  }

  @override
  Future<void> declineRequest(String requestId) async {
    throw UnimplementedError();
  }

  @override
  Future<void> cancelRequest(String requestId) async {
    throw UnimplementedError();
  }
}

void main() {
  late Traveler traveler;
  late TravelerConnection connection;
  late FakeConnectionManagementRepository repository;

  setUp(() {
    traveler = Traveler(id: 'traveler-test-id', displayName: 'Test Traveler');

    connection = TravelerConnection(
      id: 'connection-test-id',
      traveler: traveler,
    );

    repository = FakeConnectionManagementRepository();
  });

  group('GetConnections', () {
    test('retrieves existing connections', () async {
      repository.connections = [connection];

      final result = await GetConnections(repository)();

      expect(repository.getCalls, 1);
      expect(result.single, same(connection));
    });

    test('preserves empty connection collections', () async {
      final result = await GetConnections(repository)();

      expect(result, isEmpty);
    });

    test('returned connections are immutable', () async {
      repository.connections = [connection];

      final result = await GetConnections(repository)();

      expect(() => result.clear(), throwsUnsupportedError);

      repository.connections.clear();

      expect(result.single, same(connection));
    });

    test('propagates retrieval errors', () async {
      final error = StateError('Connections unavailable');

      repository.failure = error;

      await expectLater(GetConnections(repository)(), throwsA(same(error)));
    });
  });

  group('RemoveConnection', () {
    test('forwards the unique connection ID', () async {
      repository.connections = [connection];

      await RemoveConnection(repository)(connection.id);

      expect(repository.removeCalls, 1);

      expect(repository.lastConnectionId, connection.id);
    });

    test('removes only the selected connection', () async {
      final otherConnection = TravelerConnection(
        id: 'other-connection-id',
        traveler: Traveler(
          id: 'other-traveler-id',
          displayName: 'Other Traveler',
        ),
      );

      repository.connections = [connection, otherConnection];

      await RemoveConnection(repository)(connection.id);

      final remaining = await GetConnections(repository)();

      expect(remaining.length, 1);
      expect(remaining.single, same(otherConnection));
    });

    test('rejects empty connection identifiers', () async {
      for (final id in ['', '   ', '\n\t']) {
        await expectLater(
          RemoveConnection(repository)(id),
          throwsArgumentError,
        );
      }

      expect(repository.removeCalls, 0);
    });

    test('propagates removal errors', () async {
      repository.connections = [connection];

      final error = StateError('Removal failed');

      repository.failure = error;

      await expectLater(
        RemoveConnection(repository)(connection.id),
        throwsA(same(error)),
      );

      expect(repository.connections.single, same(connection));
    });
  });
}
