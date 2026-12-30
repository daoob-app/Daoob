import 'package:flutter/material.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/seeker_registration_model.dart';
import '../../../core/widgets/registration_header.dart';
import 'seeker_registration_step3_controller.dart';
import '../navigation/seeker_navigation_view.dart';

/// Seeker Registration -- Step 3: OTP phone verification.
/// Confirming the code here creates the real account (see controller).
class SeekerRegistrationStep3View extends StatefulWidget {
  const SeekerRegistrationStep3View({super.key, required this.data});

  final SeekerRegistrationModel data;

  @override
  State<SeekerRegistrationStep3View> createState() =>
      _SeekerRegistrationStep3ViewState();
}

class _SeekerRegistrationStep3ViewState
    extends State<SeekerRegistrationStep3View> {
  final _controller = SeekerRegistrationStep3Controller();
  final _codeController = TextEditingController();

  bool _isSendingCode = true;
  bool _isConfirming = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _sendCode();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    setState(() {
      _isSendingCode = true;
      _errorMessage = null;
    });

    // Note: the error passed here is already the real, mapped Arabic
    // message (AuthService.messageForError), not a hardcoded string --
    // the controller now routes through the shared AuthService.
    await _controller.sendOtp(
      data: widget.data,
      onError: (error) {
        if (!mounted) return;
        setState(() {
          _isSendingCode = false;
          _errorMessage = error;
        });
      },
            onCooldown: (message) {
        if (!mounted) return;
        setState(() {
          _isSendingCode = false;
          _errorMessage = message;
        });
      },
      onCodeSent: () {
        if (!mounted) return;
        setState(() => _isSendingCode = false);
      },
      onTick: () {
        if (mounted) setState(() {});
      },
    );

    if (mounted) setState(() {});
  }

  Future<void> _onConfirm() async {
    if (_codeController.text.trim().length != 4) {
      setState(() => _errorMessage = 'الرجاء إدخال رمز مكوّن من 4 أرقام');
      return;
    }

    setState(() {
      _isConfirming = true;
      _errorMessage = null;
    });

    final error = await _controller.confirmOtpAndCreateAccount(
      smsCode: _codeController.text.trim(),
      data: widget.data,
    );

    if (!mounted) return;
    setState(() => _isConfirming = false);

    if (error != null) {
      setState(() => _errorMessage = error);
      return;
    }

        AppMessageDialog.success(
      context,
      title: 'تم إنشاء حسابك بنجاح',
      message: 'مرحبًا بك في دؤوب!',
    );

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const SeekerNavigationView()),
      (route) => false,
    );
  }

  TextStyle get _boldTitle => AppTextStyles.subheadingBold;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RegistrationHeader.sheetColor,
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RegistrationHeader(
                title: 'تحقق من رقم جوالك',
                beeAsset: RegistrationHeader.seekerBee,
                stepText: '3 من 3 — التحقق من رقم الجوال',
                currentStep: 3,
                onBack: () => Navigator.pop(context),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),

              Text('رمز التحقق (OTP)', style: _boldTitle),
              const SizedBox(height: 8),
              Text(
                'أرسلنا رمزًا مكوّنًا من 4 أرقام إلى ${widget.data.phone}',
                style: AppTextStyles.bodySmall,
              ),
              const SizedBox(height: 16),

              if (_isSendingCode)
                const Center(child: CircularProgressIndicator())
              else ...[
                TextField(
                  controller: _codeController,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  maxLength: 4,
                  style: AppTextStyles.heading,
                  decoration: const InputDecoration(
                    hintText: '0000',
                    counterText: '',
                  ),
                ),

                if (_errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _errorMessage!,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ],

                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _controller.resendCooldownSeconds > 0
                        ? null
                        : _sendCode,
                    child: Text(
                      _controller.resendCooldownSeconds > 0
                          ? 'إعادة الإرسال بعد ${_controller.resendCooldownSeconds} ثانية'
                          : 'لم يصلك الرمز؟ إعادة الإرسال',
                      // Grey while counting down, blue once it can be tapped
                      // -- same as the edit-account screen.
                      style: _controller.resendCooldownSeconds > 0
                          ? AppTextStyles.link.copyWith(
                              color: AppColors.grey,
                              decoration: TextDecoration.none,
                            )
                          : AppTextStyles.link,
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isConfirming ? null : _onConfirm,
                    child: _isConfirming
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: AppColors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('تأكيد وإنشاء الحساب'),
                  ),
                ),
              ],

              const SizedBox(height: 24),
            ],
          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
