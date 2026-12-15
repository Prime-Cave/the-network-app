import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/app_logo.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/feed/presentation/feed_cubit.dart';
import 'package:the_network_app/features/feedback/presentation/feedback_sheet.dart';
import 'package:the_network_app/features/notifications/presentation/notification_bell.dart';
import 'package:the_network_app/features/people/presentation/widgets/meet_today_card.dart';
import 'package:the_network_app/features/posts/presentation/widgets/post_list_sliver.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// The Home tab (spec F3): Meet today, then your people's posts, the
/// caught-up divider, and More from your university.
///
/// Pull down to refresh. The next page loads as you near the end of the list.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _openAuthor(BuildContext context, UserSummary author) {
    final viewerId = context.read<AuthCubit>().state.userOrNull?.id;
    if (author.id == viewerId) {
      // Your own profile is a tab, not a pushed screen.
      context.go(Routes.me);
    } else {
      context.push(Routes.user(author.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<FeedCubit>();
    final me = context.read<AuthCubit>().state.userOrNull;
    final university = me == null ? null : Universities.byId(me.universityId);
    final universityName = university?.shortName ?? 'your university';

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: cubit.load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverAppBar(
                floating: true,
                snap: true,
                automaticallyImplyLeading: false,
                titleSpacing: AppSpace.s5,
                title: const _HomeTitle(),
                actions: [
                  IconButton(
                    key: const Key('home-feedback'),
                    onPressed: () => showFeedbackSheet(
                      context,
                      universityName: universityName,
                    ),
                    tooltip: 'Feedback',
                    icon: const Icon(Icons.feedback_outlined),
                  ),
                  const NotificationBell(),
                  const SizedBox(width: AppSpace.s1),
                ],
              ),
              const SliverToBoxAdapter(child: MeetTodayCard()),
              PostListSliver(
                cubit: cubit,
                showCaughtUp: true,
                universityName: universityName,
                emptyMessage: 'Posts from people you meet show up here.',
                emptyActionLabel: 'Find someone',
                onEmptyAction: () => context.push(Routes.peopleFind),
                onOpenAuthor: (author) => _openAuthor(context, author),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeTitle extends StatelessWidget {
  const _HomeTitle();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      label: 'Familiar',
      excludeSemantics: true,
      child: Row(
        children: [
          const AppLogo(size: 28),
          const SizedBox(width: AppSpace.s2),
          Flexible(
            child: Text(
              'Familiar',
              style: context.textStyles.titleLarge,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
