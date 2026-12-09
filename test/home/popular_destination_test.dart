import 'package:flutter_test/flutter_test.dart';
import '../../lib/features/home/application/destination_catalog.dart';
import '../../lib/features/home/application/popular_destination.dart';
import '../../lib/features/trip_planning/domain/trip_models.dart';

void main() {
  final valid = <String,Object?>{'placeId':'provider1','name':'Fort','address':'Sri Lanka',
    'latitude':9.66,'longitude':80.02,'rating':4.6,'reviewCount':120};
  const local = Destination(attraction: Attraction(attractionId:'local1',districtId:'d',name:'Fort',latitude:9.66,longitude:80.02),districtName:'Jaffna');
  test('uses real rating and preserves local identity only for unique match', () {
    final place = PopularDestination.decode(valid,[local])!;
    expect(place.rating,4.6); expect(place.reviewCount,120);
    expect(place.catalogue?.id,'local1');
    expect(PopularDestination.decode(valid,[])?.catalogue,isNull);
    expect(PopularDestination.decode(valid,[local,local])?.catalogue,isNull);
  });
  test('rejects absent or invalid review values', () {
    expect(PopularDestination.decode({...valid,'rating':null},[]),isNull);
    expect(PopularDestination.decode({...valid,'reviewCount':0},[]),isNull);
  });
}
