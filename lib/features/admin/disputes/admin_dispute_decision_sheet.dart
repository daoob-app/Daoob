import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/char_counter.dart';
import '../../../core/widgets/required_field_label.dart';
import '../../../services/admin_dispute_service.dart';
import '../../work/work_rules.dart';

/// "Are you sure?" bottom sheet before accepting or rejecting a dispute
/// -- the same layout as AdminVerificationDecisionSheet, plus the reason
/// for the decision, which both sides receive.
///
/// Only asks; the review screen performs the decision. Returns the
/// trimmed note when the Admin confirms, null otherwise.
class AdminDisputeDecisionSheet extends StatefulWidget {
  const AdminDisputeDecisionSheet({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.confirmColor,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final Color confirmColor;

  static Future<String?> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    required Color confirmColor,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: MediaQuery.of(context).viewInsets,
        child: AdminDisputeDecisionSheet(
          title: title,
          message: message,
          confirmLabel: confirmLabel,
          confirmColor: confirmColor,
        ),
      ),
    );
  }

  @override
  State<AdminDisputeDecisionSheet> createState() =>
      _AdminDisputeDecisionSheetState();
}

class _AdminDisputeDecisionSheetState extends State<AdminDisputeDecisionSheet> {
  final TextEditingController _noteController = TextEditingController();
  String? _noteError;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _confirm() {
    final error = AdminDisputeService.validateDecisionNote(_noteController.text);
    if (error != null) {
      setState(() => _noteError = error);
      return;
    }
    Navigator.pop(context, _noteController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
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
              'assets/images/character/bee_looking_at_screen.png',
              height: 112,
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),
            Text(
              widget.title,
              style: AppTextStyles.titleBold,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              widget.message,
              style: AppTextStyles.bodySmall.copyWith(height: 1.7),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            const RequiredFieldLabel('سبب القرار (يصل للباحث ومقدم الفرصة)'),
            const SizedBox(height: 6),
            TextField(
              controller: _noteController,
              minLines: 3,
              maxLines: 5,
              onChanged: (_) {
                if (_noteError != null) setState(() => _noteError = null);
              },
              decoration: InputDecoration(
                hintText: 'مثال: وصف الفرصة تصميم شعار فقط، والمطلوب عمل مختلف.',
                errorText: _noteError,
                errorMaxLines: 2,
              ),
            ),
            CharCounter(
              controller: _noteController,
              max: WorkRules.maxDisputeNoteLength,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.confirmColor,
                foregroundColor: AppColors.white,
              ),
              onPressed: _confirm,
              child: Text(widget.confirmLabel),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
          ],
        ),
      ),
    );
  }
}
