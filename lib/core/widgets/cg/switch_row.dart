import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';

/// The whole row is the switch (spec 3.7): sunk row, label on the left,
/// a 46×28 track on the right. On = accent with an onAccent knob; off = a
/// 2px muted outline with a muted knob, so it reads at 3:1 on the row.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final motion = context.motion;
    final enabled = onChanged != null;
    return Semantics(
      toggled: value,
      enabled: enabled,
      label: label,
      hint: subtitle,
      excludeSemantics: true,
      child: Material(
        color: t.sunk,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.input),
          onTap: enabled ? () => onChanged!(!value) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: AppText.bodyStrong.copyWith(color: t.text),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: AppText.caption.copyWith(color: t.muted),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  AnimatedContainer(
                    duration: motion.tap,
                    width: 46,
                    height: 28,
                    padding: const EdgeInsets.all(3),
                    decoration: ShapeDecoration(
                      color: value ? t.accent : Colors.transparent,
                      shape: StadiumBorder(
                        side: value
                            ? BorderSide.none
                            : BorderSide(color: t.muted, width: 2),
                      ),
                    ),
                    child: AnimatedAlign(
                      duration: motion.tap,
                      curve: motion.spring,
                      alignment: value
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: AnimatedContainer(
                        key: const Key('switch-knob'),
                        duration: motion.tap,
                        width: value ? 22 : 18,
                        height: value ? 22 : 18,
                        margin: EdgeInsets.all(value ? 0 : 2),
                        decoration: BoxDecoration(
                          color: value ? t.onAccent : t.muted,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
