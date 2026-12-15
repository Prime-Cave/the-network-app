import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';

/// A rounded square with the venture's first letter: its logo until logos
/// can be uploaded.
class VentureMark extends StatelessWidget {
  const VentureMark({super.key, required this.name, this.size = 48});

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
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Text(
          initial,
          style: context.textStyles.titleLarge?.copyWith(
            color: colors.onPrimaryContainer,
            fontSize: size * 0.42,
          ),
        ),
      ),
    );
  }
}

/// One venture in the directory: mark, name, kind and category, a short
/// description and who runs it.
class VentureCard extends StatelessWidget {
  const VentureCard({super.key, required this.venture, required this.onTap});

  final Venture venture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final muted = text.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    return Semantics(
      button: true,
      label:
          '${venture.name}, ${venture.type.label} in ${venture.category}, '
          'run by ${venture.owner.displayName}',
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
              VentureMark(name: venture.name),
              const SizedBox(width: AppSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      venture.name,
                      style: text.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${venture.type.label} · ${venture.category}',
                      style: muted,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpace.s1),
                    Text(
                      venture.description,
                      style: text.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpace.s1),
                    Text(
                      'by @${venture.owner.username}',
                      style: muted,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
