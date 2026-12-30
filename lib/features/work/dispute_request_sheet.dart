import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/char_counter.dart';
import '../../core/widgets/required_field_label.dart';
import '../../services/work_service.dart';
import '../seeker/models/seeker_application_model.dart';
import 'work_rules.dart';
import 'work_widgets.dart';

/// Seeker -- «الاعتراض على طلب التعديل».
///
/// For a revision request that is outside what was agreed (a different
/// piece of work, not a change to the delivered one). The Seeker picks a
/// reason and explains it; an Admin compares the opportunity with the
/// request and decides. While the dispute is open the application shows
/// «معلّق» and its deadline is paused, so no failure can be counted.
///
/// Same layout as the reject-applicant sheet: radio rows, a required
/// field with the shared counter, the error under it.
///
/// Returns true once the dispute was sent.
class DisputeRequestSheet extends StatefulWidget {
  const DisputeRequestSheet({super.key, required this.application});

  final SeekerApplicationModel application;

  static Future<bool> show(
    BuildContext context, {
    required SeekerApplicationModel application,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      // Keeps the tall sheet below the status bar.
      useSafeArea: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => Padding(
        padding: MediaQuery.of(context).viewInsets,
        child: DisputeRequestSheet(application: application),
      ),
    );
    return result ?? false;
  }

  @override
  State<DisputeRequestSheet> createState() => _DisputeRequestSheetState();
}

class _DisputeRequestSheetState extends State<DisputeRequestSheet> {
  final WorkService _service = WorkService();
  final TextEditingController _noteController = TextEditingController();

  String? _reason;
  bool _isSending = false;

  /// Under the reasons (none picked) or under the note.
  String? _reasonError;
  String? _noteError;

  /// From the server (the request changed, the window passed...).
  String? _errorMessage;

  SeekerApplicationModel get _application => widget.application;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reasonError = _reason == null
        ? WorkMessages.disputeReasonRequired
        : null;
    final noteError = WorkService.validateDisputeNote(_noteController.text);
    if (reasonError != null || noteError != null) {
      setState(() {
        _reasonError = reasonError;
        _noteError = noteError;
      });
      return;
    }

    setState(() {
      _isSending = true;
      _errorMessage = null;
    });
    try {
      await _service.openDispute(
        applicationId: _application.id,
        reason: _reason!,
        note: _noteController.text,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } on WorkException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _errorMessage = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final until = _application.disputeAllowedUntil;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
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
            Center(
              child: Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: AppColors.honey.withValues(alpha: 0.35),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.gavel_rounded,
                  size: 32,
                  color: AppColors.textBrown,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'الاعتراض على طلب التعديل',
              style: AppTextStyles.titleBold,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'إذا طلب مقدم الفرصة عملًا غير المتفق عليه، ترسل الاعتراض للإدارة '
              'لتقارن وصف الفرصة بطلب التعديل وتقرر.',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),

            // The request being disputed, as the Seeker received it.
            RevisionRequestBox(
              note: _application.revisionNote,
              revisionsUsed: _application.revisionsUsed,
              maxRevisions: _application.maxRevisions,
              compact: true,
            ),
            const SizedBox(height: 16),

            const RequiredFieldLabel('سبب الاعتراض'),
            const SizedBox(height: 8),
            for (final reason in DisputeReason.values) _reasonRow(reason),
            if (_reasonError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _reasonError!,
                  style: AppTextStyles.caption.copyWith(color: AppColors.error),
                ),
              ),

            const SizedBox(height: 6),
            const RequiredFieldLabel('اشرح ما الذي يخالف الاتفاق'),
            const SizedBox(height: 6),
            TextField(
              controller: _noteController,
              enabled: !_isSending,
              minLines: 3,
              maxLines: 6,
              onChanged: (_) {
                if (_noteError != null) setState(() => _noteError = null);
              },
              decoration: InputDecoration(
                hintText:
                    'مثال: الفرصة تصميم شعار للمقهى، والمطلوب الآن تصميم دعوة لورشة عمل.',
                errorText: _noteError,
                errorMaxLines: 2,
              ),
            ),
            CharCounter(
              controller: _noteController,
              max: WorkRules.maxDisputeNoteLength,
            ),

            const SizedBox(height: 12),
            _info(
              'يصبح طلبك معلّقًا ويتوقف موعد التسليم حتى تقرر الإدارة، فلا '
              'يُحسب عليك إخفاق أثناء المراجعة.',
              Icons.pause_circle_outline_rounded,
            ),
            const SizedBox(height: 8),
            _info(
              'إن قُبل اعتراضك يُعتمد العمل المسلَّم ويُضاف المبلغ إلى محفظتك. '
              'وإن رُفض تكمل التعديل بالوقت المتبقي مع '
              '${WorkRules.disputeExtraTime.inHours} ساعة إضافية.',
              Icons.balance_rounded,
            ),
            if (until != null) ...[
              const SizedBox(height: 8),
              _info(
                'يمكنك الاعتراض حتى ${formatWorkDateTime(until)}.',
                Icons.info_outline,
              ),
            ],

            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
                textAlign: TextAlign.center,
              ),
            ],

            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _isSending ? null : _send,
              child: _isSending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.white,
                      ),
                    )
                  : const Text('إرسال الاعتراض'),
            ),
          ],
        ),
      ),
    );
  }

  /// One reason, as a radio row (same as the rejection reasons).
  Widget _reasonRow(String reason) {
    final selected = _reason == reason;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _isSending
            ? null
            : () => setState(() {
                _reason = reason;
                _reasonError = null;
              }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.backgroundBlue : AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? AppColors.primaryBlue
                  : (_reasonError != null
                        ? AppColors.error
                        : AppColors.lightGrey),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                size: 20,
                color: selected ? AppColors.primaryBlue : AppColors.grey,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  WorkLabels.disputeReason(reason),
                  style: AppTextStyles.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _info(String text, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primaryBlue),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: AppTextStyles.bodySmall)),
      ],
    );
  }
}
