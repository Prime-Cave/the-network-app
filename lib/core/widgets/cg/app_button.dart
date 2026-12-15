import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/cg/motion.dart';

enum AppButtonKind { primary, quiet, ghost }

/// Pill button (spec 3.7, design system Button).
///
/// - Primary: the one loud action on a screen. Accent fill.
/// - Quiet: the second choice beside it. Sunk fill.
/// - Ghost: inline links. Accent text, no fill.
///
/// Disabled when [onPressed] is null; the [label] should then say what's
/// missing ("Pick 2 more"), never just grey out.
class AppButton extends StatelessWidget {
  const AppButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = false,
    this.inSheet = false,
    this.loading = false,
    this.destructive = false,
    this.onAccent = false,
    this.leading,
  }) : kind = AppButtonKind.primary;

  const AppButton.quiet({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = false,
    this.inSheet = false,
    this.loading = false,
    this.destructive = false,
  }) : kind = AppButtonKind.quiet,
       onAccent = false,
       leading = null;

  const AppButton.ghost({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.destructive = false,
    this.onAccent = false,
  }) : kind = AppButtonKind.ghost,
       expand = false,
       inSheet = false,
       loading = false,
       leading = null;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonKind kind;

  /// Fill the available width.
  final bool expand;

  /// Full-width at the bottom of a sheet: 52 tall instead of 48.
  final bool inSheet;

  /// Shows a spinner in place of the label and ignores taps.
  final bool loading;

  /// For actions that remove or end something: `danger` instead of accent.
  final bool destructive;

  /// Sitting on an `accent` background: a primary button fills with
  /// `onAccent` and takes accent text; a ghost button takes `onAccent` text.
  final bool onAccent;

  /// Drawn before the label in place of [icon], e.g. a brand logo.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = onPressed != null && !loading;
    final (Color? fill, Color fg) = switch (kind) {
      _ when loading && kind != AppButtonKind.ghost => (t.sunk, t.muted),
      _ when !enabled && kind != AppButtonKind.ghost => (t.sunk, t.muted),
      // bg on danger: 5.9:1 light, 8.6:1 dark (white fails on dark danger).
      AppButtonKind.primary when destructive => (t.danger, t.bg),
      AppButtonKind.primary when onAccent => (t.onAccent, t.accent),
      AppButtonKind.primary => (t.accent, t.onAccent),
      AppButtonKind.quiet => (t.sunk, destructive ? t.danger : t.text),
      AppButtonKind.ghost when onAccent => (null, t.onAccent),
      AppButtonKind.ghost => (
        null,
        !enabled
            ? t.muted
            : destructive
            ? t.danger
            : t.accent,
      ),
    };
    final height = inSheet && expand ? 52.0 : 48.0;
    final style = kind == AppButtonKind.ghost
        ? AppText.bodyStrong
        : AppText.button;

    final content = loading
        ? Semantics(
            label: '$label, loading',
            child: SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: fg),
            ),
          )
        : Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 8),
              ] else if (icon != null) ...[
                Icon(icon, size: 20, color: fg),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  style: style.copyWith(color: fg),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          );

    return Semantics(
      button: true,
      enabled: enabled,
      child: PressScale(
        enabled: enabled,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height, minWidth: 48),
          child: Material(
            color: fill ?? Colors.transparent,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled ? onPressed : null,
              customBorder: const StadiumBorder(),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Center(widthFactor: expand ? null : 1, child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A quiet button (left, 1 part) beside a primary one (right, 1.5 parts),
/// the design system's standard pair ("Not today" / "Say hi").
class AppButtonPair extends StatelessWidget {
  const AppButtonPair({super.key, required this.quiet, required this.primary});

  final AppButton quiet;
  final AppButton primary;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(flex: 2, child: quiet),
        const SizedBox(width: 12),
        Expanded(flex: 3, child: primary),
      ],
    );
  }
}
