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
    if (request.binary) {
      return ApiResponse(statusCode: 200, body: '', bytes: Uint8List.fromList([1,2,3]));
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
    final file = await repo.uploadAttachment(connectionId: connection, kind: 'Pdf', bytes: Uint8List.fromList([1,2,3]), fileName: 'test.pdf', contentType: 'application/pdf');
    expect(transport.requests.first.multipart!.fileName, 'test.pdf');
    expect(transport.requests.first.multipart!.fields, {'connectionId': connection, 'kind': 'Pdf'});
    expect(transport.requests.first.multipart!.bytes, [1,2,3]);
    final message = await repo.sendAttachment(connectionId: connection, kind: 'Pdf', attachmentId: file.id, clientMessageId: '33333333-3333-4333-8333-333333333333');
    expect(message.attachments.single.id, file.id);
    expect(jsonDecode(transport.requests[1].body!)['attachmentIds'], [file.id]);
    expect(await repo.downloadAttachment(file.id), [1,2,3]);
    expect(transport.requests.last.binary, isTrue);
  });
}
