import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/domain/entities/traveler.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/conversation.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/chat_message.dart';
import 'package:solomate_flutter/features/connect_me/domain/repositories/chat_repository.dart';
import 'package:solomate_flutter/features/connect_me/domain/value_objects/message_draft.dart';
import 'package:solomate_flutter/features/connect_me/application/use_cases/chat_message_use_cases.dart';

class FakeChatRepository implements ChatRepository {
  FakeChatRepository(this.conversation, this.message);

  final Conversation conversation;
  final ChatMessage message;

  List<Conversation> conversations = [];
  List<ChatMessage> messages = [];

  String? lastTravelerId;
  String? lastConversationId;
  String? lastThroughMessageId;
  MessageDraft? lastDraft;

  int conversationCalls = 0;
  int openCalls = 0;
  int messageCalls = 0;
  int sendCalls = 0;
  int readCalls = 0;

  Object? failure;

  void checkFailure() {
    final error = failure;

    if (error != null) {
      throw error;
    }
  }

  @override
  Future<List<Conversation>> getConversations() async {
    conversationCalls++;
    checkFailure();
    return conversations;
  }

  @override
  Future<Conversation> getOrCreateConversation(String travelerId) async {
    openCalls++;
    checkFailure();

    lastTravelerId = travelerId;

    return conversation;
  }

  @override
  Future<List<ChatMessage>> getMessages(String conversationId) async {
    messageCalls++;
    checkFailure();

    lastConversationId = conversationId;

    return messages;
  }

  @override
  Future<ChatMessage> sendTextMessage({
    required String conversationId,
    required MessageDraft draft,
  }) async {
    sendCalls++;
    checkFailure();

    lastConversationId = conversationId;
    lastDraft = draft;

    return message;
  }

  @override
  Future<void> markConversationAsRead({
    required String conversationId,
    required String throughMessageId,
  }) async {
    readCalls++;
    checkFailure();

    lastConversationId = conversationId;
    lastThroughMessageId = throughMessageId;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

void main() {
  late Traveler traveler;
  late Conversation conversation;
  late ChatMessage message;
  late FakeChatRepository repository;

  setUp(() {
    traveler = Traveler(id: 'traveler-test-id', displayName: 'Test Traveler');

    conversation = Conversation(
      id: 'conversation-test-id',
      traveler: traveler,
      unreadCount: 2,
    );

    message = const ChatMessage(
      id: 'message-test-id',
      conversationId: 'conversation-test-id',
      senderId: 'sender-test-id',
      type: ChatMessageType.text,
      text: 'Hello traveler',
    );

    repository = FakeChatRepository(conversation, message);
  });

  test('retrieves immutable conversations', () async {
    repository.conversations = [conversation];

    final result = await GetConversations(repository)();

    expect(repository.conversationCalls, 1);
    expect(result.single, same(conversation));
    expect(result.single.unreadCount, 2);

    expect(() => result.clear(), throwsUnsupportedError);

    repository.conversations.clear();

    expect(result.length, 1);
  });

  test('preserves empty conversation collections', () async {
    final result = await GetConversations(repository)();

    expect(result, isEmpty);
  });

  test('opens conversation using traveler ID', () async {
    final result = await GetOrCreateConversation(repository)(traveler.id);

    expect(repository.openCalls, 1);
    expect(repository.lastTravelerId, traveler.id);
    expect(result, same(conversation));
  });

  test('retrieves immutable message history', () async {
    repository.messages = [message];

    final result = await GetMessages(repository)(conversation.id);

    expect(repository.messageCalls, 1);

    expect(repository.lastConversationId, conversation.id);

    expect(result.single, same(message));

    expect(() => result.clear(), throwsUnsupportedError);

    repository.messages.clear();

    expect(result.length, 1);
  });

  test('preserves empty message history', () async {
    final result = await GetMessages(repository)(conversation.id);

    expect(result, isEmpty);
  });

  test('sends validated draft without fabricated status', () async {
    final draft = MessageDraft('  Hello traveler  ');

    final result = await SendTextMessage(repository)(
      conversationId: conversation.id,
      draft: draft,
    );

    expect(repository.sendCalls, 1);

    expect(repository.lastConversationId, conversation.id);

    expect(repository.lastDraft?.text, 'Hello traveler');

    expect(result, same(message));
    expect(result.isDelivered, isFalse);
    expect(result.isRead, isFalse);
  });

  test('marks read through selected message ID', () async {
    await MarkConversationAsRead(repository)(
      conversationId: conversation.id,
      throughMessageId: message.id,
    );

    expect(repository.readCalls, 1);

    expect(repository.lastConversationId, conversation.id);

    expect(repository.lastThroughMessageId, message.id);
  });

  test('rejects invalid IDs before repository calls', () async {
    for (final id in ['', '   ', '\n\t']) {
      await expectLater(
        GetOrCreateConversation(repository)(id),
        throwsArgumentError,
      );

      await expectLater(GetMessages(repository)(id), throwsArgumentError);

      await expectLater(
        SendTextMessage(repository)(
          conversationId: id,
          draft: MessageDraft('Hello'),
        ),
        throwsArgumentError,
      );

      await expectLater(
        MarkConversationAsRead(repository)(
          conversationId: id,
          throughMessageId: message.id,
        ),
        throwsArgumentError,
      );

      await expectLater(
        MarkConversationAsRead(repository)(
          conversationId: conversation.id,
          throughMessageId: id,
        ),
        throwsArgumentError,
      );
    }

    expect(repository.openCalls, 0);
    expect(repository.messageCalls, 0);
    expect(repository.sendCalls, 0);
    expect(repository.readCalls, 0);
  });

  test('rejects empty message drafts', () async {
    for (final input in ['', '   ', '\n\t']) {
      await expectLater(
        SendTextMessage(repository)(
          conversationId: conversation.id,
          draft: MessageDraft(input),
        ),
        throwsArgumentError,
      );
    }

    expect(repository.sendCalls, 0);
  });

  test('propagates errors without fake success', () async {
    final error = StateError('Chat unavailable');

    repository.failure = error;

    await expectLater(GetConversations(repository)(), throwsA(same(error)));

    await expectLater(
      GetOrCreateConversation(repository)(traveler.id),
      throwsA(same(error)),
    );

    await expectLater(
      GetMessages(repository)(conversation.id),
      throwsA(same(error)),
    );

    await expectLater(
      SendTextMessage(repository)(
        conversationId: conversation.id,
        draft: MessageDraft('Hello'),
      ),
      throwsA(same(error)),
    );

    await expectLater(
      MarkConversationAsRead(repository)(
        conversationId: conversation.id,
        throughMessageId: message.id,
      ),
      throwsA(same(error)),
    );
  });
}
