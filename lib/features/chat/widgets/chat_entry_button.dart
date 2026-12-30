import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/count_text.dart';
import '../../../services/chat_service.dart';
import '../chat_navigation.dart';
import '../models/chat_model.dart';

/// «المحادثة» -- opens the conversation about one opportunity between
/// its Provider and the accepted Seeker (task #20).
///
/// The screen that shows it decides WHEN (only for an accepted
/// application). The service checks it again and refuses anyone else.
///
/// - Seeker: pass [opportunityId] only.
/// - Provider: also pass the accepted Seeker's [seekerId].
///
/// Shows the user's unread count for that conversation, and ignores
/// repeated taps while the conversation is being opened.
class ChatEntryButton extends StatefulWidget {
  const ChatEntryButton({
    super.key,
    required this.opportunityId,
    this.seekerId,
  });

  final String opportunityId;
  final String? seekerId;

  @override
  State<ChatEntryButton> createState() => _ChatEntryButtonState();
}

class _ChatEntryButtonState extends State<ChatEntryButton> {
  final ChatService _chatService = ChatService();

  bool _isOpening = false;
  Stream<ChatModel?>? _chatStream;

  @override
  void initState() {
    super.initState();
    _chatStream = _watch();
  }

  @override
  void didUpdateWidget(ChatEntryButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.opportunityId != widget.opportunityId ||
        oldWidget.seekerId != widget.seekerId) {
      _chatStream = _watch();
    }
  }

  /// The conversation (if it already exists), for the unread badge.
  Stream<ChatModel?>? _watch() {
    final seekerId = widget.seekerId ?? _chatService.currentUserId;
    if (seekerId == null || seekerId.isEmpty) return null;
    return _chatService.watchChat(
      ChatModel.opportunityChatId(
        opportunityId: widget.opportunityId,
        seekerId: seekerId,
      ),
    );
  }

  Future<void> _open() async {
    if (_isOpening) return;
    setState(() => _isOpening = true);

    try {
      final chat = await _chatService.getOrCreateOpportunityChat(
        opportunityId: widget.opportunityId,
        seekerId: widget.seekerId,
      );
      if (!mounted) return;
      setState(() => _isOpening = false);
      await ChatNavigation.openConversation(
        context,
        chat,
        service: _chatService,
      );
    } on ChatException catch (e) {
      if (!mounted) return;
      setState(() => _isOpening = false);
      await AppMessageDialog.error(
        context,
        title: 'تعذر فتح المحادثة',
        message: e.message,
      );
    } finally {
      if (mounted && _isOpening) setState(() => _isOpening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stream = _chatStream;
    if (stream == null) return _button(unread: 0);

    return StreamBuilder<ChatModel?>(
      stream: stream,
      builder: (context, snapshot) {
        final uid = _chatService.currentUserId;
        final chat = snapshot.hasError ? null : snapshot.data;
        // Closed (a version waits for review, or the work ended): the
        // button disappears on every screen.
        if (chat != null && chat.isClosed) return const SizedBox.shrink();
        final unread = (chat == null || uid == null) ? 0 : chat.unreadFor(uid);
        return _button(unread: unread);
      },
    );
  }

  Widget _button({required int unread}) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: _isOpening ? null : _open,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaryBlue,
          side: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_isOpening)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              const Icon(Icons.chat_bubble_outline, size: 20),
            const SizedBox(width: 8),
            Text(
              'المحادثة',
              style: AppTextStyles.labelBold.copyWith(
                color: AppColors.primaryBlue,
              ),
            ),
            if (unread > 0) ...[
              const SizedBox(width: 8),
              _UnreadBadge(count: unread),
            ],
          ],
        ),
      ),
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primaryBlue,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Text(
        count > 99 ? '99+' : CountText.digits(count),
        style: AppTextStyles.captionBold.copyWith(color: AppColors.white),
      ),
    );
  }
}
