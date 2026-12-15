import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/settings/data/live_settings_repository.dart';
import 'package:the_network_app/features/settings/domain/app_settings.dart';

import '../../fake_server.dart';

void main() {
  test('reads settings from the account and saves them back', () async {
    final server = FakeServer();
    server.routes['GET /me'] = (_) => ok(
      meJson(
        settings: {
          'palette': 'ocean',
          'themeMode': 'dark',
          'discoveryOn': false,
          'streaksOn': true,
          'whoCanMessage': 'following',
          'compassOn': false,
          'notificationPrefs': {
            'types': {'like': false},
            'quietHours': {'on': false, 'start': '22:00', 'end': '07:00'},
          },
        },
      ),
    );
    server.routes['PATCH /me'] = (_) => ok(meJson());
    final repository = LiveSettingsRepository(server.signedIn().api);

    final settings = await repository.load();
    expect(settings.palette, ColorPalette.ocean);
    expect(settings.themeMode, ThemeMode.dark);
    expect(settings.discoveryOn, isFalse);
    expect(settings.whoCanMessage, WhoCanMessage.following);
    expect(settings.compassOn, isFalse);
    expect(settings.notificationPrefs.isOn(NotificationType.like), isFalse);
    expect(settings.notificationPrefs.isOn(NotificationType.message), isTrue);
    expect(settings.notificationPrefs.quietHoursOn, isFalse);

    await repository.save(settings.copyWith(palette: ColorPalette.berry));
    expect(server.sent.last.json, {
      'palette': 'berry',
      'themeMode': 'dark',
      'discoveryOn': false,
      'streaksOn': true,
      'whoCanMessage': 'following',
      'compassOn': false,
      'notificationPrefs': {
        'types': {
          for (final type in NotificationType.switchable)
            type.api: type != NotificationType.like,
        },
        'quietHours': {'on': false, 'start': '22:00', 'end': '07:00'},
      },
    });
  });

  test('before sign-in, gives the defaults', () async {
    final server = FakeServer();
    final session = server.signedIn();
    session.tokens.tokens = null;
    final repository = LiveSettingsRepository(session.api);
    expect(await repository.load(), const AppSettings());
  });
}
