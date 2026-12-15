import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';

/// Sibling lists on one screen (Chat: Favourites · Chats · Archived ·
/// Groups). A sunk track with a raised pill that slides to the selected
/// segment. A small accent dot marks unread content in an unselected tab;
/// callers never pass Archived in [unread].
class SegmentedTabs extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.unread = const {},
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  /// Indexes of tabs with unread content.
  final Set<int> unread;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final motion = context.motion;
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(color: t.sunk, shape: const StadiumBorder()),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth / labels.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: motion.reduced ? Duration.zero : motion.sheet,
                curve: motion.spring,
                left: width * selected,
                top: 0,
                bottom: 0,
                width: width,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: t.surface,
                    shape: const StadiumBorder(),
                    shadows: t.shadowRaised,
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: _Segment(
                        label: labels[i],
                        selected: i == selected,
                        unread: unread.contains(i) && i != selected,
                        onTap: () => onChanged(i),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.unread,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      selected: selected,
      button: true,
      inMutuallyExclusiveGroup: true,
      label: unread ? '$label, new messages' : label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.bodyStrong.copyWith(
                    color: selected ? t.text : t.muted,
                  ),
                ),
              ),
              if (unread) ...[
                const SizedBox(width: 4),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: t.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
