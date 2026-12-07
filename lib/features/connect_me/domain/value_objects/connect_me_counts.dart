import '../entities/connection_request.dart';
import '../entities/conversation.dart';
import '../entities/traveler_connection.dart';

class ConnectMeCounts {
  ConnectMeCounts({
    required this.unreadMessages,
    required this.connections,
    required this.pendingReceivedRequests,
  }) {
    if (unreadMessages < 0 || connections < 0 || pendingReceivedRequests < 0) {
      throw ArgumentError('Counts cannot be negative.');
    }
  }

  factory ConnectMeCounts.fromCollections({
    required Iterable<Conversation> conversations,
    required Iterable<TravelerConnection> connections,
    required Iterable<ConnectionRequest> requests,
  }) {
    return ConnectMeCounts(
      unreadMessages: conversations.fold<int>(
        0,
        (total, item) => total + item.unreadCount,
      ),
      connections: connections.length,
      pendingReceivedRequests: requests
          .where((item) => item.isPending && item.isReceived)
          .length,
    );
  }

  final int unreadMessages;
  final int connections;
  final int pendingReceivedRequests;
}
