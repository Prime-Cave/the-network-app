import 'package:equatable/equatable.dart';

/// The few fields needed to show a user in a list, a post or a notification.
class UserSummary extends Equatable {
  const UserSummary({
    required this.id,
    required this.username,
    required this.displayName,
    this.photoUrl,
  });

  final String id;
  final String username;
  final String displayName;

  /// The profile photo, if they have one. Starts as their Google photo.
  final String? photoUrl;

  /// First letter used by the fallback avatar.
  String get initial {
    final name = displayName.trim();
    final source = name.isNotEmpty ? name : username.trim();
    return source.isEmpty ? '?' : source[0].toUpperCase();
  }

  @override
  List<Object?> get props => [id, username, displayName, photoUrl];
}
