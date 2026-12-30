import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import 'landing_controller.dart';
import 'honeycomb_background.dart';
import 'flight_trail_painter.dart';
import 'landing_bee.dart';
import 'flight_path.dart';
import 'landing_sky_life.dart';

class LandingView extends StatefulWidget {
  const LandingView({super.key});

  /// Route argument passed by a successful logout, so this screen shows
  /// «تم تسجيل خروجك بنجاح» once after it appears.
  static const String loggedOutArgument = 'loggedOut';

  /// Route argument passed after an account was deleted successfully, so
  /// this screen shows «تم حذف حسابك بنجاح» once after it appears.
  static const String accountDeletedArgument = 'accountDeleted';

  /// The success message for each argument above.
  static const Map<String, String> _successMessages = {
    loggedOutArgument: 'تم تسجيل خروجك بنجاح',
    accountDeletedArgument: 'تم حذف حسابك بنجاح',
  };

  @override
  State<LandingView> createState() => _LandingViewState();
}

class _LandingViewState extends State<LandingView>
    with TickerProviderStateMixin {
  // ---- The words on this page: change them here only ----
  static const String _badgeText = 'مهارات • خبرات • فرص';
    static const String _taglineLine1 = 'كما يصنع النحل شَهده';
  static const String _taglineLine2 = 'يصنع الدؤوبُ أثره';
  static const String _loginLabel = 'تسجيل الدخول';
  static const String _signUpLabel = 'إنشاء حساب جديد';

  // Sky colours, from the top of the screen to the bottom.
  static const Color _skyMid = Color(0xFF8CCBFF);
  static const Color _skyLight = Color(0xFFC9E4FF);

  late final LandingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = LandingController(vsync: this);
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Opened right after a successful logout or account deletion:
    // confirm it once, after the first frame, from this screen's own
    // context (the previous screens are already gone). _started makes
    // sure it never shows twice.
    final arguments = ModalRoute.of(context)?.settings.arguments;
    final successMessage =
        arguments is String ? LandingView._successMessages[arguments] : null;
    if (successMessage != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AppMessageDialog.success(
          context,
          title: successMessage,
          autoClose: const Duration(seconds: 3),
        );
      });
    }
    // Load the pictures first, then start the animation.
    Future.wait([
      for (final p in LandingBee.poses) precacheImage(AssetImage(p), context),
    ]).whenComplete(() {
      if (mounted) _controller.start();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height;
    final beeHeight = (height * 0.22).clamp(130.0, 190.0);
    final width = MediaQuery.of(context).size.width;
    final topInset = MediaQuery.of(context).padding.top;
    // Where the bee ends up: the centre of her slot in the column below.
    final landing = Offset(width / 2, topInset + height * 0.06 + beeHeight / 2);

    return Scaffold(
      body: Stack(
        children: [
          // Layer 1: the sky.
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.primaryBlue,
                    _skyMid,
                    _skyLight,
                    AppColors.backgroundBlue,
                  ],
                  stops: [0.0, 0.30, 0.54, 1.0],
                ),
              ),
            ),
          ),
          // NEW: the clouds, behind the honeycomb.
          const Positioned.fill(child: LandingSkyLife.clouds()),
          // Layer 2: the honeycomb.
          const Positioned.fill(child: HoneycombBackground()),
          // Layer 3: the dotted flight trail.
          Positioned.fill(
            child: FlightTrail(progress: _controller.flight, landing: landing),
          ),

          // Layer 4: the page content.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  SizedBox(height: height * 0.06),
                  SizedBox(height: beeHeight),
                  const SizedBox(height: 16),
                  _buildTexts(),
                  const Spacer(),
                  _buildButtons(context),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
          _buildFlyingBee(
            size: Size(width, height),
            landing: landing,
            beeHeight: beeHeight,
          ),
        ],
      ),
    );
  }

  Widget _buildFlyingBee({
    required Size size,
    required Offset landing,
    required double beeHeight,
  }) {
    // The same path the dotted trail is drawn on.
    final metric = buildFlightPath(size, landing).computeMetrics().first;
    final beeWidth = LandingBee.widthFor(beeHeight);

    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _controller.flight,
            _controller.idleController,
          ]),
          child: LandingBee(
            height: beeHeight,
            landing: _controller.landing,
            joy: _controller.joyController,
          ),
          builder: (context, bee) {
            final t = _controller.flight.value.clamp(0.0, 1.0);
            final tangent = metric.getTangentForOffset(metric.length * t)!;
            final pos = tangent.position;

            // She leans into the climb, and straightens up as she lands.
            final landed = _controller.landing.value;
            final lean = tangent.vector.dy * 0.4 * (1 - landed);

            // Gentle hover once she has landed. Both start at zero,
            // so there is no jump when it begins.
            final v = _controller.idleController.value;
            final bob = -6 * math.sin(v * math.pi);
            final tilt = 0.044 * math.sin(v * 2 * math.pi);

            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: pos.dx - beeWidth / 2,
                  top: pos.dy - beeHeight / 2 + bob,
                  width: beeWidth,
                  height: beeHeight,
                  child: Transform.rotate(angle: lean + tilt, child: bee),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTexts() {
    return Column(
      children: [
        FadeTransition(
          opacity: _controller.nameOpacity,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.honey,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _badgeText,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textBrown,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        FadeTransition(
          opacity: _controller.nameOpacity,
          child: Text(
            'دؤوب',
            style: AppTextStyles.heading.copyWith(fontSize: 56),
          ),
        ),
        const SizedBox(height: 10),
        FadeTransition(
          opacity: _controller.contentOpacity,
          child: SlideTransition(
            position: _controller.contentSlide,
            child: Text(
              '$_taglineLine1\n$_taglineLine2',
              textAlign: TextAlign.center,
              style: AppTextStyles.body,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildButtons(BuildContext context) {
    return FadeTransition(
      opacity: _controller.contentOpacity,
      child: SlideTransition(
        position: _controller.contentSlide,
        child: Column(
          children: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pushNamed('/login'),
                child: const Text(_loginLabel),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.honey,
                  foregroundColor: AppColors.textBrown,
                ),
                onPressed: () =>
                    Navigator.of(context).pushNamed('/role-selection'),
                child: const Text(_signUpLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
