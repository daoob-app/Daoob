import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/portfolio_service.dart';
import 'portfolio_item_model.dart';
import 'portfolio_work_view.dart';
import 'portfolio_preview.dart';

/// What others see of a Seeker's portfolio: only the works the Seeker
/// chose to show. Put it inside a section card.
class PublicPortfolioSection extends StatefulWidget {
  const PublicPortfolioSection({super.key, required this.seekerId});

  final String seekerId;

  @override
  State<PublicPortfolioSection> createState() => _PublicPortfolioSectionState();
}

class _PublicPortfolioSectionState extends State<PublicPortfolioSection> {
  late final Future<List<PortfolioItem>> _future = PortfolioService()
      .listPublicOf(widget.seekerId);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PortfolioItem>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        final items = snapshot.data ?? const <PortfolioItem>[];
        if (items.isEmpty) {
          return Text('لم يضف أعمالًا بعد', style: AppTextStyles.bodySmall);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final item in items) _tile(context, item)],
        );
      },
    );
  }

  Widget _tile(BuildContext context, PortfolioItem item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PortfolioWorkView(item: item)),
        ),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.lightGrey),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: item.previews.isEmpty
                    ? Container(
                        width: 64,
                        height: 64,
                        color: AppColors.backgroundBlue,
                        child: const Icon(
                          Icons.image_outlined,
                          color: AppColors.primaryBlue,
                        ),
                      )
                    : PortfolioImage(
                        bytes: item.previews.first,
                        width: 64,
                        height: 64,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: AppTextStyles.labelBold,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'لصالح ${item.providerTypeLabel}',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              if (item.stars != null) ...[
                const Icon(
                  Icons.star_rounded,
                  size: 18,
                  color: AppColors.honey,
                ),
                const SizedBox(width: 2),
                Text('${item.stars}', style: AppTextStyles.captionBold),
                const SizedBox(width: 6),
              ],
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: AppColors.grey,
              ),
            ],
          ),
        ),
      ),
    );
  }
}