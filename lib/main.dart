import 'package:flutter/material.dart';
import 'package:the_network_app/app/app.dart';
import 'package:the_network_app/app/app_dependencies.dart';
import 'package:the_network_app/app/mock_google_account_picker.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/observability/crash_reporting.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Shared with the router so the mock account chooser can open a sheet from
  // outside the widget tree.
  final navigatorKey = GlobalKey<NavigatorState>();

  // Mock by default; `--dart-define=BACKEND=live` signs in against the API
  // (see README). Nothing else changes between the two.
  final dependencies = switch (AppConfig.backend) {
    BackendMode.mock => AppDependencies.mock(
      pickGoogleAccount: () => showMockGoogleAccountPicker(navigatorKey),
    ),
    BackendMode.live => AppDependencies.live(),
  };

  await runWithCrashReporting(
    () => runApp(
      TheNetworkApp(navigatorKey: navigatorKey, dependencies: dependencies),
    ),
  );
}
