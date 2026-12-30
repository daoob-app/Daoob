import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/portfolio_service.dart';
import 'my_portfolio_view.dart';
import 'portfolio_item_model.dart';
import 'portfolio_preview.dart';

/// The «معرض أعمالي» card on the Seeker's account: a small preview of
/// the works; the whole card opens the portfolio page.
class PortfolioAccountCard extends StatelessWidget {
  const PortfolioAccountCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MyPortfolioView()),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: StreamBuilder<List<PortfolioItem>>(
            stream: PortfolioService().watchMine(),
            builder: (context, snapshot) {
              final items = snapshot.data ?? const <PortfolioItem>[];
              return Column(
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
                      const Icon(
                        Icons.folder_open_outlined,
                        color: AppColors.primaryBlue,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'معرض أعمالي',
                          style: AppTextStyles.subheading.copyWith(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        'عرض الكل',
                        style: AppTextStyles.labelBold.copyWith(
                          color: AppColors.primaryBlue,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.primaryBlue,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (items.isEmpty)
                    Text(
                      'لا توجد أعمال في معرضك حتى الآن',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.grey,
                      ),
                    )
                  else
                    Row(
                      children: [
                        for (var i = 0; i < 3; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: i < items.length
                                ? _Thumb(item: items[i])
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.item});

  final PortfolioItem item;

  @override
  Widget build(BuildContext context) {
    final hidden = !item.isPublic;
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Opacity(
              opacity: hidden ? 0.55 : 1,
              child: item.previews.isEmpty
                  ? Container(color: AppColors.backgroundBlue)
                  : PortfolioImage(bytes: item.previews.first),
            ),
            if (hidden)
              PositionedDirectional(
                start: 6,
                bottom: 6,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.visibility_off_outlined,
                    size: 16,
                    color: AppColors.grey,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}