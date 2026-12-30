import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';

/// Shared decorations for Daoob's "blue hero + honey cards" look (first
/// used on the Admin Dashboard, verification review and user details).
///
/// Everything here is built from [AppColors] -- the only extra values
/// are the two hero blues around [AppColors.primaryBlue] and
/// transparent tints of [AppColors.honey].
///
/// Usage:
///   Container(decoration: AppDecorations.honeyCard(), child: ...)
///   Text('العنوان', style: AppDecorations.sectionTitle)
class AppDecorations {
  AppDecorations._();

  // ---------------------------------------------------------------
  // Blue hero card
  // ---------------------------------------------------------------

  /// Deeper blue at the start of the hero gradient.
  static const Color heroBlueDeep = Color(0xFF1F7FD6);

  /// Lighter blue at the end of the hero gradient.
  static const Color heroBlueLight = Color(0xFF5CB8FC);

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [heroBlueDeep, AppColors.primaryBlue, heroBlueLight],
    stops: [0.0, 0.7, 1.0],
  );

  static const List<BoxShadow> heroShadow = [
    BoxShadow(color: Color(0x4D1F7FD6), blurRadius: 26, offset: Offset(0, 12)),
  ];

  /// Blue gradient card (radius 26) -- see also the HeroCard widget.
  static BoxDecoration heroCard({double radius = 26}) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: heroGradient,
      boxShadow: heroShadow,
    );
  }

  // ---------------------------------------------------------------
  // Honey / cream cards
  // ---------------------------------------------------------------

  /// [AppColors.honey] at 12% on white -- the cream card background.
  static final Color honeyCream = Color.alphaBlend(
    AppColors.honey.withValues(alpha: 0.12),
    AppColors.white,
  );

  /// Card and icon-tile border.
  static final Color honeyBorder = AppColors.honey.withValues(alpha: 0.55);

  /// Thin divider between rows inside a honey card.
  static final Color honeyDivider = AppColors.honey.withValues(alpha: 0.45);

  /// Cream card (radius 24) with a honey border and a soft peach shadow.
  /// Pass [borderColor] to override the border (e.g. an error state).
  static BoxDecoration honeyCard({Color? borderColor, double radius = 24}) {
    return BoxDecoration(
      color: honeyCream,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor ?? honeyBorder),
      boxShadow: [
        BoxShadow(
          color: AppColors.peach.withValues(alpha: 0.10),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------
  // Text
  // ---------------------------------------------------------------

  /// Title of a card section (17 pt, bold display font).
  static final TextStyle sectionTitle = AppTextStyles.titleBold.copyWith(
    fontSize: 17,
  );
}
