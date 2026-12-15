import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/settings/domain/app_settings.dart';
import 'package:the_network_app/features/settings/domain/settings_repository.dart';

class SettingsState extends Equatable {
  const SettingsState({this.settings = const AppSettings(), this.failure});

  final AppSettings settings;

  /// A failed save. Shown once as a snackbar.
  final Failure? failure;

  @override
  List<Object?> get props => [settings, failure];
}

/// App-wide preferences. Lives above the router because the palette and
/// light/dark choice change the theme of the whole app.
class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit(this._repository) : super(const SettingsState());

  final SettingsRepository _repository;

  Future<void> load() async {
    try {
      final settings = await _repository.load();
      if (isClosed) {
        return;
      }
      emit(SettingsState(settings: settings));
    } catch (_) {
      // Keep the defaults if saved settings cannot be read.
    }
  }

  Future<void> setPalette(ColorPalette palette) {
    return _save(state.settings.copyWith(palette: palette));
  }

  Future<void> setThemeMode(ThemeMode mode) {
    return _save(state.settings.copyWith(themeMode: mode));
  }

  Future<void> setDiscoveryOn({required bool on}) {
    return _save(state.settings.copyWith(discoveryOn: on));
  }

  Future<void> setStreaksOn({required bool on}) {
    return _save(state.settings.copyWith(streaksOn: on));
  }

  Future<void> setCompassOn({required bool on}) {
    return _save(state.settings.copyWith(compassOn: on));
  }

  Future<void> setWhoCanMessage(WhoCanMessage who) {
    return _save(state.settings.copyWith(whoCanMessage: who));
  }

  Future<void> setNotificationsEnabled({required bool enabled}) {
    return _save(state.settings.copyWith(notificationsEnabled: enabled));
  }

  /// Turns one kind of notification on or off (spec F15).
  Future<void> setNotificationType(NotificationType type, {required bool on}) {
    if (!type.canTurnOff) return Future.value();
    final prefs = state.settings.notificationPrefs.withType(type, on: on);
    return _save(state.settings.copyWith(notificationPrefs: prefs));
  }

  /// Quiet hours: pushes arrive silently, 22:00–07:00 by default.
  Future<void> setQuietHours({required bool on}) {
    final prefs = state.settings.notificationPrefs.withQuietHours(on: on);
    return _save(state.settings.copyWith(notificationPrefs: prefs));
  }

  /// Applies the change immediately and rolls it back if saving fails.
  Future<void> _save(AppSettings next) async {
    final before = state.settings;
    emit(SettingsState(settings: next));
    try {
      await _repository.save(next);
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(SettingsState(settings: before, failure: asFailure(error)));
    }
  }
}
