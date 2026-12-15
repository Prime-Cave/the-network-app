import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/empty_state.dart';
import 'package:the_network_app/features/people/domain/intro.dart';
import 'package:the_network_app/features/people/presentation/intros_cubit.dart';
import 'package:the_network_app/features/people/presentation/widgets/intro_card.dart';
import 'package:the_network_app/features/people/presentation/widgets/swipe_deck.dart';

/// The People tab: today's three (spec F6, D-People).
class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key});

  static Future<void> sayHi(BuildContext context, Intro intro) async {
    final cubit = context.read<IntrosCubit>();
    if (await cubit.sayHi(intro) && context.mounted) {
      await context.push(Routes.directChat(intro.person.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return BlocListener<IntrosCubit, IntrosState>(
      listenWhen: (a, b) => b.message != null && a.message != b.message,
      listener: (context, state) {
        if (state.status == IntrosStatus.ready) {
          showAppToast(context, state.message!);
        }
      },
      child: Scaffold(
        backgroundColor: t.bg,
        body: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: context.read<IntrosCubit>().load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
              children: [
                // The AI sparkle comes back when Compass is in People.
                Semantics(
                  header: true,
                  child: Text(
                    'People',
                    style: AppText.title.copyWith(color: t.text),
                  ),
                ),
                const SizedBox(height: 12),
                const _FindBar(),
                const SizedBox(height: 24),
                const _Deck(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FindBar extends StatelessWidget {
  const _FindBar();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: "Find someone you've seen around",
      excludeSemantics: true,
      child: Material(
        color: t.sunk,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: InkWell(
          key: const Key('people-find-bar'),
          borderRadius: BorderRadius.circular(AppRadius.input),
          onTap: () => context.push(Routes.peopleFind),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, color: t.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      "Find someone you've seen around",
                      style: AppText.body.copyWith(color: t.muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Deck extends StatelessWidget {
  const _Deck();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return BlocBuilder<IntrosCubit, IntrosState>(
      builder: (context, state) {
        final cubit = context.read<IntrosCubit>();
        if (state.status == IntrosStatus.loading && state.intros.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (state.status == IntrosStatus.failure) {
          return EmptyState(
            message:
                state.message ??
                "Today's intros didn't load. Check your connection and try "
                    'again.',
            actionLabel: 'Try again',
            onAction: cubit.load,
          );
        }
        final log = [
          for (final line in state.log)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(line, style: AppText.meta.copyWith(color: t.muted)),
            ),
        ];
        if (state.intros.isEmpty) {
          return EmptyState(
            message:
                "No intros yet today. Tell us where you're going this week "
                "and we'll find people you cross paths with.",
            actionLabel: 'Where are you going?',
            onAction: () => context.push(Routes.peopleWeek),
          );
        }
        if (state.finished) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EmptyState(
                message: "That's today's three. Three new people tomorrow.",
                actionLabel: 'Find someone',
                onAction: () => context.push(Routes.peopleFind),
              ),
              const SizedBox(height: 12),
              ...log,
            ],
          );
        }
        final top = state.deck.first;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwipeDeck(
              cardKey: ValueKey(top.id),
              ghosts: state.deck.length - 1,
              onSwipeLeft: () => cubit.skip(top),
              onSwipeRight: () => PeopleScreen.sayHi(context, top),
              child: IntroCard(
                intro: top,
                total: state.intros.length,
                busy: state.busyId != null,
                onSkip: () => cubit.skip(top),
                onSayHi: () => PeopleScreen.sayHi(context, top),
                onOpenProfile: () => context.push(Routes.user(top.person.id)),
              ),
            ),
            const SizedBox(height: 16),
            ...log,
            if (state.log.isEmpty)
              Center(
                child: AppButton.ghost(
                  label: 'Find someone instead',
                  onPressed: () => context.push(Routes.peopleFind),
                ),
              ),
          ],
        );
      },
    );
  }
}
