import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/theme/app_motion.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/core/theme/person_color.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';

/// WCAG relative luminance and contrast ratio.
double _luminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

Color _css(String v) {
  if (v.startsWith('#')) {
    return Color(int.parse('FF${v.substring(1)}', radix: 16));
  }
  final p = v
      .substring(v.indexOf('(') + 1, v.indexOf(')'))
      .split(',')
      .map((s) => s.trim())
      .toList();
  return Color.fromARGB(
    (double.parse(p[3]) * 255).round(),
    int.parse(p[0]),
    int.parse(p[1]),
    int.parse(p[2]),
  );
}

void main() {
  final json =
      jsonDecode(File('design/tokens.json').readAsStringSync())
          as Map<String, dynamic>;
  final colorTokens = (json['color'] as Map)['tokens'] as List;
  final themes = [
    for (final p in ColorPalette.values)
      for (final b in Brightness.values) (p, b),
  ];
  String id(ColorPalette p, Brightness b) =>
      '${p.name}-${b == Brightness.dark ? 'dark' : 'light'}';

  group('generated colours match design/tokens.json', () {
    // Fails if someone edits the JSON and forgets to run the generator.
    Color field(AppColors c, String name) => switch (name) {
      'bg' => c.bg,
      'surface' => c.surface,
      'sunk' => c.sunk,
      'text' => c.text,
      'muted' => c.muted,
      'line' => c.line,
      'accent' => c.accent,
      'on-accent' => c.onAccent,
      'accent-soft' => c.accentSoft,
      'warm' => c.warm,
      'on-warm' => c.onWarm,
      'like' => c.like,
      'danger' => c.danger,
      'bar' => c.bar,
      'scrim' => c.scrim,
      _ => throw ArgumentError(name),
    };

    for (final (p, b) in themes) {
      test(id(p, b), () {
        final c = AppColors.of(p, b);
        for (final t in colorTokens.cast<Map>()) {
          final value = t['value'];
          if (value is Map) {
            expect(
              field(c, t['name'] as String),
              _css(value[id(p, b)] as String),
              reason: '${t['name']} in ${id(p, b)}',
            );
          }
        }
      });
    }

    test('person colours', () {
      final people = colorTokens
          .cast<Map>()
          .where((t) => (t['name'] as String).startsWith('person-'))
          .map((t) => _css(t['value'] as String))
          .toList();
      expect(AppColors.people, people);
      expect(people, hasLength(12));
    });
  });

  group('contrast (design system: 4.5:1 for text)', () {
    for (final (p, b) in themes) {
      test(id(p, b), () {
        final c = AppColors.of(p, b);
        for (final bg in [c.bg, c.surface, c.sunk]) {
          expect(contrast(c.text, bg), greaterThanOrEqualTo(4.5));
          expect(contrast(c.muted, bg), greaterThanOrEqualTo(4.5));
        }
        expect(contrast(c.onAccent, c.accent), greaterThanOrEqualTo(4.5));
      });
    }

    test('white text passes 4.5:1 on every profile colour', () {
      for (final person in AppColors.people) {
        expect(contrast(Colors.white, person), greaterThanOrEqualTo(4.5));
      }
    });
  });

  // WCAG 1.4.11: the parts of a control you need to see reach 3:1 against
  // what they sit on (design audit, 16 Nov 2026, items 5-7).
  group('contrast (non-text: 3:1 for controls and indicators)', () {
    for (final (p, b) in themes) {
      final c = AppColors.of(p, b);
      final surroundings = {'bg': c.bg, 'surface': c.surface, 'sunk': c.sunk};

      test('${id(p, b)}: off switch outline and knob (muted) on the row', () {
        // SwitchRow sits on sunk; the off track is a muted outline with a
        // muted knob, never the old line-on-sunk (1.1:1).
        for (final MapEntry(:key, :value) in surroundings.entries) {
          expect(
            contrast(c.muted, value),
            greaterThanOrEqualTo(3),
            reason: 'muted on $key',
          );
        }
      });

      test('${id(p, b)}: status and unread dots (accent)', () {
        for (final MapEntry(:key, :value) in surroundings.entries) {
          expect(
            contrast(c.accent, value),
            greaterThanOrEqualTo(3),
            reason: 'accent on $key',
          );
        }
      });

      test('${id(p, b)}: text field border (field-line, accent on focus)', () {
        for (final MapEntry(:key, :value) in surroundings.entries) {
          expect(
            contrast(c.fieldLine, value),
            greaterThanOrEqualTo(3),
            reason: 'field-line on $key',
          );
          expect(
            contrast(c.accent, value),
            greaterThanOrEqualTo(3),
            reason: 'focused border on $key',
          );
        }
      });
    }
  });

  group('theme', () {
    test('builds all eight themes with the tokens attached', () {
      for (final (p, b) in themes) {
        final theme = AppTheme.build(palette: p, brightness: b);
        expect(theme.extension<AppColors>(), AppColors.of(p, b));
        expect(theme.brightness, b);
        expect(theme.scaffoldBackgroundColor, AppColors.of(p, b).bg);
        expect(theme.colorScheme.primary, AppColors.of(p, b).accent);
      }
    });

    test('uses the bundled fonts', () {
      final theme = AppTheme.light();
      expect(theme.textTheme.bodyMedium!.fontFamily, AppText.textFamily);
      expect(theme.textTheme.displaySmall!.fontFamily, AppText.displayFamily);
      expect(AppText.title.fontSize, 22);
      expect(AppText.body.fontSize, 14);
    });

    test('dark themes are never purple-black: ALU navy background', () {
      for (final p in ColorPalette.values) {
        expect(AppColors.of(p, Brightness.dark).bg, const Color(0xFF060A17));
      }
    });
  });

  group('motion', () {
    test(
      'reduced motion drops transforms and keeps fades at 150ms or less',
      () {
        const reduced = AppMotion(reduced: true);
        expect(reduced.pressScale, 1);
        expect(reduced.enterRise, 0);
        expect(reduced.dropFromScale, 1);
        expect(reduced.tap, Duration.zero);
        expect(reduced.pop, Duration.zero);
        for (final d in [reduced.enter, reduced.sheet, reduced.drop]) {
          expect(d.inMilliseconds, lessThanOrEqualTo(150));
        }
      },
    );

    test('full motion uses the spec durations', () {
      expect(AppMotion.full.tap, const Duration(milliseconds: 250));
      expect(AppMotion.full.enter, const Duration(milliseconds: 500));
      expect(AppMotion.full.drop, const Duration(milliseconds: 700));
      expect(AppMotion.full.pop, const Duration(milliseconds: 450));
      expect(AppMotion.full.pressScale, 0.96);
    });

    testWidgets('AppMotion.of reads the reduced-motion setting', (
      tester,
    ) async {
      late AppMotion seen;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              seen = AppMotion.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(seen.reduced, isTrue);
    });
  });

  test('a student keeps the same profile colour', () {
    expect(personColorFor('user-1'), personColorFor('user-1'));
    expect(AppColors.people, contains(personColorFor('anyone')));
  });
}
