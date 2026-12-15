import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/utils/username.dart';
import 'package:the_network_app/core/utils/validators.dart';

void main() {
  group('usernameFromEmail', () {
    test('uses the part of the email before the @', () {
      expect(usernameFromEmail('a.student@alustudent.com'), 'a.student');
    });

    test('lower-cases and trims', () {
      expect(usernameFromEmail('  First.Last@alustudent.com '), 'first.last');
    });

    test('removes characters usernames cannot contain', () {
      expect(usernameFromEmail('a-b+c@alustudent.com'), 'abc');
    });

    test('removes dots that would break the rules', () {
      expect(usernameFromEmail('.odd..name.@alustudent.com'), 'odd.name');
    });

    test('cuts long names to the maximum length', () {
      final username = usernameFromEmail('${'a' * 40}@alustudent.com');

      expect(username, hasLength(AppConfig.usernameMaxLength));
    });

    test('pads names that are too short', () {
      expect(usernameFromEmail('jo@alustudent.com'), 'jo_');
    });

    test('always produces a username that passes validation', () {
      const emails = [
        'a.student@alustudent.com',
        'a-b+c@alustudent.com',
        '.odd..name.@alustudent.com',
        'jo@alustudent.com',
        'x@alustudent.com',
        'averyveryverylongname.withadot@alustudent.com',
        'abcdefghijklmnopqrs.tuv@alustudent.com',
      ];

      for (final email in emails) {
        final username = usernameFromEmail(email);
        expect(
          Validators.username(username),
          isNull,
          reason: '$email -> $username',
        );
      }
    });
  });

  group('usernameWithNumber', () {
    test('appends a dot and the number', () {
      expect(usernameWithNumber('a.student', 2), 'a.student.2');
    });

    test('shortens the name so the result still fits', () {
      final base = 'a' * AppConfig.usernameMaxLength;
      final numbered = usernameWithNumber(base, 12);

      expect(numbered, hasLength(AppConfig.usernameMaxLength));
      expect(numbered, endsWith('.12'));
      expect(Validators.username(numbered), isNull);
    });
  });
}
