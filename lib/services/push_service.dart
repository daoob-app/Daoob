import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Push notifications sent from the Firebase console (Messaging).
///
/// Two kinds of notifications in Daoob:
///   - Built into the code: NotificationService writes them when
///     something happens (accepted, delivered, approved...) and the app
///     shows them as its own pop-up.
///   - Sent from Firebase: written in Firebase Console -> Messaging and
///     sent to a topic. This class only RECEIVES them: no server, no key
///     in the app.
///
/// Topics, so the console can target a group:
///   all        -- every user
///   seekers    -- every Seeker
///   providers  -- every Provider
///
/// With the app closed or in the background, Android shows the
/// notification by itself. With the app open, [start]'s [onForeground]
/// shows it as the app's own message.
class PushService {
  PushService._();

  static const String topicAll = 'all';
  static const String topicSeekers = 'seekers';
  static const String topicProviders = 'providers';

  static StreamSubscription<RemoteMessage>? _foregroundSub;

  /// Asks for permission (Android 13+ / iOS), joins the topics for
  /// [role] ('seeker' or 'provider'), and passes notifications that
  /// arrive while the app is open to [onForeground]. Never throws: push
  /// is a bonus, the app works without it.
  static Future<void> start({
    required String role,
    required void Function(String title, String body) onForeground,
  }) async {
    try {
      final messaging = FirebaseMessaging.instance;

      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('[Push] permission denied');
        return;
      }

      final isSeeker = role == 'seeker';
      await messaging.subscribeToTopic(topicAll);
      await messaging.subscribeToTopic(isSeeker ? topicSeekers : topicProviders);
      // A phone used for both roles must not keep the other role's topic.
      await messaging.unsubscribeFromTopic(
        isSeeker ? topicProviders : topicSeekers,
      );

      // For «Send test message» in the console (one device).
      final token = await messaging.getToken();
      debugPrint('[Push] FCM token: $token');

      await _foregroundSub?.cancel();
      _foregroundSub = FirebaseMessaging.onMessage.listen((message) {
        final notification = message.notification;
        if (notification == null) return;
        onForeground(notification.title ?? 'دؤوب', notification.body ?? '');
      });
    } catch (e) {
      debugPrint('[Push] not started: $e');
    }
  }

  /// On logout: stop receiving the group notifications on this phone.
  static Future<void> stop() async {
    await _foregroundSub?.cancel();
    _foregroundSub = null;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.unsubscribeFromTopic(topicAll);
      await messaging.unsubscribeFromTopic(topicSeekers);
      await messaging.unsubscribeFromTopic(topicProviders);
    } catch (e) {
      debugPrint('[Push] not stopped: $e');
    }
  }
}
