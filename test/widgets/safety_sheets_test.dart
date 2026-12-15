import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/platform/screen_capture.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/features/feedback/data/mock_feedback_repository.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/feedback/domain/feedback_repository.dart';
import 'package:the_network_app/features/feedback/presentation/feedback_sheet.dart';
import 'package:the_network_app/features/moderation/domain/moderation.dart';
import 'package:the_network_app/features/safety/data/mock_safety_repository.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/domain/safety_repository.dart';
import 'package:the_network_app/features/safety/presentation/report_sheet.dart';

import '../helpers.dart';

class _FakeCapture implements ScreenCapture {
  int calls = 0;
  bool fails = false;

  @override
  Future<Uint8List?> capture() async {
    calls++;
    if (fails) throw StateError('capture failed');
    return Uint8List.fromList([1, 2, 3]);
  }
}

void main() {
  late MockBackend backend;
  late _FakeCapture capture;
  ReportReceipt? receipt;

  Future<void> pumpHost(
    WidgetTester tester,
    Future<void> Function(BuildContext context) open,
  ) async {
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<SafetyRepository>.value(
            value: MockSafetyRepository(backend),
          ),
          RepositoryProvider<FeedbackRepository>.value(
            value: MockFeedbackRepository(backend),
          ),
          RepositoryProvider<ScreenCapture>.value(value: capture),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => open(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    backend = createBackend();
    capture = _FakeCapture();
    receipt = null;
  });

  Future<void> openReport(BuildContext context) async {
    receipt = await showReportSheet(
      context,
      target: ReportTarget.post,
      targetId: 'p_5',
      ownerUsername: 'joel.ok',
      universityName: 'ALU',
    );
  }

  testWidgets('feedback opens even when the screenshot fails', (tester) async {
    // Release builds threw while capturing (a debug-only check), and the
    // sheet never opened.
    capture.fails = true;
    await pumpHost(tester, (context) => showFeedbackSheet(context));
    expect(capture.calls, 1);
    expect(find.text("Tell us how it's going"), findsOneWidget);
  });

  group('Report sheet', () {
    testWidgets('at 200% text on a phone it scrolls instead of overflowing', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        RepositoryProvider<SafetyRepository>.value(
          value: MockSafetyRepository(backend),
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => openReport(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // The last reason is reachable by scrolling.
      await tester.scrollUntilVisible(
        find.text('Something else'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Something else'), findsOneWidget);
    });

    testWidgets('bullying asks who it is aimed at, then confirms', (
      tester,
    ) async {
      await pumpHost(tester, openReport);

      // The reasons checked first are listed.
      for (final reason in ReportReason.values) {
        expect(
          find.byKey(Key('report-reason-${reason.apiName}')),
          findsOneWidget,
        );
      }
      await tester.tap(find.byKey(const Key('report-reason-bullying')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('report-next')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('report-aimed-at')), findsOneWidget);
      expect(find.byKey(const Key('report-block')), findsOneWidget);
      expect(find.byKey(const Key('report-hide')), findsOneWidget);

      await tester.tap(find.byKey(const Key('report-send')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('report-done')), findsOneWidget);
      expect(find.text("Thanks. We're on it."), findsOneWidget);
      expect(
        find.textContaining('Bullying reports go to the front of the queue'),
        findsOneWidget,
      );
      expect(find.text('The post is hidden from you now.'), findsOneWidget);
      expect(find.text('@joel.ok is blocked.'), findsOneWidget);
      expect(find.text('Contact ALU Student Support'), findsOneWidget);

      await tester.tap(find.byKey(const Key('report-done-button')));
      await tester.pumpAndSettle();
      expect(receipt, isNotNull);
      expect(backend.safety.reports.last.reason, QueueReason.bullying);
    });

    testWidgets('a report swiped away after sending still counts', (
      tester,
    ) async {
      await pumpHost(tester, openReport);
      await tester.tap(find.byKey(const Key('report-reason-spam')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('report-next')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-done')), findsOneWidget);

      // Dismiss by tapping the barrier.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(receipt, isNotNull);
    });

    testWidgets('self-harm shows who to contact now', (tester) async {
      await pumpHost(tester, openReport);
      await tester.tap(find.byKey(const Key('report-reason-self_harm')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('report-next')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-self-harm')), findsOneWidget);
      expect(find.textContaining('ALU Student Support'), findsWidgets);
    });

    testWidgets('Something else needs details before sending', (tester) async {
      await pumpHost(tester, openReport);
      await tester.tap(find.byKey(const Key('report-reason-other')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('report-next')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-details')), findsOneWidget);
      await tester.tap(find.byKey(const Key('report-send')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-done')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('report-details')),
        'They keep posting my number',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('report-send')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-done')), findsOneWidget);
      expect(
        backend.safety.reports.last.details,
        'They keep posting my number',
      );
    });

    testWidgets('Contact Support opens Feedback with Report chosen', (
      tester,
    ) async {
      await pumpHost(tester, openReport);
      await tester.tap(find.byKey(const Key('report-reason-spam')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('report-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-contact-support')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('feedback-report-notice')), findsOneWidget);
      expect(find.text('Send to Student Support'), findsOneWidget);
      // The report went in before the Feedback sheet opened.
      expect(backend.safety.reports.last.reason, QueueReason.spam);
    });
  });

  group('Feedback sheet', () {
    Future<void> openFeedback(BuildContext context) =>
        showFeedbackSheet(context, universityName: 'ALU');

    testWidgets('takes the screenshot before opening, then sends', (
      tester,
    ) async {
      await pumpHost(tester, openFeedback);
      expect(capture.calls, 1);
      expect(find.text("Tell us how it's going"), findsOneWidget);
      expect(find.text('Pilot'), findsOneWidget);
      expect(find.byKey(const Key('feedback-report-notice')), findsNothing);

      await tester.tap(find.text('An idea'));
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('feedback-text')),
        'Let me pin a post',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('feedback-send')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('feedback-sent')), findsOneWidget);
      expect(find.text('Got it. Thank you.'), findsOneWidget);
      final record = backend.safety.feedback.single;
      expect(record.type, FeedbackType.idea);
      expect(record.hasScreenshot, isTrue);
      expect(find.byKey(Key('feedback-item-${record.id}')), findsOneWidget);
      expect(find.text('Sent'), findsWidgets);
    });

    testWidgets('choosing Report shows the notice and the support label', (
      tester,
    ) async {
      await pumpHost(tester, openFeedback);
      // The last chip sits past the edge; the row scrolls to it. (This
      // also guards ChoiceChipRow: reaching the end used to rebuild the row
      // and throw it back to the start, so Report was unreachable.)
      await tester.scrollUntilVisible(
        find.text('Report'),
        100,
        scrollable: find.descendant(
          of: find.byKey(const Key('feedback-types')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report'));
      await tester.pump();
      expect(find.byKey(const Key('feedback-report-notice')), findsOneWidget);
      expect(find.text('Send to Student Support'), findsOneWidget);
    });

    testWidgets('attach off sends no screenshot', (tester) async {
      await pumpHost(tester, openFeedback);
      await tester.tap(find.byKey(const Key('feedback-attach')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('feedback-text')),
        'Search is slow',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('feedback-send')));
      await tester.pumpAndSettle();
      final record = backend.safety.feedback.single;
      expect(record.hasScreenshot, isFalse);
      expect(record.context, isEmpty);
    });
  });
}
