import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/person_color.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/motion.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';
import 'package:the_network_app/features/profile/presentation/widgets/profile_cards.dart';

/// The block under the banner (spec F8, canvas D-Me / D-Profile), top to
/// bottom: name, handle, bio, shared-context card (others only), interest
/// chips (yours only), venture card, Say hi + Follow (others only), inline
/// stats, then Links and More info. On your incomplete profile the
/// checklist card stands in for bio, interests and venture (D-Me-Empty).
class ProfileDetails extends StatelessWidget {
  const ProfileDetails({
    super.key,
    required this.profile,
    required this.isSelf,
    required this.isFollowBusy,
    required this.onToggleFollow,
    required this.onMoreInfo,
    required this.onOpenVenture,
    required this.onMessage,
    this.viewerInterests = const [],
    this.checklist,
    this.onEditVenture,
    this.onEditInterests,
    this.onOpenStreaks,
  });

  final UserProfile profile;
  final bool isSelf;
  final bool isFollowBusy;
  final VoidCallback onToggleFollow;
  final VoidCallback onMoreInfo;

  /// Opens the venture with this id.
  final ValueChanged<String> onOpenVenture;

  /// Say hi: opens the chat with them. Only on other people's profiles.
  final VoidCallback onMessage;

  /// Your interests, to show the ones you share on someone else's profile.
  final List<String> viewerInterests;

  /// The "Help people know it's you" card, on your own incomplete profile.
  final Widget? checklist;

  /// Your own profile: add or edit your venture, change your interests.
  final VoidCallback? onEditVenture;
  final VoidCallback? onEditInterests;

  /// Your own profile: Streaks opens Chat.
  final VoidCallback? onOpenStreaks;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final checklist = this.checklist;
    final shared = [
      for (final interest in profile.interests)
        if (viewerInterests.contains(interest)) interest,
    ];

    final children = <Widget>[
      Text(
        profile.displayName,
        key: const Key('profile-name'),
        style: AppText.title.copyWith(color: t.text),
      ),
      const SizedBox(height: 2),
      Text(
        '@${profile.username}',
        style: AppText.meta.copyWith(color: t.muted),
      ),
      if (checklist != null) ...[
        const SizedBox(height: 14),
        checklist,
      ] else ...[
        if (profile.bio.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(profile.bio, style: AppText.body.copyWith(color: t.text)),
        ],
        if (!isSelf &&
            (profile.sharedContext.isNotEmpty || shared.isNotEmpty)) ...[
          const SizedBox(height: 14),
          SharedContextCard(reasons: profile.sharedContext, interests: shared),
        ],
        if (isSelf && profile.interests.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final interest in profile.interests)
                InterestChip(label: interest, onTap: onEditInterests),
            ],
          ),
        ],
        if (profile.venture != null || profile.ventures.isNotEmpty) ...[
          const SizedBox(height: 14),
          ProfileVentureCard(
            venture: profile.venture,
            others: profile.ventures,
            ownerId: profile.id,
            onEdit: isSelf ? onEditVenture : null,
            onOpenOther: onOpenVenture,
          ),
        ] else if (isSelf && onEditVenture != null) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton.ghost(
              label: '+ Add your venture',
              onPressed: onEditVenture,
            ),
          ),
        ],
      ],
      if (!isSelf) ...[
        const SizedBox(height: 16),
        _ActionPair(
          primary: AppButton.primary(
            key: const Key('profile-say-hi'),
            label: 'Say hi',
            expand: true,
            onPressed: onMessage,
          ),
          secondary: AppButton.quiet(
            key: const Key('profile-follow'),
            label: profile.isFollowedByMe ? 'Following' : 'Follow',
            expand: true,
            onPressed: isFollowBusy ? null : onToggleFollow,
          ),
        ),
      ],
      const SizedBox(height: 16),
      // A brand-new account shows "New here" rather than a row of zeros.
      if (profile.followersCount == 0 &&
          profile.followingCount == 0 &&
          (!isSelf || profile.streaksCount == 0))
        Text(
          'New here',
          key: const Key('profile-new-here'),
          style: AppText.meta.copyWith(color: context.tokens.muted),
        )
      else
        Wrap(
          spacing: 18,
          runSpacing: 6,
          children: [
            _Stat(count: profile.followersCount, label: 'Followers'),
            _Stat(count: profile.followingCount, label: 'Following'),
            // Streaks show only on your own profile (spec F8).
            if (isSelf)
              _Stat(
                count: profile.streaksCount,
                label: 'Streaks',
                onTap: onOpenStreaks,
              ),
          ],
        ),
      // Audit item 23: 16 from the stats to Links / More info, 12 from
      // there to the tabs (the bottom padding below).
      const SizedBox(height: AppSpace.s4),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (profile.links.isNotEmpty)
            _SmallQuietButton(
              key: const Key('profile-links'),
              label: 'Links',
              icon: Icons.link_rounded,
              onTap: () => _showLinks(context, profile.links),
            ),
          _SmallQuietButton(
            key: const Key('profile-more-info'),
            label: 'More info',
            onTap: onMoreInfo,
          ),
        ],
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s4,
        AppSpace.s3,
        AppSpace.s4,
        AppSpace.s3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  /// Lists the profile's links. Tapping one copies it, since opening a
  /// browser needs a package the project doesn't include yet.
  Future<void> _showLinks(BuildContext context, List<String> links) {
    return showAppSheet<void>(
      context: context,
      builder: (sheetContext) => AppSheetBody(
        title: 'Links',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final link in links) ...[
              SheetOption(
                label: link,
                selected: false,
                trailing: Icon(
                  Icons.copy_rounded,
                  size: 18,
                  color: sheetContext.tokens.muted,
                ),
                onTap: () async {
                  final navigator = Navigator.of(sheetContext);
                  await Clipboard.setData(ClipboardData(text: link));
                  navigator.pop();
                  if (context.mounted) showAppToast(context, 'Link copied');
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

/// Say hi and Follow side by side (7:5); stacked when large text would
/// otherwise break "Following" mid-word.
class _ActionPair extends StatelessWidget {
  const _ActionPair({required this.primary, required this.secondary});

  final Widget primary;
  final Widget secondary;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Tall(child: primary),
          const SizedBox(height: 10),
          _Tall(child: secondary),
        ],
      );
    }
    return Row(
      children: [
        Expanded(flex: 7, child: _Tall(child: primary)),
        const SizedBox(width: 10),
        Expanded(flex: 5, child: _Tall(child: secondary)),
      ],
    );
  }
}

/// 52 tall, for the Say hi / Follow pair.
class _Tall extends StatelessWidget {
  const _Tall({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 52),
    child: Center(child: child),
  );
}

/// An interest on your own profile: a soft tint of a person colour with
/// `text`, 32 tall, `radius-chip`. Each interest keeps its own tint.
class InterestChip extends StatelessWidget {
  const InterestChip({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tint = Color.alphaBlend(
      personColorFor(label.toLowerCase()).withValues(alpha: 0.18),
      t.surface,
    );
    // Hugs its label: 32 tall at normal text size, taller (never clipped)
    // at large text sizes.
    final chip = Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Text(label, style: AppText.bodyStrong.copyWith(color: t.text)),
    );
    if (onTap == null) return chip;
    return Semantics(
      button: true,
      hint: 'Edit interests',
      child: PressScale(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          // 44 hit area around the 32 chip.
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: chip,
          ),
        ),
      ),
    );
  }
}

/// Links and More info: quiet (sunk) pills, 44 tall, 13px bold labels.
class _SmallQuietButton extends StatelessWidget {
  const _SmallQuietButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      child: PressScale(
        child: Material(
          color: t.sunk,
          shape: const StadiumBorder(),
          child: InkWell(
            onTap: onTap,
            customBorder: const StadiumBorder(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 16, color: t.text),
                      const SizedBox(width: 6),
                    ],
                    Text(label, style: AppText.meta.copyWith(color: t.text)),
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

/// "128 Followers": the number in `stat`, the label in `meta` `muted`.
class _Stat extends StatelessWidget {
  const _Stat({required this.count, required this.label, this.onTap});

  final int count;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: formatCompactCount(count),
            style: AppText.stat.copyWith(color: t.text),
          ),
          TextSpan(
            text: ' $label',
            style: AppText.meta.copyWith(color: t.muted),
          ),
        ],
      ),
    );
    if (onTap == null) return text;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: text,
      ),
    );
  }
}
