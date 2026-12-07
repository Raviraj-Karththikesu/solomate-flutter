import '../../domain/entities/connection_request.dart';
import '../../domain/entities/traveler_connection.dart';
import '../../domain/repositories/connection_repository.dart';

void _requireId(String id, String name) {
  if (id.trim().isEmpty) {
    throw ArgumentError.value(id, name, 'ID cannot be empty.');
  }
}

class GetReceivedRequests {
  const GetReceivedRequests(this._repository);

  final ConnectionRepository _repository;

  Future<List<ConnectionRequest>> call() async {
    final requests = await _repository.getReceivedRequests();

    return List<ConnectionRequest>.unmodifiable(
      requests.where((item) => item.isReceived),
    );
  }
}

class GetSentRequests {
  const GetSentRequests(this._repository);

  final ConnectionRepository _repository;

  Future<List<ConnectionRequest>> call() async {
    final requests = await _repository.getSentRequests();

    return List<ConnectionRequest>.unmodifiable(
      requests.where((item) => item.isSent),
    );
  }
}

class SendConnectionRequest {
  const SendConnectionRequest(this._repository);

  final ConnectionRepository _repository;

  Future<ConnectionRequest> call({
    required String travelerId,
    String? message,
  }) async {
    _requireId(travelerId, 'travelerId');

    final normalizedMessage = message?.trim();

    return _repository.sendRequest(
      travelerId: travelerId,
      message: normalizedMessage == null || normalizedMessage.isEmpty
          ? null
          : normalizedMessage,
    );
  }
}

class AcceptConnectionRequest {
  const AcceptConnectionRequest(this._repository);

  final ConnectionRepository _repository;

  Future<TravelerConnection> call(ConnectionRequest request) async {
    _requireId(request.id, 'requestId');

    if (!request.canAccept) {
      throw StateError('Only pending received requests can be accepted.');
    }

    return _repository.acceptRequest(request.id);
  }
}

class DeclineConnectionRequest {
  const DeclineConnectionRequest(this._repository);

  final ConnectionRepository _repository;

  Future<void> call(ConnectionRequest request) async {
    _requireId(request.id, 'requestId');

    if (!request.canDecline) {
      throw StateError('Only pending received requests can be declined.');
    }

    await _repository.declineRequest(request.id);
  }
}

class CancelConnectionRequest {
  const CancelConnectionRequest(this._repository);

  final ConnectionRepository _repository;

  Future<void> call(ConnectionRequest request) async {
    _requireId(request.id, 'requestId');

    if (!request.canCancel) {
      throw StateError('Only pending sent requests can be cancelled.');
    }

    await _repository.cancelRequest(request.id);
  }
}
