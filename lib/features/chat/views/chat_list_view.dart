import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/count_text.dart';
import '../../../core/widgets/segmented_tabs.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../services/chat_service.dart';
import '../../auth/landing/honeycomb_background.dart';
import '../chat_navigation.dart';
import '../models/chat_model.dart';

/// «الرسائل» -- the signed-in user's conversations (task #18), for both
/// the Seeker and the Provider: النشطة / المنتهية tabs, and for each
/// conversation the other person's name, the last message, its time
/// and the unread count. Live: a new message moves its conversation to
/// the top without refreshing.
///
/// Used as the «الرسائل» tab of both navigation screens.
class ChatListView extends StatefulWidget {
  const ChatListView({super.key});

  @override
  State<ChatListView> createState() => _ChatListViewState();
}

class _ChatListViewState extends State<ChatListView> {
  static const Color _sheetColor = Color(0xFFF5F9FF);

  final ChatService _chatService = ChatService();

  late Stream<List<ChatModel>> _chats;

  /// false = النشطة, true = المنتهية.
  bool _showClosed = false;

  /// Conversations already checked this session for an approved work
  /// (see ChatService.syncClosedState), so each is checked once.
  final Set<String> _checkedForClosing = {};

  @override
  void initState() {
    super.initState();
    _chats = _chatService.watchMyChats();
  }

  void _retry() {
    setState(() => _chats = _chatService.watchMyChats());
  }

  /// Active conversations whose work was approved meanwhile are closed
  /// here; the stream then moves them to «المنتهية» by itself.
  void _closeFinished(List<ChatModel> chats) {
    for (final chat in chats) {
      if (chat.isFinished || !_checkedForClosing.add(chat.id)) continue;
      unawaited(_chatService.syncClosedState(chat));
    }
  }

  Future<void> _open(ChatModel chat) {
    return ChatNavigation.openConversation(
      context,
      chat,
      service: _chatService,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _sheetColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: false,
        toolbarHeight: 76,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primaryBlue,
        flexibleSpace: const Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.primaryBlue,
                    Color(0xFF8CCBFF),
                    Color(0xFFC9E4FF),
                  ],
                  stops: [0.0, 0.65, 1.0],
                ),
              ),
            ),
            HoneycombBackground(enterDelay: Duration.zero),
          ],
        ),
        title: Text(
          'الرسائل',
          style: AppTextStyles.heading.copyWith(
            color: AppColors.white,
            fontSize: 28,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(24),
          child: Container(
            height: 24,
            decoration: const BoxDecoration(
              color: _sheetColor,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
          ),
        ),
      ),
      body: StreamBuilder<List<ChatModel>>(
        stream: _chats,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final error = snapshot.error;
            return StateMessageView(
              imageAsset: 'assets/images/character/bee_looking_at_screen.png',
              title: 'تعذر تحميل المحادثات',
              message: error is ChatException
                  ? error.message
                  : ChatMessages.unexpected,
              onRetry: _retry,
            );
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final all = snapshot.data!;
          _closeFinished(all);

          if (all.isEmpty) {
            return const StateMessageView(
              imageAsset: 'assets/images/character/bee_holding_phone.png',
              title: 'لا توجد محادثات بعد',
              message: 'تبدأ المحادثة بعد قبول الطلب على فرصة، وتظهر هنا.',
            );
          }

          final chats = all.where((c) => c.isFinished == _showClosed).toList();
          final uid = _chatService.currentUserId ?? '';

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedTabs<bool>(
                      tabs: const [
                        SegmentedTab(value: false, label: 'النشطة'),
                        SegmentedTab(value: true, label: 'المنتهية'),
                      ],
                      selected: _showClosed,
                      onChanged: (value) =>
                          setState(() => _showClosed = value),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'عدد النتائج: ${CountText.digits(chats.length)}',
                      style: AppTextStyles.captionSemiBold,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: chats.isEmpty
                    ? StateMessageView(
                        imageAsset:
                            'assets/images/character/bee_holding_phone.png',
                        title: _showClosed
                            ? 'لا توجد محادثات منتهية'
                            : 'لا توجد محادثات نشطة',
                        message: _showClosed
                            ? 'تنتقل المحادثة إلى هنا بعد اعتماد العمل.'
                            : 'المحادثات المنتهية في تبويب «المنتهية».',
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                        itemCount: chats.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final chat = chats[index];
                          return _ChatCard(
                            chat: chat,
                            myUid: uid,
                            onTap: () => _open(chat),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One conversation: avatar, name, time, last message, unread badge.
/// No opportunity line under the name (approved Mockup A).
class _ChatCard extends StatelessWidget {
  const _ChatCard({
    required this.chat,
    required this.myUid,
    required this.onTap,
  });

  final ChatModel chat;
  final String myUid;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = chat.otherParticipantName(myUid).trim();
    final displayName = name.isEmpty ? 'مستخدم' : name;
    final unread = chat.unreadFor(myUid);
    final hasUnread = unread > 0;
    final time = chat.lastMessageAt ?? chat.createdAt;

    final String preview;
    if (!chat.hasMessages) {
      preview = 'لا توجد رسائل بعد';
    } else if (chat.lastMessageIsMine(myUid)) {
      preview = 'أنت: ${chat.lastMessageText}';
    } else {
      preview = chat.lastMessageText;
    }

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          child: Row(
            children: [
              _Avatar(
                name: displayName,
                asset: chat.otherParticipantAvatar(myUid),
                colorSeed: chat.otherParticipantId(myUid),
                userId: chat.otherParticipantId(myUid),
                isProvider: chat.isSeeker(myUid),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            displayName,
                            style: AppTextStyles.labelBold,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (time != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            ChatTimeFormat.listTime(time),
                            style: hasUnread
                                ? AppTextStyles.captionBold.copyWith(
                                    color: AppColors.primaryBlue,
                                  )
                                : AppTextStyles.caption,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: hasUnread
                                ? AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textBrown,
                                    fontWeight: FontWeight.w700,
                                  )
                                : AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.grey,
                                  ),
                          ),
                        ),
                        if (hasUnread) ...[
                          const SizedBox(width: 8),
                          Container(
                            constraints: const BoxConstraints(minWidth: 22),
                            height: 22,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlue,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Text(
                              unread > 99 ? '99+' : CountText.digits(unread),
                              style: AppTextStyles.captionBold.copyWith(
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The person's avatar picture when there is one, otherwise the first
/// letter of their name on a soft colour.
class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.name,
    required this.asset,
    required this.colorSeed,
    required this.userId,
    required this.isProvider,
  });

  final String name;

  /// The picture saved on the chat when it was created (may be old or
  /// empty); the current one is read from the person's profile.
  final String asset;
  final String colorSeed;
  final String userId;
  final bool isProvider;

  static const double _size = 50;

  static const List<(Color, Color)> _palette = [
    (AppColors.backgroundBlue, Color(0xFF1F7FD6)),
    (Color(0xFFFDEBC8), Color(0xFF8A5A00)),
    (Color(0xFFFBE1D6), Color(0xFFA4502A)),
  ];

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: ChatService().avatarOf(userId, isProvider: isProvider),
      initialData: asset,
      builder: (context, snapshot) {
        final current = snapshot.data ?? '';
        return _picture(current.isEmpty ? asset : current);
      },
    );
  }

  Widget _picture(String asset) {
    final colors = _palette[colorSeed.hashCode.abs() % _palette.length];
    final initial = name.isEmpty ? '؟' : name.characters.first;

    final letter = Center(
      child: Text(
        initial,
        style: AppTextStyles.subheadingBold.copyWith(color: colors.$2),
      ),
    );

    return Container(
      width: _size,
      height: _size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: colors.$1, shape: BoxShape.circle),
      child: asset.isEmpty
          ? letter
          : Image.asset(
              asset,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => letter,
            ),
    );
  }
}

/// Times on the conversations list, with Western digits:
/// today «10:42 ص», yesterday «أمس», this week the day's name,
/// older «12/10/2026».
class ChatTimeFormat {
  ChatTimeFormat._();

  static const List<String> _weekdays = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  static String listTime(DateTime time, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final day = DateTime(time.year, time.month, time.day);
    final daysAgo = today.difference(day).inDays;

    if (daysAgo <= 0) return clock(time);
    if (daysAgo == 1) return 'أمس';
    if (daysAgo < 7) return _weekdays[time.weekday - 1];
    return '${time.day}/${time.month}/${time.year}';
  }

  /// «10:42 ص» / «4:15 م».
  static String clock(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour < 12 ? 'ص' : 'م';
    return '$hour:$minute $period';
  }
}
