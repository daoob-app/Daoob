import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import 'reset_password_controller.dart';
import '../landing/honeycomb_background.dart';
import '../../../core/validators/field_validators.dart';
import '../../../core/widgets/app_message_dialog.dart';

class ResetPasswordView extends StatefulWidget {
  const ResetPasswordView({super.key});

  @override
  State<ResetPasswordView> createState() => _ResetPasswordViewState();
}

class _ResetPasswordViewState extends State<ResetPasswordView> {
  final ResetPasswordController _controller = ResetPasswordController();
  final _emailController = TextEditingController();
  final _emailFocus = FocusNode();
  String? _emailError;

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(() {
      if (!_emailFocus.hasFocus) {
        setState(() => _emailError = _checkEmail(_emailController.text));
      }
    });
  }

  /// Same email check on Login and Reset Password: required, a real
  /// email format and a known domain (same rules as registration), but
  /// with a short message of its own -- these screens have no checklist
  /// under the field, so «الشروط الموضحة أدناه» would point to nothing.
  String? _checkEmail(String? value) {
    final error = FieldValidators.validateEmail(value);
    if (error == null) return null;
    if ((value ?? '').trim().isEmpty) return 'البريد الإلكتروني مطلوب';
    final hasFormat = RegExp(
      r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,}$',
    ).hasMatch(value!.trim().toLowerCase());
    return hasFormat
        ? 'نطاق البريد الإلكتروني غير صحيح'
        : 'صيغة البريد الإلكتروني غير صحيحة';
  }

  @override
  void dispose() {
    _emailFocus.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handleReset() async {
    final emailError = _checkEmail(_emailController.text);
    if (emailError != null) {
      setState(() => _emailError = emailError);
      return;
    }

    final email = _emailController.text.trim();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final success = await _controller.resetPassword(
      email: email,
      onTick: () {
        if (mounted) setState(() {});
      },
    );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (!success) {
        _errorMessage = 'تعذر إرسال الرابط، تحقق من البريد الإلكتروني';
      }
    });

    // The only confirmation: a passing message on every successful send,
    // like the rest of the app's success messages (no box that stays).
    if (success) {
      AppMessageDialog.success(
        context,
        title: 'تم إرسال الرابط',
        message: 'تحقق من بريدك الإلكتروني.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // White, so the area below the form sheet matches the sheet.
      backgroundColor: AppColors.white,
      body: Stack(
        children: [
          // The sky behind the top of the page.
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 360,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.primaryBlue,
                    Color(0xFF8CCBFF),
                    Color(0xFFC9E4FF),
                  ],
                  stops: [0.0, 0.6, 1.0],
                ),
              ),
            ),
          ),

          // The faint honeycomb from the landing page, over the sky only.
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 360,
            child: HoneycombBackground(enterDelay: Duration.zero),
          ),

          SafeArea(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // Back button
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        decoration: const BoxDecoration(
                          color: AppColors.white,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: const Icon(
                            Icons.arrow_back_ios,
                            color: AppColors.textBrown,
                            size: 18,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 4),

                  // The white sheet with the form. The bee is drawn
                  // last, so she stands on the top edge of the sheet.
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 190),
                        padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
                        decoration: const BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(36),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'استعادة كلمة المرور',
                              style: AppTextStyles.heading,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'أدخل بريدك المسجّل وسنرسل لك رابطًا لإعادة التعيين',
                              style: AppTextStyles.body,
                            ),

                            const SizedBox(height: 24),

                            Text(
                              'البريد الإلكتروني المسجّل',
                              style: AppTextStyles.labelBold,
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _emailController,
                              focusNode: _emailFocus,
                              keyboardType: TextInputType.emailAddress,
                              // Left-to-right like the Login email field,
                              // so the hint and typed email align the same.
                              textDirection: TextDirection.ltr,
                              // Like Login: typing clears the field error
                              // and the old "couldn't send" message.
                              onChanged: (_) => setState(() {
                                _emailError = null;
                                _errorMessage = null;
                              }),
                              decoration: InputDecoration(
                                hintText: 'name@email.com',
                                errorText: _emailError,
                                fillColor: AppColors.backgroundBlue.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                            ),

                            if (_errorMessage != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                _errorMessage!,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.peach,
                                ),
                              ),
                            ],

                            const SizedBox(height: 24),

                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed:
                                    (_isLoading ||
                                        _controller.resendCooldownSeconds > 0)
                                    ? null
                                    : _handleReset,
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          color: AppColors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Text(
                                        _controller.resendCooldownSeconds > 0
                                            ? 'إعادة الإرسال بعد ${_controller.resendCooldownSeconds} ثانية'
                                            : 'إرسال رابط الاستعادة',
                                      ),
                              ),
                            ),

                            const SizedBox(height: 20),

                            Container(
                              padding: const EdgeInsets.all(14),
                              margin: const EdgeInsets.only(top: 12),
                              decoration: BoxDecoration(
                                color: AppColors.honey.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.mail_outline,
                                    color: AppColors.textBrown,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'الرابط صالح لمدة 60 دقيقة. إن لم يصلك، تحقق من البريد غير المرغوب.',
                                      style: AppTextStyles.bodySmall,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 20),

                            Center(
                              child: TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text(
                                  'العودة إلى تسجيل الدخول',
                                  style: AppTextStyles.link,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Transform.translate(
                            offset: const Offset(-20, 0),
                            child: Image.asset(
                              'assets/images/character/bee_forgot_password_a.png',
                              height: 240,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}