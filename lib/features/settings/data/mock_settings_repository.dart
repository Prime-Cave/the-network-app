import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/settings/domain/app_settings.dart';
import 'package:the_network_app/features/settings/domain/settings_repository.dart';

/// In-memory [SettingsRepository]. Settings reset when the app restarts.
class MockSettingsRepository implements SettingsRepository {
  MockSettingsRepository(this._backend);

  final MockBackend _backend;

  @override
  Future<AppSettings> load() async {
    await _backend.simulateCall();
    return _backend.settings;
  }

  @override
  Future<void> save(AppSettings settings) async {
    await _backend.simulateCall();
    _backend.settings = settings;
  }
}
