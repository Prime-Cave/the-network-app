import 'package:equatable/equatable.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// A student as shown on an intro card or in a Find grid: the summary plus
/// the line under their name.
class Person extends Equatable {
  const Person({
    required this.user,
    this.programme = '',
    this.bio = '',
    this.profileColor,
  });

  final UserSummary user;

  /// The programme code, such as "BSE". Empty if unknown.
  final String programme;
  final String bio;

  /// 1..12 when they picked a person colour.
  final int? profileColor;

  String get id => user.id;

  /// "Maria" from "Maria Hope".
  String get firstName {
    final name = user.displayName.trim();
    if (name.isEmpty) return user.username;
    return name.split(RegExp(r'\s+')).first;
  }

  @override
  List<Object?> get props => [user, programme, bio, profileColor];
}
