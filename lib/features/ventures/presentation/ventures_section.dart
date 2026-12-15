import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/section_toolbar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';
import 'package:the_network_app/features/ventures/presentation/ventures_cubit.dart';
import 'package:the_network_app/features/ventures/presentation/widgets/venture_card.dart';

/// The Ventures section of the Network tab: a directory of the ventures,
/// NGOs and businesses students run.
///
/// Expects a [VenturesCubit] to be provided above it, and a [Scaffold].
class VenturesSection extends StatefulWidget {
  const VenturesSection({super.key});

  @override
  State<VenturesSection> createState() => _VenturesSectionState();
}

class _VenturesSectionState extends State<VenturesSection>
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
    context.read<VenturesCubit>().queryChanged('');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cubit = context.read<VenturesCubit>();

    return BlocConsumer<VenturesCubit, VenturesState>(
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
                  hintText: 'Search ventures, sectors or founders',
                  onChanged: cubit.queryChanged,
                  onClear: _clearSearch,
                  addTooltip: 'Add your venture',
                  onAdd: () => context.push(Routes.addVenture),
                ),
              ),
              SliverToBoxAdapter(
                child: ChipFilterRow<VentureType?>(
                  options: const [null, ...VentureType.values],
                  selected: state.type,
                  labelOf: (type) => type?.label ?? 'All',
                  onSelected: cubit.typeChanged,
                ),
              ),
              ..._body(context, state),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _body(BuildContext context, VenturesState state) {
    final cubit = context.read<VenturesCubit>();
    switch (state.status) {
      case VenturesStatus.loading:
        return const [SliverFillRemaining(child: LoadingView())];
      case VenturesStatus.failure:
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: ErrorView(
              message:
                  state.failure?.message ??
                  "Ventures didn't load. Check your connection and try again.",
              onRetry: cubit.load,
            ),
          ),
        ];
      case VenturesStatus.loaded:
        if (state.ventures.isEmpty) {
          return [
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyView(
                icon: Icons.rocket_launch_outlined,
                title: state.isFiltered ? 'Nothing matches' : 'No ventures yet',
                message: state.isFiltered
                    ? 'Try another search or kind.'
                    : 'Run a venture, NGO or business? Add it so other '
                          'students can find it.',
                action: state.isFiltered
                    ? null
                    : AppButton.primary(
                        label: 'Add your venture',
                        onPressed: () => context.push(Routes.addVenture),
                      ),
              ),
            ),
          ];
        }
        return [
          SliverList.separated(
            itemCount: state.ventures.length,
            itemBuilder: (context, index) {
              final venture = state.ventures[index];
              return VentureCard(
                venture: venture,
                onTap: () => context.push(Routes.venture(venture.id)),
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
