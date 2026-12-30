import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// The "are you sure you want to log out?" bottom sheet -- same design
/// as the one in SeekerSettingsView / ProviderSettingsView, made
/// shareable so new screens don't copy it again.
///
/// [onConfirm] should perform the logout and return true on success.
/// On success the sheet returns the user to the first screen; on
/// failure it stays open and shows an error.
///
/// Usage:
///   LogoutConfirmationSheet.show(context, onConfirm: _controller.logout);
class LogoutConfirmationSheet extends StatefulWidget {
  const LogoutConfirmationSheet({
    super.key,
    required this.onConfirm,
    this.message = defaultMessage,
  });

  static const String defaultMessage =
      'ستحتاج إلى البريد الإلكتروني وكلمة المرور للدخول مرة أخرى.';

  final Future<bool> Function() onConfirm;
  final String message;

  static Future<void> show(
    BuildContext context, {
    required Future<bool> Function() onConfirm,
    String message = defaultMessage,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) =>
          LogoutConfirmationSheet(onConfirm: onConfirm, message: message),
    );
  }

  @override
  State<LogoutConfirmationSheet> createState() =>
      _LogoutConfirmationSheetState();
}

class _LogoutConfirmationSheetState extends State<LogoutConfirmationSheet> {
  bool _isLoggingOut = false;
  String? _errorMessage;

  Future<void> _confirm() async {
    setState(() {
      _isLoggingOut = true;
      _errorMessage = null;
    });

    final success = await widget.onConfirm();
    if (!mounted) return;

    if (success) {
  Navigator.of(context, rootNavigator: true)
      .pushNamedAndRemoveUntil('/', (route) => false);
    } else {
      setState(() {
        _isLoggingOut = false;
        _errorMessage = 'تعذر تسجيل الخروج، حاول مرة أخرى';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 45,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.lightGrey,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 20),
            Image.asset('assets/images/character/bee_back_view.png', height: 100),
            const SizedBox(height: 12),
            Text(
              'هل أنت متأكد من تسجيل الخروج؟',
              style: AppTextStyles.titleBold,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              widget.message,
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center,
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoggingOut ? null : _confirm,
                child: _isLoggingOut
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: AppColors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('تسجيل الخروج'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _isLoggingOut ? null : () => Navigator.pop(context),
                child: const Text('البقاء في الحساب'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
