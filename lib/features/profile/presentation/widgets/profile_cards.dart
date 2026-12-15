import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/person_color.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/empty_state.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/profile/domain/profile_completeness.dart';
import 'package:the_network_app/features/profile/domain/profile_venture.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';

/// "Help people know it's you" (spec F8.3): progress and five rows, each
/// opening the right editor and ticked once the server says it's done.
class ProfileChecklistCard extends StatelessWidget {
  const ProfileChecklistCard({
    super.key,
    required this.completeness,
    required this.onOpen,
  });

  final ProfileCompleteness completeness;
  final ValueChanged<ChecklistItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final done = completeness.doneCount;
    final total = completeness.total;

    return _RaisedCard(
      key: const Key('profile-checklist'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  "Help people know it's you",
                  style: AppText.bodyStrong.copyWith(color: t.text),
                ),
              ),
              Text(
                '$done of $total',
                style: AppText.meta.copyWith(color: t.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 6,
              backgroundColor: t.sunk,
              color: t.accent,
              semanticsLabel: 'Profile checklist',
              semanticsValue: '$done of $total done',
            ),
          ),
          const SizedBox(height: 6),
          for (final item in ChecklistItem.values)
            _ChecklistRow(
              item: item,
              done: completeness.isDone(item),
              onTap: () => onOpen(item),
            ),
        ],
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({
    required this.item,
    required this.done,
    required this.onTap,
  });

  final ChecklistItem item;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: !done,
      checked: done,
      label: item.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: done ? null : onTap,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Icon(
                done
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: done ? t.accent : t.muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.label,
                  style: AppText.body.copyWith(
                    color: done ? t.muted : t.text,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              if (!done)
                Icon(Icons.chevron_right_rounded, size: 20, color: t.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// The venture card on a profile (spec F18): raised `surface`, the initial
/// tile tilted 4°, name, one-liner, stage pill in `accent-soft`, and
/// "Looking for:". A student with more ventures gets them listed under it,
/// with "See all" past two.
class ProfileVentureCard extends StatelessWidget {
  const ProfileVentureCard({
    super.key,
    required this.venture,
    required this.ownerId,
    this.others = const [],
    this.onEdit,
    this.onOpenOther,
  });

  /// The profile's venture (F18). Null when only [others] exist.
  final ProfileVenture? venture;

  /// Ventures from the older directory, listed under the main one.
  final List<VentureSummary> others;

  /// Picks the initial tile's colour when there's no logo.
  final String ownerId;

  /// Shown on your own profile.
  final VoidCallback? onEdit;
  final ValueChanged<String>? onOpenOther;

  static const int _shown = 2;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final venture = this.venture;
    // Without an F18 venture, the first one from the older directory leads
    // the card, so it never shows a lone name with nothing under it.
    final lead = venture == null && others.isNotEmpty ? others.first : null;
    final rest = lead == null ? others : others.skip(1).toList();
    final shownOthers = rest.take(_shown).toList();
    final oneLiner = venture?.oneLiner ?? '';

    return _RaisedCard(
      key: const Key('profile-venture'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Venture', style: AppText.caption.copyWith(color: t.muted)),
              const Spacer(),
              if (onEdit != null)
                IconButton(
                  onPressed: onEdit,
                  tooltip: 'Edit venture',
                  icon: Icon(Icons.edit_outlined, color: t.muted, size: 20),
                ),
            ],
          ),
          if (venture != null || lead != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _VentureTile(
                  name: venture?.name ?? lead!.name,
                  initial: venture?.initial ?? _initialOf(lead!.name),
                  logoUrl: venture?.logoUrl,
                  seed: ownerId,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        venture?.name ?? lead!.name,
                        style: AppText.bodyStrong.copyWith(color: t.text),
                      ),
                      if (oneLiner.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          oneLiner,
                          style: AppText.body.copyWith(color: t.text),
                        ),
                      ] else if (onEdit != null)
                        _GhostLine(label: 'Add a one-liner', onTap: onEdit!),
                      if (venture != null) ...[
                        const SizedBox(height: 6),
                        _StagePill(label: venture.stage.label),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (venture != null && venture.lookingFor.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Looking for: ',
                      style: AppText.bodyStrong.copyWith(color: t.text),
                    ),
                    TextSpan(text: venture.lookingFor),
                  ],
                ),
                style: AppText.body.copyWith(color: t.text),
              ),
            ],
          ],
          for (final other in shownOthers) ...[
            if (venture != null || lead != null || other != shownOthers.first)
              Divider(height: 20, color: t.line),
            _OtherVentureRow(
              venture: other,
              seed: ownerId,
              onTap: onOpenOther == null ? null : () => onOpenOther!(other.id),
            ),
          ],
          if (rest.length > _shown)
            Align(
              alignment: Alignment.centerLeft,
              child: AppButton.ghost(
                label: 'See all',
                onPressed: () => _seeAll(context),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _seeAll(BuildContext context) {
    return showAppSheet<void>(
      context: context,
      builder: (sheetContext) => AppSheetBody(
        title: 'Ventures',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final other in others) ...[
              SheetOption(
                label: other.name,
                selected: false,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  onOpenOther?.call(other.id);
                },
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _OtherVentureRow extends StatelessWidget {
  const _OtherVentureRow({
    required this.venture,
    required this.seed,
    required this.onTap,
  });

  final VentureSummary venture;
  final String seed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final name = venture.name.trim();
    return Semantics(
      button: onTap != null,
      label: 'Open ${venture.name}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              _VentureTile(
                name: venture.name,
                initial: _initialOf(name),
                seed: '$seed${venture.id}',
                size: 32,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  venture.name,
                  style: AppText.bodyStrong.copyWith(color: t.text),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A logo, or the initial on a person colour, tilted 4°.
class _VentureTile extends StatelessWidget {
  const _VentureTile({
    required this.name,
    required this.initial,
    required this.seed,
    this.logoUrl,
    this.size = 48,
  });

  final String name;
  final String initial;
  final String seed;
  final String? logoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tile = ColoredBox(
      color: personColorFor(seed),
      child: Center(
        child: Text(
          initial,
          style: AppText.title.copyWith(
            color: Colors.white,
            fontSize: size * 0.42,
            height: 1,
          ),
          textScaler: TextScaler.noScaling,
        ),
      ),
    );
    final logo = logoUrl;
    return ExcludeSemantics(
      child: Transform.rotate(
        angle: 4 * math.pi / 180,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * AppRadius.avatarFraction),
          child: SizedBox.square(
            dimension: size,
            child: logo == null
                ? tile
                : Image.network(
                    logo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => tile,
                  ),
          ),
        ),
      ),
    );
  }
}

String _initialOf(String name) {
  final trimmed = name.trim();
  return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
}

/// A muted, tappable prompt where a field is empty on your own profile.
class _GhostLine extends StatelessWidget {
  const _GhostLine({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Text(
              label,
              style: AppText.body.copyWith(
                color: t.muted,
                decoration: TextDecoration.underline,
                decorationColor: t.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StagePill extends StatelessWidget {
  const _StagePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: t.accentSoft,
        shape: const StadiumBorder(),
      ),
      child: Text(label, style: AppText.caption.copyWith(color: t.accent)),
    );
  }
}

/// "You were both at Debate night" and the interests you share (spec
/// F8.1). On someone else's profile this is the only place interests show.
class SharedContextCard extends StatelessWidget {
  const SharedContextCard({
    super.key,
    required this.reasons,
    this.interests = const [],
  });

  final List<String> reasons;
  final List<String> interests;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: const Key('profile-shared-context'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.accentSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final reason in reasons)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Icon(Icons.people_alt_outlined, size: 18, color: t.text),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      reason,
                      style: AppText.bodyStrong.copyWith(color: t.text),
                    ),
                  ),
                ],
              ),
            ),
          if (interests.isNotEmpty) ...[
            if (reasons.isNotEmpty) const SizedBox(height: 8),
            Text(
              'You both like',
              style: AppText.caption.copyWith(color: t.muted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final interest in interests)
                  Container(
                    height: 28,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                    ),
                    child: Text(
                      interest,
                      style: AppText.caption.copyWith(color: t.text),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Raised `surface`, `radius-card`, `shadow-raised`.
class _RaisedCard extends StatelessWidget {
  const _RaisedCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: t.shadowRaised,
      ),
      child: child,
    );
  }
}

/// What an empty profile tab shows: the dashed card, one line, and on your
/// own Posts tab a way to write the first one.
class ProfileTabEmpty extends StatelessWidget {
  const ProfileTabEmpty({
    super.key,
    required this.tab,
    required this.isSelf,
    required this.username,
    this.onWritePost,
  });

  final ProfilePostTab tab;
  final bool isSelf;
  final String username;
  final VoidCallback? onWritePost;

  String get message {
    if (isSelf) {
      return switch (tab) {
        ProfilePostTab.posts =>
          "No posts yet. Start with what you're working on or looking for.",
        ProfilePostTab.likes => 'Posts you like will show here.',
        ProfilePostTab.media => 'Photos you post will show here.',
      };
    }
    return switch (tab) {
      ProfilePostTab.posts ||
      ProfilePostTab.likes => "@$username hasn't posted yet.",
      ProfilePostTab.media => "@$username hasn't shared any photos yet.",
    };
  }

  @override
  Widget build(BuildContext context) {
    final write = isSelf && tab == ProfilePostTab.posts;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: EmptyState(
        key: Key('profile-${tab.name}-empty'),
        message: message,
        actionLabel: write ? 'Write your first post' : null,
        onAction: write ? onWritePost : null,
      ),
    );
  }
}
