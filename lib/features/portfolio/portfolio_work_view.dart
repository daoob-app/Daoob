import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/honeycomb_app_bar.dart';
import '../../core/widgets/image_viewer_page.dart';
import '../../core/widgets/skill_chip.dart';
import '../../core/widgets/skill_names_builder.dart';
import 'portfolio_item_model.dart';
import 'portfolio_preview.dart';

/// One work in someone's portfolio: the previews, who it was done for
/// (a type, never a name), the date, the skills, and the review the
/// Provider gave for this job.
class PortfolioWorkView extends StatelessWidget {
  const PortfolioWorkView({super.key, required this.item});

  final PortfolioItem item;

  String _date(DateTime? d) => d == null ? '' : '${d.day}/${d.month}/${d.year}';

  String _starsLabel(int stars) => switch (stars) {
    1 => 'ضعيف',
    2 => 'مقبول',
    3 => 'جيد',
    4 => 'جيد جدًا',
    5 => 'ممتاز',
    _ => '',
  };

  Widget _row(IconData icon, String label, Widget value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primaryBlue),
          const SizedBox(width: 8),
          Text('$label: ', style: AppTextStyles.bodySmall),
          value,
        ],
      ),
    );
  }

  Widget _reviewBox(int stars, String note) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
              Text('تقييم هذا العمل', style: AppTextStyles.subheadingBold),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                Icon(
                  Icons.star_rounded,
                  size: 24,
                  color: i <= stars ? AppColors.honey : AppColors.lightGrey,
                ),
              const SizedBox(width: 8),
              Text(
                _starsLabel(stars),
                style: AppTextStyles.labelBold.copyWith(
                  color: AppColors.honeyDark,
                ),
              ),
            ],
          ),
          if (note.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF9EF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.honey.withValues(alpha: 0.55),
                ),
              ),
              child: Text(note, style: AppTextStyles.body),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stars = item.stars;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FF),
      appBar: const HoneycombAppBar(title: 'العمل'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              item.title,
              style: AppTextStyles.titleBold.copyWith(
                color: AppColors.textBrown,
              ),
            ),
            const SizedBox(height: 14),
            if (item.previews.isNotEmpty)
              SizedBox(
                height: 220,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: item.previews.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, i) => GestureDetector(
                    onTap: () async {
                      final cleaned = await Future.wait(
                        item.previews.map(PortfolioPreview.clean),
                      );
                      if (!context.mounted) return;
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ImageViewerPage(
                            images: cleaned,
                            initialIndex: i,
                            allowSave: false,
                          ),
                        ),
                      );
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: PortfolioImage(
                        bytes: item.previews[i],
                        width: 220,
                        height: 220,
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _row(
                    Icons.business_center_outlined,
                    'نُفّذ لصالح',
                    Text(
                      item.providerTypeLabel,
                      style: AppTextStyles.labelBold,
                    ),
                  ),
                  _row(
                    Icons.event_available_outlined,
                    'تاريخ الإنجاز',
                    Text(
                      _date(item.completedAt),
                      style: AppTextStyles.labelBold,
                    ),
                  ),
                  if (item.skillIds.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('المهارات', style: AppTextStyles.bodySmall),
                    const SizedBox(height: 8),
                    SkillNamesBuilder(
                      skills: item.skillIds,
                      builder: (context, names) => Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [for (final n in names) SkillChip(n)],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (stars != null) ...[
              const SizedBox(height: 14),
              _reviewBox(stars, item.note ?? ''),
            ],
          ],
        ),
      ),
    );
  }
}