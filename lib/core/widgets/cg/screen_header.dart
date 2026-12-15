import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_space.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';

/// The flat header for pushed screens (design audit item 13): a 44×44 back
/// icon, the title in `title` style, optional actions on the right, on
/// `bg` with no elevation. Use it as a Scaffold's `appBar` or at the top
/// of a screen's body.
class ScreenHeader extends StatelessWidget implements PreferredSizeWidget {
  const ScreenHeader({
    super.key,
    this.title,
    this.titleWidget,
    this.onBack,
    this.showBack = true,
    this.leading,
    this.actions = const [],
    this.background,
    this.foreground,
  });

  final String? title;

  /// In place of [title], e.g. a search field.
  final Widget? titleWidget;

  /// Defaults to popping the current route.
  final VoidCallback? onBack;
  final bool showBack;

  /// In place of the back icon, e.g. "Cancel" on Create.
  final Widget? leading;
  final List<Widget> actions;

  /// For screens that aren't on `bg`: the QR screens (accent, black).
  final Color? background;
  final Color? foreground;

  static const double height = 56;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final title = this.title;
    final fg = foreground ?? t.text;
    final leading =
        this.leading ??
        (showBack
            ? IconButton(
                tooltip: 'Back',
                constraints: const BoxConstraints.tightFor(
                  width: 44,
                  height: 44,
                ),
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                icon: Icon(Icons.chevron_left_rounded, color: fg, size: 28),
              )
            : null);
    return ColoredBox(
      color: background ?? t.bg,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
            child: Row(
              children: [
                if (leading != null) leading else const SizedBox(width: 8),
                const SizedBox(width: AppSpace.s1),
                Expanded(
                  child:
                      titleWidget ??
                      (title == null
                          ? const SizedBox.shrink()
                          : Semantics(
                              header: true,
                              child: Text(
                                title,
                                style: AppText.title.copyWith(color: fg),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            )),
                ),
                ...actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
