import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/app_logo.dart';

/// Shown while the app checks for a saved session. It has no timer and never
/// navigates itself: the router moves on as soon as the auth state is known.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 66),
            const SizedBox(height: AppSpace.s2),
            Text('Familiar', style: context.textStyles.headlineSmall),
          ],
        ),
      ),
    );
  }
}
