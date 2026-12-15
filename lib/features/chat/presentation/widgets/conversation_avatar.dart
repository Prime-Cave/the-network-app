import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/person_color.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/profile/domain/country.dart';

/// The other student's avatar for a direct conversation; for a group, its
/// photo, a country's flag, or its initial on the group's colour.
class ConversationAvatar extends StatelessWidget {
  const ConversationAvatar({
    super.key,
    required this.conversation,
    this.radius = 24,
    this.tiltIndex,
  });

  final Conversation conversation;
  final double radius;

  /// Position in a list, so faces alternate their tilt.
  final int? tiltIndex;

  @override
  Widget build(BuildContext context) {
    final other = conversation.otherUser;
    if (!conversation.isGroup && other != null) {
      return ExcludeSemantics(
        child: TiltedAvatar(
          userId: other.id,
          name: other.displayName,
          photoUrl: other.photoUrl,
          size: radius * 2,
          tiltIndex: tiltIndex,
        ),
      );
    }
    final size = radius * 2;
    final avatar = conversation.groupAvatarUrl;
    if (avatar != null) {
      return ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius * 0.6),
          child: CachedNetworkImage(
            imageUrl: avatar,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorWidget: (_, _, _) => _initialTile(context, size),
          ),
        ),
      );
    }
    final flag = conversation.groupKind == GroupKind.country
        ? Countries.byCode(conversation.groupId)?.flag
        : null;
    if (flag != null) {
      return ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: context.tokens.sunk,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(
                size * AppRadius.avatarFraction,
              ),
            ),
          ),
          child: Text(
            flag,
            style: TextStyle(fontSize: radius),
            textScaler: TextScaler.noScaling,
          ),
        ),
      );
    }
    return _initialTile(context, size);
  }

  Widget _initialTile(BuildContext context, double size) {
    final title = conversation.title.trim();
    final initial = title.isEmpty ? '?' : title[0].toUpperCase();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: personColor(
            chosen: conversation.groupColour ?? 0,
            seed: conversation.title,
          ),
          borderRadius: BorderRadius.circular(radius * 0.6),
        ),
        child: Text(
          initial,
          style: context.textStyles.titleMedium?.copyWith(
            color: Colors.white,
            fontSize: radius * 0.8,
          ),
        ),
      ),
    );
  }
}
