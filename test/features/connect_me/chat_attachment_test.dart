import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/core/network/http_api_transport.dart';
import 'package:solomate_flutter/features/connect_me/infrastructure/connect_me_api_repository.dart';

final class _Server implements ApiTransport {
  ApiRequest? last;

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    last = request;
    final multipart = request.multipart != null;

    return ApiResponse(
      statusCode: multipart ? 201 : 200,
      body: jsonEncode(
        multipart
            ? {
                'attachmentId': 'att-1',
                'originalName': request.multipart!.fileName,
                'mimeType': request.multipart!.contentType,
                'sizeBytes': request.multipart!.bytes.length,
                'status': 'Ready',
              }
            : {
                'messageId': 'm1',
                'connectionId': 'c1',
                'senderId': 'me',
                'clientMessageId': 'cm1',
                'sequence': 3,
                'kind': 'Image',
                'attachments': [
                  {
                    'attachmentId': 'att-1',
                    'originalName': 'pic.png',
                    'mimeType': 'image/png',
                    'sizeBytes': 70,
                    'status': 'Ready',
                  },
                ],
                'sentAt': '2026-12-03T10:00:00Z',
                'isDeleted': false,
                'isForwarded': false,
                'version': 'AAAAAAAAAAE=',
              },
      ),
    );
  }
}

ConnectMeApiRepository _repo(ApiTransport transport) => ConnectMeApiRepository(
  ApiClient(config: ApiConfig('https://localhost:7120'), transport: transport),
);

void main() {
  _pdfDownloadTests();

  test(
    'a photo is uploaded as multipart with its conversation and kind',
    () async {
      final server = _Server();
      final bytes = Uint8List.fromList([137, 80, 78, 71, 1, 2, 3]);

      final attachment = await _repo(server).uploadAttachment(
        connectionId: 'c1',
        kind: 'Image',
        bytes: bytes,
        fileName: 'pic.png',
        contentType: 'image/png',
      );

      final sent = server.last!;
      expect(sent.method, ApiMethod.post);
      expect(sent.uri.path, '/api/v1/connect-me/chat/attachments');
      expect(sent.multipart!.fields, {'connectionId': 'c1', 'kind': 'Image'});
      expect(sent.multipart!.fileField, 'file');
      expect(sent.multipart!.bytes, bytes);
      expect(attachment.id, 'att-1');
      expect(attachment.isImage, isTrue);
      expect(attachment.sizeLabel, '1 KB');
    },
  );

  test(
    'sending the upload carries its id once and a stable message id',
    () async {
      final server = _Server();

      final message = await _repo(server).sendAttachment(
        connectionId: 'c1',
        kind: 'Image',
        attachmentId: 'att-1',
        clientMessageId: 'cm1',
      );

      final body = jsonDecode(server.last!.body!) as Map<String, Object?>;
      expect(body['kind'], 'Image');
      expect(body['attachmentIds'], ['att-1']);
      expect(body['clientMessageId'], 'cm1');
      expect(message.attachments.single.name, 'pic.png');
    },
  );

  test(
    'the HTTP transport really sends multipart/form-data with the file',
    () async {
      late http.BaseRequest seen;
      late String wire;

      final client = MockClient.streaming((request, bodyStream) async {
        seen = request;
        wire = latin1.decode(await bodyStream.expand((c) => c).toList());

        return http.StreamedResponse(
          Stream.value(utf8.encode('{"ok":true}')),
          201,
        );
      });

      final transport = HttpApiTransport.forTesting(
        ApiConfig('https://localhost:7120'),
        client,
      );

      await transport.send(
        ApiRequest(
          method: ApiMethod.post,
          uri: Uri.parse(
            'https://localhost:7120/api/v1/connect-me/chat/attachments',
          ),
          headers: const {'Accept': 'application/json'},
          multipart: ApiMultipart(
            fields: const {'connectionId': 'c1', 'kind': 'Pdf'},
            fileField: 'file',
            fileName: 'doc.pdf',
            contentType: 'application/pdf',
            bytes: Uint8List.fromList(utf8.encode('%PDF-1.4 test')),
          ),
        ),
      );

      expect(seen.headers['content-type'], startsWith('multipart/form-data'));
      expect(wire, contains('name="connectionId"'));
      expect(wire, contains('name="kind"'));
      expect(wire, contains('filename="doc.pdf"'));
      expect(wire, contains('content-type: application/pdf'));
      expect(wire, contains('%PDF-1.4 test'));
    },
  );
}

void _pdfDownloadTests() {
  test('a PDF download keeps its raw bytes and asks for binary', () async {
    final raw = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0xff, 0xfe, 0x00]);
    late http.BaseRequest seen;

    final client = MockClient.streaming((request, bodyStream) async {
      seen = request;

      return http.StreamedResponse(Stream.value(raw), 200);
    });

    final transport = HttpApiTransport.forTesting(
      ApiConfig('https://localhost:7120'),
      client,
    );
    final repo = _repo(transport);

    final bytes = await repo.downloadAttachment('att-9');

    expect(seen.method, 'GET');
    expect(seen.url.path, '/api/v1/connect-me/chat/attachments/att-9');
    expect(bytes, raw);
  });

  test('a missing document is reported as a failure, not as bytes', () async {
    final client = MockClient.streaming(
      (request, bodyStream) async =>
          http.StreamedResponse(Stream.value(utf8.encode('{}')), 404),
    );
    final repo = _repo(
      HttpApiTransport.forTesting(ApiConfig('https://localhost:7120'), client),
    );

    expect(repo.downloadAttachment('x'), throwsA(isA<Object>()));
  });
}
