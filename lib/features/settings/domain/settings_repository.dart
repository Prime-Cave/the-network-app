import 'package:the_network_app/features/settings/domain/app_settings.dart';

/// Loads and saves [AppSettings].
///
/// Every method throws a `Failure` subtype on error.
abstract interface class SettingsRepository {
  Future<AppSettings> load();

  Future<void> save(AppSettings settings);
}
