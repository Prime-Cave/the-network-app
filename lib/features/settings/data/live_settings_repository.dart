import 'package:flutter/material.dart' show ThemeMode;
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/settings/domain/app_settings.dart';
import 'package:the_network_app/features/settings/domain/settings_repository.dart';

/// [SettingsRepository] against the API: the settings live on the account,
/// so they follow the student to a new phone (spec F16).
///
/// Before sign-in there is no account to read, so [load] gives the defaults.
class LiveSettingsRepository implements SettingsRepository {
  LiveSettingsRepository(this._api);

  final AuthorizedApi _api;

  /// Push notifications on or off is a device choice, kept here until
  /// per-type preferences land with push in Phase 7.
  bool _notificationsEnabled = true;

  @override
  Future<AppSettings> load() async {
    final Object? body;
    try {
      body = await _api.get('/me');
    } on UnauthorizedFailure {
      return const AppSettings();
    }
    final me = body is Map ? body : const {};
    final settings = me['settings'] is Map ? me['settings']! as Map : const {};
    return AppSettings(
      notificationsEnabled: _notificationsEnabled,
      palette:
          _byName(ColorPalette.values, settings['palette']) ??
          ColorPalette.violet,
      themeMode:
          _byName(ThemeMode.values, settings['themeMode']) ?? ThemeMode.system,
      discoveryOn: settings['discoveryOn'] as bool? ?? true,
      streaksOn: settings['streaksOn'] as bool? ?? true,
      whoCanMessage:
          _byName(WhoCanMessage.values, settings['whoCanMessage']) ??
          WhoCanMessage.everyone,
      compassOn: settings['compassOn'] as bool? ?? true,
      notificationPrefs: NotificationPrefs.fromJson(
        settings['notificationPrefs'],
      ),
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    _notificationsEnabled = settings.notificationsEnabled;
    await _api.patch('/me', {
      'palette': settings.palette.name,
      'themeMode': settings.themeMode.name,
      'discoveryOn': settings.discoveryOn,
      'streaksOn': settings.streaksOn,
      'whoCanMessage': settings.whoCanMessage.name,
      'compassOn': settings.compassOn,
      'notificationPrefs': settings.notificationPrefs.toJson(),
    });
  }

  static T? _byName<T extends Enum>(List<T> values, Object? name) {
    for (final value in values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }
}
