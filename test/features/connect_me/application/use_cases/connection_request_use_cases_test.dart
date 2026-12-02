import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/domain/entities/traveler.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/traveler_connection.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/connection_request.dart';
import 'package:solomate_flutter/features/connect_me/domain/repositories/connection_repository.dart';
import 'package:solomate_flutter/features/connect_me/application/use_cases/connection_request_use_cases.dart';

class FakeConnectionRepository implements ConnectionRepository {
  FakeConnectionRepository(this.traveler);

  final Traveler traveler;

  List<ConnectionRequest> received = [];
  List<ConnectionRequest> sent = [];

  String? lastTravelerId;
  String? lastRequestId;
  String? lastMessage;

  int sendCalls = 0;
  int acceptCalls = 0;
  int declineCalls = 0;
  int cancelCalls = 0;

  Object? failure;

  void checkFailure() {
    final error = failure;

    if (error != null) {
      throw error;
    }
  }

  @override
  Future<List<ConnectionRequest>> getReceivedRequests() async {
    checkFailure();
    return received;
  }

  @override
  Future<List<ConnectionRequest>> getSentRequests() async {
    checkFailure();
    return sent;
  }

  @override
  Future<ConnectionRequest> sendRequest({
    required String travelerId,
    String? message,
  }) async {
    sendCalls++;
    checkFailure();

    lastTravelerId = travelerId;
    lastMessage = message;

    return ConnectionRequest(
      id: 'sent-request-id',
      traveler: traveler,
      direction: ConnectionRequestDirection.sent,
      status: ConnectionRequestStatus.pending,
      message: message,
    );
  }

  @override
  Future<TravelerConnection> acceptRequest(String requestId) async {
    acceptCalls++;
    checkFailure();

    lastRequestId = requestId;

    return TravelerConnection(id: 'connection-test-id', traveler: traveler);
  }

  @override
  Future<void> declineRequest(String requestId) async {
    declineCalls++;
    checkFailure();
    lastRequestId = requestId;
  }

  @override
  Future<void> cancelRequest(String requestId) async {
    cancelCalls++;
    checkFailure();
    lastRequestId = requestId;
  }

  @override
  Future<List<TravelerConnection>> getConnections() async {
    throw UnimplementedError();
  }

  @override
  Future<void> removeConnection(String connectionId) async {
    throw UnimplementedError();
  }
}

void main() {
  late Traveler traveler;
  late FakeConnectionRepository repository;

  setUp(() {
    traveler = Traveler(id: 'traveler-test-id', displayName: 'Test Traveler');

    repository = FakeConnectionRepository(traveler);
  });

  ConnectionRequest request(
    ConnectionRequestDirection direction, {
    ConnectionRequestStatus status = ConnectionRequestStatus.pending,
    String id = 'request-test-id',
  }) {
    return ConnectionRequest(
      id: id,
      traveler: traveler,
      direction: direction,
      status: status,
    );
  }

  test('received requests preserve received direction', () async {
    final received = request(ConnectionRequestDirection.received);

    repository.received = [received, request(ConnectionRequestDirection.sent)];

    final result = await GetReceivedRequests(repository)();

    expect(result.single, same(received));

    expect(() => result.clear(), throwsUnsupportedError);
  });

  test('sent requests preserve sent direction', () async {
    final sent = request(ConnectionRequestDirection.sent);

    repository.sent = [sent, request(ConnectionRequestDirection.received)];

    final result = await GetSentRequests(repository)();

    expect(result.single, same(sent));

    expect(() => result.clear(), throwsUnsupportedError);
  });

  test('empty request collections remain empty', () async {
    expect(await GetReceivedRequests(repository)(), isEmpty);

    expect(await GetSentRequests(repository)(), isEmpty);
  });

  test('sends request using traveler ID', () async {
    final result = await SendConnectionRequest(repository)(
      travelerId: traveler.id,
      message: '  Hello traveler  ',
    );

    expect(repository.sendCalls, 1);
    expect(repository.lastTravelerId, traveler.id);
    expect(repository.lastMessage, 'Hello traveler');
    expect(result.isSent, isTrue);
    expect(result.isPending, isTrue);
  });

  test('empty optional message becomes null', () async {
    await SendConnectionRequest(repository)(
      travelerId: traveler.id,
      message: '   ',
    );

    expect(repository.lastMessage, isNull);
  });

  test('rejects invalid traveler ID before sending', () async {
    await expectLater(
      SendConnectionRequest(repository)(travelerId: '   '),
      throwsArgumentError,
    );

    expect(repository.sendCalls, 0);
  });

  test('accepts pending received request', () async {
    final item = request(ConnectionRequestDirection.received);

    final result = await AcceptConnectionRequest(repository)(item);

    expect(repository.acceptCalls, 1);
    expect(repository.lastRequestId, item.id);
    expect(result.id, 'connection-test-id');
  });

  test('declines pending received request', () async {
    final item = request(ConnectionRequestDirection.received);

    await DeclineConnectionRequest(repository)(item);

    expect(repository.declineCalls, 1);
    expect(repository.lastRequestId, item.id);
  });

  test('cancels pending sent request', () async {
    final item = request(ConnectionRequestDirection.sent);

    await CancelConnectionRequest(repository)(item);

    expect(repository.cancelCalls, 1);
    expect(repository.lastRequestId, item.id);
  });

  test('rejects actions with incorrect direction', () async {
    final sent = request(ConnectionRequestDirection.sent);

    final received = request(ConnectionRequestDirection.received);

    await expectLater(
      AcceptConnectionRequest(repository)(sent),
      throwsStateError,
    );

    await expectLater(
      DeclineConnectionRequest(repository)(sent),
      throwsStateError,
    );

    await expectLater(
      CancelConnectionRequest(repository)(received),
      throwsStateError,
    );

    expect(repository.acceptCalls, 0);
    expect(repository.declineCalls, 0);
    expect(repository.cancelCalls, 0);
  });

  test('rejects actions on resolved or unknown requests', () async {
    for (final status in ConnectionRequestStatus.values) {
      if (status == ConnectionRequestStatus.pending) {
        continue;
      }

      final received = request(
        ConnectionRequestDirection.received,
        status: status,
      );

      final sent = request(ConnectionRequestDirection.sent, status: status);

      await expectLater(
        AcceptConnectionRequest(repository)(received),
        throwsStateError,
      );

      await expectLater(
        DeclineConnectionRequest(repository)(received),
        throwsStateError,
      );

      await expectLater(
        CancelConnectionRequest(repository)(sent),
        throwsStateError,
      );
    }

    expect(repository.acceptCalls, 0);
    expect(repository.declineCalls, 0);
    expect(repository.cancelCalls, 0);
  });

  test('rejects missing request identifiers', () async {
    final received = request(ConnectionRequestDirection.received, id: '');

    final sent = request(ConnectionRequestDirection.sent, id: '   ');

    await expectLater(
      AcceptConnectionRequest(repository)(received),
      throwsArgumentError,
    );

    await expectLater(
      DeclineConnectionRequest(repository)(received),
      throwsArgumentError,
    );

    await expectLater(
      CancelConnectionRequest(repository)(sent),
      throwsArgumentError,
    );

    expect(repository.acceptCalls, 0);
    expect(repository.declineCalls, 0);
    expect(repository.cancelCalls, 0);
  });

  test('propagates repository errors without fake success', () async {
    final error = StateError('Repository unavailable');

    repository.failure = error;

    final received = request(ConnectionRequestDirection.received);

    final sent = request(ConnectionRequestDirection.sent);

    await expectLater(GetReceivedRequests(repository)(), throwsA(same(error)));

    await expectLater(GetSentRequests(repository)(), throwsA(same(error)));

    await expectLater(
      SendConnectionRequest(repository)(travelerId: traveler.id),
      throwsA(same(error)),
    );

    await expectLater(
      AcceptConnectionRequest(repository)(received),
      throwsA(same(error)),
    );

    await expectLater(
      DeclineConnectionRequest(repository)(received),
      throwsA(same(error)),
    );

    await expectLater(
      CancelConnectionRequest(repository)(sent),
      throwsA(same(error)),
    );
  });
}
