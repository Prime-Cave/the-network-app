import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/theme/app_theme.dart';

/// Loads the bundled fonts and the Material icon font, so goldens show real
/// text and icons instead of test boxes.
Future<void> loadAppFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final path in paths) {
      final bytes = File(path).readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  await load('Inter', [
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
  ]);
  await load('BricolageGrotesque', [
    'assets/fonts/BricolageGrotesque-ExtraBold.ttf',
  ]);
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  await load('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

/// Runs [body] with shadows drawn as the phone draws them, soft and blurred.
/// Flutter's tests draw them as hard-edged shapes by default, which made the
/// profile avatar's soft drop shadow look like a second slab under it.
/// Switched back before the test ends, as Flutter requires.
Future<void> withRealShadows(Future<void> Function() body) async {
  debugDisableShadows = false;
  try {
    await body();
  } finally {
    debugDisableShadows = true;
  }
}

/// The themes every golden is taken in: Violet light and dark (exit
/// criterion) plus one other palette.
const goldenThemes = <(ColorPalette, Brightness)>[
  (ColorPalette.violet, Brightness.light),
  (ColorPalette.violet, Brightness.dark),
  (ColorPalette.citrus, Brightness.light),
];

String themeName((ColorPalette, Brightness) theme) =>
    '${theme.$1.name}_${theme.$2.name}';

/// Pumps [child] on a 390-wide page (the design's reference width) in
/// [theme] and compares it with `goldens/<name>_<theme>.png`.
Future<void> expectGolden(
  WidgetTester tester,
  String name,
  (ColorPalette, Brightness) theme,
  Widget child, {
  double height = 600,
}) async {
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await withRealShadows(() async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(palette: theme.$1, brightness: theme.$2),
        home: Scaffold(
          body: SafeArea(
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/${name}_${themeName(theme)}.png'),
    );
  });
}
