import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../work/work_rules.dart';

/// The three stages an accepted application goes through, drawn as one
/// horizontal strip: القبول -> التسليم -> الاعتماد.
///
/// Horizontal on purpose: three short steps are read in a glance, and
/// the card stays short on a screen that already holds several cards.
///
/// [submitted] turns the middle step on by itself the moment the
/// Seeker uploads their work, so the Provider sees the progress on the
/// applicant's profile without opening anything.
class ApplicantWorkTimeline extends StatelessWidget {
  const ApplicantWorkTimeline({
    super.key,
    required this.submitted,
    this.approved = false,
    this.stage = '',
    this.revisionsUsed = 0,
    this.maxRevisions = 0,
  });

  final bool submitted;
  final bool approved;

  /// The work stage (WorkStage). When given, the middle step shows a
  /// revision in progress, and the last one a missed deadline.
  final String stage;
  final int revisionsUsed;
  final int maxRevisions;

  @override
  Widget build(BuildContext context) {
    final inRevision = stage == WorkStage.revision;
    final failed = stage == WorkStage.failed;
    final waiting = stage == WorkStage.submitted || (submitted && !approved);
    final deliveredNow = submitted && !inRevision && !failed;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Step(label: 'القبول', done: true),
        _Connector(done: submitted),
        _Step(
          label: inRevision
              ? WorkLabels.revisionOf(revisionsUsed, maxRevisions)
              : 'التسليم',
          done: deliveredNow,
          current: !deliveredNow && !failed,
          revision: inRevision,
        ),
        _Connector(done: approved),
        _Step(
          label: failed ? 'لم يُسلَّم' : 'الاعتماد',
          done: approved,
          current: waiting && !approved && !inRevision && !failed,
          failed: failed,
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.label,
    required this.done,
    this.current = false,
    this.revision = false,
    this.failed = false,
  });

  final String label;
  final bool done;
  final bool current;
  final bool revision;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    if (failed || revision) {
      final color = failed ? AppColors.grey : AppColors.peach;
      return SizedBox(
        width: 74,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 1.6),
              ),
              alignment: Alignment.center,
              child: Icon(
                failed ? Icons.close_rounded : Icons.edit_rounded,
                size: 17,
                color: failed ? AppColors.grey : AppColors.textBrown,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: AppTextStyles.captionBold.copyWith(
                color: failed ? AppColors.grey : AppColors.textBrown,
              ),
            ),
          ],
        ),
      );
    }

    final Color border = done
        ? AppColors.successDark
        : (current ? AppColors.honey : AppColors.lightGrey);

    final Color fill = done
        ? AppColors.successDark
        : (current ? AppColors.honey.withValues(alpha: 0.35) : AppColors.white);

    return SizedBox(
      width: 74,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: fill,
              shape: BoxShape.circle,
              border: Border.all(color: border, width: 1.6),
            ),
            alignment: Alignment.center,
            child: Icon(
              done
                  ? Icons.check_rounded
                  : (current ? Icons.hourglass_bottom_rounded : Icons.lock_outline_rounded),
              size: 17,
              color: done
                  ? AppColors.white
                  : (current ? AppColors.textBrown : AppColors.grey),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.captionBold.copyWith(
              color: done || current ? AppColors.textBrown : AppColors.grey,
            ),
          ),
        ],
      ),
    );
  }
}

class _Connector extends StatelessWidget {
  const _Connector({required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(top: 17),
        child: Container(
          height: 3,
          decoration: BoxDecoration(
            color: done ? AppColors.successDark : AppColors.lightGrey,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}
