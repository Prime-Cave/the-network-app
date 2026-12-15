import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/section_toolbar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/clubs/domain/club_repository.dart';
import 'package:the_network_app/features/clubs/presentation/clubs_cubit.dart';
import 'package:the_network_app/features/clubs/presentation/widgets/club_card.dart';

/// The Clubs section of the Network tab.
///
/// Expects a [ClubsCubit] to be provided above it, and a [Scaffold].
class ClubsSection extends StatefulWidget {
  const ClubsSection({super.key});

  @override
  State<ClubsSection> createState() => _ClubsSectionState();
}

class _ClubsSectionState extends State<ClubsSection>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _search = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _search.clear();
    context.read<ClubsCubit>().queryChanged('');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cubit = context.read<ClubsCubit>();

    return BlocConsumer<ClubsCubit, ClubsState>(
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
              SliverToBoxAdapter(
                child: SearchAddRow(
                  controller: _search,
                  hintText: 'Search clubs',
                  onChanged: cubit.queryChanged,
                  onClear: _clearSearch,
                  addTooltip: 'Start a club',
                  onAdd: () => context.push(Routes.addClub),
                ),
              ),
              SliverToBoxAdapter(
                child: ChipFilterRow<ClubScope>(
                  options: ClubScope.values,
                  selected: state.scope,
                  labelOf: (scope) => scope.label,
                  onSelected: cubit.scopeChanged,
                ),
              ),
              ..._body(context, state),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _body(BuildContext context, ClubsState state) {
    final cubit = context.read<ClubsCubit>();
    switch (state.status) {
      case ClubsStatus.loading:
        return const [SliverFillRemaining(child: LoadingView())];
      case ClubsStatus.failure:
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: ErrorView(
              message:
                  state.failure?.message ??
                  "Clubs didn't load. Check your connection and try again.",
              onRetry: cubit.load,
            ),
          ),
        ];
      case ClubsStatus.loaded:
        if (state.clubs.isEmpty) {
          final mine = state.scope == ClubScope.mine;
          return [
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyView(
                icon: Icons.diversity_3_outlined,
                title: state.isSearching
                    ? 'Nothing matches'
                    : mine
                    ? "You haven't joined a club yet"
                    : 'No clubs yet',
                message: state.isSearching
                    ? 'Try another search.'
                    : mine
                    ? 'Join one from All, or start your own.'
                    : 'Start the first club and invite your classmates.',
                action: state.isSearching
                    ? null
                    : AppButton.primary(
                        label: 'Start a club',
                        onPressed: () => context.push(Routes.addClub),
                      ),
              ),
            ),
          ];
        }
        return [
          SliverList.separated(
            itemCount: state.clubs.length,
            itemBuilder: (context, index) {
              final club = state.clubs[index];
              return ClubCard(
                club: club,
                onTap: () => context.push(Routes.club(club.id)),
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
