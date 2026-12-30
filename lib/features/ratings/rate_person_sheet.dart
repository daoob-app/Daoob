import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_message_dialog.dart';
import '../../services/portfolio_service.dart';
import '../../services/rating_service.dart';
import 'rating_models.dart';
import 'rating_names.dart';
import 'rating_refresh.dart';

/// Opens the rating sheet and writes the rating. Used by both sides:
///   * the Provider rates the Seeker  (toSeeker: true,  personLabel: 'الباحث')
///   * the Seeker rates the Provider  (toSeeker: false, personLabel: 'مقدم الفرصة')
///
/// The name under the title is loaded here when it is not given.
/// For the Seeker, when the Provider allowed it and there is an image,
/// the sheet also has the portfolio switch.
///
/// Returns true when a rating was sent. A failure never touches the
/// approval or the payment: it only shows a message inside the sheet.
class RatingFlow {
  RatingFlow._();

  static Future<bool> show(
    BuildContext context, {
    required String applicationId,
    required String opportunityId,
    required String ratedId,
    required bool toSeeker,
    required String personLabel,
    DateTime? approvedAt,
    String? personName,
  }) async {
    final service = RatingService();
    final portfolio = PortfolioService();

    final shownName =
        personName ?? await RatingNames.of(ratedId, isProvider: !toSeeker);

    var offerPortfolio = false;
    if (!toSeeker) {
      offerPortfolio =
          await portfolio.canOffer(applicationId) &&
          !await portfolio.exists(applicationId);
    }
    if (!context.mounted) return false;

    String? portfolioError;

    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RatePersonSheet(
        personLabel: personLabel,
        personName: shownName,
        offerPortfolio: offerPortfolio,
        onSubmit: (stars, note, addToPortfolio) async {
          try {
            await service.submitRating(
              applicationId: applicationId,
              opportunityId: opportunityId,
              ratedId: ratedId,
              toSeeker: toSeeker,
              stars: stars,
              note: note,
              approvedAt: approvedAt,
            );
          } on RatingException catch (e) {
            return e.message;
          }
          // The rating is saved. A portfolio failure must not undo it.
          if (addToPortfolio) {
            try {
              await portfolio.addApprovedWork(applicationId);
            } on PortfolioException catch (e) {
              portfolioError = e.message;
            }
          }
          return null;
        },
      ),
    );

    if (sent == true && context.mounted) {
      if (portfolioError != null) {
        await AppMessageDialog.error(
          context,
          title: 'تم إرسال التقييم',
          message: 'لكن تعذرت إضافة العمل إلى معرضك: $portfolioError',
        );
      } else {
        await AppMessageDialog.success(
          context,
          title: 'تم إرسال التقييم',
          message: 'شكرًا لك',
          autoClose: const Duration(seconds: 2),
        );
      }
    }
    if (sent == true) RatingRefresh.bump();
    return sent == true;
  }
}

/// Stars (1-5), an optional note, and (Seeker only) the portfolio
/// switch. «لاحقًا» just closes it.
class RatePersonSheet extends StatefulWidget {
  const RatePersonSheet({
    super.key,
    required this.personLabel,
    required this.onSubmit,
    this.personName,
    this.offerPortfolio = false,
  });

  final String personLabel;
  final String? personName;
  final bool offerPortfolio;

  /// Returns null on success, or a ready-to-show error message.
  final Future<String?> Function(int stars, String note, bool addToPortfolio)
  onSubmit;

  @override
  State<RatePersonSheet> createState() => _RatePersonSheetState();
}

class _RatePersonSheetState extends State<RatePersonSheet> {
  final _note = TextEditingController();
  int _stars = 0;
  bool _addToPortfolio = true;
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String get _starsLabel => switch (_stars) {
    1 => 'ضعيف',
    2 => 'مقبول',
    3 => 'جيد',
    4 => 'جيد جدًا',
    5 => 'ممتاز',
    _ => 'اختر عدد النجوم',
  };

  Future<void> _submit() async {
    if (_stars == 0 || _isSaving) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    final error = await widget.onSubmit(
      _stars,
      _note.text,
      widget.offerPortfolio && _addToPortfolio,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _isSaving = false;
        _error = error;
      });
    }
  }

  Widget _portfolioSwitch() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.lightGrey),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primaryBlue.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.photo_library_outlined,
              color: AppColors.primaryBlue,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'إضافة العمل إلى معرضي',
                  style: AppTextStyles.labelBold.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  'يبقى مخفيًا حتى تُظهره أنت',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
          Switch(
            value: _addToPortfolio,
            onChanged: _isSaving
                ? null
                : (value) => setState(() => _addToPortfolio = value),
            thumbColor: const WidgetStatePropertyAll(AppColors.white),
            trackColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? AppColors.primaryBlue
                  : AppColors.lightGrey,
            ),
            trackOutlineColor: const WidgetStatePropertyAll(
              Colors.transparent,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.personName;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            20,
            24,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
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
                Text(
                  'قيّم ${widget.personLabel}',
                  style: AppTextStyles.titleBold,
                ),
                if (name != null && name.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(name, style: AppTextStyles.caption),
                ],
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 1; i <= RatingRules.maxStars; i++)
                      IconButton(
                        onPressed: _isSaving
                            ? null
                            : () => setState(() => _stars = i),
                        tooltip: '$i من ${RatingRules.maxStars}',
                        icon: Icon(
                          Icons.star_rounded,
                          size: 40,
                          color: i <= _stars
                              ? AppColors.honey
                              : AppColors.lightGrey,
                        ),
                      ),
                  ],
                ),
                Center(
                  child: Text(
                    _starsLabel,
                    style: AppTextStyles.labelBold.copyWith(
                      color: _stars == 0 ? AppColors.grey : AppColors.honeyDark,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('ملاحظة (اختيارية)', style: AppTextStyles.labelBold),
                const SizedBox(height: 6),
                TextField(
                  controller: _note,
                  enabled: !_isSaving,
                  maxLines: 3,
                  maxLength: RatingRules.maxNoteLength,
                  decoration: const InputDecoration(
                    hintText: 'اكتب ملاحظتك هنا',
                  ),
                ),
                if (widget.offerPortfolio) ...[
                  const SizedBox(height: 8),
                  _portfolioSwitch(),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: (_stars == 0 || _isSaving) ? null : _submit,
                  child: _isSaving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('إرسال التقييم'),
                ),
                TextButton(
                  onPressed: _isSaving
                      ? null
                      : () => Navigator.pop(context, false),
                  child: const Text('لاحقًا'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}