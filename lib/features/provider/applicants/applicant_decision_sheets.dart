import 'package:flutter/material.dart';

import '../../../services/applicant_review_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/char_counter.dart';
import '../../../core/widgets/count_text.dart';
import '../../../core/widgets/required_field_label.dart';
import '../models/provider_opportunity_model.dart';
import 'applicant_labels.dart';

/// Confirmation sheet for accepting an applicant.
///
/// Accepting fills the opportunity, so the sheet says plainly what
/// happens to the other applicants before the Provider commits.
/// [onConfirm] returns null on success, or an error message to show.
class AcceptApplicantSheet extends StatefulWidget {
  const AcceptApplicantSheet({
    super.key,
    required this.applicantName,
    required this.opportunity,
    required this.onConfirm,
    this.confirmLabel = 'تأكيد القبول',
  });

  final String applicantName;
  final ProviderOpportunityModel opportunity;
  final Future<String?> Function() onConfirm;
  final String confirmLabel;

  /// Returns true when the Provider confirmed (and [onConfirm] passed).
  static Future<bool> show(
    BuildContext context, {
    required String applicantName,
    required ProviderOpportunityModel opportunity,
    required Future<String?> Function() onConfirm,
    String confirmLabel = 'تأكيد القبول',
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AcceptApplicantSheet(
        applicantName: applicantName,
        opportunity: opportunity,
        onConfirm: onConfirm,
        confirmLabel: confirmLabel,
      ),
    );

    return result ?? false;
  }

  @override
  State<AcceptApplicantSheet> createState() => _AcceptApplicantSheetState();
}

class _AcceptApplicantSheetState extends State<AcceptApplicantSheet> {
  bool _isSaving = false;
  String? _errorMessage;

  Future<void> _confirm() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final error = await widget.onConfirm();
    if (!mounted) return;

    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _isSaving = false;
        _errorMessage = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final opportunity = widget.opportunity;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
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
            Container(
              width: 70,
              height: 70,
              decoration: const BoxDecoration(
                color: AppColors.successLight,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.check_rounded,
                size: 34,
                color: AppColors.successDark,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              ApplicantMessages.acceptTitle(widget.applicantName),
              style: AppTextStyles.titleBold,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              ApplicantMessages.acceptExplanation,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            _detailTile(
              icon: Icons.work_outline_rounded,
              label: 'الفرصة',
              value: opportunity.title,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _detailTile(
                    icon: Icons.payments_outlined,
                    label: 'المبلغ',
                    value:
                        '${CountText.digits(opportunity.paymentAmount.round())} ريال',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _detailTile(
                    icon: Icons.calendar_today_outlined,
                    label: 'موعد التسليم',
                    value:
                        '${CountText.digits(opportunity.deadline.day)}/'
                        '${CountText.digits(opportunity.deadline.month)}/'
                        '${CountText.digits(opportunity.deadline.year)}',
                  ),
                ),
              ],
            ),
            if (opportunity.deadline.difference(DateTime.now()) <
                const Duration(days: 1)) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.honey.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  ApplicantMessages.acceptDeadlineSoon,
                  style: AppTextStyles.bodySmall,
                ),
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
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _confirm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: AppColors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(widget.confirmLabel),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.success,
                  side: const BorderSide(color: AppColors.success, width: 1.5),
                ),
                onPressed: _isSaving ? null : () => Navigator.pop(context, false),
                child: const Text('رجوع'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One white box with a grey border: the icon and the label above,
  /// the value below.
  Widget _detailTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: AppColors.primaryBlue),
              const SizedBox(width: 6),
              Text(label, style: AppTextStyles.captionSemiBold),
            ],
          ),
          const SizedBox(height: 6),
          Text(value, style: AppTextStyles.labelBold),
        ],
      ),
    );
  }
}

/// Rejection sheet: a required reason, and a free-text note that only
/// appears when "سبب آخر" is chosen.
class RejectApplicantSheet extends StatefulWidget {
  const RejectApplicantSheet({
    super.key,
    required this.applicantName,
    required this.onConfirm,
  });

  static const int maxNoteLength = 200;

  final String applicantName;

  /// Returns null on success, or an error message to show.
  final Future<String?> Function({required String reason, String note})
      onConfirm;

  /// Returns true when the applicant was rejected.
  static Future<bool> show(
    BuildContext context, {
    required String applicantName,
    required Future<String?> Function({required String reason, String note})
        onConfirm,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        // Lifts the sheet above the keyboard when the note is open.
        padding: MediaQuery.of(context).viewInsets,
        child: RejectApplicantSheet(
          applicantName: applicantName,
          onConfirm: onConfirm,
        ),
      ),
    );

    return result ?? false;
  }

  @override
  State<RejectApplicantSheet> createState() => _RejectApplicantSheetState();
}

class _RejectApplicantSheetState extends State<RejectApplicantSheet> {
  final TextEditingController _noteController = TextEditingController();

  String _reason = 'skills';
  bool _isSaving = false;

  /// Set when the note is missing or too long; null while it is fine.
  String? _noteError;
  String? _errorMessage;

  bool get _isOther => _reason == 'other';

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final note = _noteController.text.trim();

    // The note is the whole reason when "other" is picked, so it can't
    // be empty there.
    if (_isOther && note.isEmpty) {
      setState(() => _noteError = ApplicantMessages.rejectionReasonRequired);
      return;
    }
    if (_isOther && note.length > RejectApplicantSheet.maxNoteLength) {
      setState(() => _noteError = ApplicantMessages.rejectionReasonTooLong);
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _noteError = null;
    });

    final error = await widget.onConfirm(reason: _reason, note: note);
    if (!mounted) return;

    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _isSaving = false;
        _errorMessage = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
            // Same layout as the accept sheet: a circle with the icon in
            // the middle, the title, then the grey explanation.
            Center(
              child: Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.close_rounded,
                  size: 34,
                  color: AppColors.error,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              ApplicantMessages.rejectTitle(widget.applicantName),
              style: AppTextStyles.titleBold,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              ApplicantMessages.rejectIntro,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            ...ApplicantLabels.rejectionReasons.entries.map((entry) {
              final selected = _reason == entry.key;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _isSaving
                      ? null
                      : () => setState(() {
                          _reason = entry.key;
                          _noteError = null;
                        }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.backgroundBlue : AppColors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? AppColors.primaryBlue
                            : AppColors.lightGrey,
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
                          child: Text(entry.value, style: AppTextStyles.bodySmall),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            // The note field only exists for "other", where it carries
            // the whole reason.
            if (_isOther) ...[
              const SizedBox(height: 6),
              // Same required label (red *) as every other form.
              const RequiredFieldLabel('توضيح السبب'),
              const SizedBox(height: 6),
              TextField(
                controller: _noteController,
                maxLines: 3,
                onChanged: (_) => setState(() => _noteError = null),
                decoration: InputDecoration(
                  hintText: 'سبب واضح ومختصر...',
                  errorText: _noteError,
                ),
              ),
              // Same counter as the other fields (characters left, red
              // past the limit) instead of Flutter's built-in "0/200".
              CharCounter(
                controller: _noteController,
                max: RejectApplicantSheet.maxNoteLength,
              ),
            ],

            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
              ),
            ],

            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _isSaving ? null : _confirm,
              // Same red and white text as the «رفض» button that opened
              // this sheet.
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: AppColors.white,
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: AppColors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      'تأكيد الرفض',
                      style: AppTextStyles.button.copyWith(
                        color: AppColors.white,
                      ),
                    ),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error, width: 1.5),
              ),
              onPressed: _isSaving ? null : () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Confirmation sheet for approving the delivered work.
/// [onConfirm] returns null on success, or an error message to show.
class ApproveWorkSheet extends StatefulWidget {
  const ApproveWorkSheet({
    super.key,
    required this.applicantName,
    required this.onConfirm,
  });

  final String applicantName;
  final Future<String?> Function() onConfirm;

  /// Returns true when the work was approved.
  static Future<bool> show(
    BuildContext context, {
    required String applicantName,
    required Future<String?> Function() onConfirm,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ApproveWorkSheet(
        applicantName: applicantName,
        onConfirm: onConfirm,
      ),
    );

    return result ?? false;
  }

  @override
  State<ApproveWorkSheet> createState() => _ApproveWorkSheetState();
}

class _ApproveWorkSheetState extends State<ApproveWorkSheet> {
  bool _isSaving = false;
  String? _errorMessage;

  Future<void> _confirm() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final error = await widget.onConfirm();
    if (!mounted) return;

    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _isSaving = false;
        _errorMessage = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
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
            Container(
              width: 70,
              height: 70,
              decoration: const BoxDecoration(
                color: AppColors.successLight,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.verified_outlined,
                size: 34,
                color: AppColors.successDark,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              ApplicantMessages.approveTitle,
              style: AppTextStyles.titleBold,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              ApplicantMessages.approveExplanation,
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
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _confirm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: AppColors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('تأكيد الاعتماد'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.success,
                  side: const BorderSide(color: AppColors.success, width: 1.5),
                ),
                onPressed: _isSaving ? null : () => Navigator.pop(context, false),
                child: const Text('رجوع'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}