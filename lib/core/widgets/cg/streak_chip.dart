import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';

/// A weekly chat streak in a conversation row (spec F11).
///
/// Active: warm fill, link glyph and "N wk". Paused: sunk and "Paused".
/// Never a countdown. An ended streak shows nothing, so callers simply
/// don't build this.
class StreakChip extends StatelessWidget {
  const StreakChip({super.key, required this.weeks}) : paused = false;

  const StreakChip.paused({super.key}) : weeks = 0, paused = true;

  final int weeks;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg = paused ? t.muted : t.onWarm;
    return Semantics(
      label: paused
          ? 'Streak paused. Message this week to keep it going.'
          : 'Streak: $weeks ${weeks == 1 ? 'week' : 'weeks'} in a row',
      excludeSemantics: true,
      child: Container(
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: paused ? t.sunk : t.warm,
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!paused) ...[
              Icon(Icons.link_rounded, size: 14, color: fg),
              const SizedBox(width: 3),
            ],
            Text(
              paused ? 'Paused' : '$weeks wk',
              style: AppText.micro.copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}
