import 'package:cached_network_image/cached_network_image.dart';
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
import 'package:the_network_app/core/widgets/cg/app_row.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/confirm_sheet.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/presentation/chat_thread_cubit.dart';
import 'package:the_network_app/features/chat/presentation/widgets/conversation_avatar.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';
import 'package:the_network_app/features/media/domain/photo_alt.dart';
import 'package:the_network_app/features/media/presentation/photo_alt_field.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/presentation/report_sheet.dart';

/// One conversation (spec F10.3): header, first-conversation card,
/// messages newest at the bottom, typing, and the composer, or Accept and
/// Delete when it's a request to you.
///
/// Expects a [ChatThreadCubit] to be provided above it.
class ChatThreadScreen extends StatelessWidget {
  const ChatThreadScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<ChatThreadCubit, ChatThreadState>(
      listenWhen: (previous, current) =>
          (current.sendFailure != null &&
              previous.sendFailure != current.sendFailure) ||
          (current.status == ChatThreadStatus.loaded &&
              current.failure != null &&
              previous.failure != current.failure) ||
          (current.requestHandled && !previous.requestHandled) ||
          (current.left && !previous.left),
      listener: (context, state) {
        if (state.requestHandled || state.left) {
          Navigator.of(context).maybePop();
          return;
        }
        final failure = state.sendFailure ?? state.failure;
        if (failure != null) showAppToast(context, failure.message);
      },
      child: Scaffold(
        body: SafeArea(
          child: BlocBuilder<ChatThreadCubit, ChatThreadState>(
            builder: (context, state) {
              final cubit = context.read<ChatThreadCubit>();
              final loaded = state.status == ChatThreadStatus.loaded;
              return Column(
                children: [
                  _ThreadHeader(state: state),
                  Divider(height: 1, color: context.tokens.line),
                  Expanded(
                    child: switch (state.status) {
                      ChatThreadStatus.loading => const LoadingView(),
                      ChatThreadStatus.failure => ErrorView(
                        message:
                            state.failure?.message ??
                            "This conversation didn't load. Check your connection and try again.",
                        onRetry: cubit.load,
                      ),
                      ChatThreadStatus.loaded => _MessageList(state: state),
                    },
                  ),
                  if (loaded && state.typing.isNotEmpty)
                    _TypingLine(state: state),
                  if (loaded && state.awaitingMyAnswer)
                    const _RequestAnswerBar()
                  else if (loaded && _sentOneAndWaiting(state))
                    _WaitingBar(name: state.conversation?.title ?? '')
                  else if (loaded) ...[
                    if (state.quote != null) _QuoteBar(post: state.quote!),
                    _Composer(state: state),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Until they accept, you can send one message (spec F10.2).
  static bool _sentOneAndWaiting(ChatThreadState state) =>
      state.waitingForThem &&
      state.messages.any((m) => m.isMine && m.delivery == MessageDelivery.sent);
}

class _ThreadHeader extends StatelessWidget {
  const _ThreadHeader({required this.state});

  final ChatThreadState state;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = context.textStyles;
    final conversation = state.conversation;
    final other = conversation?.otherUser;
    final cubit = context.read<ChatThreadCubit>();

    Widget? details;
    if (conversation != null) {
      final members =
          '${conversation.memberCount} '
          '${conversation.memberCount == 1 ? 'member' : 'members'}';
      final subtitle = conversation.isGroup
          ? members
          : state.waitingForThem
          ? 'Request sent'
          : '@${other?.username ?? ''}';
      final content = Row(
        children: [
          ConversationAvatar(conversation: conversation, radius: 18),
          const SizedBox(width: AppSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    conversation.title,
                    style: text.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  subtitle,
                  style: text.bodySmall?.copyWith(color: t.muted),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      );
      details = other != null
          ? Semantics(
              button: true,
              label:
                  "${other.displayName}. Open ${other.displayName}'s profile",
              excludeSemantics: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.input),
                onTap: () => context.push(Routes.user(other.id)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: kMinInteractiveDimension,
                  ),
                  child: content,
                ),
              ),
            )
          : content;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s1,
        AppSpace.s1,
        AppSpace.s1,
        AppSpace.s1,
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: 'Back',
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(child: details ?? const SizedBox.shrink()),
          if (conversation != null)
            IconButton(
              tooltip: 'More',
              icon: const Icon(Icons.more_horiz_rounded),
              onPressed: () => showAppSheet<void>(
                context: context,
                builder: (sheetContext) => AppSheetBody(
                  title: conversation.title,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (other != null)
                        AppRow(
                          leading: const Icon(Icons.person_outline_rounded),
                          title: const Text('View profile'),
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            context.push(Routes.user(other.id));
                          },
                        ),
                      AppRow(
                        leading: Icon(
                          conversation.muted
                              ? Icons.notifications_active_outlined
                              : Icons.notifications_off_outlined,
                        ),
                        title: Text(conversation.muted ? 'Unmute' : 'Mute'),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          cubit.setMuted(muted: !conversation.muted);
                        },
                      ),
                      AppRow(
                        key: const Key('chat-report'),
                        leading: const Icon(Icons.flag_outlined),
                        title: Text(
                          other != null
                              ? 'Report ${other.displayName}'
                              : 'Report this group',
                        ),
                        onTap: () async {
                          Navigator.of(sheetContext).pop();
                          final receipt = await showReportSheet(
                            context,
                            target: other != null
                                ? ReportTarget.user
                                : ReportTarget.group,
                            targetId:
                                other?.id ??
                                conversation.groupId ??
                                conversation.id,
                            ownerUsername: other?.username,
                          );
                          if (receipt?.blocked ?? false) cubit.markBlocked();
                        },
                      ),
                      if (other != null)
                        AppRow(
                          leading: Icon(Icons.block_rounded, color: t.danger),
                          title: Text(
                            'Block ${other.displayName}',
                            style: TextStyle(color: t.danger),
                          ),
                          onTap: () async {
                            Navigator.of(sheetContext).pop();
                            final sure = await _confirmBlock(
                              context,
                              other.displayName,
                            );
                            if (sure) await cubit.blockOther();
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<bool> _confirmBlock(BuildContext context, String name) async {
    final result = await showConfirmSheet(
      context,
      title: 'Block $name?',
      message:
          "They won't be able to find you, see your posts or message you. "
          "They aren't told.",
      confirmLabel: 'Block',
      destructive: true,
    );
    return result;
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({required this.state});

  final ChatThreadState state;

  @override
  Widget build(BuildContext context) {
    final conversation = state.conversation;
    final messages = state.messages;
    if (conversation == null) return const SizedBox.shrink();
    final first = state.firstContext;
    final showFirst =
        first != null && !messages.any((m) => m.isMine && !m.isSystem);

    final header = <Widget>[
      if (state.olderCursor != null)
        Center(
          child: AppButton.ghost(
            label: state.loadingOlder ? 'Loading…' : 'Load earlier messages',
            onPressed: state.loadingOlder
                ? null
                : context.read<ChatThreadCubit>().loadOlder,
          ),
        ),
      if (showFirst) _FirstContextCard(context: first),
      if (messages.isEmpty && !showFirst)
        Padding(
          padding: const EdgeInsets.all(AppSpace.s4),
          child: Text(
            conversation.isGroup
                ? 'Be the first to say hi to ${conversation.title}.'
                : 'Say hi to ${conversation.title}.',
            textAlign: TextAlign.center,
            style: context.textStyles.bodyMedium?.copyWith(
              color: context.tokens.muted,
            ),
          ),
        ),
    ];

    // Built from the bottom, so the newest message is in view on open and
    // the list stays put when the keyboard opens.
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s4,
        vertical: AppSpace.s3,
      ),
      itemCount: messages.length + header.length,
      itemBuilder: (context, reversedIndex) {
        if (reversedIndex >= messages.length) {
          // Header items sit above the oldest message.
          return header[header.length - 1 - (reversedIndex - messages.length)];
        }
        final index = messages.length - 1 - reversedIndex;
        final message = messages[index];
        if (message.isSystem) return _SystemMessage(message: message);
        final previous = index > 0 ? messages[index - 1] : null;
        final next = index < messages.length - 1 ? messages[index + 1] : null;
        final startsRun =
            previous == null ||
            previous.isSystem ||
            previous.sender?.id != message.sender?.id;
        final endsRun =
            next == null ||
            next.isSystem ||
            next.sender?.id != message.sender?.id ||
            next.sentAt.difference(message.sentAt).inMinutes >= 10;
        return _MessageBubble(
          key: ValueKey(message.clientId ?? message.id),
          message: message,
          showSender: conversation.isGroup && !message.isMine && startsRun,
          showTime: endsRun,
        );
      },
    );
  }
}

/// "You and Maria" with why you might know each other (spec F10.3).
class _FirstContextCard extends StatelessWidget {
  const _FirstContextCard({required this.context});

  final FirstContext context;

  @override
  Widget build(BuildContext buildContext) {
    final t = buildContext.tokens;
    final text = buildContext.textStyles;
    final c = context;
    return Container(
      key: const Key('first-context'),
      margin: const EdgeInsets.only(bottom: AppSpace.s4),
      padding: const EdgeInsets.all(AppSpace.s4),
      decoration: BoxDecoration(
        color: t.accentSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('You and ${c.firstName}', style: text.titleSmall),
          for (final reason in c.reasons)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s1),
              child: Row(
                children: [
                  Icon(Icons.people_alt_outlined, size: 16, color: t.text),
                  const SizedBox(width: AppSpace.s2),
                  Expanded(child: Text(reason, style: text.bodyMedium)),
                ],
              ),
            ),
          if (c.arrivesAsRequest) ...[
            const SizedBox(height: AppSpace.s2),
            Text(
              'Your first message arrives as a request. ${c.firstName} '
              'decides whether to reply.',
              style: text.bodySmall?.copyWith(color: t.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _SystemMessage extends StatelessWidget {
  const _SystemMessage({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s3,
            vertical: AppSpace.s1,
          ),
          decoration: ShapeDecoration(
            color: t.accentSoft,
            shape: const StadiumBorder(),
          ),
          child: Text(
            message.text,
            textAlign: TextAlign.center,
            style: context.textStyles.labelMedium?.copyWith(color: t.text),
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    super.key,
    required this.message,
    required this.showSender,
    required this.showTime,
  });

  final ChatMessage message;
  final bool showSender;
  final bool showTime;

  Future<void> _onFailedTap(BuildContext context) {
    final cubit = context.read<ChatThreadCubit>();
    return showAppSheet<void>(
      context: context,
      builder: (sheetContext) => AppSheetBody(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppRow(
              leading: const Icon(Icons.refresh_rounded),
              title: const Text('Send again'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                cubit.retry(message.id);
              },
            ),
            AppRow(
              leading: const Icon(Icons.delete_outline_rounded),
              title: const Text('Delete message'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                cubit.discard(message.id);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onLongPress(BuildContext context) {
    final cubit = context.read<ChatThreadCubit>();
    return showAppSheet<void>(
      context: context,
      builder: (sheetContext) => AppSheetBody(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message.text.isNotEmpty)
              AppRow(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copy'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  Clipboard.setData(ClipboardData(text: message.text));
                },
              ),
            if (!message.isMine && message.sender != null)
              AppRow(
                key: const Key('message-report'),
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Report'),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final direct = !(cubit.state.conversation?.isGroup ?? true);
                  final receipt = await showReportSheet(
                    context,
                    target: ReportTarget.message,
                    targetId: message.id,
                    ownerUsername: message.sender!.username,
                  );
                  // In a direct chat, blocking them closes it.
                  if ((receipt?.blocked ?? false) && direct) {
                    cubit.markBlocked();
                  }
                },
              ),
            if (message.isMine)
              AppRow(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Delete for everyone'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  cubit.deleteMessage(message.id);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = context.textStyles;
    final mine = message.isMine;
    final failed = message.delivery == MessageDelivery.failed;
    final sending = message.delivery == MessageDelivery.sending;
    final muted = text.labelSmall?.copyWith(color: t.muted);
    final fg = mine ? t.onAccent : t.text;

    final String? status;
    if (failed) {
      status = 'Not sent. Tap to try again.';
    } else if (sending) {
      status = 'Sending…';
    } else if (showTime) {
      // Delivered state only; no read receipts in the pilot (spec F10.3).
      status = formatClockTime(message.sentAt);
    } else {
      status = null;
    }

    final Widget content;
    if (message.deleted) {
      content = Text(
        'Message deleted',
        style: text.bodyMedium?.copyWith(
          color: fg.withValues(alpha: 0.8),
          fontStyle: FontStyle.italic,
        ),
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (message.type == MessageType.photo)
            _Photo(
              url: message.photoUrl,
              label: photoLabel(
                message.photoAlt,
                message.sender?.displayName ?? 'someone',
              ),
            ),
          if (message.type == MessageType.postShare)
            _SharedPostCard(post: message.post),
          if (message.text.isNotEmpty) ...[
            if (message.type != MessageType.text)
              const SizedBox(height: AppSpace.s1),
            Text(message.text, style: text.bodyMedium?.copyWith(color: fg)),
          ],
        ],
      );
    }

    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.75,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s3,
        vertical: AppSpace.s2,
      ),
      decoration: BoxDecoration(
        color: mine ? t.accent : t.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: failed
            ? Border.all(color: t.danger)
            : mine
            ? null
            : Border.all(color: t.line),
      ),
      child: content,
    );

    final senderName = message.sender?.displayName ?? '';
    final description = switch (message.type) {
      _ when message.deleted => 'Message deleted',
      MessageType.photo => 'Photo. ${message.text}',
      MessageType.postShare => 'Shared post. ${message.post?.text ?? ''}',
      _ => message.text,
    };
    return Padding(
      padding: EdgeInsets.only(top: showSender ? AppSpace.s3 : 2),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (showSender)
            Padding(
              padding: const EdgeInsets.only(left: AppSpace.s3, bottom: 2),
              child: Text(senderName, style: muted),
            ),
          Semantics(
            label: [
              if (mine) 'You' else senderName,
              description,
              if (status != null) status,
            ].join('. '),
            button: failed,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: failed ? () => _onFailedTap(context) : null,
              onLongPress: failed || sending || message.deleted
                  ? null
                  : () => _onLongPress(context),
              child: Opacity(
                opacity: failed || sending ? 0.7 : 1,
                child: bubble,
              ),
            ),
          ),
          if (status != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.s2,
                2,
                AppSpace.s2,
                AppSpace.s2,
              ),
              child: Text(
                status,
                style: failed ? muted?.copyWith(color: t.danger) : muted,
              ),
            ),
        ],
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.url, required this.label});

  final String? url;

  /// What a screen reader says: the description, or who shared it.
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final placeholder = Container(
      width: 200,
      height: 150,
      color: t.sunk,
      alignment: Alignment.center,
      child: Icon(Icons.photo_outlined, color: t.muted),
    );
    final url = this.url;
    return Semantics(
      image: true,
      label: label,
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: url == null
            ? placeholder
            : CachedNetworkImage(
                imageUrl: url,
                width: 220,
                fit: BoxFit.cover,
                placeholder: (_, _) => placeholder,
                errorWidget: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}

/// A post shared into a chat, as a mini card (spec F10.3).
class _SharedPostCard extends StatelessWidget {
  const _SharedPostCard({required this.post});

  final SharedPost? post;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = context.textStyles;
    final post = this.post;
    final unavailable = post == null || post.unavailable;
    return Container(
      width: 220,
      padding: const EdgeInsets.all(AppSpace.s3),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: t.line),
      ),
      child: unavailable
          ? Text(
              "This post isn't available.",
              style: text.bodySmall?.copyWith(color: t.muted),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (post.author != null)
                  Text(post.author!.displayName, style: text.labelLarge),
                if (post.photoUrl != null) ...[
                  const SizedBox(height: AppSpace.s1),
                  _Photo(
                    url: post.photoUrl,
                    label: photoLabel(
                      null,
                      post.author?.displayName ?? 'someone',
                    ),
                  ),
                ],
                const SizedBox(height: AppSpace.s1),
                Text(
                  post.text,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: t.text),
                ),
              ],
            ),
    );
  }
}

/// The post you're replying to, above the composer, with a way to drop it.
class _QuoteBar extends StatelessWidget {
  const _QuoteBar({required this.post});

  final SharedPost post;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = context.textStyles;
    return Container(
      key: const Key('chat-quote'),
      margin: const EdgeInsets.fromLTRB(
        AppSpace.s4,
        AppSpace.s2,
        AppSpace.s4,
        0,
      ),
      padding: const EdgeInsets.only(left: AppSpace.s3),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border(left: BorderSide(color: t.accent, width: 3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post.author == null
                      ? 'Replying to a post'
                      : 'Replying to ${post.author!.displayName}',
                  style: text.labelMedium?.copyWith(color: t.muted),
                ),
                Text(
                  post.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: t.text),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove quote',
            onPressed: context.read<ChatThreadCubit>().clearQuote,
            icon: Icon(Icons.close_rounded, color: t.muted),
          ),
        ],
      ),
    );
  }
}

class _TypingLine extends StatelessWidget {
  const _TypingLine({required this.state});

  final ChatThreadState state;

  @override
  Widget build(BuildContext context) {
    final names = <String>{
      for (final id in state.typing)
        for (final m in state.messages)
          if (m.sender?.id == id) m.sender!.displayName.split(' ').first,
    };
    final conversation = state.conversation;
    final who = names.isNotEmpty
        ? names.join(', ')
        : conversation != null && !conversation.isGroup
        ? conversation.title.split(' ').first
        : 'Someone';
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.s4,
          0,
          AppSpace.s4,
          AppSpace.s1,
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '$who ${names.length > 1 ? 'are' : 'is'} typing…',
            key: const Key('typing'),
            style: context.textStyles.labelMedium?.copyWith(
              color: context.tokens.muted,
            ),
          ),
        ),
      ),
    );
  }
}

/// A request to you: read it, then Accept or Delete (spec F10.2).
class _RequestAnswerBar extends StatelessWidget {
  const _RequestAnswerBar();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ChatThreadCubit>();
    final t = context.tokens;
    return Material(
      color: t.surface,
      shape: Border(top: BorderSide(color: t.line)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "They can't see whether you've read this until you accept.",
              textAlign: TextAlign.center,
              style: context.textStyles.bodySmall?.copyWith(color: t.muted),
            ),
            const SizedBox(height: AppSpace.s3),
            AppButtonPair(
              quiet: AppButton.quiet(
                label: 'Delete',
                onPressed: cubit.deleteRequest,
              ),
              primary: AppButton.primary(
                label: 'Accept',
                onPressed: cubit.acceptRequest,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WaitingBar extends StatelessWidget {
  const _WaitingBar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final first = name.split(' ').first;
    return Material(
      color: t.sunk,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s4),
        child: Text(
          'Request sent. You can send more once $first accepts.',
          key: const Key('request-waiting'),
          textAlign: TextAlign.center,
          style: context.textStyles.bodyMedium?.copyWith(color: t.muted),
        ),
      ),
    );
  }
}

/// The text box, photo button and send button.
class _Composer extends StatefulWidget {
  const _Composer({required this.state});

  final ChatThreadState state;

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    context.read<ChatThreadCubit>().send(text);
    _controller.clear();
  }

  Future<void> _photo() async {
    final cubit = context.read<ChatThreadCubit>();
    final picker = context.read<PhotoPicker>();
    final bytes = await picker.pickPhoto();
    if (bytes == null || !mounted) return;
    final alt = await showPhotoSendSheet(context, bytes);
    if (alt == null || !mounted) return;
    await cubit.sendPhoto(bytes, caption: _controller.text, alt: alt);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final conversation = widget.state.conversation;
    final hint = conversation == null || conversation.isGroup
        ? 'Message'
        : 'Message ${conversation.title.split(' ').first}';

    final state = widget.state;
    final iveSent = state.messages.any((m) => m.isMine && !m.isSystem);
    return Material(
      color: t.surface,
      shape: Border(top: BorderSide(color: t.line)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.s1,
          AppSpace.s2,
          AppSpace.s2,
          AppSpace.s2,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hidden once you type or send (spec F10.3).
            if (state.openers.isNotEmpty && !iveSent)
              ValueListenableBuilder(
                valueListenable: _controller,
                builder: (context, value, _) => value.text.isNotEmpty
                    ? const SizedBox.shrink()
                    : _Openers(
                        openers: state.openers,
                        onPick: (text) {
                          _controller
                            ..text = text
                            ..selection = TextSelection.collapsed(
                              offset: text.length,
                            );
                        },
                      ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  onPressed: _photo,
                  tooltip: 'Send a photo',
                  icon: Icon(Icons.photo_outlined, color: t.muted),
                ),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => context.read<ChatThreadCubit>().typing(),
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(
                        AppConfig.chatMessageMaxLength,
                      ),
                    ],
                    decoration: appInputDecoration(context, hintText: hint),
                  ),
                ),
                const SizedBox(width: AppSpace.s1),
                ValueListenableBuilder(
                  valueListenable: _controller,
                  builder: (context, value, _) {
                    return IconButton.filled(
                      onPressed: value.text.trim().isEmpty ? null : _send,
                      tooltip: 'Send',
                      icon: const Icon(Icons.arrow_upward_rounded),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "Not sure how to start? Compass suggests" (spec F10.3).
class _Openers extends StatelessWidget {
  const _Openers({required this.openers, required this.onPick});

  final List<String> openers;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      key: const Key('chat-openers'),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s3,
        0,
        AppSpace.s2,
        AppSpace.s2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_outlined, size: 14, color: t.accent),
              const SizedBox(width: AppSpace.s1),
              Text(
                'Not sure how to start? Compass suggests',
                style: context.textStyles.bodySmall?.copyWith(color: t.muted),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s1),
          for (final (i, opener) in openers.indexed)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s1),
              child: SheetOption(
                key: Key('opener-$i'),
                label: opener,
                selected: false,
                onTap: () => onPick(opener),
              ),
            ),
        ],
      ),
    );
  }
}
