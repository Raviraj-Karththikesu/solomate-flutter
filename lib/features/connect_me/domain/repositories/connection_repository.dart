import '../entities/connection_request.dart';
import '../entities/traveler_connection.dart';

abstract interface class ConnectionRepository {
  Future<List<TravelerConnection>> getConnections();

  Future<List<ConnectionRequest>> getReceivedRequests();

  Future<List<ConnectionRequest>> getSentRequests();

  Future<ConnectionRequest> sendRequest({
    required String travelerId,
    String? message,
  });

  Future<TravelerConnection> acceptRequest(String requestId);

  Future<void> declineRequest(String requestId);

  Future<void> cancelRequest(String requestId);

  Future<void> removeConnection(String connectionId);
}
