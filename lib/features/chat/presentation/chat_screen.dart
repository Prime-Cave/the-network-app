import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/app_logo.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_row.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/empty_state.dart';
import 'package:the_network_app/core/widgets/cg/segmented_tabs.dart';
import 'package:the_network_app/core/widgets/cg/streak_chip.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/presentation/chat_list_cubit.dart';
import 'package:the_network_app/features/chat/presentation/widgets/conversation_avatar.dart';
import 'package:the_network_app/features/compass/presentation/compass_screen.dart';

/// The Chat tab (spec F10.1): Favourites · Chats · Archived · Groups.
///
/// Expects a [ChatListCubit] to be provided above it.
class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: BlocConsumer<ChatListCubit, ChatListState>(
          listenWhen: (previous, current) =>
              (current.refreshFailure != null &&
                  previous.refreshFailure != current.refreshFailure) ||
              (current.actionFailure != null &&
                  previous.actionFailure != current.actionFailure),
          listener: (context, state) {
            final failure = state.actionFailure ?? state.refreshFailure;
            if (failure != null) showAppToast(context, failure.message);
          },
          builder: (context, state) {
            final cubit = context.read<ChatListCubit>();
            return Column(
              children: [
                const _ChatTitle(),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.s4,
                    vertical: AppSpace.s2,
                  ),
                  child: SegmentedTabs(
                    labels: [for (final tab in ChatTab.values) tab.label],
                    selected: state.tab.index,
                    unread: {
                      for (final tab in state.unreadTabs)
                        if (tab != state.tab) tab.index,
                    },
                    onChanged: (index) =>
                        cubit.selectTab(ChatTab.values[index]),
                  ),
                ),
                Expanded(child: _Body(state: state)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ChatTitle extends StatelessWidget {
  const _ChatTitle();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s4,
        AppSpace.s3,
        AppSpace.s4,
        AppSpace.s2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              label: 'Chat',
              excludeSemantics: true,
              child: Row(
                children: [
                  const AppLogo(size: 28),
                  const SizedBox(width: AppSpace.s2),
                  Flexible(
                    child: Text(
                      'Chat',
                      style: context.textStyles.titleLarge,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // A quiet way to Compass; it's never pinned in the list (F10.1).
          if (compassEnabledOf(context))
            AppButton.ghost(
              key: const Key('chat-compass'),
              icon: Icons.auto_awesome_outlined,
              label: 'Compass',
              onPressed: () => context.push(Routes.compass),
            ),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.state});

  final ChatListState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ChatListCubit>();
    switch (state.status) {
      case ChatListStatus.loading:
        return const LoadingView();
      case ChatListStatus.failure:
        return ErrorView(
          message:
              state.failure?.message ??
              "Your chats didn't load. Check your connection and try again.",
          onRetry: cubit.load,
        );
      case ChatListStatus.loaded:
        final now = DateTime.now();
        final children = switch (state.tab) {
          ChatTab.favourites => _rows(
            state.visible,
            now,
            empty: const EmptyState(
              message:
                  'Favourite the people and groups you talk to most. Tap ••• '
                  'on a chat to add them.',
            ),
          ),
          ChatTab.chats => [
            if (state.requestCount > 0) _RequestsRow(count: state.requestCount),
            ..._rows(
              state.visible,
              now,
              empty: EmptyState(
                message:
                    "No chats yet. Say hi to today's people, or find someone "
                    "you've seen around.",
                actionLabel: 'Meet people',
                onAction: () => context.go(Routes.people),
              ),
            ),
            const _StreaksExplainer(),
          ],
          ChatTab.archived => _rows(
            state.visible,
            now,
            empty: const EmptyState(
              message:
                  'Archived chats rest here. Swipe a chat left to archive '
                  'it.',
            ),
          ),
          ChatTab.groups => [
            const _CreateGroupRow(),
            for (final entry in state.groupSections.entries) ...[
              _SectionHeading(
                entry.key == GroupKind.country
                    ? '${entry.key.section} · you can be in one'
                    : entry.key.section,
              ),
              ..._rows(entry.value, now),
            ],
            if (state.groupSections.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AppSpace.s4),
                child: EmptyState(
                  message:
                      'Your class and country groups show up here, with any '
                      'club you join.',
                ),
              ),
          ],
        };
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: ListView(
            key: PageStorageKey(state.tab),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 120),
            children: children,
          ),
        );
    }
  }

  List<Widget> _rows(
    List<Conversation> conversations,
    DateTime now, {
    Widget? empty,
  }) {
    if (conversations.isEmpty && empty != null) {
      return [
        Padding(padding: const EdgeInsets.all(AppSpace.s4), child: empty),
      ];
    }
    return [
      for (final conversation in conversations)
        ConversationRow(
          key: ValueKey(conversation.id),
          conversation: conversation,
          now: now,
        ),
    ];
  }
}

/// Favourite, archive or mute with a toast that can undo it (spec F10.1).
Future<void> applyConversationAction(
  BuildContext context,
  Conversation conversation,
  ConversationAction action,
) async {
  final cubit = context.read<ChatListCubit>();
  final name = conversation.title;
  switch (action) {
    case ConversationAction.favourite:
    case ConversationAction.unfavourite:
      final on = action == ConversationAction.favourite;
      showAppToast(
        context,
        on ? '$name added to Favourites' : '$name removed from Favourites',
        onUndo: () => cubit.setFavourite(conversation.id, favourite: !on),
      );
      await cubit.setFavourite(conversation.id, favourite: on);
    case ConversationAction.archive:
    case ConversationAction.unarchive:
      final on = action == ConversationAction.archive;
      showAppToast(
        context,
        on ? '$name archived' : '$name moved out of Archived',
        onUndo: () => cubit.setArchived(conversation.id, archived: !on),
      );
      await cubit.setArchived(conversation.id, archived: on);
    case ConversationAction.mute:
    case ConversationAction.unmute:
      final on = action == ConversationAction.mute;
      showAppToast(
        context,
        on ? '$name muted' : '$name unmuted',
        onUndo: () => cubit.setMuted(conversation.id, muted: !on),
      );
      await cubit.setMuted(conversation.id, muted: on);
  }
}

enum ConversationAction {
  favourite('Favourite', Icons.star_outline_rounded),
  unfavourite('Remove from favourites', Icons.star_rounded),
  archive('Archive', Icons.archive_outlined),
  unarchive('Unarchive', Icons.unarchive_outlined),
  mute('Mute', Icons.notifications_off_outlined),
  unmute('Unmute', Icons.notifications_active_outlined);

  const ConversationAction(this.label, this.icon);

  final String label;
  final IconData icon;

  static List<ConversationAction> forConversation(Conversation c) => [
    if (c.favourite) unfavourite else favourite,
    if (c.archived) unarchive else archive,
    if (c.muted) unmute else mute,
  ];
}

Future<void> _showActions(BuildContext context, Conversation conversation) {
  return showAppSheet<void>(
    context: context,
    builder: (sheetContext) => AppSheetBody(
      title: conversation.title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final action in ConversationAction.forConversation(conversation))
            AppRow(
              leading: Icon(action.icon),
              title: Text(action.label),
              onTap: () {
                Navigator.of(sheetContext).pop();
                applyConversationAction(context, conversation, action);
              },
            ),
        ],
      ),
    ),
  );
}

/// One conversation in a list: tilted avatar, name, time, preview, streak,
/// unread dot. Tap opens it; ••• or long-press for actions; swipe left to
/// archive (or, in Archived, to unarchive).
class ConversationRow extends StatelessWidget {
  const ConversationRow({
    super.key,
    required this.conversation,
    required this.now,
  });

  final Conversation conversation;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = context.textStyles;
    final c = conversation;
    final unread = c.unread && !c.muted;
    final time = formatChatTime(c.updatedAt, now: now);
    final preview = c.requestSent
        ? 'Request sent'
        : c.preview ?? (c.isGroup ? 'Be the first to say hi.' : '');
    final streak = c.streak;
    final swipeAction = c.archived
        ? ConversationAction.unarchive
        : ConversationAction.archive;

    final row = InkWell(
      onTap: () => context.push(Routes.conversation(c.id)),
      onLongPress: () => _showActions(context, c),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.s4,
          AppSpace.s2,
          AppSpace.s1,
          AppSpace.s2,
        ),
        child: Row(
          children: [
            if (c.isGroup)
              ConversationAvatar(conversation: c, radius: 25)
            else
              TiltedAvatar(
                userId: c.otherUser?.id ?? c.id,
                name: c.title,
                photoUrl: c.otherUser?.photoUrl,
              ),
            const SizedBox(width: AppSpace.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.bodyStrong.copyWith(color: t.text),
                        ),
                      ),
                      if (c.muted)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Icon(
                            Icons.notifications_off_outlined,
                            size: 14,
                            color: t.muted,
                          ),
                        ),
                      const SizedBox(width: AppSpace.s2),
                      Text(
                        time,
                        style: text.labelSmall?.copyWith(
                          color: unread ? t.accent : t.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          // Unread: strong and in text colour; read: muted.
                          style: unread
                              ? AppText.bodyStrong.copyWith(color: t.text)
                              : AppText.body.copyWith(color: t.muted),
                        ),
                      ),
                      if (streak != null && !c.isGroup) ...[
                        const SizedBox(width: AppSpace.s1),
                        if (streak.paused)
                          const StreakChip.paused()
                        else
                          StreakChip(weeks: streak.weeks),
                      ],
                      if (c.mentioned) ...[
                        const SizedBox(width: AppSpace.s1),
                        _MentionBadge(),
                      ],
                      if (unread) ...[
                        const SizedBox(width: AppSpace.s2),
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: t.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => _showActions(context, c),
              tooltip: 'Actions for ${c.title}',
              icon: Icon(Icons.more_horiz_rounded, color: t.muted),
            ),
          ],
        ),
      ),
    );

    return Semantics(
      label: [
        c.title,
        if (unread) 'unread',
        if (c.mentioned) 'you were mentioned',
        if (c.muted) 'muted',
        preview,
        if (streak != null && !c.isGroup)
          streak.paused ? 'streak paused' : 'streak ${streak.weeks} weeks',
        time,
      ].where((part) => part.isNotEmpty).join(', '),
      customSemanticsActions: {
        for (final action in ConversationAction.forConversation(c))
          CustomSemanticsAction(label: action.label): () =>
              applyConversationAction(context, c, action),
      },
      child: Dismissible(
        key: ValueKey('swipe-${c.id}'),
        direction: DismissDirection.endToStart,
        background: Container(
          color: t.sunk,
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(swipeAction.icon, color: t.text),
              const SizedBox(width: AppSpace.s1),
              Text(swipeAction.label, style: text.labelLarge),
            ],
          ),
        ),
        onDismissed: (_) => applyConversationAction(context, c, swipeAction),
        child: row,
      ),
    );
  }
}

class _MentionBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle),
      child: Text(
        '@',
        style: context.textStyles.labelSmall?.copyWith(color: t.onAccent),
      ),
    );
  }
}

class _RequestsRow extends StatelessWidget {
  const _RequestsRow({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = context.textStyles;
    return Semantics(
      button: true,
      label: 'Message requests, $count new',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => context.push(Routes.messageRequests),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s4,
            vertical: AppSpace.s3,
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: t.accentSoft,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                ),
                child: Icon(Icons.mark_email_unread_outlined, color: t.text),
              ),
              const SizedBox(width: AppSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Message requests', style: text.titleSmall),
                    Text(
                      'New people',
                      style: text.bodyMedium?.copyWith(color: t.muted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: ShapeDecoration(
                  color: t.accent,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  '$count',
                  style: text.labelMedium?.copyWith(color: t.onAccent),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: t.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// "How streaks work" (spec F11), folded away at the bottom of Chats.
class _StreaksExplainer extends StatelessWidget {
  const _StreaksExplainer();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = context.textStyles.bodyMedium?.copyWith(color: t.muted);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s3),
      child: ExpansionTile(
        key: const Key('streaks-explainer'),
        title: Text('How streaks work', style: context.textStyles.titleSmall),
        childrenPadding: const EdgeInsets.fromLTRB(
          AppSpace.s4,
          0,
          AppSpace.s4,
          AppSpace.s4,
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'A week counts when you both send at least one message in your '
            'chat, Monday to Sunday.',
            style: style,
          ),
          const SizedBox(height: AppSpace.s1),
          Text(
            'Miss a week and the streak pauses. Miss two in a row and it '
            'ends. No countdowns, no reminders.',
            style: style,
          ),
          const SizedBox(height: AppSpace.s1),
          Text(
            'Only the two of you see it. Turn streaks off in Settings → '
            'Privacy.',
            style: style,
          ),
        ],
      ),
    );
  }
}

class _CreateGroupRow extends StatelessWidget {
  const _CreateGroupRow();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppRow(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
      leading: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: t.sunk,
          borderRadius: BorderRadius.circular(AppRadius.input),
        ),
        child: Icon(Icons.group_add_outlined, color: t.text),
      ),
      title: Text('Create a group', style: context.textStyles.titleSmall),
      onTap: () => context.push(Routes.newGroup),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.s4,
          AppSpace.s4,
          AppSpace.s4,
          AppSpace.s1,
        ),
        child: Text(
          label,
          style: context.textStyles.labelLarge?.copyWith(
            color: context.tokens.muted,
          ),
        ),
      ),
    );
  }
}
