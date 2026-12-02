import '../entities/chat_message.dart';
import '../entities/conversation.dart';
import '../entities/message_attachment.dart';
import '../value_objects/message_draft.dart';

abstract interface class ChatRepository {
  Future<List<Conversation>> getConversations();

  Future<Conversation> getOrCreateConversation(String travelerId);

  Future<List<ChatMessage>> getMessages(String conversationId);

  Future<ChatMessage> sendTextMessage({
    required String conversationId,
    required MessageDraft draft,
  });

  Future<ChatMessage> sendAttachment({
    required String conversationId,
    required MessageAttachment attachment,
  });

  Future<List<MessageAttachment>> getSharedAttachments(String conversationId);

  Future<void> markConversationAsRead({
    required String conversationId,
    required String throughMessageId,
  });

  Future<void> setMuted({required String conversationId, required bool muted});

  Future<void> clearConversation(String conversationId);

  Future<void> deleteConversation(String conversationId);

  Future<void> blockTraveler(String travelerId);

  Future<void> reportTraveler({
    required String travelerId,
    required String reason,
    String? conversationId,
  });
}
