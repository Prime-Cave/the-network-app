import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_space.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/empty_state.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/features/people/presentation/week_cubit.dart';
import 'package:the_network_app/features/posts/domain/post.dart';

/// "Where are you going this week?" (Familiar rebrand, decision 3): a light
/// way to give intros better reasons. Shown once after onboarding
/// ([afterOnboarding]: no back, a Skip, and both lead Home), and from
/// People when there are no intros.
class WeekScreen extends StatelessWidget {
  const WeekScreen({super.key, this.afterOnboarding = false});

  final bool afterOnboarding;

  void _leave(BuildContext context) {
    if (afterOnboarding || !context.canPop()) {
      context.go(Routes.home);
    } else {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return BlocConsumer<WeekCubit, WeekState>(
      listenWhen: (previous, current) =>
          previous.status != current.status ||
          previous.message != current.message,
      listener: (context, state) {
        if (state.status == WeekStatus.saved) {
          _leave(context);
        } else if (state.message case final message?) {
          showAppToast(context, message);
        }
      },
      builder: (context, state) {
        final cubit = context.read<WeekCubit>();
        final busy = state.status == WeekStatus.saving;
        return Scaffold(
          backgroundColor: t.bg,
          appBar: ScreenHeader(showBack: !afterOnboarding),
          body: switch (state.status) {
            WeekStatus.loading => const Center(
              child: CircularProgressIndicator(),
            ),
            WeekStatus.failure => Padding(
              padding: const EdgeInsets.all(AppSpace.s4),
              child: EmptyState(
                message:
                    "This week didn't load. Check your connection and try "
                    'again.',
                actionLabel: 'Try again',
                onAction: cubit.start,
              ),
            ),
            _ => ListView(
              // 120 at the bottom clears the floating nav bar, as on People.
              padding: const EdgeInsets.fromLTRB(
                AppSpace.s4,
                AppSpace.s2,
                AppSpace.s4,
                120,
              ),
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Where are you going this week?',
                    style: AppText.title.copyWith(color: t.text),
                  ),
                ),
                const SizedBox(height: AppSpace.s2),
                Text(
                  "Pick any. After it happens, we'll introduce you to people "
                  'who were there too.',
                  style: AppText.body.copyWith(color: t.muted),
                ),
                const SizedBox(height: AppSpace.s6),
                _Section(
                  title: 'This week',
                  note: 'People who go can see you went, for two weeks after.',
                  empty: 'Nothing on this week yet.',
                  chips: [
                    for (final event in state.events)
                      AppChoiceChip(
                        key: ValueKey('week-event-${event.id}'),
                        label: _eventLabel(event),
                        selected: state.pickedEvents.contains(event.id),
                        onTap: busy ? null : () => cubit.toggleEvent(event.id),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.s6),
                _Section(
                  title: 'Clubs',
                  note: 'Joining a club adds you to its group chat.',
                  empty: 'No open clubs yet.',
                  chips: [
                    for (final club in state.clubs)
                      AppChoiceChip(
                        key: ValueKey('week-club-${club.id}'),
                        label: club.label,
                        selected: state.clubPicked(club),
                        onTap: busy || club.mine
                            ? null
                            : () => cubit.toggleClub(club.id),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.s8),
                AppButton.primary(
                  key: const Key('week-done'),
                  label: 'Done',
                  expand: true,
                  loading: busy,
                  onPressed: busy ? null : cubit.save,
                ),
                if (afterOnboarding) ...[
                  const SizedBox(height: AppSpace.s2),
                  AppButton.ghost(
                    key: const Key('week-skip'),
                    label: 'Skip for now',
                    onPressed: busy ? null : () => _leave(context),
                  ),
                ],
              ],
            ),
          },
        );
      },
    );
  }

  static String _eventLabel(PostEvent event) =>
      '${event.title} · ${DateFormat('EEE').format(event.startsAt)}';
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.note,
    required this.empty,
    required this.chips,
  });

  final String title;
  final String note;
  final String empty;
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: AppText.bodyStrong.copyWith(color: t.text)),
        ),
        const SizedBox(height: AppSpace.s1),
        Text(note, style: AppText.meta.copyWith(color: t.muted)),
        const SizedBox(height: AppSpace.s3),
        if (chips.isEmpty)
          Text(empty, style: AppText.body.copyWith(color: t.muted))
        else
          Wrap(spacing: AppSpace.s2, runSpacing: AppSpace.s2, children: chips),
      ],
    );
  }
}
