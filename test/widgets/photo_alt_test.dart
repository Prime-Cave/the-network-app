import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/features/media/domain/photo_alt.dart';
import 'package:the_network_app/features/media/presentation/photo_alt_field.dart';

void main() {
  group('photoLabel', () {
    test('uses the description, trimmed', () {
      expect(photoLabel('  A cat  ', 'Ada'), 'A cat');
    });

    test('says who shared it when there is no description', () {
      expect(photoLabel(null, 'Ada Obi'), 'Photo shared by Ada Obi');
      expect(photoLabel('   ', 'Ada Obi'), 'Photo shared by Ada Obi');
    });
  });

  group('cleanPhotoAlt', () {
    test('collapses spaces, keeps 120 characters, blank is null', () {
      expect(cleanPhotoAlt(' Two \n students '), 'Two students');
      expect(cleanPhotoAlt('x' * 200), hasLength(photoAltMaxLength));
      expect(cleanPhotoAlt('  '), isNull);
      expect(cleanPhotoAlt(null), isNull);
    });
  });

  group('the chat photo sheet', () {
    Future<Future<String?>> open(WidgetTester tester) async {
      late Future<String?> result;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => result = showPhotoSendSheet(
                  context,
                  Uint8List.fromList(const [0]),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('returns the description on Send photo', (tester) async {
      final result = await open(tester);
      expect(find.text('Describe this photo'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Our club stand');
      await tester.tap(find.byKey(const Key('photo-send')));
      await tester.pumpAndSettle();

      expect(await result, 'Our club stand');
    });

    testWidgets('limits the description to 120 characters', (tester) async {
      await open(tester);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.maxLength, photoAltMaxLength);
    });

    testWidgets('dismissing sends nothing', (tester) async {
      final result = await open(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(await result, isNull);
    });
  });
}
