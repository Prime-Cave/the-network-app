import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/app_motion.dart';
import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';

/// Shorthand for the theme lookups every widget needs.
extension ThemeContext on BuildContext {
  /// Material colours, mapped from the tokens. Prefer [tokens] in new code.
  ColorScheme get colors => Theme.of(this).colorScheme;

  TextTheme get textStyles => Theme.of(this).textTheme;

  /// Common Ground colours for the current theme. Falls back to Violet light
  /// so widgets still render under a bare `ThemeData()` in tests.
  AppColors get tokens =>
      Theme.of(this).extension<AppColors>() ?? AppColors.violetLight;

  AppMotion get motion => AppMotion.of(this);
}
