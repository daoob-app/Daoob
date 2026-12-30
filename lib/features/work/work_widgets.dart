import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/image_viewer_page.dart';
import '../../core/widgets/link_tile.dart';
import '../../services/work_service.dart';
import 'work_rules.dart';
import 'work_submission_model.dart';

/// Pieces shared by the Provider's review screen and the Seeker's
/// application details: a delivered version, the locked originals, and
/// the opened ones.

String formatWorkDate(DateTime date) =>
    '${date.day}/${date.month}/${date.year}';

String formatWorkDateTime(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  return '${formatWorkDate(date)} $hour:$minute ${date.hour < 12 ? 'ص' : 'م'}';
}

/// A white section card with the honey bar, like the rest of the
/// applicant screens.
class WorkSectionCard extends StatelessWidget {
  const WorkSectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 20,
                decoration: BoxDecoration(
                  color: AppColors.honey,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 8),
              Icon(icon, color: AppColors.primaryBlue, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.subheading.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// The watermarked previews of one version. Tapping opens them full
/// screen, zoom only (no saving).
class WorkPreviewGrid extends StatelessWidget {
  const WorkPreviewGrid({super.key, required this.previews});

  final List<Uint8List> previews;

  @override
  Widget build(BuildContext context) {
    if (previews.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < previews.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          GestureDetector(
            onTap: () => ImageViewerPage.open(
              context,
              images: previews,
              initialIndex: i,
              allowSave: false,
            ),
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.memory(
                    previews[i],
                    width: double.infinity,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.low,
                    errorBuilder: (context, error, stackTrace) => Container(
                      height: 120,
                      color: AppColors.lightGrey,
                      alignment: Alignment.center,
                      child: Text(
                        'تعذر عرض هذه الصورة',
                        style: AppTextStyles.bodySmall,
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: 8,
                  start: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'معاينة · جودة منخفضة',
                      style: AppTextStyles.captionBold.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// «روابط الملفات الأصلية مقفلة»: what the Provider gets on approval.
class LockedOriginalsNote extends StatelessWidget {
  const LockedOriginalsNote({
    super.key,
    required this.linkCount,
    required this.imageCount,
    this.explainWhy = true,
  });

  final int linkCount;
  final int imageCount;
  final bool explainWhy;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      if (linkCount > 0) '$linkCount ${linkCount == 1 ? 'رابط' : 'روابط'}',
      if (imageCount > 0)
        '$imageCount ${imageCount == 1 ? 'صورة أصلية' : 'صور أصلية'}',
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.backgroundBlue,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lock_rounded, color: AppColors.primaryBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  parts.isEmpty
                      ? WorkMessages.filesLocked
                      : '${parts.join(' و')} مقفلة، وتُفتح فور اعتماد العمل.',
                  style: AppTextStyles.labelBold,
                ),
              ),
            ],
          ),
          if (explainWhy) ...[
            const SizedBox(height: 8),
            Text(
              'لماذا القفل؟ سلّم الباحث قبل أن يصله المبلغ. المعاينة تكفي للحكم '
              'على العمل ولا تكفي لاستخدامه، فلا يستفيد أحد من عمل لم يُدفع ثمنه.',
              style: AppTextStyles.caption,
            ),
          ],
        ],
      ),
    );
  }
}

/// The opened originals: links (open / copy) and full-quality images
/// (zoom and save).
class OriginalFilesView extends StatelessWidget {
  const OriginalFilesView({super.key, required this.originals});

  final WorkOriginals originals;

  @override
  Widget build(BuildContext context) {
    if (originals.isEmpty) {
      return Text('لا توجد ملفات في هذه النسخة.', style: AppTextStyles.bodySmall);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final link in originals.links)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LinkTile(link),
          ),
        if (originals.images.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.zoom_in_rounded, size: 16, color: AppColors.grey),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'اضغط على الصورة لتكبيرها أو حفظها',
                  style: AppTextStyles.caption,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < originals.images.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            GestureDetector(
              onTap: () => ImageViewerPage.open(
                context,
                images: originals.images,
                initialIndex: i,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(
                  originals.images[i],
                  width: double.infinity,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// One delivered version: when, what, the Seeker's note, the previews.
class SubmissionSummary extends StatelessWidget {
  const SubmissionSummary({
    super.key,
    required this.submission,
    this.showPreviews = true,
  });

  final WorkSubmission submission;
  final bool showPreviews;

  @override
  Widget build(BuildContext context) {
    final date = submission.submittedAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              size: 20,
              color: AppColors.successDark,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${WorkLabels.version(submission.version)} · '
                '${submission.itemCount} ${submission.itemCount == 1 ? 'عنصر' : 'عناصر'}',
                style: AppTextStyles.labelBold,
              ),
            ),
            if (date != null)
              Text(formatWorkDate(date), style: AppTextStyles.caption),
          ],
        ),
        if (submission.note.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.honey.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ملاحظة الباحث', style: AppTextStyles.captionBold),
                const SizedBox(height: 4),
                Text(submission.note, style: AppTextStyles.bodySmall),
              ],
            ),
          ),
        ],
        if (showPreviews && submission.previews.isNotEmpty) ...[
          const SizedBox(height: 12),
          WorkPreviewGrid(previews: submission.previews),
        ],
      ],
    );
  }
}

/// The last revision request, as the Seeker sees it on their card.
class RevisionRequestBox extends StatelessWidget {
  const RevisionRequestBox({
    super.key,
    required this.note,
    required this.revisionsUsed,
    required this.maxRevisions,
    this.compact = false,
  });

  final String note;
  final int revisionsUsed;
  final int maxRevisions;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isLast = revisionsUsed >= maxRevisions;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.peach.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.peach.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isLast
                ? 'التعديل الأخير (${WorkLabels.revisionOf(revisionsUsed, maxRevisions)})'
                : 'مطلوب تعديل (${WorkLabels.revisionOf(revisionsUsed, maxRevisions)})',
            style: AppTextStyles.captionBold.copyWith(
              color: AppColors.textBrown,
            ),
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              note,
              style: AppTextStyles.bodySmall,
              maxLines: compact ? 2 : null,
              overflow: compact ? TextOverflow.ellipsis : null,
            ),
          ],
          if (isLast && !compact) ...[
            const SizedBox(height: 8),
            Text(
              'هذا آخر تعديل: النسخة القادمة تُعتمد تلقائيًا ويُضاف المبلغ إلى محفظتك.',
              style: AppTextStyles.caption,
            ),
          ],
        ],
      ),
    );
  }
}

/// The dispute of a revision request, as both sides see it: waiting for
/// the Admin («معلّق», deadline paused), or the Admin's decision with
/// their note. [forSeeker] picks the wording.
class DisputeStatusBox extends StatelessWidget {
  const DisputeStatusBox({
    super.key,
    required this.status,
    required this.reason,
    required this.adminNote,
    required this.forSeeker,
    this.openedAt,
    this.decidedAt,
  });

  final String status;
  final String reason;
  final String adminNote;
  final bool forSeeker;
  final DateTime? openedAt;
  final DateTime? decidedAt;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final IconData icon;
    final String title;
    final String body;
    switch (status) {
      case DisputeStatus.upheld:
        color = AppColors.successDark;
        icon = Icons.verified_outlined;
        title = forSeeker ? 'قُبل اعتراضك' : 'قبلت الإدارة اعتراض الباحث';
        body = forSeeker
            ? 'رأت الإدارة أن طلب التعديل خارج المتفق عليه، فاعتُمد عملك '
                  'وأُضيف المبلغ إلى محفظتك دون أي إخفاق.'
            : 'رأت الإدارة أن طلب التعديل خارج نطاق الفرصة، فاعتُمد العمل '
                  'المسلَّم وفُتحت الملفات الأصلية.';
      case DisputeStatus.rejected:
        color = AppColors.error;
        icon = Icons.cancel_outlined;
        title = forSeeker ? 'رُفض اعتراضك' : 'رفضت الإدارة اعتراض الباحث';
        body = forSeeker
            ? 'رأت الإدارة أن طلب التعديل ضمن الاتفاق. أكمل التعديل قبل الموعد '
                  'الجديد، وإن لم تسلّم يُسجَّل إخفاق.'
            : 'رأت الإدارة أن طلب التعديل ضمن نطاق الفرصة، ويكمل الباحث '
                  'التعديل بموعد جديد.';
      default:
        color = WorkLabels.disputedColor;
        icon = Icons.pause_circle_outline_rounded;
        title = forSeeker
            ? 'اعتراضك قيد مراجعة الإدارة'
            : 'اعترض الباحث على طلب التعديل';
        body = forSeeker
            ? 'طلبك معلّق وموعد التسليم متوقف حتى القرار، '
                  'فلا يُحسب عليك إخفاق. لا يمكن رفع نسخة أثناء المراجعة.'
            : 'الطلب معلّق وموعد التسليم متوقف حتى تقارن '
                  'الإدارة وصف الفرصة بطلب التعديل وتقرر.';
    }

    final date = status == DisputeStatus.open ? openedAt : decidedAt;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.captionBold.copyWith(color: color),
                ),
              ),
              if (date != null)
                Text(formatWorkDate(date), style: AppTextStyles.caption),
            ],
          ),
          // The Seeker wrote the dispute: the decision and the Admin's
          // note are enough for them.
          if (!forSeeker) ...[
            const SizedBox(height: 6),
            Text(body, style: AppTextStyles.bodySmall),
          ],
          if (reason.isNotEmpty && !forSeeker) ...[
            const SizedBox(height: 8),
            Text(
              'سبب الاعتراض: ${WorkLabels.disputeReason(reason)}',
              style: AppTextStyles.caption,
            ),
          ],
          if (adminNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('ملاحظة الإدارة', style: AppTextStyles.captionBold),
            const SizedBox(height: 2),
            Text(adminNote, style: AppTextStyles.bodySmall),
          ],
        ],
      ),
    );
  }
}
