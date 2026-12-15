import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/person_color.dart';
import 'package:the_network_app/core/widgets/cg/floating_nav_bar.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

/// The frame around the tabs: the current tab's content above the floating
/// nav (spec 4.2).
///
/// Home, People, Chat and You are branches that keep their own navigation
/// stack and scroll position. Create is not a branch: it opens
/// [Routes.create] as a full-screen modal.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  /// Branch order in the router. Create has no branch.
  static const List<NavTab> branchTabs = [
    NavTab.home,
    NavTab.people,
    NavTab.chat,
    NavTab.you,
  ];

  void _onTap(BuildContext context, NavTab tab) {
    if (tab == NavTab.create) {
      context.push(Routes.create);
      return;
    }
    final index = branchTabs.indexOf(tab);
    navigationShell.goBranch(
      index,
      // Tapping the tab you are already on returns it to its first screen.
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select<AuthCubit, UserProfile?>(
      (cubit) => cubit.state.userOrNull,
    );

    return Scaffold(
      // Existing screens don't yet pad their lists for a bar floating over
      // them, so the bar keeps its own strip for now. Screens move under it
      // (extendBody and FloatingNavBar.scrollPadding) as they are restyled.
      body: navigationShell,
      bottomNavigationBar: FloatingNavBar(
        current: branchTabs[navigationShell.currentIndex],
        onTap: (tab) => _onTap(context, tab),
        meId: user?.id ?? '',
        meName: user?.displayName ?? '',
        mePhotoUrl: user?.photoUrl,
        meColor: user == null
            ? null
            : personColor(chosen: user.profileColor, seed: user.id),
      ),
    );
  }
}
