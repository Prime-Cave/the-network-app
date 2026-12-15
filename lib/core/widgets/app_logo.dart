import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:the_network_app/core/theme/theme_context.dart';

/// The globe logo, tinted so it stays visible in both light and dark mode.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 32, this.color});

  static const String assetPath = 'assets/logo.svg';

  final double size;

  /// Defaults to the theme's text colour.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(
        color ?? context.colors.onSurface,
        BlendMode.srcIn,
      ),
      excludeFromSemantics: true,
    );
  }
}
