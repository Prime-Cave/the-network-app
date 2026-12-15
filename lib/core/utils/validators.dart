import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/features/profile/domain/university.dart';

/// Input validation shared by forms and the data layer.
///
/// Each validator returns null when the value is acceptable, otherwise a
/// message that can be shown under the field.
abstract final class Validators {
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _usernameCharacters = RegExp(r'^[a-z0-9_.]+$');
  // Dots may only separate other characters: "a.student" but not ".t" or
  // "t..a".
  static final RegExp _usernameShape = RegExp(r'^[a-z0-9_]+(\.[a-z0-9_]+)*$');
  static final RegExp _whitespace = RegExp(r'\s');

  /// Accepts only emails that belong to one of [universities].
  static String? schoolEmail(
    String? value, {
    List<University> universities = Universities.all,
  }) {
    final email = (value ?? '').trim().toLowerCase();
    if (email.isEmpty) {
      return 'Enter your school email.';
    }
    if (!_emailPattern.hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    if (Universities.forEmail(email, universities: universities) == null) {
      final schools = universities.map((u) => u.shortName).join(', ');
      final domains = universities
          .expand((u) => u.emailDomains)
          .map((domain) => '@$domain')
          .join(', ');
      // Spec F1 wording; the schools and domains come from the list.
      return 'Familiar is for $schools students. '
          'Sign in with your $domains account.';
    }
    return null;
  }

  /// Usernames are 3 to 30 characters: lowercase letters, digits, underscores
  /// and dots. A dot cannot start or end the name or follow another dot.
  static String? username(String? value) {
    final username = (value ?? '').trim();
    if (username.isEmpty) {
      return 'Choose a username.';
    }
    if (username.length < AppConfig.usernameMinLength) {
      return 'Usernames need at least '
          '${AppConfig.usernameMinLength} characters.';
    }
    if (username.length > AppConfig.usernameMaxLength) {
      return 'Usernames can be at most '
          '${AppConfig.usernameMaxLength} characters.';
    }
    if (!_usernameCharacters.hasMatch(username)) {
      return 'Use only lowercase letters, numbers, dots and underscores.';
    }
    if (!_usernameShape.hasMatch(username)) {
      return "A dot can't start or end a username or follow another dot.";
    }
    return null;
  }

  /// [fieldName] completes the sentence "Enter your ...".
  static String? requiredName(String? value, {required String fieldName}) {
    final name = (value ?? '').trim();
    if (name.isEmpty) {
      return 'Enter your $fieldName.';
    }
    if (name.length > AppConfig.nameMaxLength) {
      return 'Keep this under ${AppConfig.nameMaxLength} characters.';
    }
    return null;
  }

  static String? bio(String? value) {
    if ((value ?? '').trim().length > AppConfig.bioMaxLength) {
      return 'Keep your bio under ${AppConfig.bioMaxLength} characters.';
    }
    return null;
  }

  /// Returns [input] as a well-formed http(s) URL, adding `https://` when the
  /// scheme is missing, or null when it is not a usable web link.
  static String? normalizeLink(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty || _whitespace.hasMatch(trimmed)) {
      return null;
    }
    final withScheme = trimmed.contains('://') ? trimmed : 'https://$trimmed';
    final uri = Uri.tryParse(withScheme);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
    }
    final host = uri.host;
    final hasDomain =
        host.contains('.') && !host.startsWith('.') && !host.endsWith('.');
    if (!hasDomain) {
      return null;
    }
    return uri.toString();
  }
}
