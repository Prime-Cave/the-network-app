import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_space.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_row.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/empty_state.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/features/compass/presentation/compass_screen.dart';
import 'package:the_network_app/features/people/domain/person.dart';
import 'package:the_network_app/features/people/domain/place.dart';
import 'package:the_network_app/features/people/presentation/find_cubit.dart';
import 'package:the_network_app/features/people/presentation/widgets/person_face.dart';

/// Find someone you've seen around (spec F7, D-Find).
class FindScreen extends StatefulWidget {
  const FindScreen({super.key});

  @override
  State<FindScreen> createState() => _FindScreenState();
}

class _FindScreenState extends State<FindScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400) {
        context.read<FindCubit>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _open(Person person) {
    context.read<FindCubit>().faceTapped();
    context.push(Routes.user(person.id));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cubit = context.read<FindCubit>();
    return Scaffold(
      backgroundColor: t.bg,
      appBar: ScreenHeader(
        titleWidget: TextField(
          key: const Key('find-search'),
          onChanged: cubit.queryChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Name or @username',
            prefixIcon: Icon(Icons.search_rounded, color: t.muted),
            filled: true,
            fillColor: t.sunk,
            isDense: true,
          ),
        ),
        actions: const [SizedBox(width: AppSpace.s2)],
      ),
      body: BlocBuilder<FindCubit, FindState>(
        builder: (context, state) {
          if (state.searching) return _results(state);
          return CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(child: _places(context, state)),
              _grid(state),
              if (state.loadingMore)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 48)),
            ],
          );
        },
      ),
    );
  }

  Widget _results(FindState state) {
    final t = context.tokens;
    if (state.searchStatus == LoadStatus.loading && state.results.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.searchStatus == LoadStatus.failure) {
      final cubit = context.read<FindCubit>();
      return _failure(
        state.message ??
            "Search didn't finish. Check your connection and try again.",
        onRetry: () => cubit.queryChanged(state.query),
      );
    }
    if (state.results.isEmpty) {
      final compass = compassEnabledOf(context);
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpace.s4),
            child: EmptyState(
              key: const Key('find-empty'),
              message: compass
                  ? 'No one by that name. Try where you saw them, or ask '
                        'Compass.'
                  : 'No one by that name. Try where you saw them.',
              actionKey: const Key('find-ask-compass'),
              actionLabel: compass ? 'Ask Compass' : null,
              onAction: compass ? () => context.push(Routes.compass) : null,
            ),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: state.results.length,
      itemBuilder: (context, i) {
        final person = state.results[i];
        return AppRow(
          key: Key('find-result-${person.id}'),
          minTileHeight: 64,
          leading: PersonFace(person: person, size: 42, tiltIndex: i),
          title: Text(
            person.user.displayName,
            style: AppText.bodyStrong.copyWith(color: t.text),
          ),
          subtitle: Text(
            [
              '@${person.user.username}',
              if (person.programme.isNotEmpty) person.programme,
            ].join(' · '),
            style: AppText.meta.copyWith(color: t.muted),
          ),
          onTap: () => _open(person),
        );
      },
    );
  }

  /// The standard load error (audit item 19): what didn't load, what to do,
  /// and a Try again button.
  Widget _failure(String text, {VoidCallback? onRetry}) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.all(AppSpace.s6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: t.muted),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: AppSpace.s3),
            AppButton.quiet(
              key: const Key('find-try-again'),
              label: 'Try again',
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }

  Widget _places(BuildContext context, FindState state) {
    final t = context.tokens;
    final cubit = context.read<FindCubit>();
    final selected = state.places.indexWhere((p) => p.id == state.placeId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            'Where did you see them?',
            style: AppText.section.copyWith(color: t.text),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              for (final category in PlaceCategory.values)
                _TextTab(
                  label: category.label,
                  selected: category == state.category,
                  onTap: () => cubit.selectCategory(category),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // Anyone can create an event: it's an Event post (spec F17).
        if (state.category == PlaceCategory.event)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: AppButton.quiet(
              key: const Key('find-create-event'),
              label: 'Create an event',
              icon: Icons.add_rounded,
              onPressed: () => context.push(Routes.createWith('event')),
            ),
          ),
        if (state.placesStatus == LoadStatus.loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (state.places.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.s4,
              AppSpace.s2,
              AppSpace.s4,
              AppSpace.s2,
            ),
            child: EmptyState(
              message: state.category == PlaceCategory.event
                  ? 'Events you went to in the last two weeks show up here.'
                  : 'Nothing here yet.',
            ),
          )
        else ...[
          ChoiceChipRow(
            key: ValueKey(state.category),
            labels: [for (final p in state.places) p.label],
            selected: selected < 0 ? null : selected,
            onSelected: (i) => cubit.selectPlace(state.places[i].id),
          ),
          if (state.place?.note case final note? when note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Text(note, style: AppText.meta.copyWith(color: t.muted)),
            ),
          if (state.category == PlaceCategory.club &&
              state.place != null &&
              !state.place!.mine)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: AppButton.quiet(
                key: const Key('find-join'),
                label: 'Join ${state.place!.label}',
                icon: Icons.group_add_outlined,
                onPressed: () async {
                  final joined = await cubit.joinSelected();
                  if (joined && context.mounted) {
                    showAppToast(context, 'You joined ${state.place!.label}');
                  }
                },
              ),
            ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _grid(FindState state) {
    final t = context.tokens;
    if (state.peopleStatus == LoadStatus.loading) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (state.peopleStatus == LoadStatus.failure) {
      return SliverToBoxAdapter(
        child: _failure(
          state.message ??
              "This list didn't load. Check your connection and try again.",
          onRetry: state.placeId == null
              ? null
              : () => context.read<FindCubit>().selectPlace(state.placeId!),
        ),
      );
    }
    if (state.peopleStatus == LoadStatus.ready && state.people.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(AppSpace.s4),
          child: EmptyState(message: 'No one to show here yet.'),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      sliver: SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 12,
          crossAxisSpacing: 8,
          childAspectRatio: 0.72,
        ),
        itemCount: state.people.length,
        itemBuilder: (context, i) {
          final person = state.people[i];
          return InkWell(
            key: Key('find-face-${person.id}'),
            borderRadius: BorderRadius.circular(AppRadius.card),
            onTap: () => _open(person),
            child: Column(
              children: [
                const SizedBox(height: 8),
                PersonFace(person: person, size: 60, tiltIndex: i),
                const SizedBox(height: 10),
                Text(
                  person.user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: t.text),
                ),
                if (person.programme.isNotEmpty)
                  Text(
                    person.programme,
                    style: AppText.micro.copyWith(color: t.muted),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TextTab extends StatelessWidget {
  const _TextTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Text(
              label,
              style: (selected ? AppText.bodyStrong : AppText.body).copyWith(
                color: selected ? t.text : t.muted,
                decoration: selected ? TextDecoration.underline : null,
                decorationColor: t.accent,
                decorationThickness: 2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
