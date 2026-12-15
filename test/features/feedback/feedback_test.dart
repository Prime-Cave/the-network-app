import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/feedback/data/live_feedback_repository.dart';
import 'package:the_network_app/features/feedback/data/mock_feedback_repository.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/feedback/presentation/feedback_cubit.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';

import '../../fake_server.dart';
import '../../helpers.dart';

class _RecordingMedia implements MediaRepository {
  final scopes = <MediaScope>[];

  @override
  Future<String> uploadPhoto(
    Uint8List bytes, {
    MediaScope scope = MediaScope.public,
  }) async {
    scopes.add(scope);
    return 'm_shot';
  }
}

const _context = FeedbackContext(
  route: '/home',
  appVersion: '1.0.0',
  buildNumber: '7',
  os: 'ios',
  theme: 'dark',
  palette: 'campus',
);

void main() {
  group('rules', () {
    test('3 to 1000 characters', () {
      expect(feedbackProblem('hi'), isNotNull);
      expect(feedbackProblem('  ok  '), isNotNull);
      expect(feedbackProblem('yes'), isNull);
      expect(feedbackProblem('x' * 1000), isNull);
      expect(feedbackProblem('x' * 1001), isNotNull);
    });

    test('context carries only app details, never message contents', () {
      expect(_context.toJson().keys, {
        'route',
        'appVersion',
        'buildNumber',
        'os',
        'theme',
        'palette',
      });
      expect(const FeedbackContext().toJson(), isEmpty);
    });

    test('Report sits last in the type chips', () {
      expect(FeedbackType.values.last, FeedbackType.report);
      expect(FeedbackType.fromApi('nope'), FeedbackType.bug);
    });
  });

  group('cubit (mock)', () {
    late MockBackend backend;

    setUp(() => backend = createBackend());

    FeedbackCubit cubit({Uint8List? screenshot}) {
      final c = FeedbackCubit(
        feedback: MockFeedbackRepository(backend),
        context: _context,
        screenshot: screenshot,
      );
      addTearDown(c.close);
      return c;
    }

    test('too short shows a problem and sends nothing', () async {
      final c = cubit()..setText('hm');
      await c.send();
      expect(c.state.problem, isNotNull);
      expect(c.state.sent, isFalse);
      expect(backend.safety.feedback, isEmpty);
    });

    test('sends with the screen and app version by default', () async {
      final c = cubit(screenshot: Uint8List.fromList([1, 2, 3]))
        ..setType(FeedbackType.idea)
        ..setText('Dark mode for events please');
      expect(c.state.attach, isTrue);
      await c.send();

      expect(c.state.sent, isTrue);
      final record = backend.safety.feedback.single;
      expect(record.type, FeedbackType.idea);
      expect(record.context['route'], '/home');
      expect(record.hasScreenshot, isTrue);
      expect(c.state.items.single.status, FeedbackStatus.sent);
    });

    test('switching attach off sends no context or screenshot', () async {
      final c = cubit(screenshot: Uint8List.fromList([1]))
        ..setText('The button moved')
        ..setAttach(false);
      await c.send();
      final record = backend.safety.feedback.single;
      expect(record.context, isEmpty);
      expect(record.hasScreenshot, isFalse);
    });

    test('the list shows my feedback, newest first', () async {
      final c = cubit()..setText('first one');
      await c.send();
      final second = cubit()..setText('second one');
      await second.send();
      expect(second.state.items.map((i) => i.text), [
        'second one',
        'first one',
      ]);
    });
  });

  group('live', () {
    late FakeServer server;
    late _RecordingMedia media;
    late LiveFeedbackRepository repo;

    setUp(() {
      server = FakeServer();
      media = _RecordingMedia();
      repo = LiveFeedbackRepository(server.signedIn().api, media);
      server.routes['POST /feedback'] = (_) => ok({
        'id': 'f1',
        'type': 'bug',
        'text': 'It broke',
        'status': 'sent',
        'createdAt': '2026-11-13T09:00:00Z',
      });
    });

    test('uploads the screenshot privately and sends the context', () async {
      final item = await repo.send(
        NewFeedback(
          type: FeedbackType.bug,
          text: ' It broke ',
          context: _context,
          screenshot: Uint8List.fromList([9]),
        ),
      );
      expect(media.scopes, [MediaScope.private]);
      final body = server.sent.single.json! as Map<String, Object?>;
      expect(body['type'], 'bug');
      expect(body['text'], 'It broke');
      expect(body['screenshotMediaId'], 'm_shot');
      expect((body['context']! as Map)['palette'], 'campus');
      expect(item.id, 'f1');
    });

    test('without attach: no upload, no context', () async {
      await repo.send(
        const NewFeedback(type: FeedbackType.praise, text: 'Love it'),
      );
      expect(media.scopes, isEmpty);
      final body = server.sent.single.json! as Map<String, Object?>;
      expect(body.containsKey('context'), isFalse);
      expect(body.containsKey('screenshotMediaId'), isFalse);
    });

    test('the daily limit comes back as a failure', () async {
      server.routes['POST /feedback'] = (_) =>
          failWith(429, 'Too many', code: 'too_many_feedback');
      await expectLater(
        repo.send(const NewFeedback(type: FeedbackType.bug, text: 'again')),
        throwsA(isA<Failure>()),
      );
    });

    test('reads my feedback with statuses', () async {
      server.routes['GET /me/feedback'] = (_) => ok({
        'items': [
          {
            'id': 'f2',
            'type': 'idea',
            'text': 'x',
            'status': 'planned',
            'createdAt': '2026-11-12T09:00:00Z',
          },
          {
            'id': 'f3',
            'type': 'report',
            'text': 'y',
            'status': 'wont_do',
            'createdAt': '2026-11-11T09:00:00Z',
          },
        ],
      });
      final items = await repo.mine();
      expect(items.map((i) => i.status), [
        FeedbackStatus.planned,
        FeedbackStatus.wontDo,
      ]);
      expect(items.last.type, FeedbackType.report);
    });
  });
}
