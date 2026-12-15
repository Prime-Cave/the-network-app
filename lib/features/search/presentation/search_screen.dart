import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_row.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/empty_state.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';
import 'package:the_network_app/features/search/presentation/search_cubit.dart';

/// Find other students by name or username. With an empty query it shows the
/// people you looked up recently.
///
/// Expects a [SearchCubit] to be provided above it.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clearQuery() {
    _controller.clear();
    context.read<SearchCubit>().queryChanged('');
  }

  void _openUser(UserSummary user, {required bool remember}) {
    if (remember) {
      context.read<SearchCubit>().userOpened(user);
    }
    context.push(Routes.user(user.id));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final cubit = context.read<SearchCubit>();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.s4,
                AppSpace.s2,
                AppSpace.s4,
                AppSpace.s2,
              ),
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _controller,
                builder: (context, value, child) {
                  return TextField(
                    controller: _controller,
                    textInputAction: TextInputAction.search,
                    autocorrect: false,
                    onChanged: cubit.queryChanged,
                    decoration: appInputDecoration(
                      context,
                      hintText: 'Search for your friends',
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: colors.outline,
                      ),
                      suffixIcon: value.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: _clearQuery,
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: BlocConsumer<SearchCubit, SearchState>(
                listenWhen: (previous, current) =>
                    current.recentsFailure != null &&
                    previous.recentsFailure != current.recentsFailure,
                listener: (context, state) {
                  final failure = state.recentsFailure;
                  if (failure != null) {
                    showAppToast(context, failure.message);
                  }
                },
                builder: (context, state) {
                  switch (state.status) {
                    case SearchStatus.idle:
                      return _RecentSearches(
                        recents: state.recents,
                        onOpen: (user) => _openUser(user, remember: false),
                        onRemove: cubit.removeRecent,
                        onClearAll: cubit.clearRecents,
                      );
                    case SearchStatus.searching:
                      return const LoadingView();
                    case SearchStatus.failure:
                      return ErrorView(
                        message:
                            state.failure?.message ??
                            "Search didn't finish. Check your connection and try again.",
                        onRetry: cubit.retry,
                      );
                    case SearchStatus.results:
                      if (state.results.isEmpty) {
                        return ListView(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(AppSpace.s4),
                              child: EmptyState(
                                key: const Key('search-empty'),
                                message: 'No students match "${state.query}".',
                              ),
                            ),
                          ],
                        );
                      }
                      return ListView.builder(
                        itemCount: state.results.length,
                        itemBuilder: (context, index) {
                          final user = state.results[index];
                          return _UserTile(
                            user: user,
                            onTap: () => _openUser(user, remember: true),
                          );
                        },
                      );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentSearches extends StatelessWidget {
  const _RecentSearches({
    required this.recents,
    required this.onOpen,
    required this.onRemove,
    required this.onClearAll,
  });

  final List<UserSummary> recents;
  final ValueChanged<UserSummary> onOpen;
  final ValueChanged<String> onRemove;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final text = context.textStyles;

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.s4,
            AppSpace.s2,
            AppSpace.s2,
            AppSpace.s2,
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text('Recent search', style: text.titleSmall),
                ),
              ),
              if (recents.isNotEmpty)
                AppButton.ghost(label: 'Clear all', onPressed: onClearAll),
            ],
          ),
        ),
        if (recents.isEmpty)
          const Padding(
            padding: EdgeInsets.all(AppSpace.s4),
            child: EmptyState(message: 'No recent searches yet.'),
          )
        else
          for (final user in recents)
            _UserTile(
              user: user,
              onTap: () => onOpen(user),
              trailing: IconButton(
                onPressed: () => onRemove(user.id),
                tooltip: 'Remove ${user.displayName} from recent searches',
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ),
      ],
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user, required this.onTap, this.trailing});

  final UserSummary user;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = context.textStyles;

    return AppRow(
      contentPadding: const EdgeInsets.only(
        left: AppSpace.s4,
        right: AppSpace.s2,
      ),
      leading: ExcludeSemantics(
        child: TiltedAvatar(
          userId: user.id,
          name: user.displayName,
          photoUrl: user.photoUrl,
          size: 42,
        ),
      ),
      title: Text(user.displayName, style: text.labelLarge),
      subtitle: Text(
        '@${user.username}',
        style: text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
      ),
      trailing: trailing,
      onTap: onTap,
    );
  }
}
