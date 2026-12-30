import 'package:flutter/material.dart';

import '../../features/auth/landing/honeycomb_background.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'app_back_button.dart';

/// The Daoob "honeycomb" page template, built once so every screen looks
/// the same:
///   * a sky-blue gradient header with the faint honeycomb,
///   * a white circular back button at the top right and a white title,
///   * a rounded sheet (36 px top corners) that holds the page content.
///
/// It only draws the frame: the content, its loading / empty / error
/// states and all the logic stay in the screen that uses it.
///
/// Two typical looks:
///
/// ```dart
/// // With the bee (Settings, Account):
/// HoneycombPageScaffold(
///   title: 'الإعدادات',
///   heroImage: 'assets/images/character/bee_at_laptop.png',
///   child: Column(children: [...]),
/// )
///
/// // Without a bee (lists and details). The content is a list that
/// // scrolls by itself, so scrollable is false:
/// HoneycombPageScaffold(
///   title: 'المتقدمون',
///   headerHeight: 170,
///   sheetTopGap: 44,
///   titleSize: 24,
///   scrollable: false,
///   sheetPadding: EdgeInsets.zero,
///   child: ListView(...),
/// )
/// ```
///
/// Inside a tab (a screen sitting above a bottom navigation bar) the
/// body is shorter than the whole screen, so [sheetTopGap] is treated
/// as a wish, not a promise: see [minSheetHeight].
class HoneycombPageScaffold extends StatelessWidget {
  const HoneycombPageScaffold({
    super.key,
    required this.title,
    required this.child,
    this.onBack,
    this.showBackButton = true,
    this.actions = const [],
    this.headerHeight = 250,
    this.sheetTopGap = 124,
    this.heroImage,
    this.heroHeight = 210,
    this.titleSize = 26,
    this.scrollable = true,
    this.onRefresh,
    this.sheetPadding = const EdgeInsets.all(20),
    this.floatingActionButton,
    this.bottomBar,
    this.minSheetHeight = 260,
  });

  /// White title in the header.
  final String title;

  /// The page content, drawn inside the rounded sheet.
  final Widget child;

  /// What the back button does. By default it goes back.
  final VoidCallback? onBack;

  /// Hide the back button on a root screen.
  final bool showBackButton;

  /// Buttons at the other end of the header (for example logout).
  final List<Widget> actions;

  /// Height of the blue header (it starts at the very top of the screen).
  final double headerHeight;

  /// Wished-for space between the toolbar and the top of the sheet. A
  /// bigger gap leaves more room for the bee.
  final double sheetTopGap;

  /// Optional bee (or other picture) shown in the header, for example
  /// 'assets/images/character/bee_at_laptop.png'.
  final String? heroImage;

  /// Height of [heroImage].
  final double heroHeight;

  /// Font size of the title.
  final double titleSize;

  /// true: [child] scrolls INSIDE the fixed rounded sheet.
  /// false: [child] fills the sheet and manages its own scrolling.
  final bool scrollable;

  /// Pull to refresh. Only used when [scrollable] is true. When the
  /// content is a ListView, put the RefreshIndicator inside [child].
  final Future<void> Function()? onRefresh;

  /// Padding inside the sheet.
  final EdgeInsetsGeometry sheetPadding;

  final Widget? floatingActionButton;
  /// Fixed bar under the sheet (e.g. the main button of the page).
  final Widget? bottomBar;

  /// Minimum room reserved for the sheet on a short screen.
  final double minSheetHeight;

  /// Background of the sheet and of the page.
  static const Color sheetColor = Color(0xFFF5F9FF);

  /// Top corners of the sheet.
  static const double sheetRadius = 36;

  /// The blue header gradient, the same one used by HoneycombAppBar.
  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.primaryBlue, Color(0xFF8CCBFF), Color(0xFFC9E4FF)],
    stops: [0.0, 0.65, 1.0],
  );

  @override
  Widget build(BuildContext context) {
    // IMPORTANT: the header and the content are siblings, not overlapping
    // Stack layers. This prevents the page's opaque background from ever
    // painting over a verification card while scrolling.
    final topInset = MediaQuery.paddingOf(context).top;
    final availableHeader = (headerHeight - topInset - kToolbarHeight)
        .clamp(0.0, double.infinity);
    final headerGap = availableHeader < sheetTopGap
        ? availableHeader
        : sheetTopGap;

    Widget sheetContent = child;
    if (scrollable) {
      sheetContent = SingleChildScrollView(
        primary: false,
        physics: onRefresh == null
            ? const ClampingScrollPhysics()
            : const AlwaysScrollableScrollPhysics(),
        child: child,
      );
      if (onRefresh != null) {
        sheetContent = RefreshIndicator(
          onRefresh: onRefresh!,
          child: sheetContent,
        );
      }
    }

    final sheet = ClipRRect(
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(sheetRadius),
      ),
      child: ColoredBox(
        color: sheetColor,
        child: Padding(
          padding: sheetPadding,
          child: sheetContent,
        ),
      ),
    );

    Widget blueBackground() => Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(gradient: headerGradient),
        ),
        const ClipRect(
          child: HoneycombBackground(enterDelay: Duration.zero),
        ),
      ],
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        // Never use extendBodyBehindAppBar here. It allows content to
        // travel behind an unrelated painted header layer.
        extendBodyBehindAppBar: false,
        backgroundColor: sheetColor,
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: bottomBar,
        // One continuous header: the toolbar and decorative lower band
        // share the same gradient and honeycomb painter. This removes the
        // visible seam that appeared when two independent backgrounds met.
        appBar: PreferredSize(
          preferredSize: Size.fromHeight(kToolbarHeight + headerGap),
          child: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: AppColors.primaryBlue,
            elevation: 0,
            scrolledUnderElevation: 0,
            toolbarHeight: kToolbarHeight,
            flexibleSpace: blueBackground(),
            leading: showBackButton ? AppBackButton(onPressed: onBack) : null,
            title: Text(
              title,
              style: AppTextStyles.heading.copyWith(
                color: AppColors.white,
                fontSize: titleSize,
              ),
            ),
            actions: [...actions, const SizedBox(width: 12)],
            bottom: PreferredSize(
              preferredSize: Size.fromHeight(headerGap),
              child: SizedBox(height: headerGap),
            ),
          ),
        ),
        body: sheet,
      ),
    );
  }
}
