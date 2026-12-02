import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/domain/entities/message_attachment.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/connect_me_notification.dart';

void main() {
  group('MessageAttachment', () {
    test('preserves image attachment information', () {
      final attachment = MessageAttachment(
        id: 'attachment-test-id',
        type: MessageAttachmentType.image,
        fileName: 'travel.png',
        mimeType: 'image/png',
        sizeInBytes: 2048,
        contentReference: 'test-reference',
      );

      expect(attachment.fileName, 'travel.png');
      expect(attachment.mimeType, 'image/png');
      expect(attachment.sizeInBytes, 2048);
      expect(attachment.hasFileReference, isTrue);
    });

    test('preserves document information', () {
      final attachment = MessageAttachment(
        id: 'document-test-id',
        type: MessageAttachmentType.document,
        fileName: 'itinerary.pdf',
        contentReference: 'document-reference',
      );

      expect(attachment.hasFileReference, isTrue);
      expect(attachment.fileName, 'itinerary.pdf');
    });

    test('preserves valid coordinates', () {
      final attachment = MessageAttachment(
        id: 'location-test-id',
        type: MessageAttachmentType.location,
        latitude: 9.6,
        longitude: 80.0,
      );

      expect(attachment.hasLocation, isTrue);
    });

    test('preserves contact information', () {
      final attachment = MessageAttachment(
        id: 'contact-test-id',
        type: MessageAttachmentType.contact,
        contactName: 'Test Contact',
        contactPhone: 'test-phone',
      );

      expect(attachment.contactName, 'Test Contact');
      expect(attachment.contactPhone, 'test-phone');
    });

    test('rejects negative attachment size', () {
      expect(
        () => MessageAttachment(
          id: 'test-id',
          type: MessageAttachmentType.document,
          sizeInBytes: -1,
        ),
        throwsArgumentError,
      );
    });

    test('rejects incomplete coordinates', () {
      expect(
        () => MessageAttachment(
          id: 'test-id',
          type: MessageAttachmentType.location,
          latitude: 9.6,
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid latitude', () {
      expect(
        () => MessageAttachment(
          id: 'test-id',
          type: MessageAttachmentType.location,
          latitude: 91,
          longitude: 80,
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid longitude', () {
      expect(
        () => MessageAttachment(
          id: 'test-id',
          type: MessageAttachmentType.location,
          latitude: 9,
          longitude: 181,
        ),
        throwsArgumentError,
      );
    });

    test('rejects non-finite coordinates', () {
      expect(
        () => MessageAttachment(
          id: 'test-id',
          type: MessageAttachmentType.location,
          latitude: double.nan,
          longitude: 80,
        ),
        throwsArgumentError,
      );
    });

    test('does not fabricate missing attachment data', () {
      final attachment = MessageAttachment(
        id: 'test-id',
        type: MessageAttachmentType.image,
      );

      expect(attachment.fileName, isNull);
      expect(attachment.contentReference, isNull);
      expect(attachment.hasFileReference, isFalse);
      expect(attachment.hasLocation, isFalse);
    });
  });

  group('ConnectMeNotification', () {
    test('preserves notification identity and type', () {
      const notification = ConnectMeNotification(
        id: 'notification-test-id',
        type: ConnectMeNotificationType.connectionRequest,
        relatedRequestId: 'request-test-id',
      );

      expect(notification.id, 'notification-test-id');
      expect(notification.type, ConnectMeNotificationType.connectionRequest);
      expect(notification.relatedRequestId, 'request-test-id');
    });

    test('notification without read timestamp is unread', () {
      const notification = ConnectMeNotification(
        id: 'test-id',
        type: ConnectMeNotificationType.newMessage,
      );

      expect(notification.isRead, isFalse);
      expect(notification.isUnread, isTrue);
    });

    test('notification with read timestamp is read', () {
      final notification = ConnectMeNotification(
        id: 'test-id',
        type: ConnectMeNotificationType.newMessage,
        readAt: DateTime.utc(2026, 12, 1),
      );

      expect(notification.isRead, isTrue);
      expect(notification.isUnread, isFalse);
    });

    test('preserves conversation relationship', () {
      const notification = ConnectMeNotification(
        id: 'test-id',
        type: ConnectMeNotificationType.newMessage,
        relatedConversationId: 'conversation-test-id',
      );

      expect(notification.relatedConversationId, 'conversation-test-id');
    });

    test('does not fabricate missing notification details', () {
      const notification = ConnectMeNotification(
        id: 'test-id',
        type: ConnectMeNotificationType.unknown,
      );

      expect(notification.createdAt, isNull);
      expect(notification.title, isNull);
      expect(notification.body, isNull);
      expect(notification.relatedTravelerId, isNull);
    });
  });
}
