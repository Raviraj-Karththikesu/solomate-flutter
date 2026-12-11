import '../../../core/errors/api_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_transport.dart';
import '../../../shared/api/json_reader.dart';
import '../domain/local_lens_models.dart';

/// Local Lens over the shared protected [ApiClient] (traveler role, read-only).
final class LocalLensApiRepository {
  const LocalLensApiRepository(this._api);

  final ApiClient _api;

  Future<List<LocalLensCategory>> categories() async {
    final body = await _api.request(ApiMethod.get, const [
      'v1',
      'local-lens',
      'categories',
    ]);

    return Json.listOf(
      body,
      (json) => LocalLensCategory(
        slug: Json.string(json, 'slug'),
        name: Json.string(json, 'name'),
      ),
    );
  }

  Future<LocalLensPage> listings({
    String? categorySlug,
    String? search,
    int page = 1,
    int pageSize = 20,
    String? attractionId,
    double? latitude,
    double? longitude,
    double? radiusKm,
  }) async {
    final query = <String, String>{
      if (attractionId != null && attractionId.isNotEmpty)
        'attractionId': attractionId,
      'page': '$page',
      'pageSize': '$pageSize',
      if (categorySlug != null && categorySlug.isNotEmpty)
        'category': categorySlug,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (latitude != null && longitude != null) ...{
        'latitude': '$latitude',
        'longitude': '$longitude',
        'radiusKm': ?radiusKm?.toString(),
      },
    };

    final json = Json.map(
      await _api.request(ApiMethod.get, const [
        'v1',
        'local-lens',
        'listings',
      ], query: query),
    );

    return LocalLensPage(
      items: Json.listOf(json['items'], _listing),
      page: Json.integer(json, 'page', fallback: page),
      pageSize: Json.integer(json, 'pageSize', fallback: pageSize),
      total: Json.integer(json, 'total'),
    );
  }

  Future<LocalLensListing> listing(String id) async => _listing(
    Json.map(
      await _api.request(ApiMethod.get, ['v1', 'local-lens', 'listings', id]),
    ),
  );

  static LocalLensListing _listing(Map<String, Object?> json) =>
      LocalLensListing(
        id: Json.string(json, 'listingId'),
        title: Json.string(json, 'title'),
        description: Json.stringOrNull(json, 'description'),
        listingType: Json.text(json, 'listingType'),
        categoryName: Json.text(json, 'categoryName'),
        categorySlug: Json.text(json, 'categorySlug'),
        businessName: Json.text(json, 'businessName'),
        locationLabel: Json.stringOrNull(json, 'locationLabel'),
        priceMin: Json.number(json, 'priceMin'),
        priceMax: Json.number(json, 'priceMax'),
        currencyCode: Json.stringOrNull(json, 'currencyCode'),
        attractionId: Json.stringOrNull(json, 'attractionId'),
        imageMediaId: Json.stringOrNull(json, 'imageMediaId'),
        latitude: Json.number(json, 'latitude'),
        longitude: Json.number(json, 'longitude'),
        mediaIds: [
          if (json['mediaIds'] case final List<Object?> ids)
            for (final id in ids)
              if (id is String && id.isNotEmpty) id,
        ],
        distanceKm: Json.number(json, 'distanceKm'),
      );

  /// Opens (or reopens) a chat with the business behind a published service.
  /// Messages then use the normal Connect Me chat with the returned ids.
  Future<ProviderChatStart> startChat(String listingId) async {
    final body = await _api.request(ApiMethod.post, [
      'v1',
      'local-lens',
      'listings',
      listingId,
      'chat',
    ]);
    if (body is! Map<String, Object?>) {
      throw const ApiFailure(ApiErrorKind.invalidResponse);
    }
    return ProviderChatStart(
      connectionId: Json.string(body, 'connectionId'),
      chatUserId: Json.string(body, 'chatUserId'),
      displayName: Json.string(body, 'displayName'),
    );
  }
}
