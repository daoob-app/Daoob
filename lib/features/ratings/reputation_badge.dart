import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/rating_service.dart';
import 'rating_models.dart';

/// Loads one person's average (Seeker or Provider). The builder gets
/// null while it is loading.
class ReputationBuilder extends StatefulWidget {
  const ReputationBuilder({
    super.key,
    required this.userId,
    required this.builder,
  });

  final String userId;
  final Widget Function(BuildContext context, ReputationModel? reputation)
  builder;

  @override
  State<ReputationBuilder> createState() => _ReputationBuilderState();
}

class _ReputationBuilderState extends State<ReputationBuilder> {
  late Future<ReputationModel> _future;

  @override
  void initState() {
    super.initState();
    _future = RatingService().getReputation(widget.userId);
  }

  @override
  void didUpdateWidget(covariant ReputationBuilder old) {
    super.didUpdateWidget(old);
    if (old.userId != widget.userId) {
      _future = RatingService().getReputation(widget.userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ReputationModel>(
      future: _future,
      builder: (context, snapshot) => widget.builder(context, snapshot.data),
    );
  }
}

/// ★ 4.8 (12)   or   ★ جديد
class ReputationBadge extends StatelessWidget {
  const ReputationBadge({
    super.key,
    required this.userId,
    this.iconSize = 16,
    this.style,
    this.showCount = false,
  });

  final String userId;
  final double iconSize;
  final TextStyle? style;
  final bool showCount;

  @override
  Widget build(BuildContext context) {
    final textStyle = style ?? AppTextStyles.caption;
    return ReputationBuilder(
      userId: userId,
      builder: (context, rep) {
        if (rep == null) return SizedBox(height: iconSize);
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.star_rounded, size: iconSize, color: AppColors.honey),
              const SizedBox(width: 3),
              Text(rep.averageLabel, style: textStyle),
              if (showCount && rep.hasRatings) ...[
                const SizedBox(width: 4),
                Text('(${rep.ratingCount})', style: AppTextStyles.caption),
              ],
            ],
          ),
        );
      },
    );
  }
}