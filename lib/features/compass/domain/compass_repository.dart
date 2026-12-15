import 'package:the_network_app/features/compass/domain/compass.dart';

/// Compass, the AI partner (spec F12). It suggests and drafts; nothing is
/// ever sent, posted or joined for the student.
///
/// Every method throws a `Failure` subtype on error: 403 `compass_off` when
/// Use Compass is off, 429 `compass_limit` after 30 requests a day.
abstract interface class CompassRepository {
  /// Asks Compass; returns its reply.
  Future<CompassTurn> ask(
    String text, {
    CompassRequestContext context = const CompassRequestContext(),
  });

  /// Up to 3 first messages for a first conversation with [userId].
  Future<List<String>> openers(String userId);

  /// The last 30 days, oldest first.
  Future<List<CompassTurn>> history();

  /// Deletes every conversation with Compass now.
  Future<void> clearHistory();
}
