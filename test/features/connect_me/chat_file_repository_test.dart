import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/connect_me/infrastructure/connect_me_api_repository.dart';

class _Transport implements ApiTransport {
  final requests = <ApiRequest>[];
  @override
  Future<ApiResponse> send(ApiRequest request) async {
    requests.add(request);
    if (request.binaryResponse) {
      return ApiResponse(statusCode: 200, body: '', bodyBytes: Uint8List.fromList([1,2,3]), contentType: 'application/pdf');
    }
    if (request.uri.path.endsWith('/attachments')) {
      return const ApiResponse(statusCode: 201, body: '{"attachmentId":"11111111-1111-4111-8111-111111111111","originalName":"test.pdf","mimeType":"application/pdf"}');
    }
    return const ApiResponse(statusCode: 200, body: '{"messageId":"m","connectionId":"c","senderId":"s","sequence":1,"kind":"Pdf","attachments":[{"attachmentId":"11111111-1111-4111-8111-111111111111","originalName":"test.pdf","mimeType":"application/pdf"}]}');
  }
}

void main() {
  test('upload, send and retrieve an attachment through protected API routes', () async {
    final transport = _Transport();
    final repo = ConnectMeApiRepository(ApiClient(config: ApiConfig('https://localhost:7120'), transport: transport));
    const connection = '22222222-2222-4222-8222-222222222222';
    final file = await repo.uploadFile(connection, 'test.pdf', Uint8List.fromList([1,2,3]));
    expect(transport.requests.first.headers['Content-Type'], startsWith('multipart/form-data; boundary='));
    expect(utf8.decode(transport.requests.first.bodyBytes!), contains('filename="test.pdf"'));
    final message = await repo.sendFile(connection, file, '33333333-3333-4333-8333-333333333333');
    expect(message.files.single.id, file.id);
    expect(jsonDecode(transport.requests[1].body!)['attachmentIds'], [file.id]);
    expect(await repo.downloadFile(file), [1,2,3]);
    expect(transport.requests.last.binaryResponse, isTrue);
  });
}
