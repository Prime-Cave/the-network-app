import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/features/people/domain/intro.dart';
import 'package:the_network_app/features/people/presentation/widgets/person_face.dart';

/// One of today's three (spec F6, D-People).
class IntroCard extends StatelessWidget {
  const IntroCard({
    super.key,
    required this.intro,
    required this.total,
    required this.onSkip,
    required this.onSayHi,
    required this.onOpenProfile,
    this.busy = false,
  });

  final Intro intro;
  final int total;
  final VoidCallback onSkip;
  final VoidCallback onSayHi;
  final VoidCallback onOpenProfile;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final person = intro.person;
    final handle = [
      '@${person.user.username}',
      if (person.programme.isNotEmpty) person.programme,
    ].join(' · ');
    // Read as one card ("Card 1 of 3, Maria Hope, You were both at Debate
    // night"), with skip and say hi in the actions menu as well as on the
    // buttons below, which are always there for anyone who can't swipe.
    return Semantics(
      container: true,
      label:
          'Card ${intro.rank} of $total, ${person.user.displayName}, '
          '${intro.reason}',
      customSemanticsActions: busy
          ? null
          : {
              const CustomSemanticsAction(label: 'Not today'): onSkip,
              const CustomSemanticsAction(label: 'Say hi'): onSayHi,
            },
      child: DecoratedBox(
        key: Key('intro-card-${intro.id}'),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: t.line),
          boxShadow: t.shadowRaised,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.topRight,
                // Already in the card's label.
                child: ExcludeSemantics(
                  child: Text(
                    '${intro.rank} of $total',
                    style: AppText.caption.copyWith(color: t.muted),
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: 'Open ${person.user.displayName}\'s profile',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: onOpenProfile,
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PersonFace(person: person, size: 76),
                      const SizedBox(height: 14),
                      Text(
                        person.user.displayName,
                        style: AppText.heading.copyWith(color: t.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        handle,
                        style: AppText.meta.copyWith(color: t.muted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.place_outlined, size: 18, color: t.accent),
                  const SizedBox(width: 6),
                  Expanded(
                    // Already in the card's label.
                    child: ExcludeSemantics(
                      child: Text(
                        intro.reason,
                        style: AppText.bodyStrong.copyWith(color: t.text),
                      ),
                    ),
                  ),
                ],
              ),
              if (person.bio.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  person.bio,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(color: t.text),
                ),
              ],
              if (intro.sharedInterests.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'You both like',
                  style: AppText.caption.copyWith(color: t.muted),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final label in intro.sharedInterests.take(3))
                      Tag(label: label),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: AppButton.quiet(
                      label: 'Not today',
                      expand: true,
                      onPressed: busy ? null : onSkip,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton.primary(
                      label: 'Say hi',
                      expand: true,
                      onPressed: busy ? null : onSayHi,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
