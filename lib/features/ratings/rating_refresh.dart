import 'package:flutter/foundation.dart';

/// Bumped after any rating is sent, so the badge, the small button and
/// the details card on other widgets reload without leaving the page.
class RatingRefresh {
  RatingRefresh._();

  static final ValueNotifier<int> tick = ValueNotifier<int>(0);

  static void bump() => tick.value++;
}