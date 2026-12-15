import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';

/// A rounded square with the club's first letter: its badge until club
/// images can be uploaded.
class ClubMark extends StatelessWidget {
  const ClubMark({super.key, required this.name, this.size = 48});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.secondaryContainer,
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Text(
          initial,
          style: context.textStyles.titleLarge?.copyWith(
            color: colors.onSecondaryContainer,
            fontSize: size * 0.42,
          ),
        ),
      ),
    );
  }
}

/// "1 member" or "12 members".
String memberCountLabel(int count) =>
    '$count ${count == 1 ? 'member' : 'members'}';

/// A short word for where the student stands with a club, or null when
/// they have nothing to do with it.
String? membershipLabel(ClubMembership membership) {
  return switch (membership) {
    ClubMembership.admin => 'Admin',
    ClubMembership.member => 'Joined',
    ClubMembership.requested => 'Requested',
    ClubMembership.none => null,
  };
}

/// One club in the list: badge, name, category, size, privacy, and where
/// the student stands with it.
class ClubCard extends StatelessWidget {
  const ClubCard({super.key, required this.club, required this.onTap});

  final Club club;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final muted = text.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final status = membershipLabel(club.membership);

    return Semantics(
      button: true,
      label: [
        club.name,
        club.category,
        memberCountLabel(club.memberCount),
        if (club.isPrivate) 'Private',
        if (status != null) status,
      ].join(', '),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s4,
            vertical: AppSpace.s3,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClubMark(name: club.name),
              const SizedBox(width: AppSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            club.name,
                            style: text.titleSmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (club.isPrivate) ...[
                          const SizedBox(width: AppSpace.s1),
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 16,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${club.category} · '
                      '${memberCountLabel(club.memberCount)}',
                      style: muted,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpace.s1),
                    Text(
                      club.description,
                      style: text.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (status != null) ...[
                const SizedBox(width: AppSpace.s2),
                _StatusPill(label: status),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2, vertical: 2),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Text(
        label,
        style: context.textStyles.labelSmall?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
    );
  }
}
