import 'package:flutter/material.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/registration_header.dart';
import '../models/provider_registration_model.dart';
import 'provider_registration_step3_controller.dart';
import '../navigation/provider_navigation_view.dart';

/// Provider Registration -- Step 3: OTP phone verification.
/// Reached by every identity type (Company, Expert and Normal Person).
class ProviderRegistrationStep3View extends StatefulWidget {
  const ProviderRegistrationStep3View({super.key, required this.data});

  final ProviderRegistrationModel data;

  @override
  State<ProviderRegistrationStep3View> createState() =>
      _ProviderRegistrationStep3ViewState();
}

class _ProviderRegistrationStep3ViewState
    extends State<ProviderRegistrationStep3View> {
  final _controller = ProviderRegistrationStep3Controller();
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

         final isNormal = widget.data.identityType == 'normalPerson';

    AppMessageDialog.success(
      context,
      title: 'تم إنشاء حسابك بنجاح',
      message: isNormal
          ? 'مرحبًا بك في دؤوب!'
          : 'مرحبًا بك في دؤوب! طلب توثيق حسابك قيد المراجعة، وسيتم إشعارك بعد مراجعته من قبل المشرف.',
      // الرسالة الطويلة تحتاج وقت أطول عشان تنقرأ
      autoClose: Duration(seconds: isNormal ? 2 : 5),
    );

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ProviderNavigationView()),
      (route) => false,
    );  


  }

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
                beeAsset: RegistrationHeader.providerBee,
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

              Text('رمز التحقق (OTP)', style: AppTextStyles.subheadingBold),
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
