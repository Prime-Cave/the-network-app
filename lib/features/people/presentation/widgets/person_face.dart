import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/person_color.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/features/people/domain/person.dart';

/// A [Person]'s tilted face in their chosen colour.
class PersonFace extends StatelessWidget {
  const PersonFace({
    super.key,
    required this.person,
    this.size = 50,
    this.tiltIndex,
    this.tilt,
  });

  final Person person;
  final double size;
  final int? tiltIndex;
  final double? tilt;

  @override
  Widget build(BuildContext context) {
    return TiltedAvatar(
      userId: person.id,
      name: person.user.displayName,
      photoUrl: person.user.photoUrl,
      size: size,
      tiltIndex: tiltIndex,
      tilt: tilt,
      color: personColor(chosen: person.profileColor ?? 0, seed: person.id),
    );
  }
}
