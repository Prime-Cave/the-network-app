import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/data/mock_safety_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/feedback/domain/feedback_repository.dart';

/// In-memory [FeedbackRepository].
class MockFeedbackRepository implements FeedbackRepository {
  MockFeedbackRepository(this._backend);

  final MockBackend _backend;

  @override
  Future<FeedbackItem> send(NewFeedback feedback) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final problem = feedbackProblem(feedback.text);
    if (problem != null) throw ValidationFailure(problem);
    final store = _backend.safety;
    final record = MockFeedbackRecord(
      id: store.nextFeedbackId(),
      userId: me,
      type: feedback.type,
      text: feedback.text.trim(),
      context: feedback.context?.toJson() ?? const {},
      hasScreenshot: feedback.screenshot != null,
      createdAt: _backend.clock(),
    );
    store.feedback.add(record);
    return itemOf(record);
  }

  @override
  Future<List<FeedbackItem>> mine() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final items = _backend.safety.feedback.where((f) => f.userId == me).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return [for (final f in items) itemOf(f)];
  }

  static FeedbackItem itemOf(MockFeedbackRecord f) => FeedbackItem(
    id: f.id,
    type: f.type,
    text: f.text,
    status: f.status,
    createdAt: f.createdAt,
  );
}
