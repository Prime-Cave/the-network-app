import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/profile/domain/profile_venture.dart';
import 'package:the_network_app/features/profile/presentation/widgets/profile_cards.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';

Future<void> _pump(WidgetTester tester, Widget child) {
  return tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.build(
        palette: ColorPalette.violet,
        brightness: Brightness.light,
      ),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  group('ProfileVentureCard', () {
    const legacy = VentureSummary(
      id: 'v1',
      name: 'BuildLog',
      type: VentureType.venture,
    );

    testWidgets('names the venture once, without the type label', (
      tester,
    ) async {
      await _pump(
        tester,
        const ProfileVentureCard(
          venture: null,
          others: [legacy],
          ownerId: 'u1',
        ),
      );
      // The card's caption, and nothing else that says "Venture".
      expect(find.text('Venture'), findsOneWidget);
      expect(find.text('BuildLog'), findsOneWidget);
    });

    testWidgets('your own card with no one-liner offers to add one', (
      tester,
    ) async {
      var edits = 0;
      await _pump(
        tester,
        ProfileVentureCard(
          venture: const ProfileVenture(
            name: 'BuildLog',
            stage: VentureStage.building,
          ),
          ownerId: 'u1',
          onEdit: () => edits++,
        ),
      );
      await tester.tap(find.text('Add a one-liner'));
      expect(edits, 1);
      expect(find.text('Building'), findsOneWidget);
    });

    testWidgets("someone else's card never shows the prompt", (tester) async {
      await _pump(
        tester,
        const ProfileVentureCard(
          venture: ProfileVenture(name: 'BuildLog', stage: VentureStage.idea),
          ownerId: 'u1',
        ),
      );
      expect(find.text('Add a one-liner'), findsNothing);
    });
  });

  group('ProfileTabEmpty', () {
    testWidgets('your own Posts tab offers to write the first post', (
      tester,
    ) async {
      var writes = 0;
      await _pump(
        tester,
        ProfileTabEmpty(
          tab: ProfilePostTab.posts,
          isSelf: true,
          username: 'hita_poppa',
          onWritePost: () => writes++,
        ),
      );
      expect(
        find.text(
          "No posts yet. Start with what you're working on or looking for.",
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Write your first post'));
      expect(writes, 1);
    });

    testWidgets("someone else's tabs name them and have no button", (
      tester,
    ) async {
      for (final (tab, text) in [
        (ProfilePostTab.posts, "@kenny_larry hasn't posted yet."),
        (ProfilePostTab.media, "@kenny_larry hasn't shared any photos yet."),
      ]) {
        await _pump(
          tester,
          ProfileTabEmpty(tab: tab, isSelf: false, username: 'kenny_larry'),
        );
        expect(find.text(text), findsOneWidget);
        expect(find.text('Write your first post'), findsNothing);
      }
    });
  });
}
