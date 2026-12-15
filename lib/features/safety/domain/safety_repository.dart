import 'package:the_network_app/features/safety/domain/safety.dart';

/// The pre-post check's word list, reports and nudge logging (spec F4,
/// F13.1).
///
/// Every method throws a `Failure` subtype on error.
abstract interface class SafetyRepository {
  /// The word list, fetched once and kept for the session.
  Future<WordList> getWordList();

  /// Sends a report. Blocking and hiding happen at once.
  Future<ReportReceipt> report(ReportRequest request);

  /// Records a nudge and what the student did. Never throws: losing one
  /// pilot statistic is better than an error on screen.
  Future<void> logNudge(NudgeOutcome outcome, NudgeSource source);
}
