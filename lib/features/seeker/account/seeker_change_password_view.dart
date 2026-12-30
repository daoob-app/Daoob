import 'package:flutter/material.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/discard_changes_sheet.dart';
import '../../../core/widgets/password_strength_indicator.dart';
import '../../../core/widgets/bar_section_card.dart';
import '../../../core/widgets/honeycomb_page_scaffold.dart';
import '../../../core/widgets/required_field_label.dart';
import 'seeker_change_password_controller.dart';
/// Standalone "Change Password" screen, reached from a tappable row on
/// SeekerEditAccountView. Kept separate from profile editing so saving
/// one never risks losing unsaved work on the other.
class SeekerChangePasswordView extends StatefulWidget {
  const SeekerChangePasswordView({super.key});

  @override
  State<SeekerChangePasswordView> createState() =>
      _SeekerChangePasswordViewState();
}

class _SeekerChangePasswordViewState extends State<SeekerChangePasswordView> {
  final _controller = SeekerChangePasswordController();

  final _currentPasswordController = TextEditingController();
  final _currentPasswordFocus = FocusNode();
  String? _currentPasswordError;
  bool _obscureCurrentPassword = true;

  final _newPasswordController = TextEditingController();
  final _newPasswordFocus = FocusNode();
  String? _newPasswordError;

  final _confirmPasswordController = TextEditingController();
  final _confirmPasswordFocus = FocusNode();
  String? _confirmPasswordError;
  bool _obscureNewPassword = true;

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();

    _currentPasswordFocus.addListener(() {
      if (!_currentPasswordFocus.hasFocus) {
        setState(
          () => _currentPasswordError = _controller.validateCurrentPassword(
            _currentPasswordController.text,
          ),
        );
      }
    });
    _newPasswordFocus.addListener(() {
      if (!_newPasswordFocus.hasFocus) {
        setState(
          () => _newPasswordError = _controller.validateNewPassword(
            _newPasswordController.text,
          ),
        );
      }
    });
    _confirmPasswordFocus.addListener(() {
      if (!_confirmPasswordFocus.hasFocus) {
        setState(
          () => _confirmPasswordError = _controller.validateConfirmNewPassword(
            _confirmPasswordController.text,
            _newPasswordController.text,
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _currentPasswordFocus.dispose();
    _newPasswordController.dispose();
    _newPasswordFocus.dispose();
    _confirmPasswordController.dispose();
    _confirmPasswordFocus.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges =>
      _currentPasswordController.text.isNotEmpty ||
      _newPasswordController.text.isNotEmpty ||
      _confirmPasswordController.text.isNotEmpty;

  void _handleBack() {
    if (!_hasUnsavedChanges) {
      Navigator.pop(context);
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => DiscardChangesSheet(
        onDiscard: () {
          Navigator.pop(context); // closes the sheet
          Navigator.pop(context); // closes this screen
        },
      ),
    );
  }

  Future<void> _onSubmit() async {
    setState(() {
      _currentPasswordError = _controller.validateCurrentPassword(
        _currentPasswordController.text,
      );
      _newPasswordError = _controller.validateNewPassword(
        _newPasswordController.text,
      );
      _confirmPasswordError = _controller.validateConfirmNewPassword(
        _confirmPasswordController.text,
        _newPasswordController.text,
      );
    });

    if (_currentPasswordError != null ||
        _newPasswordError != null ||
        _confirmPasswordError != null) {
      return;
    }

    setState(() => _isSubmitting = true);

    final error = await _controller.changePassword(
      currentPassword: _currentPasswordController.text,
      newPassword: _newPasswordController.text,
    );

    if (!mounted) return;

    if (error != null) {
  setState(() => _isSubmitting = false);
  AppMessageDialog.error(
    context,
    title: 'تعذر تغيير كلمة المرور',
    message: error,
  );
  return;
}

    setState(() => _isSubmitting = false);

    AppMessageDialog.success(context, title: 'تم تغيير كلمة المرور بنجاح');
Navigator.of(context).pop(); // يرجع لتعديل الحساب
  }

  /// Field look on this page: light fill, soft blue border, round corners.
  InputDecoration _fieldDecoration({
    required String? error,
    required bool obscured,
    required VoidCallback onToggle,
  }) {
    OutlineInputBorder border(Color color, [double width = 1.2]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecoration(
      hintText: '••••••••',
      errorText: error,
      filled: true,
      fillColor: HoneycombPageScaffold.sheetColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      enabledBorder: border(AppColors.backgroundBlue),
      focusedBorder: border(AppColors.primaryBlue, 2),
      errorBorder: border(AppColors.peach, 1.5),
      focusedErrorBorder: border(AppColors.peach, 2),
      suffixIcon: IconButton(
        onPressed: onToggle,
        tooltip: obscured ? 'إظهار' : 'إخفاء',
        icon: Icon(
          obscured ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          color: AppColors.grey,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // One toggle state for BOTH new-password fields, same as
    // registration -- showing one while hiding the other confuses more
    // than it helps. Either eye flips both.
    void toggleNew() =>
        setState(() => _obscureNewPassword = !_obscureNewPassword);

    return HoneycombPageScaffold(
      title: 'تغيير كلمة المرور',
      onBack: _handleBack,
      headerHeight: 170,
      sheetTopGap: 44,
      titleSize: 24,
      sheetPadding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: BarSectionCard.shadow,
            ),
            child: Row(
              children: [
                TintedIconTile(
                  icon: Icons.verified_user_outlined,
                  color: AppColors.honeyDark,
                  background: AppColors.honey.withValues(alpha: 0.35),
                  size: 46,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'أدخل كلمة مرورك الحالية، ثم اختر كلمة مرور قوية لا تستخدمها في حسابات أخرى.',
                    style: AppTextStyles.bodySmall.copyWith(
                      height: 1.6,
                      color: AppColors.textBrown.withValues(alpha: 0.75),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          BarSectionCard(
            title: 'كلمة المرور',
            icon: Icons.lock_outline_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const RequiredFieldLabel('كلمة المرور الحالية'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _currentPasswordController,
                  focusNode: _currentPasswordFocus,
                  obscureText: _obscureCurrentPassword,
                  onChanged: (_) =>
                      setState(() => _currentPasswordError = null),
                  decoration: _fieldDecoration(
                    error: _currentPasswordError,
                    obscured: _obscureCurrentPassword,
                    onToggle: () => setState(
                      () => _obscureCurrentPassword = !_obscureCurrentPassword,
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                const RequiredFieldLabel('كلمة المرور الجديدة'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _newPasswordController,
                  focusNode: _newPasswordFocus,
                  obscureText: _obscureNewPassword,
                  onChanged: (_) => setState(() => _newPasswordError = null),
                    decoration: _fieldDecoration(
                    error: _newPasswordError,
                    obscured: _obscureNewPassword,
                    onToggle: toggleNew,
                  ),
                ),
                if (_newPasswordError == null)
                  PasswordStrengthIndicator(
                    password: _newPasswordController.text,
                    soft: true,
                  ),
                const SizedBox(height: 18),

                const RequiredFieldLabel('تأكيد كلمة المرور الجديدة'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _confirmPasswordController,
                  focusNode: _confirmPasswordFocus,
                  obscureText: _obscureNewPassword,
                  onChanged: (_) =>
                      setState(() => _confirmPasswordError = null),
                  decoration: _fieldDecoration(
                    error: _confirmPasswordError,
                    obscured: _obscureNewPassword,
                    onToggle: toggleNew,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _onSubmit,
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: AppColors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text('حفظ كلمة المرور الجديدة'),
            ),
          ),
        ],
      ),
    );
  }
}