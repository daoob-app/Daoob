import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';

class AppTheme {
  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,

    // --------------------------------------------------
    // COLORS
    // --------------------------------------------------
    colorScheme: ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primaryBlue,
      onPrimary: AppColors.white,
      secondary: AppColors.honey,
      onSecondary: AppColors.textBrown,
      error: AppColors.error,
      onError: AppColors.white,
      surface: AppColors.white,
      onSurface: AppColors.textBrown,
    ),

    scaffoldBackgroundColor: AppColors.backgroundBlue,

    // --------------------------------------------------
    // TYPOGRAPHY
    // --------------------------------------------------
    textTheme: TextTheme(
      headlineLarge: AppTextStyles.heading,
      headlineMedium: AppTextStyles.heading,
      titleLarge: AppTextStyles.subheading,
      bodyLarge: AppTextStyles.body,
      bodyMedium: AppTextStyles.body,
      bodySmall: AppTextStyles.bodySmall,
      labelLarge: AppTextStyles.button,
      labelMedium: AppTextStyles.label,
      labelSmall: AppTextStyles.caption,
    ),

    // --------------------------------------------------
    // APP BAR
    // --------------------------------------------------
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.backgroundBlue,
      foregroundColor: AppColors.textBrown,
      elevation: 0,
      centerTitle: true,
    ),

    // --------------------------------------------------
    // CARDS
    // --------------------------------------------------
    cardTheme: CardThemeData(
      color: AppColors.white,
      elevation: 2,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      margin: EdgeInsets.zero,
    ),

    // --------------------------------------------------
    // TEXT FIELDS
    // --------------------------------------------------
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.white,

      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.lightGrey),
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.lightGrey),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primaryBlue, width: 2),
      ),

      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.peach, width: 1.5),
      ),

      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.peach, width: 2),
      ),

      hintStyle: AppTextStyles.caption,
      labelStyle: AppTextStyles.label,

      // Long error messages wrap instead of being cut off after one line.
      errorMaxLines: 3,
    ),
    // --------------------------------------------------
    // PRIMARY BUTTON
    // --------------------------------------------------
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: AppColors.white,
        elevation: 2,

        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),

        textStyle: AppTextStyles.button,
      ),
    ),

    // --------------------------------------------------
    // OUTLINED / SECONDARY BUTTON
    // --------------------------------------------------
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryBlue,

        side: const BorderSide(color: AppColors.primaryBlue, width: 1.5),

        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),

        textStyle: AppTextStyles.button.copyWith(color: AppColors.primaryBlue),
      ),
    ),

    // --------------------------------------------------
    // TEXT BUTTON / LINKS
    // --------------------------------------------------
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primaryBlue,
        textStyle: AppTextStyles.link,
      ),
    ),

    // --------------------------------------------------
    // CHECKBOX
    // --------------------------------------------------
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return AppColors.primaryBlue;
        }
        return AppColors.white;
      }),
      checkColor: WidgetStateProperty.all(AppColors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),

    // --------------------------------------------------
    // RADIO BUTTON
    // --------------------------------------------------
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return AppColors.primaryBlue;
        }
        return AppColors.grey;
      }),
    ),

    // --------------------------------------------------
    // DIVIDERS
    // --------------------------------------------------
    dividerTheme: const DividerThemeData(
      color: AppColors.lightGrey,
      thickness: 1,
    ),
  );
}
