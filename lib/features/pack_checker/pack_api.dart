import '../../core/errors/api_failure.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_transport.dart';
import 'pack_models.dart';

class RemotePackList {
  const RemotePackList(this.revision, this.trip);
  final int revision;
  final PackTrip? trip;

  factory RemotePackList.read(Object? body) {
    if (body is JsonMap && body['revision'] is int) {
      final revision = body['revision'] as int;
      final json = body['trip'];
      if (revision == 0 && json == null) return const RemotePackList(0, null);
      if (revision > 0 && json is JsonMap) {
        return RemotePackList(revision, PackTrip.read(json));
      }
    }
    throw const ApiFailure(ApiErrorKind.invalidResponse);
  }
}

class PackApi {
  PackApi(this.client, this.isCurrentTraveler);
  final ApiClient client;
  final bool Function() isCurrentTraveler;
  static const path = ['v1', 'me', 'pack-checker'];

  Future<RemotePackList> fetch() => _request(ApiMethod.get);
  Future<RemotePackList> put(int revision, PackTrip trip) =>
      _request(ApiMethod.put, {
        'expectedRevision': revision,
        'trip': trip.toJson(),
        'confirmedLeftItemIds': [
          for (final i in trip.items)
            if (i.status == PackStatus.left) i.id,
        ],
      });
  Future<RemotePackList> _request(ApiMethod method, [JsonMap? body]) async {
    if (!isCurrentTraveler()) throw const ApiFailure(ApiErrorKind.unauthorized);
    final result = await client.request(method, path, body: body);
    if (!isCurrentTraveler()) throw const ApiFailure(ApiErrorKind.unauthorized);
    return RemotePackList.read(result);
  }
}
