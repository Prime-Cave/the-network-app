import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/features/events/domain/event.dart';

/// A small calendar page with the event's month and day.
class EventDateBadge extends StatelessWidget {
  const EventDateBadge({
    super.key,
    required this.date,
    this.size = 52,
    this.muted = false,
  });

  final DateTime date;
  final double size;

  /// Greyed out, for cancelled events.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final background = muted
        ? colors.surfaceContainerHigh
        : colors.tertiaryContainer;
    final foreground = muted
        ? colors.onSurfaceVariant
        : colors.onTertiaryContainer;

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(size * 0.24),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              formatMonthBadge(date),
              style: text.labelSmall?.copyWith(color: foreground),
            ),
            Text(
              '${date.day}',
              style: text.titleMedium?.copyWith(color: foreground, height: 1.1),
            ),
          ],
        ),
      ),
    );
  }
}

/// The one thing most worth knowing about an event's state for the
/// signed-in student, or null when nothing stands out.
String? eventHighlight(Event event) {
  if (event.status == EventStatus.cancelled) {
    return 'Cancelled';
  }
  if (event.status == EventStatus.completed) {
    return event.isGoing ? 'You went' : null;
  }
  if (event.isHostedByMe) {
    return 'Hosting';
  }
  if (event.isGoing) {
    return 'Going';
  }
  if (event.isFull) {
    return 'Full';
  }
  if (event.status == EventStatus.ongoing) {
    return 'Happening now';
  }
  final left = event.spotsLeft;
  if (left != null && left <= 5) {
    return '$left ${left == 1 ? 'spot' : 'spots'} left';
  }
  return null;
}

/// One event in the list: date, title, time, place, host and its state.
class EventCard extends StatelessWidget {
  const EventCard({
    super.key,
    required this.event,
    required this.now,
    required this.onTap,
  });

  final Event event;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final muted = text.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final cancelled = event.status == EventStatus.cancelled;
    final when = formatEventTime(event.startTime, event.endTime, now: now);
    final highlight = eventHighlight(event);
    final going =
        '${event.attendeeCount} going'
        '${event.capacity == null ? '' : ' of ${event.capacity}'}';

    return Semantics(
      button: true,
      label: [
        event.title,
        when,
        event.location,
        'hosted by ${event.host.displayName}',
        going,
        if (highlight != null) highlight,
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
              EventDateBadge(date: event.startTime, muted: cancelled),
              const SizedBox(width: AppSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: text.titleSmall?.copyWith(
                        decoration: cancelled
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(when, style: muted, overflow: TextOverflow.ellipsis),
                    Text(
                      event.location,
                      style: muted,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpace.s1),
                    Text(
                      'by @${event.host.username} · $going',
                      style: muted,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (highlight != null) ...[
                const SizedBox(width: AppSpace.s2),
                EventHighlightPill(label: highlight, isAlert: cancelled),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A short status word on a tinted background.
class EventHighlightPill extends StatelessWidget {
  const EventHighlightPill({
    super.key,
    required this.label,
    this.isAlert = false,
  });

  final String label;

  /// Uses the error colours, for "Cancelled".
  final bool isAlert;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2, vertical: 2),
      decoration: BoxDecoration(
        color: isAlert ? colors.errorContainer : colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Text(
        label,
        style: context.textStyles.labelSmall?.copyWith(
          color: isAlert ? colors.onErrorContainer : colors.onSurfaceVariant,
        ),
      ),
    );
  }
}
