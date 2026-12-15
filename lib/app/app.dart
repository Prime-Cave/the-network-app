import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/app/app_dependencies.dart';
import 'package:the_network_app/app/router/app_router.dart';
import 'package:the_network_app/core/analytics/analytics.dart';
import 'package:the_network_app/core/platform/link_sharer.dart';
import 'package:the_network_app/core/platform/screen_capture.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/features/auth/domain/auth_repository.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/chat/domain/chat_repository.dart';
import 'package:the_network_app/features/clubs/domain/club_repository.dart';
import 'package:the_network_app/features/compass/domain/compass_repository.dart';
import 'package:the_network_app/features/events/domain/event_repository.dart';
import 'package:the_network_app/features/feedback/domain/feedback_repository.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';
import 'package:the_network_app/features/moderation/domain/moderation_repository.dart';
import 'package:the_network_app/features/notifications/domain/notification_repository.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/safety/domain/safety_repository.dart';
import 'package:the_network_app/features/search/domain/search_repository.dart';
import 'package:the_network_app/features/settings/domain/settings_repository.dart';
import 'package:the_network_app/features/settings/presentation/settings_cubit.dart';
import 'package:the_network_app/features/ventures/domain/venture_repository.dart';

/// The root widget. Provides the repositories and the two app-wide cubits
/// (session and settings), then hands over to the router.
class TheNetworkApp extends StatelessWidget {
  const TheNetworkApp({
    super.key,
    required this.dependencies,
    this.navigatorKey,
  });

  final AppDependencies dependencies;

  /// Key for the root navigator. Only needed by code that must show UI from
  /// outside the widget tree, such as the mock Google account chooser.
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>.value(
          value: dependencies.authRepository,
        ),
        RepositoryProvider<ProfileRepository>.value(
          value: dependencies.profileRepository,
        ),
        RepositoryProvider<PostRepository>.value(
          value: dependencies.postRepository,
        ),
        RepositoryProvider<NotificationRepository>.value(
          value: dependencies.notificationRepository,
        ),
        RepositoryProvider<SearchRepository>.value(
          value: dependencies.searchRepository,
        ),
        RepositoryProvider<SettingsRepository>.value(
          value: dependencies.settingsRepository,
        ),
        RepositoryProvider<VentureRepository>.value(
          value: dependencies.ventureRepository,
        ),
        RepositoryProvider<ChatRepository>.value(
          value: dependencies.chatRepository,
        ),
        RepositoryProvider<ClubRepository>.value(
          value: dependencies.clubRepository,
        ),
        RepositoryProvider<EventRepository>.value(
          value: dependencies.eventRepository,
        ),
        RepositoryProvider<MediaRepository>.value(
          value: dependencies.mediaRepository,
        ),
        RepositoryProvider<PhotoPicker>.value(value: dependencies.photoPicker),
        RepositoryProvider<LinkSharer>.value(value: dependencies.linkSharer),
        RepositoryProvider<PeopleRepository>.value(
          value: dependencies.peopleRepository,
        ),
        RepositoryProvider<CompassRepository>.value(
          value: dependencies.compassRepository,
        ),
        RepositoryProvider<SafetyRepository>.value(
          value: dependencies.safetyRepository,
        ),
        RepositoryProvider<FeedbackRepository>.value(
          value: dependencies.feedbackRepository,
        ),
        RepositoryProvider<ModerationRepository>.value(
          value: dependencies.moderationRepository,
        ),
        RepositoryProvider<ScreenCapture>.value(
          value: dependencies.screenCapture,
        ),
        RepositoryProvider<Analytics>.value(value: dependencies.analytics),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthCubit>(
            lazy: false,
            create: (context) => AuthCubit(
              authRepository: dependencies.authRepository,
              profileRepository: dependencies.profileRepository,
            )..restoreSession(),
          ),
          BlocProvider<SettingsCubit>(
            lazy: false,
            create: (context) =>
                SettingsCubit(dependencies.settingsRepository)..load(),
          ),
        ],
        // Settings live on the account: read them again whenever someone
        // signs in, so their palette and privacy choices follow them.
        child: BlocListener<AuthCubit, AuthState>(
          listenWhen: (previous, current) =>
              current is AuthSignedIn &&
              previous.userOrNull?.id != current.userOrNull?.id,
          listener: (context, state) => context.read<SettingsCubit>().load(),
          child: _AppView(
            navigatorKey: navigatorKey,
            screenCapture: dependencies.screenCapture,
          ),
        ),
      ),
    );
  }
}

class _AppView extends StatefulWidget {
  const _AppView({required this.screenCapture, this.navigatorKey});

  final GlobalKey<NavigatorState>? navigatorKey;
  final BoundaryScreenCapture screenCapture;

  @override
  State<_AppView> createState() => _AppViewState();
}

class _AppViewState extends State<_AppView> {
  late final AppRouter _appRouter;

  /// Sends waiting analytics when the app goes to the background (spec §8).
  late final AppLifecycleListener _lifecycle;
  late final Analytics _analytics;

  // Built once per palette: constructing a ThemeData on every rebuild is
  // wasteful.
  final Map<(ColorPalette, Brightness), ThemeData> _themes = {};

  ThemeData _theme(ColorPalette palette, Brightness brightness) =>
      _themes.putIfAbsent((
        palette,
        brightness,
      ), () => AppTheme.build(palette: palette, brightness: brightness));

  @override
  void initState() {
    super.initState();
    _appRouter = AppRouter(
      context.read<AuthCubit>(),
      navigatorKey: widget.navigatorKey,
    );
    _analytics = context.read<Analytics>();
    _lifecycle = AppLifecycleListener(
      onHide: () => unawaited(_analytics.flush()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _analytics.dispose();
    _appRouter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.select<SettingsCubit, ColorPalette>(
      (cubit) => cubit.state.settings.palette,
    );
    final themeMode = context.select<SettingsCubit, ThemeMode>(
      (cubit) => cubit.state.settings.themeMode,
    );

    return MaterialApp.router(
      title: 'Familiar',
      debugShowCheckedModeBanner: false,
      theme: _theme(palette, Brightness.light),
      darkTheme: _theme(palette, Brightness.dark),
      themeMode: themeMode,
      routerConfig: _appRouter.router,
      builder: (context, child) =>
          widget.screenCapture.wrap(child ?? const SizedBox.shrink()),
    );
  }
}
