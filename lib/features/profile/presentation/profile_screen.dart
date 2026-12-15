import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/platform/link_sharer.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/confirm_sheet.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/segmented_tabs.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';
import 'package:the_network_app/features/people/presentation/qr_screens.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';
import 'package:the_network_app/features/posts/presentation/post_list_cubit.dart';
import 'package:the_network_app/features/posts/presentation/widgets/post_list_sliver.dart';
import 'package:the_network_app/features/profile/domain/profile_completeness.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';
import 'package:the_network_app/features/profile/presentation/profile_cubit.dart';
import 'package:the_network_app/features/profile/presentation/widgets/profile_banner.dart';
import 'package:the_network_app/features/profile/presentation/widgets/profile_cards.dart';
import 'package:the_network_app/features/profile/presentation/widgets/profile_details.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/presentation/report_sheet.dart';

/// A student's profile.
///
/// Used both for the signed-in user's own profile (the Profile tab) and for
/// other students opened from search. On your own profile the banner shows
/// notifications, edit and settings; on someone else's it shows a back button
/// and the header shows a follow button.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.userId});

  final String userId;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// Likes are private: the tab exists only on your own profile (spec F8).
  late final List<ProfilePostTab> _tabs = _isSelf
      ? const [ProfilePostTab.posts, ProfilePostTab.likes, ProfilePostTab.media]
      : const [ProfilePostTab.posts, ProfilePostTab.media];

  late final String _viewerId;
  late final ProfileCubit _profileCubit;
  late final List<PostListCubit> _postCubits;
  int _tab = 0;
  final ScrollController _scrollController = ScrollController();

  bool get _isSelf => widget.userId == _viewerId;

  PostListCubit get _currentPosts => _postCubits[_tab];

  @override
  void initState() {
    super.initState();
    _viewerId = context.read<AuthCubit>().state.userOrNull?.id ?? '';
    _profileCubit = ProfileCubit(
      profileRepository: context.read<ProfileRepository>(),
      userId: widget.userId,
      isSelf: _isSelf,
      mediaRepository: context.read<MediaRepository>(),
    )..load();

    final postRepository = context.read<PostRepository>();
    _postCubits = [
      for (final tab in _tabs)
        PostListCubit(
          postRepository: postRepository,
          userId: widget.userId,
          tab: tab,
          viewerId: _viewerId,
        ),
    ];
    // Only the visible tab loads up front; the others load when first opened.
    _postCubits.first.load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _profileCubit.close();
    for (final cubit in _postCubits) {
      cubit.close();
    }
    super.dispose();
  }

  void _selectTab(int index) {
    setState(() => _tab = index);
    final cubit = _currentPosts;
    if (cubit.state.status == PostListStatus.initial) {
      cubit.load();
    }
  }

  Future<void> _refresh() async {
    await Future.wait([_profileCubit.load(), _currentPosts.load()]);
  }

  Future<void> _changePhoto() async {
    final picker = context.read<PhotoPicker>();
    final Uint8List? bytes;
    try {
      bytes = await picker.pickPhoto();
    } catch (_) {
      if (mounted) {
        showAppToast(context, "Your photos couldn't be opened.");
      }
      return;
    }
    if (bytes != null) {
      await _profileCubit.changePhoto(bytes);
    }
  }

  void _openChecklistItem(ChecklistItem item) {
    switch (item) {
      case ChecklistItem.photo:
        _changePhoto();
      case ChecklistItem.bio:
        context.push(Routes.editProfile);
      case ChecklistItem.interests:
        context.push(Routes.editInterests);
      case ChecklistItem.venture:
        context.push(Routes.editVenture);
      case ChecklistItem.groups:
        context.go(Routes.chatGroups);
    }
  }

  Future<void> _confirmBlock(UserProfile profile) async {
    final confirmed = await showConfirmSheet(
      context,
      title: 'Block @${profile.username}?',
      message:
          'You won’t see each other’s profiles, posts or messages, and you '
          'stop following each other. They won’t be told. You can unblock '
          'them in Settings.',
      confirmLabel: 'Block',
      destructive: true,
    );
    if (confirmed) {
      await _profileCubit.block();
    }
  }

  Future<void> _report(UserProfile profile) async {
    final receipt = await showReportSheet(
      context,
      target: ReportTarget.user,
      targetId: profile.id,
      ownerUsername: profile.username,
      universityName:
          Universities.byId(profile.universityId)?.shortName ??
          'your university',
    );
    // Blocked from the report: their profile is gone for me.
    if ((receipt?.blocked ?? false) && mounted) {
      await Navigator.of(context).maybePop();
    }
  }

  /// ••• on someone else's banner: Report, Block, Share profile.
  Future<void> _openMore(UserProfile profile) async {
    final choice = await showAppSheet<String>(
      context: context,
      builder: (sheetContext) => AppSheetBody(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (key, label) in const [
              ('report', 'Report'),
              ('block', 'Block'),
              ('share', 'Share profile'),
            ]) ...[
              SheetOption(
                key: Key('profile-more-$key'),
                label: label,
                selected: false,
                onTap: () => Navigator.of(sheetContext).pop(key),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'report':
        await _report(profile);
      case 'block':
        await _confirmBlock(profile);
      case 'share':
        await context.read<LinkSharer>().shareLink(
          profile.shareLink,
          text: '${profile.displayName} on Familiar',
        );
    }
  }

  /// The 12 person colours (spec F8 AC).
  Future<void> _pickColour(UserProfile profile) async {
    final chosen = await showAppSheet<int>(
      context: context,
      builder: (sheetContext) => AppSheetBody(
        title: 'Pick a banner colour',
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (var i = 0; i < AppColors.people.length; i++)
              Semantics(
                button: true,
                selected: profile.profileColor == i + 1,
                label: 'Colour ${i + 1}',
                excludeSemantics: true,
                child: GestureDetector(
                  key: Key('profile-colour-${i + 1}'),
                  onTap: () => Navigator.of(sheetContext).pop(i + 1),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: ShapeDecoration(
                      color: AppColors.people[i],
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(AppRadius.input),
                        side: profile.profileColor == i + 1
                            ? BorderSide(
                                color: sheetContext.tokens.text,
                                width: 3,
                              )
                            : BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (chosen != null) await _profileCubit.setProfileColor(chosen);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProfileCubit, ProfileState>(
      bloc: _profileCubit,
      listenWhen: (previous, current) =>
          (current.actionFailure != null &&
              previous.actionFailure != current.actionFailure) ||
          (current.blocked && !previous.blocked),
      listener: (context, state) {
        if (state.blocked) {
          final name = state.profile?.username ?? '';
          showAppToast(context, 'Blocked @$name');
          Navigator.of(context).maybePop();
          return;
        }
        final failure = state.actionFailure;
        if (failure != null) {
          showAppToast(context, failure.message);
        }
      },
      builder: (context, state) {
        final profile = state.profile;
        if (profile != null) {
          return _buildProfile(context, profile, state);
        }
        return Scaffold(
          // Other people's profiles are pushed routes, so they need a way
          // back even before the banner exists.
          appBar: _isSelf ? null : const ScreenHeader(),
          body: SafeArea(
            child: state.status == ProfileStatus.failure
                ? ErrorView(
                    message:
                        state.failure?.message ??
                        "This profile didn't load. Check your connection and try again.",
                    onRetry: _profileCubit.load,
                  )
                : const LoadingView(),
          ),
        );
      },
    );
  }

  Widget _buildProfile(
    BuildContext context,
    UserProfile profile,
    ProfileState state,
  ) {
    final completeness = state.completeness;
    final incomplete =
        _isSelf && completeness != null && completeness.showChecklist;
    final filter = _tabs[_tab];
    final viewerInterests = context.select<AuthCubit, List<String>>(
      (cubit) => cubit.state.userOrNull?.interests ?? const [],
    );
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      // The banner is inset, so `bg` sits behind the status bar: dark icons
      // in light themes, light icons in dark ones.
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Stack(
          children: [
            RefreshIndicator(
              onRefresh: _refresh,
              // Starts the spinner below the status bar.
              edgeOffset: MediaQuery.paddingOf(context).top,
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: ProfileBanner(
                      profile: profile,
                      pickColour: incomplete && profile.profileColor == 0,
                      onPickColour: () => _pickColour(profile),
                      photoSlot: _isSelf && profile.photoUrl == null,
                      onAddPhoto: _changePhoto,
                      leading: _isSelf
                          ? [
                              BannerIconButton(
                                icon: Icons.qr_code_2_rounded,
                                tooltip: 'Add someone in person',
                                onPressed: () => showQrSheet(context),
                              ),
                            ]
                          : [
                              BannerIconButton(
                                icon: Icons.chevron_left_rounded,
                                tooltip: 'Back',
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                              ),
                            ],
                      trailing: _isSelf
                          ? [
                              BannerIconButton(
                                icon: Icons.edit_outlined,
                                tooltip: 'Edit profile',
                                onPressed: () =>
                                    context.push(Routes.editProfile),
                              ),
                              BannerIconButton(
                                icon: Icons.settings_outlined,
                                tooltip: 'Settings',
                                onPressed: () => context.push(Routes.settings),
                              ),
                            ]
                          : [
                              BannerIconButton(
                                icon: Icons.more_horiz_rounded,
                                tooltip: 'More',
                                onPressed: () => _openMore(profile),
                              ),
                            ],
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: ProfileDetails(
                      profile: profile,
                      isSelf: _isSelf,
                      isFollowBusy: state.isFollowBusy,
                      viewerInterests: viewerInterests,
                      checklist: incomplete
                          ? ProfileChecklistCard(
                              completeness: completeness,
                              onOpen: _openChecklistItem,
                            )
                          : null,
                      // With only an older directory venture, start the
                      // F18 one from its name rather than from blank.
                      onEditVenture: () => context.push(
                        Routes.editVenture,
                        extra:
                            profile.venture ??
                            (profile.ventures.isEmpty
                                ? null
                                : profile.ventures.first.name),
                      ),
                      onEditInterests: () => context.push(
                        Routes.editInterests,
                        extra: profile.interests,
                      ),
                      onOpenStreaks: () => context.go(Routes.chat),
                      onToggleFollow: _profileCubit.toggleFollow,
                      onMoreInfo: () =>
                          context.push(Routes.userInfo(profile.id)),
                      onOpenVenture: (ventureId) =>
                          context.push(Routes.venture(ventureId)),
                      onMessage: () =>
                          context.push(Routes.directChat(profile.id)),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                    sliver: SliverToBoxAdapter(
                      child: SegmentedTabs(
                        key: const Key('profile-tabs'),
                        labels: [for (final tab in _tabs) tab.label],
                        selected: _tab,
                        onChanged: _selectTab,
                      ),
                    ),
                  ),
                  PostListSliver(
                    // A fresh element per tab, so one tab's snackbar listener
                    // never fires for another tab's state.
                    key: ValueKey(filter),
                    cubit: _currentPosts,
                    emptyMessage: ProfileTabEmpty(
                      tab: filter,
                      isSelf: _isSelf,
                      username: profile.username,
                    ).message,
                    emptyState: ProfileTabEmpty(
                      tab: filter,
                      isSelf: _isSelf,
                      username: profile.username,
                      onWritePost: () => context.push(Routes.create),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _StatusBarScrim(controller: _scrollController),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fades a solid strip in behind the status bar as the banner scrolls away,
/// so list content never shows through under the clock and battery icons.
class _StatusBarScrim extends StatelessWidget {
  const _StatusBarScrim({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return IgnorePointer(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, child) {
          final offset = controller.hasClients ? controller.offset : 0.0;
          final progress = offset / ProfileBanner.height;
          final opacity = progress < 0 ? 0.0 : (progress > 1 ? 1.0 : progress);
          return Opacity(
            opacity: opacity,
            child: Container(height: topInset, color: context.tokens.bg),
          );
        },
      ),
    );
  }
}
