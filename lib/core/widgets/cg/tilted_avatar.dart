import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/person_color.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/theme/tokens/app_tilt.g.dart';

/// A face: a rounded square (32% corners, never a circle) tilted like it was
/// placed by hand (spec 3.5, 3.7). Photo first; otherwise the initial in the
/// display face on the student's person colour.
class TiltedAvatar extends StatelessWidget {
  const TiltedAvatar({
    super.key,
    required this.userId,
    required this.name,
    this.size = 50,
    this.photoUrl,
    this.color,
    this.tiltIndex,
    this.tilt,
    this.ring = false,
    this.raised = true,
    this.hero = false,
  });

  final String userId;

  /// Used for the initial and the accessible label.
  final String name;

  /// One of 28, 42, 50, 60, 76, 100.
  final double size;
  final String? photoUrl;

  /// The student's chosen person colour. Defaults to one picked from [userId].
  final Color? color;

  /// Position in a list or grid; picks from [AppTilt.sequence].
  final int? tiltIndex;

  /// Explicit tilt in degrees. Overrides [tiltIndex]. Default -5.
  final double? tilt;

  /// A 2px accent ring (selected state).
  final bool ring;

  /// Faces are raised content and get `shadow-raised`.
  final bool raised;

  /// Wrap in a Hero tagged `avatar-<userId>` for list → profile transitions.
  final bool hero;

  static double tiltFor(int index) =>
      AppTilt.sequence[index % AppTilt.sequence.length];

  String get _initial {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final degrees =
        tilt ?? (tiltIndex != null ? tiltFor(tiltIndex!) : AppTilt.avatar);
    final radius = BorderRadius.circular(size * AppRadius.avatarFraction);
    final shape = RoundedSuperellipseBorder(borderRadius: radius);
    final fill = color ?? personColorFor(userId);

    final initial = Center(
      child: Text(
        _initial,
        style: AppText.title.copyWith(
          fontSize: size * 0.42,
          height: 1,
          letterSpacing: 0,
          color: Colors.white,
        ),
        textScaler: TextScaler.noScaling,
      ),
    );

    Widget face = DecoratedBox(
      decoration: ShapeDecoration(
        shape: ring
            ? RoundedSuperellipseBorder(
                borderRadius: radius,
                side: BorderSide(color: t.accent, width: 2),
              )
            : shape,
        color: fill,
        shadows: raised ? t.shadowRaised : null,
      ),
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: photoUrl == null
            ? initial
            : CachedNetworkImage(
                imageUrl: photoUrl!,
                fit: BoxFit.cover,
                width: size,
                height: size,
                placeholder: (_, _) => initial,
                errorWidget: (_, _, _) => initial,
              ),
      ),
    );

    face = Transform.rotate(
      angle: degrees * math.pi / 180,
      child: SizedBox.square(dimension: size, child: face),
    );
    if (hero) face = Hero(tag: 'avatar-$userId', child: face);

    return Semantics(
      image: true,
      label: name,
      excludeSemantics: true,
      child: SizedBox.square(dimension: size, child: face),
    );
  }
}
