import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';

/// Who may start a conversation with the student (spec F16).
enum WhoCanMessage {
  everyone,
  following;

  /// "Everyone at" the university, or "People I follow".
  String labelAt(String university) => switch (this) {
    everyone => 'Everyone at $university',
    following => 'People I follow',
  };
}

/// The user's app preferences.
///
/// Appearance defaults to Violet and follows the system's light/dark
/// setting (spec 3.1). The privacy choices default to the spec's: shown in
/// People and Find, streaks on, anyone at the student's university can message.
class AppSettings extends Equatable {
  const AppSettings({
    this.notificationsEnabled = true,
    this.palette = ColorPalette.violet,
    this.themeMode = ThemeMode.system,
    this.discoveryOn = true,
    this.streaksOn = true,
    this.whoCanMessage = WhoCanMessage.everyone,
    this.compassOn = true,
    this.notificationPrefs = const NotificationPrefs(),
  });

  final bool notificationsEnabled;
  final ColorPalette palette;
  final ThemeMode themeMode;

  /// "Show me in People and Find".
  final bool discoveryOn;

  /// "Show chat streaks".
  final bool streaksOn;
  final WhoCanMessage whoCanMessage;

  /// "Use Compass": off hides every way into it (spec F12).
  final bool compassOn;

  /// Per-type switches and quiet hours (spec F15).
  final NotificationPrefs notificationPrefs;

  AppSettings copyWith({
    bool? notificationsEnabled,
    ColorPalette? palette,
    ThemeMode? themeMode,
    bool? discoveryOn,
    bool? streaksOn,
    WhoCanMessage? whoCanMessage,
    bool? compassOn,
    NotificationPrefs? notificationPrefs,
  }) {
    return AppSettings(
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      palette: palette ?? this.palette,
      themeMode: themeMode ?? this.themeMode,
      discoveryOn: discoveryOn ?? this.discoveryOn,
      streaksOn: streaksOn ?? this.streaksOn,
      whoCanMessage: whoCanMessage ?? this.whoCanMessage,
      compassOn: compassOn ?? this.compassOn,
      notificationPrefs: notificationPrefs ?? this.notificationPrefs,
    );
  }

  @override
  List<Object?> get props => [
    notificationsEnabled,
    palette,
    themeMode,
    discoveryOn,
    streaksOn,
    whoCanMessage,
    compassOn,
    notificationPrefs,
  ];
}
