import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/domain/entities/chat_message.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/message_attachment.dart';
import 'package:solomate_flutter/features/connect_me/domain/repositories/chat_repository.dart';
import 'package:solomate_flutter/features/connect_me/application/use_cases/chat_management_use_cases.dart';

class FakeChatManagementRepository implements ChatRepository {
  final List<String> calls = [];

  List<MessageAttachment> attachments = [];

  MessageAttachment? lastAttachment;

  String? lastConversationId;
  String? lastTravelerId;
  String? lastReason;

  bool? muted;

  Object? failure;

  void record(String action) {
    calls.add(action);

    final error = failure;

    if (error != null) {
      throw error;
    }
  }

  @override
  Future<ChatMessage> sendAttachment({
    required String conversationId,
    required MessageAttachment attachment,
  }) async {
    record('sendAttachment');

    lastConversationId = conversationId;
    lastAttachment = attachment;

    return ChatMessage(
      id: 'message-test-id',
      conversationId: conversationId,
      senderId: 'sender-test-id',
      type: ChatMessageType.unknown,
    );
  }

  @override
  Future<List<MessageAttachment>> getSharedAttachments(
    String conversationId,
  ) async {
    record('getSharedAttachments');

    lastConversationId = conversationId;

    return attachments;
  }

  @override
  Future<void> setMuted({
    required String conversationId,
    required bool muted,
  }) async {
    record('setMuted');

    lastConversationId = conversationId;
    this.muted = muted;
  }

  @override
  Future<void> clearConversation(String conversationId) async {
    record('clearConversation');
    lastConversationId = conversationId;
  }

  @override
  Future<void> deleteConversation(String conversationId) async {
    record('deleteConversation');
    lastConversationId = conversationId;
  }

  @override
  Future<void> blockTraveler(String travelerId) async {
    record('blockTraveler');
    lastTravelerId = travelerId;
  }

  @override
  Future<void> reportTraveler({
    required String travelerId,
    required String reason,
    String? conversationId,
  }) async {
    record('reportTraveler');

    lastTravelerId = travelerId;
    lastReason = reason;
    lastConversationId = conversationId;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

void main() {
  const conversationId = 'conversation-test-id';
  const travelerId = 'traveler-test-id';

  late FakeChatManagementRepository repository;
  late MessageAttachment image;

  setUp(() {
    repository = FakeChatManagementRepository();

    image = MessageAttachment(
      id: 'image-test-id',
      type: MessageAttachmentType.image,
      contentReference: 'test-reference',
    );
  });

  test('forwards supported attachment types', () async {
    final attachments = [
      image,
      MessageAttachment(
        id: 'document-id',
        type: MessageAttachmentType.document,
        contentReference: 'document-reference',
      ),
      MessageAttachment(
        id: 'location-id',
        type: MessageAttachmentType.location,
        latitude: 9.6,
        longitude: 80,
      ),
      MessageAttachment(
        id: 'contact-id',
        type: MessageAttachmentType.contact,
        contactPhone: 'test-contact',
      ),
    ];

    for (final attachment in attachments) {
      final result = await SendAttachment(repository)(
        conversationId: conversationId,
        attachment: attachment,
      );

      expect(repository.lastAttachment, same(attachment));

      expect(repository.lastConversationId, conversationId);

      expect(result.isDelivered, isFalse);
      expect(result.isRead, isFalse);
    }

    expect(repository.calls.length, 4);
  });

  test('rejects incomplete or unsupported attachments', () async {
    for (final type in MessageAttachmentType.values) {
      final attachment = MessageAttachment(
        id: 'incomplete-attachment-id',
        type: type,
      );

      await expectLater(
        SendAttachment(repository)(
          conversationId: conversationId,
          attachment: attachment,
        ),
        throwsArgumentError,
      );
    }

    expect(repository.calls, isEmpty);
  });

  test('retrieves immutable shared attachments', () async {
    repository.attachments = [image];

    final result = await GetSharedAttachments(repository)(conversationId);

    expect(result.single, same(image));

    expect(() => result.clear(), throwsUnsupportedError);

    repository.attachments.clear();

    expect(result.length, 1);

    expect(await GetSharedAttachments(repository)(conversationId), isEmpty);
  });

  test('forwards mute and unmute operations', () async {
    for (final muted in [true, false]) {
      await SetConversationMuted(repository)(
        conversationId: conversationId,
        muted: muted,
      );

      expect(repository.muted, muted);

      expect(repository.lastConversationId, conversationId);
    }

    expect(repository.calls, ['setMuted', 'setMuted']);
  });

  test('clear and delete remain distinct operations', () async {
    await ClearConversation(repository)(conversationId);

    expect(repository.lastConversationId, conversationId);

    await DeleteConversation(repository)(conversationId);

    expect(repository.calls, ['clearConversation', 'deleteConversation']);
  });

  test('blocks by unique traveler ID', () async {
    await BlockTraveler(repository)(travelerId);

    expect(repository.lastTravelerId, travelerId);
    expect(repository.calls, ['blockTraveler']);
  });

  test('reports traveler with normalized reason', () async {
    await ReportTraveler(repository)(
      travelerId: travelerId,
      conversationId: conversationId,
      reason: '  Test report reason  ',
    );

    expect(repository.lastTravelerId, travelerId);
    expect(repository.lastConversationId, conversationId);
    expect(repository.lastReason, 'Test report reason');

    await ReportTraveler(repository)(
      travelerId: travelerId,
      reason: 'Another test reason',
    );

    expect(repository.lastConversationId, isNull);
  });

  test('rejects invalid IDs before repository calls', () async {
    for (final id in ['', '   ', '\n\t']) {
      await expectLater(
        SendAttachment(repository)(conversationId: id, attachment: image),
        throwsArgumentError,
      );

      await expectLater(
        SendAttachment(repository)(
          conversationId: conversationId,
          attachment: MessageAttachment(
            id: id,
            type: MessageAttachmentType.image,
            contentReference: 'test-reference',
          ),
        ),
        throwsArgumentError,
      );

      await expectLater(
        GetSharedAttachments(repository)(id),
        throwsArgumentError,
      );

      await expectLater(
        SetConversationMuted(repository)(conversationId: id, muted: true),
        throwsArgumentError,
      );

      await expectLater(ClearConversation(repository)(id), throwsArgumentError);

      await expectLater(
        DeleteConversation(repository)(id),
        throwsArgumentError,
      );

      await expectLater(BlockTraveler(repository)(id), throwsArgumentError);

      await expectLater(
        ReportTraveler(repository)(travelerId: id, reason: 'Test reason'),
        throwsArgumentError,
      );

      await expectLater(
        ReportTraveler(repository)(
          travelerId: travelerId,
          conversationId: id,
          reason: 'Test reason',
        ),
        throwsArgumentError,
      );
    }

    expect(repository.calls, isEmpty);
  });

  test('rejects empty report reasons', () async {
    for (final reason in ['', '   ', '\n\t']) {
      await expectLater(
        ReportTraveler(repository)(travelerId: travelerId, reason: reason),
        throwsArgumentError,
      );
    }

    expect(repository.calls, isEmpty);
  });

  test('propagates failures without fabricated success', () async {
    final error = StateError('Operation unavailable');

    repository.failure = error;

    await expectLater(
      SendAttachment(repository)(
        conversationId: conversationId,
        attachment: image,
      ),
      throwsA(same(error)),
    );

    await expectLater(
      GetSharedAttachments(repository)(conversationId),
      throwsA(same(error)),
    );

    await expectLater(
      SetConversationMuted(repository)(
        conversationId: conversationId,
        muted: true,
      ),
      throwsA(same(error)),
    );

    await expectLater(
      ClearConversation(repository)(conversationId),
      throwsA(same(error)),
    );

    await expectLater(
      DeleteConversation(repository)(conversationId),
      throwsA(same(error)),
    );

    await expectLater(
      BlockTraveler(repository)(travelerId),
      throwsA(same(error)),
    );

    await expectLater(
      ReportTraveler(repository)(travelerId: travelerId, reason: 'Test reason'),
      throwsA(same(error)),
    );

    expect(repository.muted, isNull);
    expect(repository.lastAttachment, isNull);
  });
}
