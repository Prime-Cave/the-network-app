import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/section_toolbar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/events/domain/event_repository.dart';
import 'package:the_network_app/features/events/presentation/events_cubit.dart';
import 'package:the_network_app/features/events/presentation/widgets/event_card.dart';

/// The Events section of the Network tab.
///
/// Expects an [EventsCubit] to be provided above it, and a [Scaffold].
class EventsSection extends StatefulWidget {
  const EventsSection({super.key});

  @override
  State<EventsSection> createState() => _EventsSectionState();
}

class _EventsSectionState extends State<EventsSection>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cubit = context.read<EventsCubit>();

    return BlocConsumer<EventsCubit, EventsState>(
      listenWhen: (previous, current) =>
          current.refreshFailure != null &&
          previous.refreshFailure != current.refreshFailure,
      listener: (context, state) {
        final failure = state.refreshFailure;
        if (failure != null) {
          showAppToast(context, failure.message);
        }
      },
      builder: (context, state) {
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: AppSpace.s3)),
              SliverToBoxAdapter(
                child: ChipFilterRow<EventScope>(
                  options: EventScope.values,
                  selected: state.scope,
                  labelOf: (scope) => scope.label,
                  onSelected: cubit.scopeChanged,
                  trailing: IconButton.filledTonal(
                    onPressed: () => context.push(Routes.addEvent),
                    tooltip: 'Host an event',
                    icon: const Icon(Icons.add_rounded),
                  ),
                ),
              ),
              ..._body(context, state),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _body(BuildContext context, EventsState state) {
    final cubit = context.read<EventsCubit>();
    switch (state.status) {
      case EventsStatus.loading:
        return const [SliverFillRemaining(child: LoadingView())];
      case EventsStatus.failure:
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: ErrorView(
              message:
                  state.failure?.message ??
                  "Events didn't load. Check your connection and try again.",
              onRetry: cubit.load,
            ),
          ),
        ];
      case EventsStatus.loaded:
        if (state.events.isEmpty) {
          final (title, message) = switch (state.scope) {
            EventScope.upcoming => (
              'Nothing planned yet',
              'Host the first event and invite your classmates.',
            ),
            EventScope.going => (
              "You're not going to anything yet",
              'Open an upcoming event and tap Going.',
            ),
            EventScope.hosting => (
              "You're not hosting anything",
              'Host a study session, a workshop or a party.',
            ),
            EventScope.past => ('No past events', 'Ended events show here.'),
          };
          final offerHosting =
              state.scope == EventScope.upcoming ||
              state.scope == EventScope.hosting;
          return [
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyView(
                icon: Icons.event_outlined,
                title: title,
                message: message,
                action: offerHosting
                    ? AppButton.primary(
                        label: 'Host an event',
                        onPressed: () => context.push(Routes.addEvent),
                      )
                    : null,
              ),
            ),
          ];
        }
        final now = DateTime.now();
        return [
          SliverList.separated(
            itemCount: state.events.length,
            itemBuilder: (context, index) {
              final event = state.events[index];
              return EventCard(
                event: event,
                now: now,
                onTap: () => context.push(Routes.event(event.id)),
              );
            },
            separatorBuilder: (context, index) => const Divider(
              height: 1,
              indent: AppSpace.s5,
              endIndent: AppSpace.s5,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: AppSpace.s6)),
        ];
    }
  }
}
