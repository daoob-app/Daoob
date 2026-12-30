import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';

/// Full-area message with a bee illustration, used for empty lists,
/// "nothing found", and load errors. Shows a retry button when
/// [onRetry] is given, or a custom [action] instead.
///
/// Scrollable on purpose, so it can sit inside a RefreshIndicator and
/// pull-to-refresh still works while the message is showing.
class StateMessageView extends StatelessWidget {
  const StateMessageView({
    super.key,
    required this.imageAsset,
    required this.title,
    required this.message,
    this.onRetry,
    this.action,
  });

  final String imageAsset;
  final String title;
  final String message;
  final VoidCallback? onRetry;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: ConstrainedBox(
            // minWidth matters as much as minHeight: without it the
            // column shrinks to its text and sits on the start (right)
            // side in RTL instead of the middle of the screen.
            constraints: BoxConstraints(
              minWidth: constraints.maxWidth.isFinite && constraints.maxWidth > 64
                  ? constraints.maxWidth - 64
                  : 0,
              minHeight:
                  constraints.maxHeight.isFinite && constraints.maxHeight > 48
                  ? constraints.maxHeight - 48
                  : 0,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Image.asset(
                  imageAsset,
                  height: 140,
                  fit: BoxFit.contain,
                  // A missing image must never hide the message itself.
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: AppTextStyles.titleBold,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: AppTextStyles.bodySmall,
                  textAlign: TextAlign.center,
                ),
                if (onRetry != null) ...[
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: onRetry,
                    child: const Text('إعادة المحاولة'),
                  ),
                ] else if (action != null) ...[
                  const SizedBox(height: 12),
                  action!,
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
