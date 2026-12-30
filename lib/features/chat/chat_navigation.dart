import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/widgets/app_message_dialog.dart';
import '../../services/chat_service.dart';
import 'models/chat_model.dart';

/// Builds the conversation screen for [chat].
typedef ChatConversationBuilder =
    Widget Function(BuildContext context, ChatModel chat);

/// The one place every chat entry point (the «الرسائل» list and the
/// «المحادثة» buttons) uses to open a conversation.
///
/// The conversation screen itself is task #19 (Yusra). It is plugged in
/// with ONE line, once, before the app runs -- e.g. at the top of
/// `main()` in main.dart, after Firebase is initialised:
///
/// ```dart
/// ChatNavigation.conversationBuilder =
///     (context, chat) => ChatConversationView(chat: chat);
/// ```
///
/// Until then, opening a conversation shows a short "not available yet"
/// message instead of a screen; nothing else is affected.
class ChatNavigation {
  ChatNavigation._();

  /// Set by the conversation screen's owner (see above).
  static ChatConversationBuilder? conversationBuilder;

  static bool get isConversationScreenAvailable => conversationBuilder != null;

  static const String _notReadyTitle = 'المحادثة غير متاحة بعد';
  static const String _notReadyMessage =
      'شاشة المحادثة قيد التطوير، وستتوفر قريبًا.';

  /// Opens [chat]. The user's unread count for it is cleared when it
  /// opens and again when they come back (messages that arrived while it
  /// was open were read there).
  static Future<void> openConversation(
    BuildContext context,
    ChatModel chat, {
    ChatService? service,
  }) async {
    final builder = conversationBuilder;
    if (builder == null) {
      await AppMessageDialog.error(
        context,
        title: _notReadyTitle,
        message: _notReadyMessage,
      );
      return;
    }

    final chatService = service ?? ChatService();
    unawaited(_markAsRead(chatService, chat.id));

    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (context) => builder(context, chat)),
    );

    unawaited(_markAsRead(chatService, chat.id));
  }

  static Future<void> _markAsRead(ChatService service, String chatId) async {
    try {
      await service.markAsRead(chatId);
    } catch (_) {
      // Only the unread badge depends on this; it is cleared next time.
    }
  }
}
