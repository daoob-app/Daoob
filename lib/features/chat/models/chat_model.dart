import 'package:cloud_firestore/cloud_firestore.dart';

/// One conversation between a Seeker and a Provider about one context
/// (an opportunity today; a consultation once consultations exist).
///
/// Stored in `chats/{chatId}`. The id is fixed per participants and
/// context -- see [opportunityChatId] -- so the same pair can never end
/// up with two conversations about the same opportunity.
///
/// Fields:
///   participantIds      -- [seekerId, providerId] (for "my chats" queries)
///   seekerId, providerId
///   contextType         -- 'opportunity' (or 'consultation' later)
///   contextId           -- the opportunity id
///   contextTitle        -- the opportunity title, for the chats list
///   seekerName, providerName, seekerAvatar, providerAvatar
///                       -- copied once when the chat is created, so the
///                          list can show them without extra reads
///   lastMessageText, lastMessageSenderId, lastMessageAt
///   unreadCounts        -- { uid: number of messages they haven't read }
///   isClosed            -- true while the conversation is read-only
///   closedReason        -- why: 'submitted' (a version is waiting for
///                          review; it opens again on a revision request),
///                          'disputed' (the Admin is reviewing a dispute;
///                          it opens again if the dispute is rejected)
///                          or 'finished' (approved / failed: for good).
///                          Empty while open.
///   createdAt, updatedAt -- server time
class ChatModel {
  const ChatModel({
    required this.id,
    required this.participantIds,
    required this.seekerId,
    required this.providerId,
    required this.contextType,
    required this.contextId,
    this.contextTitle = '',
    this.seekerName = '',
    this.providerName = '',
    this.seekerAvatar = '',
    this.providerAvatar = '',
    this.lastMessageText = '',
    this.lastMessageSenderId = '',
    this.lastMessageAt,
    this.unreadCounts = const {},
    this.isClosed = false,
    this.closedReason = '',
    this.createdAt,
    this.updatedAt,
  });

  static const String collection = 'chats';
  static const String messagesCollection = 'messages';
  static const String imagesCollection = 'images';
  static const String originalsCollection = 'originals';
  static const String contextOpportunity = 'opportunity';
  static const String contextConsultation = 'consultation';

  /// Closed while a delivered version waits for the Provider.
  static const String closedSubmitted = 'submitted';

  /// Closed for good (the work was approved, or the deadline passed).
  static const String closedFinished = 'finished';

  /// Closed while an Admin reviews the Seeker's dispute of a revision
  /// request, so the two sides don't argue it out meanwhile.
  static const String closedDisputed = 'disputed';

  final String id;
  final List<String> participantIds;
  final String seekerId;
  final String providerId;
  final String contextType;
  final String contextId;
  final String contextTitle;
  final String seekerName;
  final String providerName;
  final String seekerAvatar;
  final String providerAvatar;
  final String lastMessageText;
  final String lastMessageSenderId;
  final DateTime? lastMessageAt;
  final Map<String, int> unreadCounts;
  final bool isClosed;
  final String closedReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// The one id for a Seeker's conversation about an opportunity -- the
  /// same idea as application ids (`{opportunityId}_{seekerId}`).
  static String opportunityChatId({
    required String opportunityId,
    required String seekerId,
  }) => '${contextOpportunity}_${opportunityId}_$seekerId';

  factory ChatModel.fromMap(String id, Map<String, dynamic> map) {
    String read(String key) {
      final value = map[key];
      return value is String ? value : '';
    }

    DateTime? readTime(String key) {
      final value = map[key];
      return value is Timestamp ? value.toDate() : null;
    }

    final rawParticipants = map['participantIds'];
    final rawUnread = map['unreadCounts'];

    return ChatModel(
      id: id,
      participantIds: rawParticipants is List
          ? rawParticipants.whereType<String>().toList()
          : const [],
      seekerId: read('seekerId'),
      providerId: read('providerId'),
      contextType: read('contextType'),
      contextId: read('contextId'),
      contextTitle: read('contextTitle'),
      seekerName: read('seekerName'),
      providerName: read('providerName'),
      seekerAvatar: read('seekerAvatar'),
      providerAvatar: read('providerAvatar'),
      lastMessageText: read('lastMessageText'),
      lastMessageSenderId: read('lastMessageSenderId'),
      lastMessageAt: readTime('lastMessageAt'),
      unreadCounts: rawUnread is Map
          ? {
              for (final entry in rawUnread.entries)
                if (entry.key is String && entry.value is num)
                  entry.key as String: (entry.value as num).toInt(),
            }
          : const {},
      isClosed: map['isClosed'] == true,
      closedReason: read('closedReason'),
      createdAt: readTime('createdAt'),
      updatedAt: readTime('updatedAt'),
    );
  }

  /// Reads a chat document. While a write from this device is still on
  /// its way, server timestamps read as null; the device's clock is used
  /// for them meanwhile, so the chats list keeps its order.
  factory ChatModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final chat = ChatModel.fromMap(doc.id, doc.data() ?? const {});
    if (!doc.metadata.hasPendingWrites) return chat;
    final now = DateTime.now();
    return chat._withTimes(
      lastMessageAt: chat.hasMessages ? (chat.lastMessageAt ?? now) : null,
      createdAt: chat.createdAt ?? now,
      updatedAt: chat.updatedAt ?? now,
    );
  }

  ChatModel _withTimes({
    DateTime? lastMessageAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChatModel(
      id: id,
      participantIds: participantIds,
      seekerId: seekerId,
      providerId: providerId,
      contextType: contextType,
      contextId: contextId,
      contextTitle: contextTitle,
      seekerName: seekerName,
      providerName: providerName,
      seekerAvatar: seekerAvatar,
      providerAvatar: providerAvatar,
      lastMessageText: lastMessageText,
      lastMessageSenderId: lastMessageSenderId,
      lastMessageAt: lastMessageAt,
      unreadCounts: unreadCounts,
      isClosed: isClosed,
      closedReason: closedReason,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  /// This chat as read-only (used right after it is closed, before the
  /// stream brings the saved version).
  ChatModel markedClosed() {
    return ChatModel(
      id: id,
      participantIds: participantIds,
      seekerId: seekerId,
      providerId: providerId,
      contextType: contextType,
      contextId: contextId,
      contextTitle: contextTitle,
      seekerName: seekerName,
      providerName: providerName,
      seekerAvatar: seekerAvatar,
      providerAvatar: providerAvatar,
      lastMessageText: lastMessageText,
      lastMessageSenderId: lastMessageSenderId,
      lastMessageAt: lastMessageAt,
      unreadCounts: unreadCounts,
      isClosed: true,
      closedReason: closedFinished,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  /// The application this opportunity chat belongs to
  /// (`applications/{opportunityId}_{seekerId}`).
  String get applicationId => '${contextId}_$seekerId';

  bool get isOpportunityChat => contextType == contextOpportunity;

  /// Closed for good (approved or failed). A chat closed only while a
  /// version waits for review is not finished: it opens again if a
  /// revision is asked for. Chats closed before closedReason existed
  /// were closed by an approval.
  bool get isFinished =>
      isClosed &&
      closedReason != closedSubmitted &&
      closedReason != closedDisputed;

  /// Closed only until the Provider decides on the delivered version.
  bool get isWaitingReview => isClosed && closedReason == closedSubmitted;

  /// Closed only until the Admin decides on the dispute.
  bool get isWaitingDispute => isClosed && closedReason == closedDisputed;
  bool get hasMessages => lastMessageText.isNotEmpty;

  /// Used to order the chats list: newest activity first.
  DateTime get sortTime =>
      lastMessageAt ?? updatedAt ?? createdAt ??
      DateTime.fromMillisecondsSinceEpoch(0);

  bool isSeeker(String uid) => uid == seekerId;
  bool isParticipant(String uid) => participantIds.contains(uid);

  /// The other person in the conversation, seen from [myUid].
  String otherParticipantId(String myUid) =>
      myUid == seekerId ? providerId : seekerId;

  String otherParticipantName(String myUid) =>
      myUid == seekerId ? providerName : seekerName;

  String otherParticipantAvatar(String myUid) =>
      myUid == seekerId ? providerAvatar : seekerAvatar;

  /// How many messages [uid] hasn't read yet (for the unread badge).
  int unreadFor(String uid) => unreadCounts[uid] ?? 0;

  /// Whether the last message was sent by [uid] (e.g. to prefix «أنت:»).
  bool lastMessageIsMine(String uid) => lastMessageSenderId == uid;
}
