import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/image_viewer_page.dart';
import '../../../services/chat_service.dart';
import '../models/chat_message_model.dart';

/// A picture sent in the chat (task #8): shown inside the bubble, and
/// opened full screen (zoom, swipe, save) when tapped.
///
/// The picture is not part of the message: it is loaded on its own, once,
/// when the bubble first shows -- so opening a long chat never downloads
/// every picture at once.
class ChatImageBubble extends StatefulWidget {
  const ChatImageBubble({
    super.key,
    required this.chatId,
    required this.message,
    required this.mine,
    required this.timeLabel,
    this.chatService,
    this.seekerSent = false,
  });

  final String chatId;
  final ChatMessage message;
  final bool mine;
    /// The Seeker sent this picture: the Provider sees a watermarked
  /// preview, the Seeker sees the clean original.
  final bool seekerSent;

  /// The time under the picture, already formatted ('' while unknown).
  final String timeLabel;

  /// For tests; the real one is created when not given.
  final ChatService? chatService;

  @override
  State<ChatImageBubble> createState() => _ChatImageBubbleState();
}

class _ChatImageBubbleState extends State<ChatImageBubble> {
  late final ChatService _service = widget.chatService ?? ChatService();
  late Future<Uint8List?> _image = _load();

  Future<Uint8List?> _load() => _service.loadImage(
    chatId: widget.chatId,
    imageId: widget.message.imageId,
    original: widget.mine && widget.seekerSent,
  );
  void _retry() => setState(() => _image = _load());

  @override
  Widget build(BuildContext context) {
    final mine = widget.mine;
    final width = MediaQuery.sizeOf(context).width * 0.6;
    return Align(
      // RTL: start is the right side, where my own messages sit.
      alignment: mine
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: Container(
        width: width,
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: mine ? AppColors.primaryBlue : AppColors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: FutureBuilder<Uint8List?>(
                future: _image,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return _placeholder(
                      width,
                      const CircularProgressIndicator(strokeWidth: 2),
                    );
                  }
                  final bytes = snapshot.data;
                  if (bytes == null) {
                    return _placeholder(
                      width,
                      TextButton.icon(
                        onPressed: _retry,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(
                          ChatMessages.imageGone,
                          style: AppTextStyles.caption,
                        ),
                      ),
                    );
                  }
                  return GestureDetector(
                    onTap: () => ImageViewerPage.open(
                      context,
                      images: [bytes],
                      // The Provider cannot save the preview.
                      allowSave: !(widget.seekerSent && !widget.mine),
                    ),
                    child: Image.memory(
                      bytes,
                      width: width,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      // Decoded no larger than shown: the list stays smooth.
                      cacheWidth: (width * MediaQuery.devicePixelRatioOf(context))
                          .round(),
                    ),
                  );
                },
              ),
            ),
                        if (widget.message.text != ChatMessage.imageText)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                child: Text(
                  widget.message.text,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 14,
                    color: mine ? AppColors.white : AppColors.black,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.timeLabel,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 11,
                      color: mine
                          ? AppColors.white.withValues(alpha: 0.8)
                          : AppColors.grey,
                    ),
                  ),
                  if (widget.message.isPending) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.schedule_rounded,
                      size: 12,
                      color: mine ? AppColors.white : AppColors.grey,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Keeps the bubble the same size while the picture loads, so the list
  /// does not jump.
  Widget _placeholder(double width, Widget child) {
    return Container(
      width: width,
      height: width * 0.75,
      color: AppColors.backgroundBlue,
      alignment: Alignment.center,
      child: child,
    );
  }
}
