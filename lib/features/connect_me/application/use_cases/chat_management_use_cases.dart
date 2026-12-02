import '../../domain/entities/chat_message.dart';
import '../../domain/entities/message_attachment.dart';
import '../../domain/repositories/chat_repository.dart';

void _requireId(String id, String name) {
  if (id.trim().isEmpty) {
    throw ArgumentError.value(id, name, 'ID cannot be empty.');
  }
}

class SendAttachment {
  const SendAttachment(this._repository);

  final ChatRepository _repository;

  Future<ChatMessage> call({
    required String conversationId,
    required MessageAttachment attachment,
  }) async {
    _requireId(conversationId, 'conversationId');
    _requireId(attachment.id, 'attachmentId');

    final valid = switch (attachment.type) {
      MessageAttachmentType.image ||
      MessageAttachmentType.document => attachment.hasFileReference,
      MessageAttachmentType.location => attachment.hasLocation,
      MessageAttachmentType.contact =>
        attachment.contactPhone?.trim().isNotEmpty ?? false,
      MessageAttachmentType.unknown => false,
    };

    if (!valid) {
      throw ArgumentError(
        'Attachment information is incomplete or unsupported.',
      );
    }

    return _repository.sendAttachment(
      conversationId: conversationId,
      attachment: attachment,
    );
  }
}

class GetSharedAttachments {
  const GetSharedAttachments(this._repository);

  final ChatRepository _repository;

  Future<List<MessageAttachment>> call(String conversationId) async {
    _requireId(conversationId, 'conversationId');

    final attachments = await _repository.getSharedAttachments(conversationId);

    return List<MessageAttachment>.unmodifiable(attachments);
  }
}

class SetConversationMuted {
  const SetConversationMuted(this._repository);

  final ChatRepository _repository;

  Future<void> call({
    required String conversationId,
    required bool muted,
  }) async {
    _requireId(conversationId, 'conversationId');

    await _repository.setMuted(conversationId: conversationId, muted: muted);
  }
}

class ClearConversation {
  const ClearConversation(this._repository);

  final ChatRepository _repository;

  Future<void> call(String conversationId) async {
    _requireId(conversationId, 'conversationId');

    await _repository.clearConversation(conversationId);
  }
}

class DeleteConversation {
  const DeleteConversation(this._repository);

  final ChatRepository _repository;

  Future<void> call(String conversationId) async {
    _requireId(conversationId, 'conversationId');

    await _repository.deleteConversation(conversationId);
  }
}

class BlockTraveler {
  const BlockTraveler(this._repository);

  final ChatRepository _repository;

  Future<void> call(String travelerId) async {
    _requireId(travelerId, 'travelerId');

    await _repository.blockTraveler(travelerId);
  }
}

class ReportTraveler {
  const ReportTraveler(this._repository);

  final ChatRepository _repository;

  Future<void> call({
    required String travelerId,
    required String reason,
    String? conversationId,
  }) async {
    _requireId(travelerId, 'travelerId');

    if (conversationId != null) {
      _requireId(conversationId, 'conversationId');
    }

    final normalizedReason = reason.trim();

    if (normalizedReason.isEmpty) {
      throw ArgumentError('Report reason cannot be empty.');
    }

    await _repository.reportTraveler(
      travelerId: travelerId,
      reason: normalizedReason,
      conversationId: conversationId,
    );
  }
}
