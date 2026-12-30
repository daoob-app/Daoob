import 'dart:async';

import 'package:flutter/material.dart';

class LandingController {
  LandingController({required TickerProvider vsync}) {
    flyController = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 3200),
    );

    nameOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: flyController,
        curve: const Interval(0.88, 1.0, curve: Curves.easeOut),
      ),
    );

    // Idle loop: bigger, clearly visible float + a small continuous wiggle.
    idleController = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 1600),
    );

    contentController = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 900),
    );
    contentOpacity = CurvedAnimation(
      parent: contentController,
      curve: Curves.easeOut,
    );
    contentSlide = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: contentController,
            curve: Curves.easeOutCubic,
          ),
        );

    // One shared curve for the flight: the bee and the trail both read it,
    // so the dots always end exactly under her.
    flight = CurvedAnimation(
      parent: flyController,
      curve: Curves.easeInOut,
    );
    // The bee swaps from the flying pose to the standing pose at the
    // very end of the flight.
    landing = CurvedAnimation(
      parent: flyController,
      curve: const Interval(0.85, 1.0, curve: Curves.easeOut),
    );

    // 8-second loop: the "jump for joy" happens inside it.
    joyController = AnimationController(
      vsync: vsync,
      duration: const Duration(seconds: 8),
    );
    flyController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        idleController.repeat(reverse: true);
        contentController.forward();
        _joyTimer = Timer(const Duration(seconds: 2), () {
          joyController.repeat();
        });
      }
    });
  }

  late final AnimationController flyController;
  late final Animation<double> nameOpacity;

  late final AnimationController idleController;

  late final AnimationController contentController;
  late final Animation<double> contentOpacity;
  late final Animation<Offset> contentSlide;
  late final Animation<double> landing;
  late final Animation<double> flight;
  late final AnimationController joyController;
  Timer? _joyTimer;

  void start() {
    flyController.forward();
  }

  void dispose() {
    _joyTimer?.cancel();
    joyController.dispose();
    flyController.dispose();
    idleController.dispose();
    contentController.dispose();
  }
}
