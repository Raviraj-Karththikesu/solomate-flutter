import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/domain/entities/traveler.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/conversation.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/traveler_connection.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/connection_request.dart';
import 'package:solomate_flutter/features/connect_me/domain/value_objects/connect_me_counts.dart';
import 'package:solomate_flutter/features/connect_me/domain/value_objects/message_draft.dart';

void main() {
  final traveler = Traveler(
    id: 'traveler-test-id',
    displayName: 'Test Traveler',
  );

  ConnectionRequest request(
    String id,
    ConnectionRequestDirection direction,
    ConnectionRequestStatus status,
  ) {
    return ConnectionRequest(
      id: id,
      traveler: traveler,
      direction: direction,
      status: status,
    );
  }

  group('ConnectMeCounts', () {
    test('empty collections produce zero counts', () {
      final counts = ConnectMeCounts.fromCollections(
        conversations: [],
        connections: [],
        requests: [],
      );

      expect(counts.unreadMessages, 0);
      expect(counts.connections, 0);
      expect(counts.pendingReceivedRequests, 0);
    });

    test('chat count sums unread messages', () {
      final counts = ConnectMeCounts.fromCollections(
        conversations: [
          Conversation(id: 'chat-1', traveler: traveler, unreadCount: 3),
          Conversation(id: 'chat-2', traveler: traveler, unreadCount: 5),
          Conversation(id: 'chat-3', traveler: traveler),
        ],
        connections: [],
        requests: [],
      );

      expect(counts.unreadMessages, 8);
    });

    test('counts existing connections', () {
      final counts = ConnectMeCounts.fromCollections(
        conversations: [],
        connections: [
          TravelerConnection(id: 'connection-1', traveler: traveler),
          TravelerConnection(id: 'connection-2', traveler: traveler),
        ],
        requests: [],
      );

      expect(counts.connections, 2);
    });

    test('counts only pending received requests', () {
      final counts = ConnectMeCounts.fromCollections(
        conversations: [],
        connections: [],
        requests: [
          request(
            'request-1',
            ConnectionRequestDirection.received,
            ConnectionRequestStatus.pending,
          ),
          request(
            'request-2',
            ConnectionRequestDirection.sent,
            ConnectionRequestStatus.pending,
          ),
          request(
            'request-3',
            ConnectionRequestDirection.received,
            ConnectionRequestStatus.accepted,
          ),
          request(
            'request-4',
            ConnectionRequestDirection.received,
            ConnectionRequestStatus.declined,
          ),
        ],
      );

      expect(counts.pendingReceivedRequests, 1);
    });

    test('acceptance changes derived counts correctly', () {
      final before = ConnectMeCounts.fromCollections(
        conversations: [],
        connections: [],
        requests: [
          request(
            'request-1',
            ConnectionRequestDirection.received,
            ConnectionRequestStatus.pending,
          ),
        ],
      );

      final after = ConnectMeCounts.fromCollections(
        conversations: [],
        connections: [
          TravelerConnection(id: 'connection-1', traveler: traveler),
        ],
        requests: [
          request(
            'request-1',
            ConnectionRequestDirection.received,
            ConnectionRequestStatus.accepted,
          ),
        ],
      );

      expect(before.pendingReceivedRequests, 1);
      expect(before.connections, 0);

      expect(after.pendingReceivedRequests, 0);
      expect(after.connections, 1);
    });

    test('rejects negative counts', () {
      for (final values in [
        [-1, 0, 0],
        [0, -1, 0],
        [0, 0, -1],
      ]) {
        expect(
          () => ConnectMeCounts(
            unreadMessages: values[0],
            connections: values[1],
            pendingReceivedRequests: values[2],
          ),
          throwsArgumentError,
        );
      }
    });

    test('preserves actual counts above 99', () {
      final counts = ConnectMeCounts(
        unreadMessages: 150,
        connections: 110,
        pendingReceivedRequests: 105,
      );

      expect(counts.unreadMessages, 150);
      expect(counts.connections, 110);
      expect(counts.pendingReceivedRequests, 105);
    });
  });

  group('MessageDraft', () {
    test('empty input cannot be sent', () {
      final draft = MessageDraft('');

      expect(draft.isEmpty, isTrue);
      expect(draft.canSend, isFalse);
    });

    test('whitespace-only input cannot be sent', () {
      final draft = MessageDraft('   \n\t  ');

      expect(draft.isEmpty, isTrue);
      expect(draft.canSend, isFalse);
    });

    test('valid message can be sent', () {
      final draft = MessageDraft('Hello traveler');

      expect(draft.canSend, isTrue);
      expect(draft.isEmpty, isFalse);
      expect(draft.text, 'Hello traveler');
    });

    test('removes surrounding whitespace', () {
      final draft = MessageDraft('  Hello traveler  ');

      expect(draft.text, 'Hello traveler');
    });

    test('preserves internal message formatting', () {
      final draft = MessageDraft('Hello\nHow are you?');

      expect(draft.text, 'Hello\nHow are you?');
    });

    test('supports Unicode messages', () {
      final draft = MessageDraft('வணக்கம்');

      expect(draft.canSend, isTrue);
      expect(draft.text, 'வணக்கம்');
    });
  });
}
