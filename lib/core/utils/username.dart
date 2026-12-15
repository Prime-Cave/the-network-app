import 'package:the_network_app/core/config/app_config.dart';

final RegExp _disallowed = RegExp('[^a-z0-9_.]');
final RegExp _repeatedDots = RegExp(r'\.{2,}');
final RegExp _edgeDots = RegExp(r'^\.+|\.+$');

/// The username a new account starts with: the part of [email] before the
/// "@", so "a.student@alustudent.com" becomes "a.student".
///
/// Mirrors the server (spec F1): characters other than a-z, 0-9, "." and "_"
/// are removed and the name is cut to 30. On top of that, stray dots are
/// removed and very short names padded with underscores so the result also
/// passes the app's edit rules.
String usernameFromEmail(String email) {
  final local = email.trim().toLowerCase().split('@').first;
  var name = local
      .replaceAll(_disallowed, '')
      .replaceAll(_repeatedDots, '.')
      .replaceAll(_edgeDots, '');

  if (name.length > AppConfig.usernameMaxLength) {
    name = name
        .substring(0, AppConfig.usernameMaxLength)
        .replaceAll(_edgeDots, '');
  }
  return name.padRight(AppConfig.usernameMinLength, '_');
}

/// [base] with ".[number]" appended, shortened first if needed so the result
/// still fits the maximum length. Used to resolve clashes: "name.2",
/// "name.3" (spec F1).
String usernameWithNumber(String base, int number) {
  final suffix = '.$number';
  final room = AppConfig.usernameMaxLength - suffix.length;
  final head = base.length > room
      ? base.substring(0, room).replaceAll(_edgeDots, '')
      : base;
  return '$head$suffix';
}
