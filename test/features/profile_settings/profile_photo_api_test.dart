import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/shared/widgets/profile_photo_avatar.dart';

class _Transport implements ApiTransport {
  final requests = <ApiRequest>[];
  ApiResponse response = const ApiResponse(statusCode: 204, body: '');
  @override
  Future<ApiResponse> send(ApiRequest request) async {
    requests.add(request);
    return response;
  }
}

void main() {
  test('photo routes use the configured API origin and encode only the selected bytes', () async {
    final transport = _Transport();
    final api = ProfilePhotoApi(ApiClient(config: ApiConfig('https://localhost:7120'), transport: transport));
    await api.upload(Uint8List.fromList([1, 2, 3]));
    expect(transport.requests.single.method, ApiMethod.put);
    expect(transport.requests.single.uri.path, '/api/v1/me/profile/photo');
    expect(jsonDecode(transport.requests.single.body!), {'base64': 'AQID'});
    await api.remove();
    expect(transport.requests.last.method, ApiMethod.delete);
    expect(await api.load(), isNull);
    transport.response = const ApiResponse(statusCode: 200, body: '{"base64":"AQID"}');
    expect(await api.load(travelerId: 'test-id'), [1, 2, 3]);
    expect(transport.requests.last.uri.path, '/api/v1/me/profile/photo/test-id');
  });
  test('oversized uploads never reach the network', () async {
    final transport = _Transport();
    final api = ProfilePhotoApi(ApiClient(config: ApiConfig('https://localhost:7120'), transport: transport));
    await expectLater(api.upload(Uint8List(ProfilePhotoApi.maxBytes + 1)), throwsFormatException);
    expect(transport.requests, isEmpty);
  });
}
