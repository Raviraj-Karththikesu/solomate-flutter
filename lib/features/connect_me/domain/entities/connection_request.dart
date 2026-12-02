import 'traveler.dart';

enum ConnectionRequestDirection { received, sent }

enum ConnectionRequestStatus { pending, accepted, declined, cancelled, unknown }

class ConnectionRequest {
  const ConnectionRequest({
    required this.id,
    required this.traveler,
    required this.direction,
    required this.status,
    this.createdAt,
    this.respondedAt,
    this.message,
  });

  final String id;
  final Traveler traveler;
  final ConnectionRequestDirection direction;
  final ConnectionRequestStatus status;

  final DateTime? createdAt;
  final DateTime? respondedAt;
  final String? message;

  bool get isPending => status == ConnectionRequestStatus.pending;

  bool get isReceived => direction == ConnectionRequestDirection.received;

  bool get isSent => direction == ConnectionRequestDirection.sent;

  bool get canAccept => isPending && isReceived;

  bool get canDecline => isPending && isReceived;

  bool get canCancel => isPending && isSent;
}
