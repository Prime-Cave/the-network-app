import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';

export 'package:the_network_app/core/theme/tokens/app_colors.g.dart'
    show AppColors, ColorPalette;

/// Builds the eight Common Ground themes (4 palettes × light/dark) from the
/// generated tokens. Fonts are bundled (assets/fonts), so nothing is fetched.
abstract final class AppTheme {
  static ThemeData light({ColorPalette palette = ColorPalette.violet}) =>
      build(palette: palette, brightness: Brightness.light);

  static ThemeData dark({ColorPalette palette = ColorPalette.violet}) =>
      build(palette: palette, brightness: Brightness.dark);

  static ThemeData build({
    ColorPalette palette = ColorPalette.violet,
    Brightness brightness = Brightness.light,
  }) {
    final t = AppColors.of(palette, brightness);
    final scheme = ColorScheme(
      brightness: brightness,
      primary: t.accent,
      onPrimary: t.onAccent,
      primaryContainer: t.accentSoft,
      onPrimaryContainer: t.text,
      secondary: t.warm,
      onSecondary: t.onWarm,
      secondaryContainer: t.accentSoft,
      onSecondaryContainer: t.text,
      tertiary: t.warm,
      onTertiary: t.onWarm,
      error: t.danger,
      onError: t.surface,
      surface: t.surface,
      onSurface: t.text,
      onSurfaceVariant: t.muted,
      surfaceContainerLowest: t.surface,
      surfaceContainerLow: t.surface,
      surfaceContainer: t.sunk,
      surfaceContainerHigh: t.sunk,
      surfaceContainerHighest: t.sunk,
      outline: t.muted,
      outlineVariant: t.line,
      inverseSurface: t.text,
      onInverseSurface: t.bg,
      inversePrimary: t.accentSoft,
      scrim: t.scrim,
      shadow: Colors.black,
    );
    final text = _textTheme(t.text);
    const pill = StadiumBorder();
    WidgetStateProperty<Color?> disabledOr(Color enabled, Color disabled) =>
        WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? disabled : enabled,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: AppText.textFamily,
      textTheme: text,
      scaffoldBackgroundColor: t.bg,
      canvasColor: t.bg,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: NoSplash.splashFactory,
      extensions: <ThemeExtension<dynamic>>[t],
      appBarTheme: AppBarTheme(
        backgroundColor: t.bg,
        foregroundColor: t.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.title.copyWith(color: t.text),
      ),
      iconTheme: IconThemeData(color: t.text, size: 24),
      dividerTheme: DividerThemeData(color: t.line, thickness: 1, space: 1),
      // App screens use cg/AppButton. This styles the text buttons that
      // Flutter's own date and time pickers draw: no fill, accent text.
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          shape: const WidgetStatePropertyAll(pill),
          textStyle: const WidgetStatePropertyAll(AppText.bodyStrong),
          foregroundColor: disabledOr(t.accent, t.muted),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.sunk,
        hintStyle: AppText.body.copyWith(color: t.muted),
        labelStyle: AppText.meta.copyWith(color: t.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide.none,
        ),
        // A visible 1px edge (WCAG 1.4.11: sunk on bg alone is 1.08:1).
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: t.fieldLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: t.accent, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: t.danger, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: t.danger, width: 2),
        ),
        errorStyle: AppText.caption.copyWith(color: t.danger),
      ),
      cardTheme: CardThemeData(
        color: t.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: t.scrim,
        showDragHandle: true,
        dragHandleColor: t.line,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        barrierColor: t.scrim,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        titleTextStyle: AppText.heading.copyWith(color: t.text),
        contentTextStyle: AppText.body.copyWith(color: t.text),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: t.text,
        contentTextStyle: AppText.bodyStrong.copyWith(color: t.bg),
        actionTextColor: t.accentSoft,
        shape: pill,
        elevation: 0,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.onAccent : t.surface,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.accent : t.line,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: t.accent),
      tabBarTheme: TabBarThemeData(
        labelColor: t.text,
        unselectedLabelColor: t.muted,
        indicatorColor: t.accent,
        labelStyle: AppText.bodyStrong,
        unselectedLabelStyle: AppText.bodyStrong,
        dividerColor: t.line,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: t.accent,
        selectionColor: t.accentSoft,
        selectionHandleColor: t.accent,
      ),
    );
  }

  /// Maps the Common Ground type scale onto Material's text roles, so
  /// existing `context.textStyles.*` calls pick up the new fonts and sizes.
  static TextTheme _textTheme(Color color) {
    TextStyle c(TextStyle s) => s.copyWith(color: color);
    return TextTheme(
      displayLarge: c(AppText.title),
      displayMedium: c(AppText.title),
      displaySmall: c(AppText.title),
      headlineLarge: c(AppText.title),
      headlineMedium: c(AppText.title),
      headlineSmall: c(AppText.title),
      titleLarge: c(AppText.heading),
      titleMedium: c(AppText.section),
      titleSmall: c(AppText.bodyStrong),
      bodyLarge: c(AppText.body),
      bodyMedium: c(AppText.body),
      bodySmall: c(AppText.meta),
      labelLarge: c(AppText.button),
      labelMedium: c(AppText.caption),
      labelSmall: c(AppText.micro),
    );
  }
}
