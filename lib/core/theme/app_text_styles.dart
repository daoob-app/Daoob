import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

class AppTextStyles {
  // Main headings
  static final TextStyle heading = GoogleFonts.playpenSansArabic(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: AppColors.textBrown,
  );

  // Secondary headings
  static final TextStyle subheading = GoogleFonts.playpenSansArabic(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.textBrown,
  );

  // Normal body text
  static final TextStyle body = GoogleFonts.tajawal(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textBrown,
  );

  // Smaller body / descriptions
  static final TextStyle bodySmall = GoogleFonts.tajawal(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textBrown,
  );

  // Labels above text fields
  static final TextStyle label = GoogleFonts.tajawal(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textBrown,
  );

  // Bold labels above text fields (e.g. registration form field titles).
  // NOTE: this calls GoogleFonts.tajawal(fontWeight: bold) directly,
  // rather than doing `label.copyWith(fontWeight: FontWeight.bold)` --
  // copyWith on a GoogleFonts style doesn't reliably load the actual
  // bold font file, so the text can silently fail to render as bold.
  static final TextStyle labelBold = GoogleFonts.tajawal(
    fontSize: 14,
    fontWeight: FontWeight.bold,
    color: AppColors.textBrown,
  );

  // Bold subheading variant, for the same reason as labelBold above.
  static final TextStyle subheadingBold = GoogleFonts.tajawal(
    fontSize: 20,
    fontWeight: FontWeight.bold,
    color: AppColors.textBrown,
  );

  // Smaller heading, e.g. a person's name at the top of an account page.
  static final TextStyle headingSmall = GoogleFonts.playpenSansArabic(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.textBrown,
  );

  // Bold title for app bars and section cards. Same font as subheading,
  // with the weight set here (not via copyWith) so it really is bold.
  static final TextStyle titleBold = GoogleFonts.playpenSansArabic(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.textBrown,
  );

  // Button text
  static final TextStyle button = GoogleFonts.tajawal(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.white,
  );

  // Links
  static final TextStyle link = GoogleFonts.tajawal(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.primaryBlue,
  );

  // Small/caption text
  static final TextStyle caption = GoogleFonts.tajawal(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.grey,
  );

  // Semi-bold caption, e.g. the grey label beside a value in an info row.
  static final TextStyle captionSemiBold = GoogleFonts.tajawal(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.grey,
  );

  // Bold caption, e.g. text inside small status badges.
  static final TextStyle captionBold = GoogleFonts.tajawal(
    fontSize: 12,
    fontWeight: FontWeight.bold,
    color: AppColors.grey,
  );
}
