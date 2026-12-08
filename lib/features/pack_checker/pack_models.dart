enum PackStatus {
  packed('Packed'),
  withMe('With Me'),
  atStay('At Stay'),
  handover('Handover'),
  inUse('In Use'),
  left('Intentionally left');

  const PackStatus(this.label);
  final String label;
  bool get ready => this == packed || this == withMe;
  bool get resolved => ready || this == left;
}

enum TravelMode {
  stay('At Stay'),
  out('Going Out'),
  checkout('Check Out');

  const TravelMode(this.label);
  final String label;
}

typedef JsonMap = Map<String, dynamic>;

class PackPoint {
  const PackPoint(this.lat, this.lng);
  final double lat, lng;
  JsonMap toJson() => {'lat': lat, 'lng': lng};
  static PackPoint? read(JsonMap? j) => j == null
      ? null
      : PackPoint((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble());
}

const commonItems = <String, String>{
  'Passport': 'Documents',
  'Phone Charger': 'Electronics',
  'Clothes': 'Clothing',
  'Wallet': 'Valuables',
  'Power Bank': 'Electronics',
  'Medicine': 'Health',
  'Camera': 'Electronics',
  'Water Bottle': 'Essentials',
  'Headphones': 'Electronics',
  'Laptop': 'Electronics',
  'Sunglasses': 'Essentials',
  'Travel Documents': 'Documents',
};
const packCategories = [
  'Essentials',
  'Documents',
  'Electronics',
  'Clothing',
  'Valuables',
  'Health',
];

class PackItem {
  PackItem({
    required this.id,
    required this.name,
    required this.updated,
    this.status = PackStatus.inUse,
    this.category = 'Essentials',
    this.quantity = 1,
    this.important = false,
    this.location = 'Location not recorded',
    this.point,
    this.holder,
    this.due,
    this.departed = false,
    this.photo,
  });
  final String id;
  String name, category, location;
  int quantity;
  bool important, departed;
  PackStatus status;
  DateTime updated;
  PackPoint? point;
  String? holder, photo;
  DateTime? due;

  JsonMap toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'quantity': quantity,
    'important': important,
    'departed': departed,
    'status': status.name,
    'updated': updated.toUtc().toIso8601String(),
    'location': location,
    'point': point?.toJson(),
    'holder': holder,
    'due': due?.toUtc().toIso8601String(),
    'photo': photo,
  };
  factory PackItem.read(JsonMap j) => PackItem(
    id: j['id'],
    name: j['name'],
    category: j['category'],
    quantity: j['quantity'],
    important: j['important'],
    departed: j['departed'],
    status: PackStatus.values.byName(j['status']),
    updated: DateTime.parse(j['updated']).toLocal(),
    location: j['location'],
    point: PackPoint.read(j['point']),
    holder: j['holder'],
    due: DateTime.tryParse(j['due'] ?? '')?.toLocal(),
    photo: j['photo'],
  );
}

class PackTrip {
  PackTrip(
    this.items,
    this.checkout, {
    this.mode = TravelMode.stay,
    this.stay = 'Ella Mountain Stay',
    this.stayPoint = const PackPoint(6.8667, 81.0466),
    this.manualPlace = '',
    required this.start,
  });
  final List<PackItem> items;
  TravelMode mode;
  DateTime checkout;
  final DateTime start;
  String stay, manualPlace;
  PackPoint? stayPoint;
  int get ready => items.where((i) => i.status.ready).length;
  int get confirmed => items.where((i) => i.status.resolved).length;
  bool get allSet => items.isNotEmpty && confirmed == items.length;
  bool warning(PackItem i) =>
      !i.status.resolved &&
      (mode == TravelMode.checkout ||
          (i.status == PackStatus.inUse && i.departed));
  bool dueNow(PackItem i, DateTime now) =>
      i.status == PackStatus.handover && !(i.due ?? checkout).isAfter(now);
  factory PackTrip.sample(DateTime day) {
    final trip = PackTrip(
      [],
      DateTime(day.year, day.month, day.day + 3, 11),
      start: day,
    );
    for (final (name, status) in [
      ('Passport', PackStatus.handover),
      ('Phone Charger', PackStatus.atStay),
      ('Clothes', PackStatus.packed),
      ('Wallet', PackStatus.withMe),
      ('Medicine', PackStatus.packed),
    ]) {
      trip.items.add(
        PackItem(
          id: 'sample-${trip.items.length}',
          name: name,
          status: status,
          updated: day,
          important: name == 'Passport',
          category: commonItems[name]!,
          holder: status == PackStatus.handover ? 'Reception' : null,
          location: status == PackStatus.handover
              ? 'Reception'
              : status == PackStatus.atStay
              ? 'Hotel room'
              : 'Ella Mountain Stay',
          point: trip.stayPoint,
        ),
      );
    }
    return trip;
  }
  JsonMap toJson() => {
    'version': 1,
    'mode': mode.name,
    'stay': stay,
    'stayPoint': stayPoint?.toJson(),
    'checkout': checkout.toUtc().toIso8601String(),
    'start': start.toUtc().toIso8601String(),
    'manualPlace': manualPlace,
    'items': items.map((i) => i.toJson()).toList(),
  };
  factory PackTrip.read(JsonMap j) {
    if (j['version'] != 1) {
      throw const FormatException('Unknown packing list version');
    }
    return PackTrip(
      [for (final row in j['items']) PackItem.read(row)],
      DateTime.parse(j['checkout']).toLocal(),
      start: DateTime.parse(j['start']).toLocal(),
      mode: TravelMode.values.byName(j['mode']),
      stay: j['stay'],
      stayPoint: PackPoint.read(j['stayPoint']),
      manualPlace: j['manualPlace'] ?? '',
    );
  }
}
