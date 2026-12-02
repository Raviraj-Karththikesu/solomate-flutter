import 'traveler.dart';

class TravelerConnection {
  const TravelerConnection({
    required this.id,
    required this.traveler,
    this.connectedAt,
  });

  final String id;
  final Traveler traveler;
  final DateTime? connectedAt;
}
