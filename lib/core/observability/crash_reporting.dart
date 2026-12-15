import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:the_network_app/core/config/app_config.dart';

/// Starts crash reporting (Sentry), then calls [appRunner] inside it so
/// uncaught errors from the app are reported. With no DSN it just runs the
/// app.
///
/// No personal data is sent (spec: no PII in logs). Traces: every one in
/// debug builds, 10% in release.
Future<void> runWithCrashReporting(VoidCallback appRunner) async {
  const dsn = AppConfig.sentryDsn;
  if (dsn.isEmpty) {
    appRunner();
    return;
  }
  await SentryFlutter.init((options) {
    options
      ..dsn = dsn
      ..environment = kReleaseMode ? 'production' : 'development'
      ..sendDefaultPii = false
      ..tracesSampleRate = kReleaseMode ? 0.1 : 1.0
      ..enableLogs = true;
  }, appRunner: appRunner);
}
