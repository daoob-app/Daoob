import 'package:flutter/material.dart';

import '../../../services/suspension_service.dart';
import '../suspended/suspended_view.dart';
import 'package:flutter/gestures.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import 'login_controller.dart';
import '../landing/honeycomb_background.dart';
import '../../../core/widgets/password_visibility_toggle.dart';
import '../../../core/validators/field_validators.dart';
class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final LoginController _controller = LoginController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _errorMessage;
  bool _obscurePassword = true;
  final _emailFocus = FocusNode();
  String? _emailError;
  final _passwordFocus = FocusNode();
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(() {
      if (!_emailFocus.hasFocus) {
        setState(() => _emailError = _checkEmail(_emailController.text));
      }
    });
    _passwordFocus.addListener(() {
      if (!_passwordFocus.hasFocus) {
        setState(() {
          _passwordError = _passwordController.text.trim().isEmpty
              ? 'كلمة المرور مطلوبة'
              : null;
        });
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
    _passwordFocus.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    // Catch empty fields here, so Firebase isn't asked to sign in with
    // an empty email and the user gets a vague "unexpected error".
    _emailError = null;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    // login() now returns the REAL error message (or null on success),
    // instead of always showing one hardcoded message regardless of
    // what actually went wrong (wrong password vs. no internet vs.
    // account doesn't exist, etc.).
    final error = await _controller.login(
      _emailController.text.trim(),
      _passwordController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error != null) {
      if (error.startsWith('ERROR:')) {
        setState(() {
          _errorMessage = error.substring(6);
        });
      } else if (error == 'seeker' || error == 'provider') {
        // A suspended account (by an Admin, or a Seeker with too many
        // missed deadlines) sees why, and how to reach support.
        setState(() => _isLoading = true);
        final suspension = await SuspensionService().check(role: error);
        if (!mounted) return;
        setState(() => _isLoading = false);
        if (suspension != null) {
          await SuspendedView.replace(context, info: suspension, role: error);
          return;
        }
        Navigator.pushReplacementNamed(
          context,
          error == 'seeker' ? '/seeker-account' : '/provider-account',
        );
      } else if (error == 'admin') {
        Navigator.pushReplacementNamed(context, '/admin');
      } else {
        setState(() {
          _errorMessage = error;
        });
      }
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
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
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
                          margin: const EdgeInsets.only(top: 170),
                          padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(36),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'أهلاً بعودتك',
                                style: AppTextStyles.heading,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'سجّل دخولك لمتابعة فرصك',
                                style: AppTextStyles.body,
                              ),

                              const SizedBox(height: 24),

                              Text(
                                'البريد الإلكتروني',
                                style: AppTextStyles.labelBold,
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _emailController,
                                focusNode: _emailFocus,
                                keyboardType: TextInputType.emailAddress,
                                textDirection: TextDirection.ltr,
                                textInputAction: TextInputAction.next,
                                validator: _checkEmail,
                                // Live checklist while typing, like
                                // registration: typing clears the
                                // "invalid email" message and old sign-in
                                // error so the checklist shows again.
                                onChanged: (_) => setState(() {
                                  _emailError = null;
                                  _errorMessage = null;
                                }),
                                decoration: InputDecoration(
                                  hintText: 'name@email.com',
                                  errorText: _emailError,
                                  fillColor: AppColors.backgroundBlue
                                      .withValues(alpha: 0.5),
                                ),
                              ),

                              const SizedBox(height: 20),

                              // The label and "forgot password" share a row.
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'كلمة المرور',
                                    style: AppTextStyles.labelBold,
                                  ),
                                 
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () {
                                      Navigator.pushNamed(
                                        context,
                                        '/reset-password',
                                      );
                                    },
                                    child: Text(
                                      'نسيت كلمة المرور؟',
                                      style: AppTextStyles.link,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _passwordController,
                                focusNode: _passwordFocus,
                                obscureText: _obscurePassword,
                                validator: (value) =>
                                    (value == null || value.trim().isEmpty)
                                    ? 'كلمة المرور مطلوبة'
                                    : null,
                                decoration: InputDecoration(
                                  hintText: '••••••••',
                                  errorText: _passwordError,
                                  fillColor: AppColors.backgroundBlue
                                      .withValues(alpha: 0.5),
                                                                        suffixIcon: PasswordVisibilityIcon(
                                    obscured: _obscurePassword,
                                    onPressed: () => setState(
                                      () => _obscurePassword =
                                          !_obscurePassword,
                                    ),
                                  ),
                                
                                ),
                              ),

                              if (_errorMessage != null) ...[
                                const SizedBox(height: 12),
                                Text(
                                  _errorMessage!,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.error,
                                  ),
                                ),
                              ],

                              const SizedBox(height: 24),

                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _isLoading ? null : _handleLogin,
                                  child: _isLoading
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            color: AppColors.white,
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Text('تسجيل الدخول'),
                                ),
                              ),

                              const SizedBox(height: 20),

                              Center(
                                child: RichText(
                                  text: TextSpan(
                                    text: 'ليس لديك حساب؟ ',
                                    style: AppTextStyles.body,
                                    children: [
                                      TextSpan(
                                        text: 'أنشئ حساباً',
                                        style: AppTextStyles.link,
                                        recognizer: TapGestureRecognizer()
                                          ..onTap = () {
                                            Navigator.pushNamed(
                                              context,
                                              '/role-selection',
                                            );
                                          },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        Positioned(
                          top: 0,
                          left: 20,
                          child: Image.asset(
                            'assets/images/character/bee_login_wave.png',
                            height: 220,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}