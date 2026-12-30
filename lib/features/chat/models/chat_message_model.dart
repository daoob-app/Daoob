import 'package:cloud_firestore/cloud_firestore.dart';

/// One message in `chats/{chatId}/messages/{messageId}`:
///   senderId  -- the signed-in user who sent it (never chosen by the UI)
///   text      -- the message text (trimmed, 1 to [maxLength] characters)
///   type      -- 'text', or 'revision' (a revision request the Provider
///                sent from the review screen, shown as a card)
///   createdAt -- server time
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    this.type = typeText,
    this.imageId = '',
    this.createdAt,
    this.isPending = false,
  });

  static const String typeText = 'text';
  static const String typeRevision = 'revision';
  static const String typeImage = 'image';
  static const String imageText = '📷 صورة';
  static const int maxLength = 1000;

  final String id;
  final String senderId;
  final String text;
  final String type;
  final String imageId;

  /// Server time. While a just-sent message is still on its way, this is
  /// the device's clock, so it already shows in the right place.
  final DateTime? createdAt;

  /// True until the server has confirmed the message (e.g. show a small
  /// clock instead of the time).
  final bool isPending;

  bool isMine(String uid) => senderId == uid;

  bool get isRevision => type == typeRevision;
  bool get isImage => type == typeImage && imageId.isNotEmpty;
  factory ChatMessage.fromMap(
    String id,
    Map<String, dynamic> map, {
    bool isPending = false,
  }) {
    final createdAt = map['createdAt'];
    return ChatMessage(
      id: id,
      senderId: map['senderId'] is String ? map['senderId'] as String : '',
      text: map['text'] is String ? map['text'] as String : '',
      type: map['type'] is String ? map['type'] as String : typeText,
      imageId: map['imageId'] is String ? map['imageId'] as String : '',
      createdAt: createdAt is Timestamp ? createdAt.toDate() : null,
      isPending: isPending,
    );
  }

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final pending = doc.metadata.hasPendingWrites;
    final message = ChatMessage.fromMap(
      doc.id,
      doc.data() ?? const {},
      isPending: pending,
    );
    // Server time reads as null until the server has it.
    if (message.createdAt != null || !pending) return message;
    return ChatMessage(
      id: message.id,
      senderId: message.senderId,
      text: message.text,
      type: message.type,
      imageId: message.imageId,
      createdAt: DateTime.now(),
      isPending: true,
    );
  }
}
