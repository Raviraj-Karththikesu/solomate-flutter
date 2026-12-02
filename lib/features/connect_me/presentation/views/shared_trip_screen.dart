import 'package:flutter/material.dart';

import '../../domain/connect_models.dart';

/// A trip plan a connection shared in a chat, shown read-only inside SoloMate.
/// It is a snapshot taken when it was sent: no notes, no editing.
class SharedTripScreen extends StatelessWidget {
  const SharedTripScreen({super.key, required this.trip, this.sharedBy});

  final SharedTrip trip;
  final String? sharedBy;

  static const _forest = Color(0xFF073F2C);
  static const _cream = Color(0xFFFAF8F1);

  String _time(DateTime? at) {
    if (at == null) return '';
    final local = at.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');

    return '$hour:$minute ${local.hour < 12 ? 'AM' : 'PM'}';
  }

  @override
  Widget build(BuildContext context) {
    final places = trip.placeCount;

    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        title: const Text('Shared trip plan'),
        backgroundColor: _cream,
        foregroundColor: _forest,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            trip.title,
            style: const TextStyle(
              color: _forest,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (trip.districtName != null) trip.districtName!,
              trip.dates,
              '$places ${places == 1 ? 'place' : 'places'}',
            ].join(' · '),
            style: const TextStyle(color: Color(0xFF53645A), fontSize: 14),
          ),
          if (sharedBy != null) ...[
            const SizedBox(height: 4),
            Text(
              'Shared by $sharedBy. This is a read-only copy.',
              style: const TextStyle(color: Color(0xFF53645A), fontSize: 13),
            ),
          ],
          const SizedBox(height: 16),
          if (trip.days.isEmpty) const Text('No places have been planned yet.'),
          for (final day in trip.days) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 6),
              child: Text(
                'Day ${day.dayNumber} · ${day.date}',
                style: const TextStyle(
                  color: _forest,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (day.places.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('No places on this day.'),
              ),
            for (var i = 0; i < day.places.length; i++)
              Card(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFFEDE8DD)),
                ),
                child: ListTile(
                  key: Key('shared_place_${day.dayNumber}_$i'),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFE8F3E7),
                    foregroundColor: _forest,
                    child: Text('${i + 1}'),
                  ),
                  title: Text(
                    day.places[i].name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    [
                      if (day.places[i].arrival != null)
                        _time(day.places[i].arrival),
                      '${day.places[i].visitMinutes} min',
                    ].join(' · '),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
