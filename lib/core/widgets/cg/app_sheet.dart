import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/app_motion.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';

/// Opens a Common Ground sheet (spec 3.7): over the scrim, top radius 28,
/// a 40×5 grab handle, sliding up with the sheet curve. Tap the scrim or
/// drag down to close.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  final motion = AppMotion.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    // Above the floating nav bar, not under it.
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: false,
    sheetAnimationStyle: AnimationStyle(
      duration: motion.sheet,
      curve: motion.sheetCurve,
      reverseDuration: motion.reduced ? motion.sheet : AppDurations.tap,
    ),
    builder: builder,
  );
}

/// The inside of a sheet: grab handle, optional heading, content.
/// Padding 10 top, 16 sides, 24 bottom.
class AppSheetBody extends StatelessWidget {
  const AppSheetBody({super.key, this.title, required this.child});

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // Scrolls when the content is taller than the sheet (large text sizes).
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: ShapeDecoration(
                color: t.line,
                shape: const StadiumBorder(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (title != null) ...[
            Semantics(
              header: true,
              child: Text(
                title!,
                style: AppText.heading.copyWith(color: t.text),
              ),
            ),
            const SizedBox(height: 16),
          ],
          child,
        ],
      ),
    );
  }
}

/// Multi-step sheets swap content in place, the new step entering from the
/// right, instead of stacking sheets. Change [step] to move.
class AppSheetSteps extends StatelessWidget {
  const AppSheetSteps({super.key, required this.step, required this.child});

  /// A value identifying the current step.
  final Object step;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final motion = context.motion;
    return AnimatedSwitcher(
      duration: motion.sheet,
      switchInCurve: motion.sheetCurve,
      transitionBuilder: (child, animation) {
        final fade = FadeTransition(opacity: animation, child: child);
        if (motion.reduced) return fade;
        return SlideTransition(
          position: Tween(
            begin: const Offset(0.25, 0),
            end: Offset.zero,
          ).animate(animation),
          child: fade,
        );
      },
      child: KeyedSubtree(key: ValueKey(step), child: child),
    );
  }
}

/// An option in a sheet: a full-width 48 row. Selected = accent-soft with a
/// 2px accent ring.
class SheetOption extends StatelessWidget {
  /// From 150% text, the trailing widget moves under the label.
  static bool _stacked(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(10) >= 15;

  const SheetOption({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.trailing,
    this.subtitle,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;

  /// One `meta` line under the label, e.g. what the option does.
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(AppRadius.input);
    final title = Text(
      label,
      style: AppText.bodyStrong.copyWith(color: t.text),
    );
    final subtitle = this.subtitle;
    final labelText = subtitle == null
        ? title
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              const SizedBox(height: 2),
              Text(subtitle, style: AppText.meta.copyWith(color: t.muted)),
            ],
          );
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? t.accentSoft : t.sunk,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: selected
              ? BorderSide(color: t.accent, width: 2)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              // At large text sizes the trailing tag goes under the label,
              // so the label keeps the full width and never breaks mid-word.
              child: trailing != null && _stacked(context)
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        labelText,
                        const SizedBox(height: 6),
                        trailing!,
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: labelText),
                        ?trailing,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
