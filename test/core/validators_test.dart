import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/utils/validators.dart';

void main() {
  group('Validators.schoolEmail', () {
    test('requires a value', () {
      expect(Validators.schoolEmail(null), 'Enter your school email.');
      expect(Validators.schoolEmail('   '), 'Enter your school email.');
    });

    test('rejects malformed addresses', () {
      expect(
        Validators.schoolEmail('not-an-email'),
        'Enter a valid email address.',
      );
      expect(
        Validators.schoolEmail('two@@alustudent.com'),
        'Enter a valid email address.',
      );
    });

    test('rejects emails from outside ALU and says which domain to use', () {
      final error = Validators.schoolEmail('someone@gmail.com');

      expect(
        error,
        'Familiar is for ALU students. '
        'Sign in with your @alustudent.com account.',
      );
    });

    test('accepts ALU student emails, ignoring case and outer spaces', () {
      expect(Validators.schoolEmail('student@alustudent.com'), isNull);
      expect(Validators.schoolEmail('  Student@AluStudent.com '), isNull);
    });
  });

  group('Validators.username', () {
    test('requires a value', () {
      expect(Validators.username(''), 'Choose a username.');
    });

    test('enforces the length limits', () {
      expect(Validators.username('ab'), isNotNull);
      expect(Validators.username('abc'), isNull);
      expect(Validators.username('a' * AppConfig.usernameMaxLength), isNull);
      expect(
        Validators.username('a' * (AppConfig.usernameMaxLength + 1)),
        isNotNull,
      );
    });

    test('allows lowercase letters, digits, underscores and dots', () {
      expect(Validators.username('hita_poppa201'), isNull);
      expect(Validators.username('a.student'), isNull);
      expect(Validators.username('Hita'), isNotNull);
      expect(Validators.username('hita poppa'), isNotNull);
      expect(Validators.username('hita-poppa'), isNotNull);
    });

    test('rejects a dot at either end or two dots in a row', () {
      expect(Validators.username('.hita'), isNotNull);
      expect(Validators.username('hita.'), isNotNull);
      expect(Validators.username('hi..ta'), isNotNull);
    });
  });

  group('Validators.requiredName', () {
    test('names the missing field', () {
      expect(
        Validators.requiredName('  ', fieldName: 'first name'),
        'Enter your first name.',
      );
    });

    test('accepts a normal name and rejects an overlong one', () {
      expect(Validators.requiredName('Hita', fieldName: 'first name'), isNull);
      expect(
        Validators.requiredName(
          'a' * (AppConfig.nameMaxLength + 1),
          fieldName: 'first name',
        ),
        isNotNull,
      );
    });
  });

  group('Validators.bio', () {
    test('is optional but capped', () {
      expect(Validators.bio(null), isNull);
      expect(Validators.bio('a' * AppConfig.bioMaxLength), isNull);
      expect(Validators.bio('a' * (AppConfig.bioMaxLength + 1)), isNotNull);
    });
  });

  group('Validators.normalizeLink', () {
    test('adds https when the scheme is missing', () {
      expect(
        Validators.normalizeLink('github.com/me'),
        'https://github.com/me',
      );
    });

    test('keeps an explicit http or https scheme and trims spaces', () {
      expect(
        Validators.normalizeLink('http://example.com'),
        'http://example.com',
      );
      expect(
        Validators.normalizeLink('  https://example.com/a  '),
        'https://example.com/a',
      );
    });

    test('rejects text that is not a web link', () {
      expect(Validators.normalizeLink(''), isNull);
      expect(Validators.normalizeLink('not a link'), isNull);
      expect(Validators.normalizeLink('localhost'), isNull);
      expect(Validators.normalizeLink('ftp://example.com'), isNull);
    });
  });
}
