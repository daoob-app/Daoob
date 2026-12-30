import 'package:flutter/material.dart';

import '../../services/account_deletion_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'password_visibility_toggle.dart';
/// The "delete your account?" bottom sheet -- shared by Seeker and
/// Provider settings, since the confirmation flow (warn, ask for the
/// current password, delete) is identical for both; only the
/// Firestore collection differs.
///
/// Reuses the same bee illustration as LogoutConfirmationSheet for
/// now -- swap the asset path below once a dedicated "bee with an X"
/// image exists.
///
/// [roleCollection] is 'seekers' or 'providers'. On success the
/// account is gone and the user is signed out -- [onDeleted] should
/// navigate back to the landing/login screen.
class DeleteAccountSheet extends StatefulWidget {
  const DeleteAccountSheet({
    super.key,
    required this.roleCollection,
    required this.onDeleted,
  });

  final String roleCollection;
  final VoidCallback onDeleted;

  static Future<void> show(
    BuildContext context, {
    required String roleCollection,
    required VoidCallback onDeleted,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) =>
          DeleteAccountSheet(roleCollection: roleCollection, onDeleted: onDeleted),
    );
  }

  @override
  State<DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<DeleteAccountSheet> {
  final _service = AccountDeletionService();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isDeleting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete() async {
    if (_passwordController.text.isEmpty) {
      setState(() => _errorMessage = 'الرجاء إدخال كلمة المرور للتأكيد');
      return;
    }

    setState(() {
      _isDeleting = true;
      _errorMessage = null;
    });

    // Capture callback before Firebase Auth deletes and signs out the user.
    // The sheet may be unmounted by an auth-state navigation change.
    final onDeleted = widget.onDeleted;
    final error = await _service.deleteAccount(
      currentPassword: _passwordController.text,
      roleCollection: widget.roleCollection,
    );

    if (error == null) {
      // The caller navigates to LandingView with
      // LandingView.accountDeletedArgument. LandingView displays the
      // existing "تم حذف حسابك بنجاح" success dialog there.
      // Do not pop the sheet first: the caller replaces the route stack.
      onDeleted();
      return;
    }

    if (!mounted) return;
    setState(() {
      _isDeleting = false;
      _errorMessage = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          20,
          24,
          MediaQuery.of(context).viewInsets.bottom + 30,
        ),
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
            Image.asset('assets/images/character/bee_delete_account.png', height: 100),
            const SizedBox(height: 12),
            Text(
              'هل أنت متأكد من حذف حسابك؟',
              style: AppTextStyles.subheading.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'سيتم حذف حسابك وجميع بياناتك بشكل نهائي، ولا يمكن التراجع عن هذا الإجراء.',
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
                               TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              onChanged: (_) => setState(() => _errorMessage = null),
              decoration: InputDecoration(
                hintText: 'كلمة المرور',
                errorText: _errorMessage,
                suffixIcon: PasswordVisibilityIcon(
                  obscured: _obscurePassword,
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
            ),    
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: _isDeleting ? null : _confirmDelete,
                child: _isDeleting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: AppColors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('حذف الحساب'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _isDeleting ? null : () => Navigator.pop(context),
                child: const Text('إلغاء'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}