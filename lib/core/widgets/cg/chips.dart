import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/cg/motion.dart';

/// A choice chip: 40 tall pill. Off = surface with a 1px line ring;
/// on = accent fill (spec 3.7, design system Chip).
class AppChoiceChip extends StatelessWidget {
  const AppChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final motion = context.motion;
    return Semantics(
      button: true,
      selected: selected,
      child: PressScale(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: ConstrainedBox(
            // 40 visible, 44 hit area.
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              widthFactor: 1,
              child: AnimatedContainer(
                duration: motion.tap,
                curve: motion.spring,
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  color: selected ? t.accent : t.surface,
                  shape: StadiumBorder(
                    side: selected
                        ? BorderSide.none
                        : BorderSide(color: t.line),
                  ),
                ),
                child: Text(
                  label,
                  style: AppText.bodyStrong.copyWith(
                    color: selected ? t.onAccent : t.text,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of choice chips that scrolls sideways instead of wrapping, snaps
/// each chip to the start edge, and fades the right edge while there's more.
class ChoiceChipRow extends StatefulWidget {
  const ChoiceChipRow({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final List<String> labels;

  /// Selected index, or null.
  final int? selected;
  final ValueChanged<int> onSelected;
  final EdgeInsets padding;

  @override
  State<ChoiceChipRow> createState() => _ChoiceChipRowState();
}

class _ChoiceChipRowState extends State<ChoiceChipRow> {
  final _controller = ScrollController();
  late List<GlobalKey> _keys;
  bool _moreToRight = false;

  @override
  void initState() {
    super.initState();
    _keys = [for (final _ in widget.labels) GlobalKey()];
    _controller.addListener(_updateFade);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateFade());
  }

  @override
  void didUpdateWidget(ChoiceChipRow old) {
    super.didUpdateWidget(old);
    if (old.labels.length != widget.labels.length) {
      _keys = [for (final _ in widget.labels) GlobalKey()];
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _updateFade() {
    if (!_controller.hasClients) return;
    final p = _controller.position;
    final more = p.pixels < p.maxScrollExtent - 1;
    if (more != _moreToRight) setState(() => _moreToRight = more);
  }

  /// After a fling or drag ends, settle so a chip's start meets the edge.
  bool _snap(ScrollEndNotification n) {
    if (!_controller.hasClients) return false;
    final pos = _controller.position;
    final rowBox = context.findRenderObject() as RenderBox?;
    if (rowBox == null) return false;
    double? best;
    for (final key in _keys) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null) continue;
      final dx =
          box.localToGlobal(Offset.zero, ancestor: rowBox).dx -
          widget.padding.left;
      final target = (pos.pixels + dx).clamp(0.0, pos.maxScrollExtent);
      if (best == null ||
          (target - pos.pixels).abs() < (best - pos.pixels).abs()) {
        best = target;
      }
    }
    if (best != null && (best - pos.pixels).abs() > 0.5) {
      final motion = context.motion;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_controller.hasClients) {
          _controller.animateTo(
            best!,
            duration: motion.reduced ? Duration.zero : motion.tap,
            curve: Curves.easeOut,
          );
        }
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final list = NotificationListener<ScrollEndNotification>(
      onNotification: _snap,
      child: SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: widget.padding,
        child: Row(
          children: [
            for (var i = 0; i < widget.labels.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              AppChoiceChip(
                key: _keys[i],
                label: widget.labels[i],
                selected: widget.selected == i,
                onTap: () => widget.onSelected(i),
              ),
            ],
          ],
        ),
      ),
    );
    // Always the same tree: swapping the mask in and out would rebuild the
    // scroll view and throw the row back to the start.
    final fade = _moreToRight;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => LinearGradient(
        colors: [
          Colors.black,
          Colors.black,
          fade ? Colors.transparent : Colors.black,
        ],
        stops: const [0, 0.85, 1],
      ).createShader(rect),
      child: list,
    );
  }
}

/// A read-only label: 28 tall, chip radius, sunk. The intent variant (a
/// post's "Looking for…" badge) is accent-soft with accent text.
class Tag extends StatelessWidget {
  const Tag({super.key, required this.label}) : intent = false;

  const Tag.intent({super.key, required this.label}) : intent = true;

  final String label;
  final bool intent;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: intent ? t.accentSoft : t.sunk,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Text(
        label,
        style: AppText.caption.copyWith(color: intent ? t.accent : t.text),
      ),
    );
  }
}

/// Someone or something already picked, with a way to take it out: an
/// `accent-soft` pill with the label and a ×. The whole chip removes it
/// (44 tall), read as "Remove {label}".
class RemovableChip extends StatelessWidget {
  const RemovableChip({super.key, required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: 'Remove $label',
      excludeSemantics: true,
      child: Tooltip(
        message: 'Remove $label',
        child: GestureDetector(
          onTap: onRemove,
          behavior: HitTestBehavior.opaque,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              widthFactor: 1,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.only(left: 14, right: 8),
                decoration: ShapeDecoration(
                  color: t.accentSoft,
                  shape: const StadiumBorder(),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: AppText.bodyStrong.copyWith(color: t.text),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.close_rounded, size: 18, color: t.text),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
