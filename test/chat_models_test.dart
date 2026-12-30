import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:daoob_app/features/chat/models/chat_message_model.dart';
import 'package:daoob_app/features/chat/models/chat_model.dart';
import 'package:flutter_test/flutter_test.dart';

// Pure model tests (no Firebase connection needed):
//   flutter test test/chat_models_test.dart
void main() {
  group('ChatModel', () {
    final sent = DateTime(2026, 10, 20, 9, 30);
    final chat = ChatModel.fromMap('opportunity_opp1_seekerA', {
      'participantIds': ['seekerA', 'providerB'],
      'seekerId': 'seekerA',
      'providerId': 'providerB',
      'contextType': 'opportunity',
      'contextId': 'opp1',
      'contextTitle': 'تصميم شعار',
      'seekerName': 'سارة',
      'providerName': 'شركة النحل',
      'lastMessageText': 'مرحبًا',
      'lastMessageSenderId': 'seekerA',
      'lastMessageAt': Timestamp.fromDate(sent),
      'unreadCounts': {'seekerA': 0, 'providerB': 2},
      'isClosed': false,
    });

    test('one fixed id per opportunity and Seeker', () {
      expect(
        ChatModel.opportunityChatId(opportunityId: 'opp1', seekerId: 'seekerA'),
        'opportunity_opp1_seekerA',
      );
    });

    test('reads fields', () {
      expect(chat.isOpportunityChat, isTrue);
      expect(chat.contextTitle, 'تصميم شعار');
      expect(chat.lastMessageAt, sent);
      expect(chat.hasMessages, isTrue);
      expect(chat.isClosed, isFalse);
    });

    test('the other participant from each side', () {
      expect(chat.otherParticipantId('seekerA'), 'providerB');
      expect(chat.otherParticipantName('seekerA'), 'شركة النحل');
      expect(chat.otherParticipantId('providerB'), 'seekerA');
      expect(chat.otherParticipantName('providerB'), 'سارة');
    });

    test('participants and unread counts', () {
      expect(chat.isParticipant('seekerA'), isTrue);
      expect(chat.isParticipant('someoneElse'), isFalse);
      expect(chat.unreadFor('providerB'), 2);
      expect(chat.unreadFor('seekerA'), 0);
      expect(chat.lastMessageIsMine('seekerA'), isTrue);
    });

    test('missing or wrong fields do not crash', () {
      final empty = ChatModel.fromMap('x', {
        'participantIds': 'not a list',
        'unreadCounts': 5,
        'lastMessageAt': 'yesterday',
      });
      expect(empty.participantIds, isEmpty);
      expect(empty.unreadCounts, isEmpty);
      expect(empty.lastMessageAt, isNull);
      expect(empty.hasMessages, isFalse);
      expect(empty.sortTime, DateTime.fromMillisecondsSinceEpoch(0));
    });
  });

  group('ChatMessage', () {
    test('reads a text message', () {
      final at = DateTime(2026, 10, 20, 10);
      final message = ChatMessage.fromMap('m1', {
        'senderId': 'seekerA',
        'text': 'أهلًا',
        'type': 'text',
        'createdAt': Timestamp.fromDate(at),
      });
      expect(message.isMine('seekerA'), isTrue);
      expect(message.isMine('providerB'), isFalse);
      expect(message.text, 'أهلًا');
      expect(message.createdAt, at);
      expect(message.isPending, isFalse);
    });

    test('defaults for missing fields', () {
      final message = ChatMessage.fromMap('m2', const {});
      expect(message.senderId, '');
      expect(message.type, ChatMessage.typeText);
      expect(message.createdAt, isNull);
    });
  });
}
