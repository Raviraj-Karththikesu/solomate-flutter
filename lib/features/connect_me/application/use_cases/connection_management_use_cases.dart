import '../../domain/entities/traveler_connection.dart';
import '../../domain/repositories/connection_repository.dart';

class GetConnections {
  const GetConnections(this._repository);

  final ConnectionRepository _repository;

  Future<List<TravelerConnection>> call() async {
    final connections = await _repository.getConnections();

    return List<TravelerConnection>.unmodifiable(connections);
  }
}

class RemoveConnection {
  const RemoveConnection(this._repository);

  final ConnectionRepository _repository;

  Future<void> call(String connectionId) async {
    if (connectionId.trim().isEmpty) {
      throw ArgumentError.value(
        connectionId,
        'connectionId',
        'Connection ID cannot be empty.',
      );
    }

    await _repository.removeConnection(connectionId);
  }
}
