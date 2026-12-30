import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/honeycomb_app_bar.dart';
import '../../../services/chat_service.dart';
import '../../../services/work_service.dart';
import '../../seeker/models/seeker_application_model.dart';
import '../../work/work_rules.dart';
import '../models/chat_message_model.dart';
import '../models/chat_model.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import '../../../services/file_service.dart';
import '../widgets/chat_image_bubble.dart';
import '../widgets/chat_image_preview_page.dart';
/// One conversation between the Provider and the accepted Seeker of an
/// opportunity (task #19).
///
/// Opens automatically with the acceptance. Closes while a delivered
/// version waits for the Provider's review, opens again with a revision
/// request (which arrives here as a highlighted card), and closes for
/// good once the work is approved or the deadline passes. While closed
/// it stays readable.
///
/// Plugged in once in main.dart through ChatNavigation.conversationBuilder.
class ChatConversationView extends StatefulWidget {
  const ChatConversationView({super.key, required this.chat});

  final ChatModel chat;

  @override
  State<ChatConversationView> createState() => _ChatConversationViewState();
}

class _ChatConversationViewState extends State<ChatConversationView> {
  final ChatService _chatService = ChatService();
  final WorkService _workService = WorkService();
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final ImagePicker _picker = ImagePicker();

  late final Stream<ChatModel?> _chatStream = _chatService.watchChat(
    widget.chat.id,
  );
  late final Stream<List<ChatMessage>> _messages = _chatService.watchMessages(
    widget.chat.id,
  );
  Stream<SeekerApplicationModel?>? _application;

  bool _isSending = false;
  int _lastSeenCount = 0;

  String get _uid => _chatService.currentUserId ?? '';

  @override
  void initState() {
    super.initState();
    if (widget.chat.isOpportunityChat) {
      _application = _workService.watchApplication(widget.chat.applicationId);
    }
    _input.addListener(() => setState(() {}));
    // Bring the chat in line with the work (e.g. a version was delivered
    // since it was listed).
    unawaited(_chatService.syncClosedState(widget.chat));
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(ChatModel chat) async {
    final text = _input.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    try {
      await _chatService.sendMessage(chatId: chat.id, text: text);
      if (!mounted) return;
      _input.clear();
    } on ChatException catch (e) {
      if (!mounted) return;
      await AppMessageDialog.error(
        context,
        title: 'تعذر إرسال الرسالة',
        message: e.message,
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  /// Picks a picture from the gallery and sends it as a message. The
  /// picture is shrunk and compressed by [ChatService.sendImage].
  Future<void> _pickAndSendImage(ChatModel chat) async {
    if (_isSending) return;
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;

      final typeError = FileService.validateFileType(File(picked.path));
      if (typeError != null) {
        await AppMessageDialog.error(
          context,
          title: 'تعذر إرسال الصورة',
          message: typeError,
        );
        return;
      }

            final bytes = await picked.readAsBytes();
      if (!mounted) return;
      final caption = await ChatImagePreviewPage.open(context, bytes);
      if (caption == null || !mounted) return; // cancelled
      setState(() => _isSending = true);
      await _chatService.sendImage(
        chatId: chat.id,
        bytes: bytes,
        caption: caption,
        watermark: chat.isSeeker(_uid),

      );
    } on ChatException catch (e) {
      if (!mounted) return;
      await AppMessageDialog.error(
        context,
        title: 'تعذر إرسال الصورة',
        message: e.message,
      );
    } catch (_) {
      if (!mounted) return;
      await AppMessageDialog.error(
        context,
        title: 'تعذر إرسال الصورة',
        message: ChatMessages.imageUnreadable,
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }
  /// New messages arrived while the screen is open: they are read.
  void _onMessages(int count) {
    if (count == _lastSeenCount) return;
    _lastSeenCount = count;
    unawaited(_markRead());
  }

  Future<void> _markRead() async {
    try {
      await _chatService.markAsRead(widget.chat.id);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<ChatModel?>(
      stream: _chatStream,
      initialData: widget.chat,
      builder: (context, chatSnapshot) {
        final chat = chatSnapshot.data ?? widget.chat;
        return Scaffold(
          backgroundColor: const Color(0xFFF5F9FF),
          appBar: HoneycombAppBar(title: _title(chat)),
          body: Column(
            children: [
              _header(chat),
              Expanded(child: _messageList(chat)),
              _composer(chat),
            ],
          ),
        );
      },
    );
  }

  String _title(ChatModel chat) {
    final name = chat.otherParticipantName(_uid).trim();
    return name.isEmpty ? 'المحادثة' : name;
  }

  /// The opportunity and where the work is («التعديل ١ من ٢»).
  Widget _header(ChatModel chat) {
    final stream = _application;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.work_outline_rounded,
            size: 18,
            color: AppColors.primaryBlue,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              chat.contextTitle.isEmpty ? 'فرصة' : chat.contextTitle,
              style: AppTextStyles.labelBold,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (stream != null)
            StreamBuilder<SeekerApplicationModel?>(
              stream: stream,
              builder: (context, snapshot) {
                final application = snapshot.data;
                if (application == null) return const SizedBox.shrink();
                final stage = application.stageAt();
                final disputed = application.isDisputeOpen;
                final color = disputed
                    ? WorkLabels.disputedColor
                    : WorkLabels.color(stage);
                final label = disputed
                    ? WorkLabels.disputed
                    : stage == WorkStage.revision ||
                        application.revisionsUsed > 0
                    ? WorkLabels.revisionOf(
                        application.revisionsUsed,
                        application.maxRevisions,
                      )
                    : (chat.isSeeker(_uid)
                          ? WorkLabels.seekerStage(stage)
                          : WorkLabels.providerStage(stage));
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    label,
                    style: AppTextStyles.captionBold.copyWith(
                      color: color,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _messageList(ChatModel chat) {
    return StreamBuilder<List<ChatMessage>>(
      stream: _messages,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                snapshot.error is ChatException
                    ? (snapshot.error as ChatException).message
                    : ChatMessages.unexpected,
                style: AppTextStyles.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final messages = snapshot.data!;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _onMessages(messages.length),
        );

        // Newest at the bottom: the list is reversed.
        final items = <Widget>[];
        DateTime? lastDay;
        for (final message in messages) {
          final time = message.createdAt ?? DateTime.now();
          final day = DateTime(time.year, time.month, time.day);
          if (lastDay == null || day != lastDay) {
            items.add(_daySeparator(day));
            lastDay = day;
          }
          if (message.isRevision) {
  items.add(_revisionCard(message));
} else if (message.isImage) {
  items.add(ChatImageBubble(
    seekerSent: message.senderId == chat.seekerId,
    key: ValueKey(message.id),
    chatId: chat.id,
    message: message,
    mine: message.isMine(_uid),
    timeLabel: message.createdAt == null ? '' : _clock(message.createdAt!),
  ));
} else {
  items.add(_bubble(message, mine: message.isMine(_uid)));
}
        }

        return ListView(
          controller: _scroll,
          reverse: true,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          children: [
            ...items.reversed,
            _openedNote(chat),
          ],
        );
      },
    );
  }

  /// The first line of every conversation.
  Widget _openedNote(ChatModel chat) {
    final created = chat.createdAt;
    final date = created == null
        ? ''
        : ' · ${created.day}/${created.month}/${created.year}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Text(
        'فُتحت المحادثة تلقائيًا بعد قبول الطلب$date',
        style: AppTextStyles.caption,
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _daySeparator(DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final String label;
    if (day == today) {
      label = 'اليوم';
    } else if (day == today.subtract(const Duration(days: 1))) {
      label = 'أمس';
    } else {
      label = '${day.day}/${day.month}/${day.year}';
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.lightGrey.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(label, style: AppTextStyles.caption),
        ),
      ),
    );
  }

  Widget _bubble(ChatMessage message, {required bool mine}) {
    final time = message.createdAt;
    return Align(
      // RTL: start is the right side, where my own messages sit.
      alignment: mine
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        decoration: BoxDecoration(
          color: mine ? AppColors.primaryBlue : AppColors.white,
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(18),
            topEnd: const Radius.circular(18),
            bottomStart: Radius.circular(mine ? 4 : 18),
            bottomEnd: Radius.circular(mine ? 18 : 4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              message.text,
              style: AppTextStyles.body.copyWith(
                color: mine ? AppColors.white : AppColors.textBrown,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time == null ? '' : _clock(time),
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 11,
                    color: mine
                        ? AppColors.white.withValues(alpha: 0.8)
                        : AppColors.grey,
                  ),
                ),
                if (message.isPending) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.schedule_rounded,
                    size: 12,
                    color: mine ? AppColors.white : AppColors.grey,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// A revision request sent from the review screen: highlighted, so the
  /// Seeker finds exactly what to change.
  Widget _revisionCard(ChatMessage message) {
    final lines = message.text.split('\n');
    final header = lines.first;
    final body = lines.skip(1).join('\n');
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.peach.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.peach, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.edit_note_rounded, color: AppColors.peach),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  header,
                  style: AppTextStyles.labelBold.copyWith(
                    color: AppColors.textBrown,
                  ),
                ),
              ),
              if (message.createdAt != null)
                Text(_clock(message.createdAt!), style: AppTextStyles.caption),
            ],
          ),
          if (body.isNotEmpty) ...[
            const SizedBox(height: 8),
            SelectableText(body, style: AppTextStyles.body),
          ],
        ],
      ),
    );
  }

  Widget _composer(ChatModel chat) {
    if (chat.isClosed) {
      return Container(
        width: double.infinity,
        color: AppColors.white,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Row(
          children: [
            Icon(
              chat.isWaitingReview || chat.isWaitingDispute
                  ? Icons.hourglass_top_rounded
                  : Icons.lock_outline_rounded,
              color: AppColors.grey,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                chat.isWaitingReview
                    ? ChatMessages.chatWaitingReview
                    : chat.isWaitingDispute
                    ? ChatMessages.chatWaitingDispute
                    : 'انتهى العمل على هذه الفرصة، والمحادثة للقراءة فقط.',
                style: AppTextStyles.bodySmall,
              ),
            ),
          ],
        ),
      );
    }

    final length = _input.text.trim().length;
    final tooLong = length > ChatMessage.maxLength;
    return Container(
      color: AppColors.white,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (length > ChatMessage.maxLength - 100)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  '$length / ${ChatMessage.maxLength}',
                  style: AppTextStyles.caption.copyWith(
                    color: tooLong ? AppColors.error : AppColors.grey,
                  ),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              // RTL: the first child sits on the right -- the send button.
              children: [
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton.filled(
                    onPressed: (length == 0 || tooLong || _isSending)
                        ? null
                        : () => _send(chat),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                    ),
                    icon: _isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : const Icon(
                            // Points away from the text field, the
                            // same in RTL and LTR.
                            Icons.send_rounded,
                            textDirection: TextDirection.ltr,
                            color: AppColors.white,
                          ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 5,
                    textInputAction: TextInputAction.newline,
                    keyboardType: TextInputType.multiline,
                    decoration: InputDecoration(
                      hintText: 'نص الرسالة',
                      filled: true,
                      fillColor: AppColors.backgroundBlue,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                                const SizedBox(width: 4),
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    tooltip: 'إرفاق صورة',
                    onPressed: _isSending ? null : () => _pickAndSendImage(chat),
                    icon: const Icon(
                      Icons.add_photo_alternate_outlined,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _clock(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${time.hour < 12 ? 'ص' : 'م'}';
  }
}
