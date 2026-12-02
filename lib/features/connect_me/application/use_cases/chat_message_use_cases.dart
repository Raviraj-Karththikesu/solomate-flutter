import '../../domain/entities/chat_message.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../domain/value_objects/message_draft.dart';

void _requireId(String id, String name) {
  if (id.trim().isEmpty) {
    throw ArgumentError.value(id, name, 'ID cannot be empty.');
  }
}

class GetConversations {
  const GetConversations(this._repository);

  final ChatRepository _repository;

  Future<List<Conversation>> call() async {
    final conversations = await _repository.getConversations();

    return List<Conversation>.unmodifiable(conversations);
  }
}

class GetOrCreateConversation {
  const GetOrCreateConversation(this._repository);

  final ChatRepository _repository;

  Future<Conversation> call(String travelerId) async {
    _requireId(travelerId, 'travelerId');

    return _repository.getOrCreateConversation(travelerId);
  }
}

class GetMessages {
  const GetMessages(this._repository);

  final ChatRepository _repository;

  Future<List<ChatMessage>> call(String conversationId) async {
    _requireId(conversationId, 'conversationId');

    final messages = await _repository.getMessages(conversationId);

    return List<ChatMessage>.unmodifiable(messages);
  }
}

class SendTextMessage {
  const SendTextMessage(this._repository);

  final ChatRepository _repository;

  Future<ChatMessage> call({
    required String conversationId,
    required MessageDraft draft,
  }) async {
    _requireId(conversationId, 'conversationId');

    if (!draft.canSend) {
      throw ArgumentError('Message cannot be empty.');
    }

    return _repository.sendTextMessage(
      conversationId: conversationId,
      draft: draft,
    );
  }
}

class MarkConversationAsRead {
  const MarkConversationAsRead(this._repository);

  final ChatRepository _repository;

  Future<void> call({
    required String conversationId,
    required String throughMessageId,
  }) async {
    _requireId(conversationId, 'conversationId');
    _requireId(throughMessageId, 'throughMessageId');

    await _repository.markConversationAsRead(
      conversationId: conversationId,
      throughMessageId: throughMessageId,
    );
  }
}
