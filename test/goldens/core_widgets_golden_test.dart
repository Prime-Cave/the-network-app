@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/empty_state.dart';
import 'package:the_network_app/core/widgets/cg/floating_nav_bar.dart';
import 'package:the_network_app/core/widgets/cg/segmented_tabs.dart';
import 'package:the_network_app/core/widgets/cg/streak_chip.dart';
import 'package:the_network_app/core/widgets/cg/switch_row.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';

import 'golden_harness.dart';

void main() {
  setUpAll(loadAppFonts);

  for (final theme in goldenThemes) {
    group(themeName(theme), () {
      testWidgets('buttons', (tester) async {
        await expectGolden(
          tester,
          'buttons',
          theme,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppButton.primary(label: 'Say hi', onPressed: () {}),
              const SizedBox(height: 12),
              AppButton.quiet(label: 'Not today', onPressed: () {}),
              const SizedBox(height: 12),
              AppButton.ghost(label: 'See all three', onPressed: () {}),
              const SizedBox(height: 12),
              const AppButton.primary(label: 'Pick 2 more', onPressed: null),
              const SizedBox(height: 12),
              AppButtonPair(
                quiet: AppButton.quiet(
                  label: 'Later',
                  onPressed: () {},
                  expand: true,
                ),
                primary: AppButton.primary(
                  label: 'Say hi',
                  onPressed: () {},
                  expand: true,
                ),
              ),
              const SizedBox(height: 12),
              AppButton.primary(
                label: 'Send report',
                onPressed: () {},
                expand: true,
                inSheet: true,
              ),
            ],
          ),
          height: 460,
        );
      });

      testWidgets('avatars', (tester) async {
        const names = [
          'Maria Hope',
          'Kenny O',
          'Ama Darko',
          'Yusuf',
          'Ola',
          'Zee',
        ];
        await expectGolden(
          tester,
          'avatars',
          theme,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  for (final size in [100.0, 76.0, 60.0, 50.0, 42.0, 28.0])
                    TiltedAvatar(userId: 'u$size', name: 'Hita', size: size),
                ],
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 14,
                children: [
                  for (var i = 0; i < names.length; i++)
                    TiltedAvatar(
                      userId: 'user-$i',
                      name: names[i],
                      size: 50,
                      tiltIndex: i,
                      ring: i == 0,
                    ),
                ],
              ),
            ],
          ),
          height: 340,
        );
      });

      testWidgets('chips, tags and streaks', (tester) async {
        await expectGolden(
          tester,
          'chips',
          theme,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChoiceChipRow(
                padding: EdgeInsets.zero,
                // The server's intent catalog (spec F4), as the mock has it.
                labels: [
                  for (final id in const [
                    'looking_for',
                    'going_to',
                    'event',
                    'asking',
                    'win',
                    'selling',
                  ])
                    mockIntents.firstWhere((i) => i.id == id).label,
                ],
                selected: 1,
                onSelected: (_) {},
              ),
              const SizedBox(height: 16),
              const Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Tag(label: 'Photography'),
                  Tag(label: 'Debate'),
                  Tag.intent(label: 'Looking for'),
                ],
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  StreakChip(weeks: 12),
                  SizedBox(width: 8),
                  StreakChip(weeks: 1),
                  SizedBox(width: 8),
                  StreakChip.paused(),
                ],
              ),
            ],
          ),
          height: 230,
        );
      });

      testWidgets('tabs and switches', (tester) async {
        await expectGolden(
          tester,
          'tabs_switches',
          theme,
          Column(
            children: [
              SegmentedTabs(
                labels: const ['Favourites', 'Chats', 'Archived', 'Groups'],
                selected: 1,
                unread: const {0, 3},
                onChanged: (_) {},
              ),
              const SizedBox(height: 16),
              SwitchRow(
                label: 'Show me in People',
                subtitle: 'Others can find you by where you’ve been',
                value: true,
                onChanged: (_) {},
              ),
              const SizedBox(height: 8),
              SwitchRow(label: 'Streaks', value: false, onChanged: (_) {}),
            ],
          ),
          height: 260,
        );
      });

      testWidgets('text fields: resting and focused', (tester) async {
        await expectGolden(
          tester,
          'text_fields',
          theme,
          Builder(
            builder: (context) => Column(
              children: [
                TextField(
                  decoration: appInputDecoration(
                    context,
                    hintText: 'Resting: 1px field-line',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  autofocus: true,
                  decoration: appInputDecoration(
                    context,
                    hintText: 'Focused: 2px accent',
                  ),
                ),
                const SizedBox(height: 12),
                const TextField(
                  decoration: InputDecoration(hintText: 'Theme default'),
                ),
              ],
            ),
          ),
          height: 260,
        );
      });

      testWidgets('nav bar, toast and empty state', (tester) async {
        await expectGolden(
          tester,
          'nav_toast_empty',
          theme,
          Column(
            children: [
              EmptyState(
                message:
                    'Your feed fills up as you follow people and join groups',
                actionLabel: 'Meet people',
                onAction: () {},
              ),
              const SizedBox(height: 24),
              AppToast(message: 'Moved to Favourites', onUndo: () {}),
              const SizedBox(height: 24),
              Builder(
                builder: (context) => MediaQuery.removePadding(
                  context: context,
                  removeBottom: true,
                  child: FloatingNavBar(
                    current: NavTab.home,
                    onTap: (_) {},
                    meId: 'me',
                    meName: 'Hita',
                  ),
                ),
              ),
            ],
          ),
          height: 420,
        );
      });

      testWidgets('sheet', (tester) async {
        await expectGolden(
          tester,
          'sheet',
          theme,
          Builder(
            builder: (context) => Material(
              color: Theme.of(context).bottomSheetTheme.backgroundColor,
              child: AppSheetBody(
                title: 'Report this post',
                child: Column(
                  children: [
                    SheetOption(
                      label: 'Bullying',
                      selected: true,
                      onTap: () {},
                    ),
                    const SizedBox(height: 8),
                    SheetOption(label: 'Spam', selected: false, onTap: () {}),
                  ],
                ),
              ),
            ),
          ),
          height: 300,
        );
      });
    });
  }
}
