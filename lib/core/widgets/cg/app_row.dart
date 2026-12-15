import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_space.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';

/// The one list row (design audit item 13), in place of Material's
/// ListTile: 48–72 tall, `radius-input` ink, title in `body-strong`,
/// subtitle in `meta`. Same slot names as ListTile. Screen readers hear
/// the row as one item, and as a button when it has [onTap].
class AppRow extends StatelessWidget {
  const AppRow({
    super.key,
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.contentPadding,
    this.selected = false,
    this.minTileHeight,
  });

  final Widget? leading;
  final Widget? title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Defaults to the screen's 16 on each side.
  final EdgeInsetsGeometry? contentPadding;
  final bool selected;

  /// At least 48; rows with a subtitle start at 64.
  final double? minTileHeight;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(AppRadius.input);
    final min = minTileHeight ?? (subtitle == null ? 48.0 : 64.0);
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: min),
      child: Padding(
        padding:
            contentPadding ??
            const EdgeInsets.symmetric(horizontal: AppSpace.s4),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: AppSpace.s3),
            ],
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (title != null)
                      DefaultTextStyle.merge(
                        style: AppText.bodyStrong.copyWith(
                          color: selected ? t.accent : t.text,
                        ),
                        child: title!,
                      ),
                    if (subtitle != null)
                      DefaultTextStyle.merge(
                        style: AppText.meta.copyWith(color: t.muted),
                        child: subtitle!,
                      ),
                  ],
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpace.s2),
              IconTheme.merge(
                data: IconThemeData(color: t.muted),
                child: trailing!,
              ),
            ],
          ],
        ),
      ),
    );
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        selected: selected,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(onTap: onTap, borderRadius: radius, child: row),
        ),
      ),
    );
  }
}
