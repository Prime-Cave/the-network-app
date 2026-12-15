import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/confirm_sheet.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/form_widgets.dart';
import 'package:the_network_app/core/widgets/primary_button.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';
import 'package:the_network_app/features/clubs/presentation/club_detail_cubit.dart';
import 'package:the_network_app/features/clubs/presentation/widgets/club_card.dart';

/// One club's page: what it is, joining or leaving, its group chat, its
/// announcements, and for admins the students waiting to join.
///
/// Expects a [ClubDetailCubit] to be provided above it.
class ClubDetailScreen extends StatelessWidget {
  const ClubDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<ClubDetailCubit, ClubDetailState>(
      listenWhen: (previous, current) =>
          (current.actionFailure != null &&
              previous.actionFailure != current.actionFailure) ||
          (current.club != null &&
              current.failure != null &&
              previous.failure != current.failure),
      listener: (context, state) {
        final failure = state.actionFailure ?? state.failure;
        if (failure != null) {
          showAppToast(context, failure.message);
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Club'),
              Expanded(
                child: BlocBuilder<ClubDetailCubit, ClubDetailState>(
                  builder: (context, state) {
                    final cubit = context.read<ClubDetailCubit>();
                    final club = state.club;
                    if (club != null) {
                      return RefreshIndicator(
                        onRefresh: cubit.load,
                        child: _ClubBody(club: club, state: state),
                      );
                    }
                    if (state.status == ClubDetailStatus.failure) {
                      return ErrorView(
                        message:
                            state.failure?.message ??
                            "This club didn't load. Check your connection and try again.",
                        onRetry: cubit.load,
                      );
                    }
                    return const LoadingView();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClubBody extends StatelessWidget {
  const _ClubBody({required this.club, required this.state});

  final Club club;
  final ClubDetailState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final muted = text.bodyMedium?.copyWith(color: colors.onSurfaceVariant);
    final isAdmin = club.membership == ClubMembership.admin;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s4,
        AppSpace.s4,
        AppSpace.s4,
        AppSpace.s8,
      ),
      children: [
        Row(
          children: [
            ClubMark(name: club.name, size: 64),
            const SizedBox(width: AppSpace.s4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(club.name, style: text.titleLarge),
                  ),
                  const SizedBox(height: AppSpace.s1),
                  Text(
                    '${club.category} · ${memberCountLabel(club.memberCount)}',
                    style: muted,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        club.isPrivate
                            ? Icons.lock_outline_rounded
                            : Icons.public_rounded,
                        size: 16,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpace.s1),
                      Text(
                        club.isPrivate ? 'Private club' : 'Public club',
                        style: muted,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s5),
        Text(club.description, style: text.bodyLarge),
        const SizedBox(height: AppSpace.s5),
        _MembershipActions(club: club),
        if (isAdmin && (club.isPrivate || state.requests.isNotEmpty)) ...[
          const SizedBox(height: AppSpace.s6),
          _SectionTitle(
            state.requests.isEmpty
                ? 'Requests to join'
                : 'Requests to join (${state.requests.length})',
          ),
          if (state.requests.isEmpty)
            Text('No one is waiting right now.', style: muted)
          else
            for (final request in state.requests) _RequestRow(request: request),
        ],
        const SizedBox(height: AppSpace.s6),
        Row(
          children: [
            const Expanded(child: _SectionTitle('Announcements')),
            if (isAdmin)
              AppButton.ghost(
                icon: Icons.campaign_outlined,
                label: 'Post',
                onPressed: () => _openAnnouncementForm(context),
              ),
          ],
        ),
        if (!club.canSeeAnnouncements)
          _Note(
            icon: Icons.lock_outline_rounded,
            text:
                'Announcements are for members. '
                '${club.membership == ClubMembership.requested ? "You'll see them once an admin lets you in." : 'Ask to join to see them.'}',
          )
        else if (state.announcements.isEmpty)
          Text(
            isAdmin
                ? 'Nothing yet. Post the first announcement for your members.'
                : 'No announcements yet.',
            style: muted,
          )
        else
          for (final announcement in state.announcements)
            _AnnouncementTile(announcement: announcement),
      ],
    );
  }

  Future<void> _openAnnouncementForm(BuildContext context) {
    final cubit = context.read<ClubDetailCubit>()..clearActionFailure();
    return showAppSheet<void>(
      context: context,
      builder: (sheetContext) =>
          BlocProvider.value(value: cubit, child: const _AnnouncementForm()),
    );
  }
}

class _MembershipActions extends StatelessWidget {
  const _MembershipActions({required this.club});

  final Club club;

  Future<void> _confirmLeave(BuildContext context) async {
    final cubit = context.read<ClubDetailCubit>();
    final confirmed = await showConfirmSheet(
      context,
      title: 'Leave ${club.name}?',
      message: club.isPrivate
          ? "You'll leave its group chat and need an admin's approval to "
                'come back.'
          : "You'll leave its group chat. You can join again at any time.",
      confirmLabel: 'Leave',
      destructive: true,
    );
    if (confirmed) {
      await cubit.leave();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ClubDetailCubit>();
    final conversationId = club.conversationId;

    switch (club.membership) {
      case ClubMembership.none:
        return AppButton.primary(
          icon: club.isPrivate
              ? Icons.lock_open_rounded
              : Icons.group_add_rounded,
          label: club.isPrivate ? 'Ask to join' : 'Join club',
          expand: true,
          onPressed: cubit.join,
        );
      case ClubMembership.requested:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Note(
              icon: Icons.hourglass_top_rounded,
              text: 'Request sent. An admin will let you in.',
            ),
            const SizedBox(height: AppSpace.s2),
            AppButton.quiet(
              label: 'Withdraw request',
              expand: true,
              onPressed: cubit.leave,
            ),
          ],
        );
      case ClubMembership.member:
      case ClubMembership.admin:
        return Row(
          children: [
            Expanded(
              child: AppButton.primary(
                icon: Icons.forum_outlined,
                label: 'Group chat',
                expand: true,
                onPressed: conversationId == null
                    ? null
                    : () => context.push(Routes.conversation(conversationId)),
              ),
            ),
            const SizedBox(width: AppSpace.s2),
            AppButton.quiet(
              label: 'Leave',
              destructive: true,
              onPressed: () => _confirmLeave(context),
            ),
          ],
        );
    }
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s2),
      child: Semantics(
        header: true,
        child: Text(title, style: context.textStyles.titleSmall),
      ),
    );
  }
}

/// A quiet boxed message with an icon.
class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.s3),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.onSurfaceVariant),
          const SizedBox(width: AppSpace.s3),
          Expanded(child: Text(text, style: context.textStyles.bodyMedium)),
        ],
      ),
    );
  }
}

class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.request});

  final ClubJoinRequest request;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ClubDetailCubit>();
    final user = request.user;
    final text = context.textStyles;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s1),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: "Open ${user.displayName}'s profile",
              excludeSemantics: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.input),
                onTap: () => context.push(Routes.user(user.id)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: kMinInteractiveDimension,
                  ),
                  child: Row(
                    children: [
                      TiltedAvatar(
                        userId: user.id,
                        name: user.displayName,
                        photoUrl: user.photoUrl,
                        size: 42,
                      ),
                      const SizedBox(width: AppSpace.s3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.displayName,
                              style: text.titleSmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '@${user.username}',
                              style: text.bodySmall?.copyWith(
                                color: context.colors.onSurfaceVariant,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: () => cubit.decline(user.id),
            tooltip: 'Decline ${user.displayName}',
            icon: const Icon(Icons.close_rounded),
          ),
          IconButton.filled(
            onPressed: () => cubit.approve(user.id),
            tooltip: 'Approve ${user.displayName}',
            icon: const Icon(Icons.check_rounded),
          ),
        ],
      ),
    );
  }
}

class _AnnouncementTile extends StatelessWidget {
  const _AnnouncementTile({required this.announcement});

  final ClubAnnouncement announcement;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final when = formatRelativeTime(
      announcement.createdAt,
      now: DateTime.now(),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s3),
      padding: const EdgeInsets.all(AppSpace.s4),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(announcement.title, style: text.titleSmall),
          const SizedBox(height: AppSpace.s1),
          Text(announcement.content, style: text.bodyMedium),
          const SizedBox(height: AppSpace.s2),
          Text(
            '${announcement.author.displayName} · $when',
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// The admin's form for a new announcement, shown in a bottom sheet.
class _AnnouncementForm extends StatefulWidget {
  const _AnnouncementForm();

  @override
  State<_AnnouncementForm> createState() => _AnnouncementFormState();
}

class _AnnouncementFormState extends State<_AnnouncementForm> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _content = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    final navigator = Navigator.of(context);
    final posted = await context.read<ClubDetailCubit>().postAnnouncement(
      title: _title.text,
      content: _content.text,
    );
    if (posted && mounted) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpace.s5,
        0,
        AppSpace.s5,
        AppSpace.s5 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'New announcement',
                style: context.textStyles.titleMedium,
              ),
            ),
            const SizedBox(height: AppSpace.s4),
            LabeledField(
              label: 'Title',
              child: TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(
                    AppConfig.announcementTitleMaxLength,
                  ),
                ],
                decoration: appInputDecoration(
                  context,
                  hintText: 'What is it about?',
                ),
              ),
            ),
            const SizedBox(height: AppSpace.s4),
            LabeledField(
              label: 'Message',
              child: TextField(
                controller: _content,
                minLines: 3,
                maxLines: 8,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(
                    AppConfig.announcementMaxLength,
                  ),
                ],
                decoration: appInputDecoration(
                  context,
                  hintText: 'Members will see this on the club page.',
                ),
              ),
            ),
            // The page's snack bar sits under this sheet, so say what went
            // wrong here too.
            BlocSelector<ClubDetailCubit, ClubDetailState, String?>(
              selector: (state) => state.actionFailure?.message,
              builder: (context, message) {
                if (message == null) {
                  return const SizedBox(height: AppSpace.s5);
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.s3),
                  child: Text(
                    message,
                    style: context.textStyles.bodySmall?.copyWith(
                      color: context.colors.error,
                    ),
                  ),
                );
              },
            ),
            BlocSelector<ClubDetailCubit, ClubDetailState, bool>(
              selector: (state) => state.isPosting,
              builder: (context, isPosting) {
                return PrimaryButton(
                  label: 'Post announcement',
                  isLoading: isPosting,
                  onPressed: _post,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
