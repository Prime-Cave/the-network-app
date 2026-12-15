import 'package:the_network_app/features/feedback/domain/feedback.dart';

/// Pilot feedback (spec F14).
///
/// Every method throws a `Failure` subtype on error.
abstract interface class FeedbackRepository {
  /// Sends [feedback], uploading its screenshot first when there is one.
  Future<FeedbackItem> send(NewFeedback feedback);

  /// My feedback, newest first.
  Future<List<FeedbackItem>> mine();
}
