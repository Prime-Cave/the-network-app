import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/floating_nav_bar.dart';
import 'package:the_network_app/core/widgets/cg/motion.dart';
import 'package:the_network_app/core/widgets/cg/segmented_tabs.dart';
import 'package:the_network_app/core/widgets/cg/streak_chip.dart';
import 'package:the_network_app/core/widgets/cg/switch_row.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';

Widget _app(Widget child, {bool reduceMotion = false}) => MaterialApp(
  theme: AppTheme.light(),
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  group('AppButton', () {
    testWidgets('calls onPressed', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(AppButton.primary(label: 'Say hi', onPressed: () => taps++)),
      );
      await tester.tap(find.text('Say hi'));
      expect(taps, 1);
    });

    testWidgets('disabled says what is missing and does nothing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const AppButton.primary(label: 'Pick 2 more', onPressed: null)),
      );
      await tester.tap(find.text('Pick 2 more'));
      expect(
        tester.getSemantics(find.text('Pick 2 more')),
        containsSemantics(
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
    });

    testWidgets('is at least 48 tall, 52 at the bottom of a sheet', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppButton.quiet(
                key: const Key('a'),
                label: 'Later',
                onPressed: () {},
              ),
              AppButton.primary(
                key: const Key('b'),
                label: 'Send',
                onPressed: () {},
                expand: true,
                inSheet: true,
              ),
            ],
          ),
        ),
      );
      expect(
        tester.getSize(find.byKey(const Key('a'))).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getSize(find.byKey(const Key('b'))).height,
        greaterThanOrEqualTo(52),
      );
    });

    testWidgets('press scales to 0.96, but not with reduced motion', (
      tester,
    ) async {
      Future<double> pressedScale({required bool reduce}) async {
        await tester.pumpWidget(
          _app(
            AppButton.primary(label: 'Go', onPressed: () {}),
            reduceMotion: reduce,
          ),
        );
        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Go')),
        );
        await tester.pumpAndSettle();
        final scale = tester
            .widget<AnimatedScale>(
              find.descendant(
                of: find.byType(PressScale),
                matching: find.byType(AnimatedScale),
              ),
            )
            .scale;
        await gesture.up();
        await tester.pumpAndSettle();
        return scale;
      }

      expect(await pressedScale(reduce: false), 0.96);
      expect(await pressedScale(reduce: true), 1);
    });
  });

  group('TiltedAvatar', () {
    testWidgets('shows the initial, tilts -5 by default, is labelled', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const TiltedAvatar(userId: 'u1', name: 'maria hope')),
      );
      expect(find.text('M'), findsOneWidget);
      expect(find.bySemanticsLabel('maria hope'), findsOneWidget);
      final rotate = tester.widget<Transform>(
        find.descendant(
          of: find.byType(TiltedAvatar),
          matching: find.byType(Transform),
        ),
      );
      expect(
        rotate.transform.getRotation().entry(1, 0),
        closeTo(-0.0872, 1e-3),
      );
    });

    test('alternates tilts by index', () {
      expect(
        [for (var i = 0; i < 7; i++) TiltedAvatar.tiltFor(i)],
        [-5, 4, -3, 3, -4, 5, -5],
      );
    });
  });

  group('ChoiceChipRow', () {
    testWidgets('selects a chip', (tester) async {
      int? picked;
      await tester.pumpWidget(
        _app(
          ChoiceChipRow(
            labels: const ['Intakes', 'Clubs'],
            selected: 0,
            onSelected: (i) => picked = i,
          ),
        ),
      );
      await tester.tap(find.text('Clubs'));
      expect(picked, 1);
      expect(
        tester.getSemantics(find.text('Intakes')),
        containsSemantics(isSelected: true),
      );
    });
  });

  group('SegmentedTabs', () {
    testWidgets('changes tab and announces unread', (tester) async {
      int? picked;
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 360,
            child: SegmentedTabs(
              labels: const ['Favourites', 'Chats', 'Archived', 'Groups'],
              selected: 0,
              unread: const {3},
              onChanged: (i) => picked = i,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Groups'));
      expect(picked, 3);
      expect(find.bySemanticsLabel('Groups, new messages'), findsOneWidget);
    });

    testWidgets('never shows a dot on the selected tab', (tester) async {
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 360,
            child: SegmentedTabs(
              labels: const ['Favourites', 'Chats'],
              selected: 1,
              unread: const {1},
              onChanged: (_) {},
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Chats, new messages'), findsNothing);
    });
  });

  group('SwitchRow', () {
    testWidgets('the whole row toggles and exposes its state', (tester) async {
      var value = false;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => SwitchRow(
              label: 'Streaks',
              value: value,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Streaks'));
      await tester.pumpAndSettle();
      expect(value, isTrue);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Streaks')),
        containsSemantics(hasToggledState: true, isToggled: true),
      );
    });
  });

  group('SwitchRow off state (WCAG 1.4.11)', () {
    testWidgets('off: muted outline and muted knob; on: accent and onAccent', (
      tester,
    ) async {
      final t = AppTheme.light().extension<AppColors>()!;
      Color knob() =>
          ((tester
                      .widget<AnimatedContainer>(
                        find.byKey(const Key('switch-knob')),
                      )
                      .decoration!
                  as BoxDecoration)
              .color)!;
      ShapeDecoration track() =>
          tester
                  .widget<AnimatedContainer>(
                    find
                        .ancestor(
                          of: find.byKey(const Key('switch-knob')),
                          matching: find.byType(AnimatedContainer),
                        )
                        .last,
                  )
                  .decoration!
              as ShapeDecoration;

      var value = false;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => SwitchRow(
              label: 'Streaks',
              value: value,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      );
      expect(knob(), t.muted);
      expect((track().shape as StadiumBorder).side.color, t.muted);
      expect((track().shape as StadiumBorder).side.width, 2);

      await tester.tap(find.text('Streaks'));
      await tester.pumpAndSettle();
      expect(knob(), t.onAccent);
      expect(track().color, t.accent);
    });
  });

  group('text fields', () {
    test('have a field-line edge, 2px accent on focus', () {
      final theme = AppTheme.light();
      final t = theme.extension<AppColors>()!;
      final input = theme.inputDecorationTheme;
      final enabled = (input.enabledBorder! as OutlineInputBorder).borderSide;
      final focused = (input.focusedBorder! as OutlineInputBorder).borderSide;
      expect(enabled.color, t.fieldLine);
      expect(enabled.width, 1);
      expect(focused.color, t.accent);
      expect(focused.width, 2);
    });
  });

  group('StreakChip', () {
    testWidgets('active and paused labels; never a countdown', (tester) async {
      await tester.pumpWidget(
        _app(
          const Column(children: [StreakChip(weeks: 12), StreakChip.paused()]),
        ),
      );
      expect(find.text('12 wk'), findsOneWidget);
      expect(find.text('Paused'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Streak: 12 weeks in a row'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Streak paused. Message this week to keep it going.',
        ),
        findsOneWidget,
      );
    });
  });

  group('FloatingNavBar', () {
    testWidgets('five labelled items, reports taps', (tester) async {
      final taps = <NavTab>[];
      await tester.pumpWidget(
        _app(
          FloatingNavBar(
            current: NavTab.home,
            onTap: taps.add,
            meId: 'me',
            meName: 'Hita',
          ),
        ),
      );
      for (final label in ['Home', 'People', 'Create a post', 'Chat', 'You']) {
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }
      await tester.tap(find.bySemanticsLabel('People'));
      await tester.tap(find.bySemanticsLabel('Create a post'));
      await tester.tap(find.bySemanticsLabel('You'));
      expect(taps, [NavTab.people, NavTab.create, NavTab.you]);
    });
  });

  group('Toast', () {
    testWidgets('shows, offers Undo, and leaves after 4 seconds', (
      tester,
    ) async {
      var undone = false;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppToast(
                context,
                'Archived',
                onUndo: () => undone = true,
              ),
              child: const Text('go'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(find.text('Archived'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Archived'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Archived'), findsNothing);

      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.tap(find.text('Undo'));
      await tester.pump();
      expect(undone, isTrue);
      expect(find.text('Archived'), findsNothing);
    });
  });
}
