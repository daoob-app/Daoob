import 'package:flutter/material.dart';

import '../../../core/widgets/state_message_view.dart';

/// The one empty state used across the Admin screens: the Daoob bee
/// sitting with a clock (the existing assets/images/waiting_daoob.png),
/// centred above the screen's own title and message.
///
/// Only for "nothing here" states (no users, no results, no requests in
/// a tab). Loading and error states keep their own views.
///
/// Built on the shared StateMessageView, so sizing, spacing, scrolling
/// inside a RefreshIndicator and RTL behave exactly like before.
class AdminEmptyState extends StatelessWidget {
  const AdminEmptyState({
    super.key,
    required this.title,
    required this.message,
  });

  /// The clock-holding bee.
  static const String beeAsset = 'assets/images/waiting_daoob.png';

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return StateMessageView(imageAsset: beeAsset, title: title, message: message);
  }
}
