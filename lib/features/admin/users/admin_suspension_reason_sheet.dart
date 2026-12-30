import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/char_counter.dart';
import '../../../core/widgets/required_field_label.dart';
import '../../../services/admin_service.dart';
import 'admin_user_details_controller.dart';

/// «إيقاف الحساب» -- asks the Admin for the reason before suspending an
/// account, in the same layout as the other Admin decision sheets.
///
/// The reason is required: empty or spaces-only text is refused here
/// (and again by AdminService). [onSubmit] performs the suspension and
/// returns null on success or an Arabic error, which is shown in the
/// sheet so the Admin can retry without retyping. While it runs the
/// buttons are disabled and the sheet can't be closed, so the request
/// is never sent twice.
///
/// Returns true when the account was suspended.
class AdminSuspensionReasonSheet extends StatefulWidget {
  const AdminSuspensionReasonSheet({
    super.key,
    required this.userName,
    required this.onSubmit,
  });

  final String userName;
  final Future<String?> Function(String reason) onSubmit;

  static Future<bool> show(
    BuildContext context, {
    required String userName,
    required Future<String?> Function(String reason) onSubmit,
  }) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AdminSuspensionReasonSheet(
        userName: userName,
        onSubmit: onSubmit,
      ),
    );
    return done == true;
  }

  @override
  State<AdminSuspensionReasonSheet> createState() =>
      _AdminSuspensionReasonSheetState();
}

class _AdminSuspensionReasonSheetState
    extends State<AdminSuspensionReasonSheet> {
  final TextEditingController _reasonController = TextEditingController();

  String? _error;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_isSubmitting) return;
    final reason = _reasonController.text;
    final invalid = AdminUserDetailsController.validateReason(reason);
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    final error = await widget.onSubmit(reason.trim());
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _isSubmitting = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.userName.isNotEmpty ? widget.userName : 'هذا المستخدم';

    return PopScope(
      canPop: !_isSubmitting,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(26, 20, 26, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 45,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.lightGrey,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Image.asset(
                  'assets/images/character/bee_hands_on_hips.png',
                  height: 104,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
                const SizedBox(height: 16),
                Text(
                  'إيقاف الحساب',
                  style: AppTextStyles.titleBold.copyWith(
                    color: AppColors.error,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  'سيتم إيقاف حساب $name لمخالفته اتفاقية مستخدمي دؤوب. '
                  'لن يتمكن من بدء التزامات جديدة، ويمكنه إكمال الأعمال '
                  'المقبولة قبل الإيقاف فقط. سيظهر السبب للمستخدم.',
                  style: AppTextStyles.bodySmall.copyWith(height: 1.7),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                const RequiredFieldLabel('سبب الإيقاف'),
                const SizedBox(height: 6),
                TextField(
                  controller: _reasonController,
                  enabled: !_isSubmitting,
                  minLines: 3,
                  maxLines: 5,
                  textInputAction: TextInputAction.newline,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: InputDecoration(
                    hintText: 'مثال: نشر محتوى مخالف لاتفاقية المستخدم.',
                    errorText: _error,
                    errorMaxLines: 3,
                  ),
                ),
                CharCounter(
                  controller: _reasonController,
                  max: AdminService.maxSuspensionReasonLength,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: AppColors.white,
                  ),
                  onPressed: _isSubmitting ? null : _confirm,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: AppColors.white,
                          ),
                        )
                      : const Text('تأكيد الإيقاف'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: _isSubmitting
                      ? null
                      : () => Navigator.pop(context, false),
                  child: const Text('إلغاء'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
