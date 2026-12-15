import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/person_color.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/theme/tokens/app_tilt.g.dart';
import 'package:the_network_app/core/widgets/cg/motion.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

/// The top of a profile (canvas D-Me, D-Profile, D-Me-Empty; spec F8): a
/// floating banner card in the student's person colour with one soft
/// circle, buttons along its top, and the 100px tilted face dropping in
/// over its bottom edge with the programme badge beside it.
class ProfileBanner extends StatelessWidget {
  const ProfileBanner({
    super.key,
    required this.profile,
    this.leading = const [],
    this.trailing = const [],
    this.pickColour = false,
    this.onPickColour,
    this.photoSlot = false,
    this.onAddPhoto,
  });

  final UserProfile profile;

  /// Buttons in the banner's top-left corner.
  final List<Widget> leading;

  /// Buttons in the banner's top-right corner.
  final List<Widget> trailing;

  /// D-Me-Empty: an `accent-soft` banner with a "Pick a banner colour" pill.
  final bool pickColour;
  final VoidCallback? onPickColour;

  /// D-Me-Empty: a dashed "+ Photo" slot instead of the face.
  final bool photoSlot;
  final VoidCallback? onAddPhoto;

  /// Inset of the banner card from the screen's left, top and right edges.
  static const double inset = 10;
  static const double bannerHeight = 144;

  static const double _avatar = 100;
  static const double _frame = 5;
  static const double _framed = _avatar + _frame * 2;

  /// How much of the framed face hangs below the banner.
  static const double _below = 54;

  /// Height of everything this widget draws below the status bar.
  static const double height = inset + bannerHeight + _below;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final topInset = MediaQuery.paddingOf(context).top;
    final colour = personColor(chosen: profile.profileColor, seed: profile.id);
    final badge = profile.programmeBadge;
    final onBanner = pickColour ? t.text : Colors.white;

    return SizedBox(
      height: topInset + height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: topInset + inset,
            left: inset,
            right: inset,
            height: bannerHeight,
            child: _BannerCard(
              colour: pickColour ? t.accentSoft : colour,
              softShape: !pickColour,
              centre: pickColour ? _PickColourPill(onTap: onPickColour) : null,
              leading: [
                for (final w in leading)
                  IconTheme.merge(
                    data: IconThemeData(color: onBanner),
                    child: w,
                  ),
              ],
              trailing: [
                for (final w in trailing)
                  IconTheme.merge(
                    data: IconThemeData(color: onBanner),
                    child: w,
                  ),
              ],
            ),
          ),
          Positioned(
            left: inset + 14,
            bottom: 0,
            child: photoSlot
                ? _PhotoSlot(onTap: onAddPhoto)
                : _DroppingFace(profile: profile, colour: colour),
          ),
          if (badge.isNotEmpty)
            Positioned(
              left: inset + 14 + _framed + 10,
              // Sits on the avatar's bottom edge (inside its 5px frame).
              bottom: _frame,
              child: _ProgrammeBadge(label: badge),
            ),
        ],
      ),
    );
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({
    required this.colour,
    required this.softShape,
    required this.leading,
    required this.trailing,
    this.centre,
  });

  final Color colour;
  final bool softShape;
  final List<Widget> leading;
  final List<Widget> trailing;
  final Widget? centre;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.banner),
      child: ColoredBox(
        color: colour,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // One large soft shape, partly off the top-right edge (D-Me).
            if (softShape)
              Positioned(
                top: -70,
                right: -50,
                width: 200,
                height: 200,
                child: ExcludeSemantics(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color.lerp(colour, Colors.white, 0.22),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            if (centre case final c?) Center(child: c),
            Positioned(
              top: 10,
              left: 10,
              child: Row(mainAxisSize: MainAxisSize.min, children: leading),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < trailing.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    trailing[i],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The face in its 5px `bg` frame with `shadow-avatar`, dropping in: scale
/// 0.6 → 1 while turning to its tilt (`duration-drop`, `ease-drop`).
/// Reduced motion fades it in instead.
class _DroppingFace extends StatefulWidget {
  const _DroppingFace({required this.profile, required this.colour});

  final UserProfile profile;
  final Color colour;

  @override
  State<_DroppingFace> createState() => _DroppingFaceState();
}

class _DroppingFaceState extends State<_DroppingFace>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.duration == null) {
      _controller
        ..duration = context.motion.drop
        ..forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final motion = context.motion;
    final curved = CurvedAnimation(
      parent: _controller,
      curve: motion.dropCurve,
    );
    const framed = ProfileBanner._framed;
    final face = Container(
      width: framed,
      height: framed,
      padding: const EdgeInsets.all(ProfileBanner._frame),
      decoration: ShapeDecoration(
        color: t.bg,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(
            framed * AppRadius.avatarFraction,
          ),
        ),
        shadows: AppColors.shadowAvatar,
      ),
      child: TiltedAvatar(
        userId: widget.profile.id,
        name: widget.profile.displayName,
        photoUrl: widget.profile.photoUrl,
        color: widget.colour,
        size: ProfileBanner._avatar,
        tilt: 0,
        raised: false,
        hero: true,
      ),
    );

    if (motion.reduced) {
      return FadeTransition(
        opacity: curved,
        child: Transform.rotate(angle: _rad(AppTilt.avatar), child: face),
      );
    }
    return AnimatedBuilder(
      animation: curved,
      child: face,
      builder: (context, child) {
        final v = curved.value;
        return Opacity(
          opacity: _controller.value.clamp(0.0, 1.0),
          child: Transform.rotate(
            angle: _rad(AppTilt.avatar * v),
            child: Transform.scale(scale: 0.6 + 0.4 * v, child: child),
          ),
        );
      },
    );
  }

  static double _rad(double degrees) => degrees * math.pi / 180;
}

/// D-Me-Empty: a dashed `muted` rounded square with "+ Photo".
class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const framed = ProfileBanner._framed;
    return Semantics(
      button: true,
      label: 'Add a photo',
      excludeSemantics: true,
      child: PressScale(
        child: GestureDetector(
          key: const Key('profile-photo-slot'),
          onTap: onTap,
          child: Container(
            width: framed,
            height: framed,
            padding: const EdgeInsets.all(ProfileBanner._frame),
            decoration: ShapeDecoration(
              color: t.bg,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(
                  framed * AppRadius.avatarFraction,
                ),
              ),
            ),
            child: CustomPaint(
              painter: _DashedSquare(color: t.muted),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Center(
                  // Shrinks rather than spilling out at large text sizes.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '+ Photo',
                      maxLines: 1,
                      style: AppText.bodyStrong.copyWith(color: t.muted),
                    ),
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

class _DashedSquare extends CustomPainter {
  const _DashedSquare({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(size.width * AppRadius.avatarFraction),
        ).deflate(0.75),
      );
    const dash = 6.0, gap = 5.0;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedSquare old) => old.color != color;
}

class _PickColourPill extends StatelessWidget {
  const _PickColourPill({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      child: PressScale(
        child: Material(
          color: t.surface,
          shape: const StadiumBorder(),
          child: InkWell(
            key: const Key('profile-pick-colour'),
            onTap: onTap,
            customBorder: const StadiumBorder(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    'Pick a banner colour',
                    style: AppText.bodyStrong.copyWith(color: t.text),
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

/// "BSE · Year 2": a `surface` pill with `shadow-raised`.
class _ProgrammeBadge extends StatelessWidget {
  const _ProgrammeBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: const Key('profile-programme'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(
        color: t.surface,
        shape: const StadiumBorder(),
        shadows: t.shadowRaised,
      ),
      child: Text(label, style: AppText.caption.copyWith(color: t.text)),
    );
  }
}

/// A 44×44 button on the banner: radius 16, white at 20%.
class BannerIconButton extends StatelessWidget {
  const BannerIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;

  /// Also read out by screen readers.
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final fg = IconTheme.of(context).color ?? Colors.white;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: PressScale(
          child: Material(
            color: Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(AppRadius.input),
            child: InkWell(
              onTap: onPressed,
              borderRadius: BorderRadius.circular(AppRadius.input),
              child: SizedBox.square(
                dimension: 44,
                child: Icon(icon, size: 22, color: fg),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
