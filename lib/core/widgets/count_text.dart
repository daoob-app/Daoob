import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// A number shown in Western digits (0-9) inside a fixed-height
/// box with a forced strut, so counts in sibling tiles always share the
/// same size, weight and baseline whatever the digit. Large values
/// shrink to fit instead of overflowing.
///
/// Tajawal bold is used because all its numerals share the same height
/// and weight, so counts in sibling tiles line up exactly.
///
/// The app shows every number in Western digits -- dates, amounts,
/// counts and percentages alike -- so one screen never mixes ٥ and 5.
///
/// Usage:
///   CountText(stats.seekers, size: 36, color: AppColors.white)
///   CountText(count, size: 32, color: AppColors.textBrown,
///       alignment: Alignment.center)
class CountText extends StatelessWidget {
  const CountText(
    this.value, {
    super.key,
    required this.size,
    required this.color,
    this.alignment = AlignmentDirectional.centerStart,
  });

  final int value;
  final double size;
  final Color color;
  final AlignmentGeometry alignment;

  /// The shared count style (also usable on its own).
  static TextStyle style({required double size, required Color color}) {
    return GoogleFonts.tajawal(
      fontSize: size,
      fontWeight: FontWeight.bold,
      height: 1.0,
      color: color,
    );
  }

  /// Display-only: the number as text, in Western digits.
  static String digits(int number) => number.toString();

  /// Old name, kept so existing screens keep compiling. It no longer
  /// converts anything: the app standardised on Western digits.
  @Deprecated('Use CountText.digits -- the app shows Western digits now')
  static String arabicDigits(int number) => digits(number);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: size * 1.25,
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: Text(
          digits(value),
          maxLines: 1,
          style: style(size: size, color: color),
          strutStyle: StrutStyle(
            fontSize: size,
            height: 1.0,
            forceStrutHeight: true,
          ),
        ),
      ),
    );
  }
}
