import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/app/router/redirect.dart';
import 'package:the_network_app/app/shell/app_shell.dart';
import 'package:the_network_app/core/analytics/analytics.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/features/auth/domain/auth_repository.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/auth/presentation/sign_in_cubit.dart';
import 'package:the_network_app/features/auth/presentation/sign_in_screen.dart';
import 'package:the_network_app/features/auth/presentation/splash_screen.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/domain/chat_repository.dart';
import 'package:the_network_app/features/chat/presentation/chat_list_cubit.dart';
import 'package:the_network_app/features/chat/presentation/chat_screen.dart';
import 'package:the_network_app/features/chat/presentation/chat_thread_cubit.dart';
import 'package:the_network_app/features/chat/presentation/chat_thread_screen.dart';
import 'package:the_network_app/features/chat/presentation/new_group_screen.dart';
import 'package:the_network_app/features/chat/presentation/requests_cubit.dart';
import 'package:the_network_app/features/chat/presentation/requests_screen.dart';
import 'package:the_network_app/features/clubs/domain/club_repository.dart';
import 'package:the_network_app/features/clubs/presentation/add_club_cubit.dart';
import 'package:the_network_app/features/clubs/presentation/add_club_screen.dart';
import 'package:the_network_app/features/clubs/presentation/club_detail_cubit.dart';
import 'package:the_network_app/features/clubs/presentation/club_detail_screen.dart';
import 'package:the_network_app/features/compass/domain/compass.dart';
import 'package:the_network_app/features/compass/domain/compass_repository.dart';
import 'package:the_network_app/features/compass/presentation/compass_cubit.dart';
import 'package:the_network_app/features/compass/presentation/compass_screen.dart';
import 'package:the_network_app/features/events/domain/event_repository.dart';
import 'package:the_network_app/features/events/presentation/add_event_cubit.dart';
import 'package:the_network_app/features/events/presentation/add_event_screen.dart';
import 'package:the_network_app/features/events/presentation/event_detail_cubit.dart';
import 'package:the_network_app/features/events/presentation/event_detail_screen.dart';
import 'package:the_network_app/features/feed/presentation/create_post_cubit.dart';
import 'package:the_network_app/features/feed/presentation/create_screen.dart';
import 'package:the_network_app/features/feed/presentation/feed_cubit.dart';
import 'package:the_network_app/features/feed/presentation/home_screen.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';
import 'package:the_network_app/features/moderation/domain/moderation_repository.dart';
import 'package:the_network_app/features/moderation/presentation/moderation_cubits.dart';
import 'package:the_network_app/features/moderation/presentation/moderation_screen.dart';
import 'package:the_network_app/features/moderation/presentation/report_detail_screen.dart';
import 'package:the_network_app/features/notifications/domain/notification_repository.dart';
import 'package:the_network_app/features/notifications/presentation/notifications_cubit.dart';
import 'package:the_network_app/features/notifications/presentation/notifications_screen.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_cubit.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_screen.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';
import 'package:the_network_app/features/people/presentation/find_cubit.dart';
import 'package:the_network_app/features/people/presentation/find_screen.dart';
import 'package:the_network_app/features/people/presentation/intros_cubit.dart';
import 'package:the_network_app/features/people/presentation/people_screen.dart';
import 'package:the_network_app/features/people/presentation/qr_cubits.dart';
import 'package:the_network_app/features/people/presentation/qr_screens.dart';
import 'package:the_network_app/features/people/presentation/week_cubit.dart';
import 'package:the_network_app/features/people/presentation/week_screen.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_venture.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/presentation/edit_interests_screen.dart';
import 'package:the_network_app/features/profile/presentation/edit_profile_cubit.dart';
import 'package:the_network_app/features/profile/presentation/edit_profile_screen.dart';
import 'package:the_network_app/features/profile/presentation/edit_venture_cubit.dart';
import 'package:the_network_app/features/profile/presentation/edit_venture_screen.dart';
import 'package:the_network_app/features/profile/presentation/more_info_screen.dart';
import 'package:the_network_app/features/profile/presentation/profile_cubit.dart';
import 'package:the_network_app/features/profile/presentation/profile_screen.dart';
import 'package:the_network_app/features/safety/domain/safety_repository.dart';
import 'package:the_network_app/features/settings/presentation/blocked_accounts_screen.dart';
import 'package:the_network_app/features/settings/presentation/settings_cubit.dart';
import 'package:the_network_app/features/settings/presentation/settings_screen.dart';
import 'package:the_network_app/features/ventures/domain/venture_repository.dart';
import 'package:the_network_app/features/ventures/presentation/add_venture_cubit.dart';
import 'package:the_network_app/features/ventures/presentation/add_venture_screen.dart';
import 'package:the_network_app/features/ventures/presentation/venture_detail_cubit.dart';
import 'package:the_network_app/features/ventures/presentation/venture_detail_screen.dart';

/// Owns the app's [GoRouter].
///
/// The router re-runs its redirect whenever [AuthCubit] emits, so signing in,
/// finishing onboarding and logging out all move the user to the right screen
/// without any screen navigating explicitly.
class AppRouter {
  AppRouter(AuthCubit authCubit, {GlobalKey<NavigatorState>? navigatorKey})
    : _authChanges = _StreamListenable(
        // Only changes that can alter the redirect need a refresh. A profile
        // edit or a follow also emits a new auth state, but must not make the
        // router re-evaluate every route.
        authCubit.stream.map(_redirectInputs).distinct(),
      ) {
    router = GoRouter(
      navigatorKey: navigatorKey,
      initialLocation: Routes.splash,
      refreshListenable: _authChanges,
      redirect: (context, state) {
        return resolveRedirect(auth: authCubit.state, location: state.uri.path);
      },
      routes: _buildRoutes(),
    );
  }

  final _StreamListenable _authChanges;
  late final GoRouter router;

  void dispose() {
    router.dispose();
    _authChanges.dispose();
  }

  /// The parts of the auth state that [resolveRedirect] depends on.
  static (Type, bool?) _redirectInputs(AuthState state) {
    return (state.runtimeType, state.userOrNull?.onboardingComplete);
  }

  // Built per router instance: a shell route owns navigator keys that must
  // not be shared between routers.
  List<RouteBase> _buildRoutes() => [
    // A bare "/" (for example from a web URL) has no screen of its own. The
    // app opens on Home.
    GoRoute(path: '/', redirect: (context, state) => Routes.home),
    GoRoute(
      path: Routes.splash,
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: Routes.signIn,
      builder: (context, state) => BlocProvider(
        create: (context) => SignInCubit(context.read<AuthRepository>()),
        child: const SignInScreen(),
      ),
    ),
    GoRoute(
      path: Routes.onboarding,
      builder: (context, state) => BlocProvider(
        create: (context) {
          final user = context.read<AuthCubit>().state.userOrNull;
          return OnboardingCubit(
            profileRepository: context.read<ProfileRepository>(),
            universityId: user?.universityId ?? Universities.all.first.id,
            firstName: user?.firstName ?? '',
            lastName: user?.lastName ?? '',
          );
        },
        child: const OnboardingScreen(),
      ),
    ),

    // The four tab branches: Home, People, Chat and You. Create is a modal,
    // not a branch. Each branch keeps its own state while another is shown.
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        // Today's three are shared by Home's Meet today and People.
        return BlocProvider(
          create: (context) => IntrosCubit(
            context.read<PeopleRepository>(),
            analytics: analyticsOf(context),
          )..load(),
          child: AppShell(navigationShell: navigationShell),
        );
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.home,
              builder: (context, state) => BlocProvider(
                create: (context) => FeedCubit(
                  postRepository: context.read<PostRepository>(),
                  profileRepository: context.read<ProfileRepository>(),
                )..load(),
                child: const HomeScreen(),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.people,
              builder: (context, state) => const PeopleScreen(),
              routes: [
                GoRoute(
                  path: 'week',
                  builder: (context, state) => BlocProvider(
                    create: (context) => WeekCubit(
                      posts: context.read<PostRepository>(),
                      people: context.read<PeopleRepository>(),
                    )..start(),
                    child: WeekScreen(
                      afterOnboarding:
                          state.uri.queryParameters['first'] == '1',
                    ),
                  ),
                ),
                GoRoute(
                  path: 'find',
                  builder: (context, state) => BlocProvider(
                    create: (context) => FindCubit(
                      context.read<PeopleRepository>(),
                      analytics: analyticsOf(context),
                    )..start(),
                    child: const FindScreen(),
                  ),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.chat,
              builder: (context, state) => BlocProvider(
                create: (context) => ChatListCubit(
                  context.read<ChatRepository>(),
                  analytics: analyticsOf(context),
                )..load(),
                child: _ChatTabFromQuery(
                  tab: ChatTab.values
                      .asNameMap()[state.uri.queryParameters['tab']],
                  child: const ChatScreen(),
                ),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.me,
              builder: (context, state) {
                final userId = context.read<AuthCubit>().state.userOrNull?.id;
                if (userId == null) {
                  // Briefly possible while logging out, before the redirect.
                  return const SizedBox.shrink();
                }
                return ProfileScreen(key: ValueKey(userId), userId: userId);
              },
            ),
          ],
        ),
      ],
    ),

    // Full-screen routes. They sit outside the shell, so they cover the
    // floating nav.
    GoRoute(
      path: Routes.create,
      pageBuilder: (context, state) {
        final me = context.read<AuthCubit>().state.userOrNull;
        final university = me == null
            ? null
            : Universities.byId(me.universityId);
        // "Edit and post" from a Compass draft (spec F12).
        final seed = state.extra is CompassDraft
            ? state.extra! as CompassDraft
            : null;
        final compassOn = context
            .read<SettingsCubit>()
            .state
            .settings
            .compassOn;
        return MaterialPage(
          fullscreenDialog: true,
          child: BlocProvider(
            create: (context) => CreatePostCubit(
              posts: context.read<PostRepository>(),
              media: context.read<MediaRepository>(),
              safety: context.read<SafetyRepository>(),
              compass: compassOn ? context.read<CompassRepository>() : null,
              initialText: seed?.text ?? '',
              initialIntentId:
                  seed?.intentId ?? state.uri.queryParameters['intent'],
            )..loadIntents(),
            child: CreateScreen(
              universityName: university?.shortName ?? 'your university',
            ),
          ),
        );
      },
    ),
    GoRoute(
      path: Routes.userPattern,
      builder: (context, state) {
        final userId = state.pathParameters['userId'] ?? '';
        return ProfileScreen(key: ValueKey(userId), userId: userId);
      },
    ),
    GoRoute(
      path: Routes.userInfoPattern,
      builder: (context, state) {
        final userId = state.pathParameters['userId'] ?? '';
        return BlocProvider(
          key: ValueKey(userId),
          create: (context) => ProfileCubit(
            profileRepository: context.read<ProfileRepository>(),
            userId: userId,
          )..load(),
          child: const MoreInfoScreen(),
        );
      },
    ),
    GoRoute(
      path: Routes.editVenture,
      builder: (context, state) {
        final user = context.read<AuthCubit>().state.userOrNull;
        final existing = state.extra is ProfileVenture
            ? state.extra! as ProfileVenture
            : user?.venture;
        return BlocProvider(
          create: (context) => EditVentureCubit(
            profileRepository: context.read<ProfileRepository>(),
            existing: existing,
            draftName: state.extra is String ? state.extra! as String : null,
          ),
          child: const EditVentureScreen(),
        );
      },
    ),
    GoRoute(
      path: Routes.editInterests,
      builder: (context, state) {
        final initial = state.extra is List<String>
            ? state.extra! as List<String>
            : context.read<AuthCubit>().state.userOrNull?.interests ??
                  const <String>[];
        return EditInterestsScreen(initial: initial);
      },
    ),
    GoRoute(
      path: Routes.blockedAccounts,
      builder: (context, state) => const BlockedAccountsScreen(),
    ),
    GoRoute(
      path: Routes.compass,
      builder: (context, state) => BlocProvider(
        create: (context) =>
            CompassCubit(context.read<CompassRepository>())..load(),
        child: const CompassScreen(),
      ),
    ),
    GoRoute(
      path: Routes.moderation,
      // Moderators and admins only; the server answers 404 to anyone else.
      redirect: (context, state) =>
          (context.read<AuthCubit>().state.userOrNull?.isModerator ?? false)
          ? null
          : Routes.settings,
      builder: (context, state) {
        final repository = context.read<ModerationRepository>();
        return MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => QueueCubit(repository)..load()),
            BlocProvider(create: (_) => InboxCubit(repository)..load()),
            BlocProvider(create: (_) => StatsCubit(repository)..load()),
          ],
          child: const ModerationScreen(),
        );
      },
    ),
    GoRoute(
      path: Routes.moderationReportPattern,
      redirect: (context, state) =>
          (context.read<AuthCubit>().state.userOrNull?.isModerator ?? false)
          ? null
          : Routes.settings,
      builder: (context, state) => BlocProvider(
        create: (_) => ReportDetailCubit(
          context.read<ModerationRepository>(),
          state.pathParameters['reportId']!,
        )..load(),
        child: const ReportDetailScreen(),
      ),
    ),
    GoRoute(
      path: Routes.editProfile,
      builder: (context, state) {
        final user = context.read<AuthCubit>().state.userOrNull;
        if (user == null) {
          return const SizedBox.shrink();
        }
        return BlocProvider(
          create: (context) => EditProfileCubit(
            profileRepository: context.read<ProfileRepository>(),
            profile: user,
          ),
          child: EditProfileScreen(profile: user),
        );
      },
    ),
    GoRoute(
      path: Routes.myCode,
      builder: (context, state) => BlocProvider(
        create: (context) => MyCodeCubit(
          context.read<PeopleRepository>(),
          analytics: analyticsOf(context),
        )..load(),
        child: const MyCodeScreen(),
      ),
    ),
    GoRoute(
      path: Routes.scanCode,
      builder: (context, state) => BlocProvider(
        create: (context) => ScanCubit(
          people: context.read<PeopleRepository>(),
          profiles: context.read<ProfileRepository>(),
          analytics: analyticsOf(context),
        ),
        child: const ScanCodeScreen(),
      ),
    ),
    GoRoute(
      path: Routes.addByCodePattern,
      builder: (context, state) => BlocProvider(
        create: (context) => ScanCubit(
          people: context.read<PeopleRepository>(),
          profiles: context.read<ProfileRepository>(),
          analytics: analyticsOf(context),
        ),
        child: AddByCodeScreen(token: state.pathParameters['token'] ?? ''),
      ),
    ),
    GoRoute(
      path: Routes.messageRequests,
      builder: (context, state) => BlocProvider(
        create: (context) =>
            RequestsCubit(context.read<ChatRepository>())..load(),
        child: const RequestsScreen(),
      ),
    ),
    GoRoute(
      path: Routes.newGroup,
      builder: (context, state) {
        final me = context.read<AuthCubit>().state.userOrNull;
        final university = me == null
            ? null
            : Universities.byId(me.universityId);
        return BlocProvider(
          create: (context) => CreateGroupCubit(
            chat: context.read<ChatRepository>(),
            people: context.read<PeopleRepository>(),
          ),
          child: NewGroupScreen(
            universityName: university?.shortName ?? 'your university',
          ),
        );
      },
    ),
    GoRoute(
      path: Routes.directChatPattern,
      builder: (context, state) => _chatThread(
        context,
        withUserId: state.pathParameters['userId'] ?? '',
        replyTo: state.extra is SharedPost ? state.extra! as SharedPost : null,
      ),
    ),
    GoRoute(
      path: Routes.conversationPattern,
      builder: (context, state) => _chatThread(
        context,
        conversationId: state.pathParameters['conversationId'] ?? '',
      ),
    ),
    // Listed before the venture pattern so "new" is not read as an id.
    GoRoute(
      path: Routes.addVenture,
      builder: (context, state) => BlocProvider(
        create: (context) => AddVentureCubit(context.read<VentureRepository>()),
        child: const AddVentureScreen(),
      ),
    ),
    GoRoute(
      path: Routes.venturePattern,
      builder: (context, state) {
        final ventureId = state.pathParameters['ventureId'] ?? '';
        return BlocProvider(
          key: ValueKey(ventureId),
          create: (context) => VentureDetailCubit(
            repository: context.read<VentureRepository>(),
            ventureId: ventureId,
          )..load(),
          child: const VentureDetailScreen(),
        );
      },
    ),
    // Listed before the club pattern so "new" is not read as an id.
    GoRoute(
      path: Routes.addClub,
      builder: (context, state) => BlocProvider(
        create: (context) => AddClubCubit(context.read<ClubRepository>()),
        child: const AddClubScreen(),
      ),
    ),
    GoRoute(
      path: Routes.clubPattern,
      builder: (context, state) {
        final clubId = state.pathParameters['clubId'] ?? '';
        return BlocProvider(
          key: ValueKey(clubId),
          create: (context) => ClubDetailCubit(
            repository: context.read<ClubRepository>(),
            clubId: clubId,
          )..load(),
          child: const ClubDetailScreen(),
        );
      },
    ),
    // Listed before the event pattern so "new" is not read as an id.
    GoRoute(
      path: Routes.addEvent,
      builder: (context, state) => BlocProvider(
        create: (context) => AddEventCubit(context.read<EventRepository>()),
        child: const AddEventScreen(),
      ),
    ),
    GoRoute(
      path: Routes.eventPattern,
      builder: (context, state) {
        final eventId = state.pathParameters['eventId'] ?? '';
        final me = context.read<AuthCubit>().state.userOrNull;
        if (me == null) {
          // Briefly possible while logging out, before the redirect.
          return const SizedBox.shrink();
        }
        return BlocProvider(
          key: ValueKey(eventId),
          create: (context) => EventDetailCubit(
            repository: context.read<EventRepository>(),
            eventId: eventId,
            me: me.toSummary(),
          )..load(),
          child: const EventDetailScreen(),
        );
      },
    ),
    GoRoute(
      path: Routes.settings,
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: Routes.notifications,
      builder: (context, state) => BlocProvider(
        create: (context) => NotificationsCubit(
          context.read<NotificationRepository>(),
          analytics: analyticsOf(context),
        )..load(),
        child: const NotificationsScreen(),
      ),
    ),
  ];
}

/// A conversation, opened by its id or by the other student's id.
Widget _chatThread(
  BuildContext context, {
  String? conversationId,
  String? withUserId,
  SharedPost? replyTo,
}) {
  final me = context.read<AuthCubit>().state.userOrNull;
  if (me == null) {
    // Briefly possible while logging out, before the redirect.
    return const SizedBox.shrink();
  }
  return BlocProvider(
    key: ValueKey(conversationId ?? withUserId),
    create: (context) => ChatThreadCubit(
      repository: context.read<ChatRepository>(),
      media: context.read<MediaRepository>(),
      profiles: context.read<ProfileRepository>(),
      me: me.toSummary(),
      conversationId: conversationId,
      withUserId: withUserId,
      replyTo: replyTo,
      compass: context.read<SettingsCubit>().state.settings.compassOn
          ? context.read<CompassRepository>()
          : null,
    )..load(),
    child: const ChatThreadScreen(),
  );
}

/// Adapts a stream to the [Listenable] that GoRouter refreshes on.
class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<Object?> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _subscription;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}

/// Opens a Chat tab named in the link (`/chat?tab=groups`), also when the
/// Chat screen is already alive in its branch.
class _ChatTabFromQuery extends StatefulWidget {
  const _ChatTabFromQuery({required this.tab, required this.child});

  final ChatTab? tab;
  final Widget child;

  @override
  State<_ChatTabFromQuery> createState() => _ChatTabFromQueryState();
}

class _ChatTabFromQueryState extends State<_ChatTabFromQuery> {
  @override
  void initState() {
    super.initState();
    _apply();
  }

  @override
  void didUpdateWidget(_ChatTabFromQuery old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab) _apply();
  }

  void _apply() {
    final tab = widget.tab;
    if (tab != null) context.read<ChatListCubit>().selectTab(tab);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
