import 'package:equatable/equatable.dart';
import 'package:the_network_app/features/people/domain/person.dart';

/// "Show my code" (spec F9): a rotating token, never a user id or email.
class QrCode extends Equatable {
  const QrCode({
    required this.token,
    required this.payload,
    required this.expiresAt,
  });

  final String token;

  /// What the QR encodes: `thenetwork://add/<token>`.
  final String payload;
  final DateTime expiresAt;

  @override
  List<Object?> get props => [token, payload, expiresAt];
}

/// Who a scanned code belongs to.
class ScannedPerson extends Equatable {
  const ScannedPerson({
    required this.person,
    this.club,
    this.isMe = false,
    this.following = false,
  });

  final Person person;

  /// The first club they joined, shown after the programme.
  final String? club;

  /// The student scanned their own code.
  final bool isMe;
  final bool following;

  @override
  List<Object?> get props => [person, club, isMe, following];
}

/// The QR payload's prefix.
const String qrScheme = 'thenetwork://add/';

/// What a scanned code says when it ran out (spec F9 AC).
const String qrExpiredMessage =
    'This code has expired. Ask them to refresh it.';
