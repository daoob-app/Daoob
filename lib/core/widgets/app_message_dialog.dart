import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class AppMessageDialog extends StatelessWidget {
  const AppMessageDialog._({
    required this.title,
    required this.message,
    required this.isSuccess,
  });

  final String title;
  final String message;
  final bool isSuccess;

  static const String _successImage = 'assets/images/character/bee_happy.png';
  static const String _errorImage =
      'assets/images/character/bee_hands_on_hips.png';

  /// The passing success message currently on screen, if any: a new
  /// one replaces it instead of stacking.
  static OverlayEntry? _currentToast;

  /// Shows a passing success message at the bottom of the screen for
  /// [autoClose] (2 seconds by default). Tapping it hides it early.
  ///
  /// Returns at once: the message lives on the app's top layer, so it
  /// stays visible even if the caller closes the current page.
  static Future<void> success(
    BuildContext context, {
    required String title,
    String message = '',
    Duration? autoClose = const Duration(seconds: 2),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return Future.value();

    _currentToast?.remove();
    _currentToast = null;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _SuccessToast(
        title: title,
        message: message,
        duration: autoClose ?? const Duration(seconds: 2),
        onDone: () {
          if (_currentToast == entry) _currentToast = null;
          if (entry.mounted) entry.remove();
        },
      ),
    );

    _currentToast = entry;
    overlay.insert(entry);
    return Future.value();
  }

  /// Shows a failure message. Stays open until "حسنًا" is tapped, so the
  /// reason can be read.
  static Future<void> error(
    BuildContext context, {
    required String title,
    String message = '',
  }) {
    return _show(
      context,
      title: title,
      message: message,
      isSuccess: false,
      autoClose: null,
    );
  }

  static Future<void> _show(
    BuildContext context, {
    required String title,
    required String message,
    required bool isSuccess,
    required Duration? autoClose,
  }) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    var isOpen = true;

    if (autoClose != null) {
      Future.delayed(autoClose, () {
        // Only closes the dialog if it is still the one on top; it may
        // already have been closed with "حسنًا".
        if (isOpen && navigator.mounted) navigator.pop();
      });
    }

    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (_) => AppMessageDialog._(
        title: title,
        message: message,
        isSuccess: isSuccess,
      ),
    );
    isOpen = false;
  }

  @override
  Widget build(BuildContext context) {
    final color = isSuccess ? AppColors.successDark : AppColors.error;

    return Dialog(
      backgroundColor: AppColors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              isSuccess ? _successImage : _errorImage,
              height: 110,
              fit: BoxFit.contain,
              // A missing image falls back to an icon, never to nothing.
              errorBuilder: (context, error, stackTrace) => Icon(
                isSuccess
                    ? Icons.check_circle_rounded
                    : Icons.error_outline_rounded,
                size: 64,
                color: color,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: AppTextStyles.titleBold.copyWith(color: color),
              textAlign: TextAlign.center,
            ),
            if (message.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                message,
                style: AppTextStyles.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      isSuccess ? AppColors.success : AppColors.primaryBlue,
                ),
                child: const Text('حسنًا'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The passing success message: slides up from the bottom, stays for
/// [duration], then fades away. Tapping it hides it straight away.
class _SuccessToast extends StatefulWidget {
  const _SuccessToast({
    required this.title,
    required this.message,
    required this.duration,
    required this.onDone,
  });

  final String title;
  final String message;
  final Duration duration;
  final VoidCallback onDone;

  @override
  State<_SuccessToast> createState() => _SuccessToastState();
}

class _SuccessToastState extends State<_SuccessToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );

  bool _isClosing = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    Future.delayed(widget.duration, _close);
  }

  Future<void> _close() async {
    if (_isClosing || !mounted) return;
    _isClosing = true;
    await _controller.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewPadding.bottom + 24;

    return Positioned(
      left: 20,
      right: 20,
      bottom: bottom,
      child: FadeTransition(
        opacity: _controller,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.4),
            end: Offset.zero,
          ).animate(
            CurvedAnimation(parent: _controller, curve: Curves.easeOut),
          ),
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              onTap: _close,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.black.withValues(alpha: 0.12),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Image.asset(
                      AppMessageDialog._successImage,
                      height: 46,
                      width: 46,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.check_circle_rounded,
                        size: 36,
                        color: AppColors.successDark,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            style: AppTextStyles.labelBold.copyWith(
                              color: AppColors.successDark,
                            ),
                          ),
                          if (widget.message.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              widget.message,
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}