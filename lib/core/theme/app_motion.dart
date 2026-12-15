import 'package:flutter/widgets.dart';
import 'package:the_network_app/core/theme/tokens/app_motion.g.dart';

export 'package:the_network_app/core/theme/tokens/app_motion.g.dart';

/// Motion that honours the system's reduced-motion setting (spec 3.6).
///
/// With reduced motion on, every transform is dropped (no scale, rise,
/// overshoot or tilt animation) and fades are kept to 150ms or less.
@immutable
class AppMotion {
  const AppMotion({required this.reduced});

  /// Full motion, for tests and previews.
  static const AppMotion full = AppMotion(reduced: false);

  static AppMotion of(BuildContext context) =>
      AppMotion(reduced: MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  final bool reduced;

  Duration get tap => reduced ? Duration.zero : AppDurations.tap;
  Duration get enter => reduced ? AppDurations.fadeReduced : AppDurations.enter;
  Duration get sheet => reduced ? AppDurations.fadeReduced : AppDurations.sheet;
  Duration get drop => reduced ? AppDurations.fadeReduced : AppDurations.drop;
  Duration get pop => reduced ? Duration.zero : AppDurations.pop;

  /// Stagger between cards and rows arriving (spec: 45-70ms).
  Duration get stagger =>
      reduced ? Duration.zero : const Duration(milliseconds: 55);

  Curve get spring => reduced ? Curves.linear : AppCurves.spring;
  Curve get enterCurve => reduced ? Curves.easeOut : AppCurves.enter;
  Curve get sheetCurve => reduced ? Curves.easeOut : AppCurves.sheet;
  Curve get dropCurve => reduced ? Curves.easeOut : AppCurves.drop;
  Curve get popCurve => reduced ? Curves.linear : AppCurves.pop;

  /// Scale while pressed.
  double get pressScale => reduced ? 1 : 0.96;

  /// How far content rises as it fades in, in logical pixels.
  double get enterRise => reduced ? 0 : 16;

  /// Scale the profile avatar drops in from.
  double get dropFromScale => reduced ? 1 : 0.6;
}

/// Shorthand the spec uses: `motionOf(context)`.
AppMotion motionOf(BuildContext context) => AppMotion.of(context);
