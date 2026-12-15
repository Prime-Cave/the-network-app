@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/core/widgets/cg/segmented_tabs.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_completeness.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';
import 'package:the_network_app/features/profile/presentation/widgets/profile_banner.dart';
import 'package:the_network_app/features/profile/presentation/widgets/profile_cards.dart';
import 'package:the_network_app/features/profile/presentation/widgets/profile_details.dart';

import '../helpers.dart';
import 'golden_harness.dart';

/// The top of a profile in its three states (canvas D-Me, D-Profile,
/// D-Me-Empty), in light and dark.
void main() {
  setUpAll(loadAppFonts);

  const themes = <(ColorPalette, Brightness)>[
    (ColorPalette.violet, Brightness.light),
    (ColorPalette.violet, Brightness.dark),
    (ColorPalette.berry, Brightness.light),
  ];
  // 2.0 also proves nothing overflows at the largest text size (spec §9).
  const scales = [1.0, 2.0];

  Future<void> pumpProfile(
    WidgetTester tester,
    String name,
    (ColorPalette, Brightness) theme,
    double scale, {
    required UserProfile profile,
    required bool isSelf,
    List<String> viewerInterests = const [],
    ProfileCompleteness? completeness,
  }) async {
    final height = scale > 1 ? 1500.0 : 780.0;
    tester.view
      ..physicalSize = Size(390, height)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final incomplete = completeness != null && completeness.showChecklist;
    debugDisableShadows = false;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(palette: theme.$1, brightness: theme.$2),
        home: MediaQuery(
          // Reduced motion: the face is already in place for the picture.
          data: MediaQueryData(
            size: Size(390, height),
            disableAnimations: true,
            textScaler: TextScaler.linear(scale),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ProfileBanner(
                    profile: profile,
                    pickColour: incomplete && profile.profileColor == 0,
                    onPickColour: () {},
                    photoSlot: isSelf && profile.photoUrl == null,
                    onAddPhoto: () {},
                    leading: [
                      BannerIconButton(
                        icon: isSelf
                            ? Icons.qr_code_2_rounded
                            : Icons.chevron_left_rounded,
                        tooltip: isSelf ? 'Add someone in person' : 'Back',
                        onPressed: () {},
                      ),
                    ],
                    trailing: [
                      if (isSelf) ...[
                        BannerIconButton(
                          icon: Icons.edit_outlined,
                          tooltip: 'Edit profile',
                          onPressed: () {},
                        ),
                        BannerIconButton(
                          icon: Icons.settings_outlined,
                          tooltip: 'Settings',
                          onPressed: () {},
                        ),
                      ] else
                        BannerIconButton(
                          icon: Icons.more_horiz_rounded,
                          tooltip: 'More',
                          onPressed: () {},
                        ),
                    ],
                  ),
                  ProfileDetails(
                    profile: profile,
                    isSelf: isSelf,
                    isFollowBusy: false,
                    viewerInterests: viewerInterests,
                    checklist: incomplete
                        ? ProfileChecklistCard(
                            completeness: completeness,
                            onOpen: (_) {},
                          )
                        : null,
                    onEditVenture: () {},
                    onEditInterests: () {},
                    onOpenStreaks: () {},
                    onToggleFollow: () {},
                    onMoreInfo: () {},
                    onOpenVenture: (_) {},
                    onMessage: () {},
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SegmentedTabs(
                      labels: isSelf
                          ? const ['Posts', 'Likes', 'Media']
                          : const ['Posts', 'Media'],
                      selected: 0,
                      onChanged: (_) {},
                    ),
                  ),
                  ProfileTabEmpty(
                    tab: ProfilePostTab.posts,
                    isSelf: isSelf,
                    username: profile.username,
                    onWritePost: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/profile_${name}_${themeName(theme)}'
        '${scale > 1 ? '_x2' : ''}.png',
      ),
    );
    // Real shadows for the picture; Flutter wants the setting back after.
    debugDisableShadows = true;
  }

  late MockBackend backend;

  setUp(() => backend = createBackend(now: DateTime(2026, 11, 13, 12)));

  for (final theme in themes) {
    for (final scale in scales) {
      group('${themeName(theme)} x$scale', () {
        testWidgets('your profile', (tester) async {
          final me = backend.profileFor(MockBackend.demoUserId);
          await pumpProfile(
            tester,
            'self',
            theme,
            scale,
            profile: me,
            isSelf: true,
          );
        });

        testWidgets("someone else's profile", (tester) async {
          final repo = MockProfileRepository(backend);
          final kenny = (await tester.runAsync(
            () => repo.getProfile('u_kenny'),
          ))!;
          final me = backend.profileFor(MockBackend.demoUserId);
          await pumpProfile(
            tester,
            'other',
            theme,
            scale,
            profile: kenny,
            isSelf: false,
            viewerInterests: me.interests,
          );
        });

        testWidgets('an empty profile', (tester) async {
          final empty = UserProfile(
            id: 'u_new',
            email: 'new@example.com',
            universityId: 'alu',
            joinedAt: DateTime(2026, 11, 13),
            username: 'ada_new',
            firstName: 'Ada',
            lastName: 'Mensah',
            programme: 'BSE',
            year: 1,
            onboardingComplete: true,
          );
          await pumpProfile(
            tester,
            'empty',
            theme,
            scale,
            profile: empty,
            isSelf: true,
            completeness: ProfileCompleteness(
              done: {for (final item in ChecklistItem.values) item: false},
              hidden: false,
            ),
          );
        });
      });
    }
  }
}
