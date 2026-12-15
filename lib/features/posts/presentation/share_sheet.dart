import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/analytics/analytics.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/platform/link_sharer.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/chat/domain/chat_repository.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';
import 'package:the_network_app/features/posts/presentation/share_cubit.dart';

/// Opens the Send sheet for [post] (spec F5).
Future<void> showShareSheet(BuildContext context, Post post) {
  final cubit = ShareCubit(
    postId: post.id,
    posts: context.read<PostRepository>(),
    chats: context.read<ChatRepository>(),
    people: context.read<PeopleRepository>(),
    analytics: analyticsOf(context),
  )..load();
  final sharer = context.read<LinkSharer>();
  final router = GoRouter.maybeOf(context);
  return showAppSheet<void>(
    context: context,
    builder: (sheetContext) => BlocProvider.value(
      value: cubit,
      child: ShareSheet(
        post: post,
        onShareLink: () async {
          cubit.sharedOutside('system');
          await sharer.shareLink(postLink(post.id));
        },
        onSent: (message) {
          Navigator.of(sheetContext).pop();
          showAppToast(
            context,
            message,
            undoLabel: 'Open chats',
            onUndo: router == null ? null : () => router.go(Routes.chat),
          );
        },
      ),
    ),
  ).whenComplete(cubit.close);
}

/// Post preview, search, recent chats, note and "Send to N"; with nothing
/// picked, Copy link and the phone's share sheet.
class ShareSheet extends StatefulWidget {
  const ShareSheet({
    super.key,
    required this.post,
    required this.onShareLink,
    required this.onSent,
  });

  final Post post;
  final VoidCallback onShareLink;
  final ValueChanged<String> onSent;

  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> {
  final _search = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send(ShareCubit cubit) async {
    final ok = await cubit.send();
    if (!mounted || !ok) return;
    final state = cubit.state;
    if (state.selected.isEmpty) {
      widget.onSent(state.sentMessage ?? 'Sent');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cubit = context.read<ShareCubit>();
    return AppSheetBody(
      title: 'Send',
      child: BlocBuilder<ShareCubit, ShareState>(
        builder: (context, state) {
          final count = state.selected.length;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Preview(post: widget.post),
              const SizedBox(height: AppSpace.s3),
              TextField(
                key: const Key('share-search'),
                controller: _search,
                onChanged: cubit.search,
                textInputAction: TextInputAction.search,
                decoration: appInputDecoration(
                  context,
                  hintText: 'Search people and groups',
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: AppSpace.s3),
              SizedBox(
                height: 104,
                child: switch (state.status) {
                  ShareStatus.loading => const LoadingView(),
                  ShareStatus.failure => ErrorView(
                    message:
                        state.failure?.message ??
                        "Your chats didn't load. Check your connection and try again.",
                    onRetry: cubit.load,
                  ),
                  ShareStatus.ready =>
                    state.shown.isEmpty
                        ? Center(
                            child: Text(
                              state.query.trim().isEmpty
                                  ? 'No chats yet. Search for someone.'
                                  : 'No one matches.',
                              style: AppText.meta.copyWith(color: t.muted),
                            ),
                          )
                        : ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: state.shown.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: AppSpace.s3),
                            itemBuilder: (context, index) {
                              final target = state.shown[index];
                              return _TargetTile(
                                target: target,
                                index: index,
                                selected: state.isSelected(target),
                                onTap: () => cubit.toggle(target),
                              );
                            },
                          ),
                },
              ),
              if (state.failure != null && state.status == ShareStatus.ready)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s2),
                  child: Text(
                    state.failure!.message,
                    style: AppText.meta.copyWith(color: t.danger),
                  ),
                ),
              const SizedBox(height: AppSpace.s3),
              if (count > 0) ...[
                TextField(
                  key: const Key('share-note'),
                  controller: _note,
                  onChanged: cubit.setNote,
                  maxLength: 500,
                  decoration: appInputDecoration(
                    context,
                    hintText: 'Add a note (optional)',
                  ),
                ),
                AppButton.primary(
                  key: const Key('share-send'),
                  label: 'Send to $count',
                  expand: true,
                  inSheet: true,
                  onPressed: state.sending ? null : () => _send(cubit),
                ),
              ] else
                _AppRow(
                  onCopy: () async {
                    cubit.sharedOutside('copy_link');
                    await Clipboard.setData(
                      ClipboardData(text: postLink(widget.post.id)),
                    );
                    if (context.mounted) showAppToast(context, 'Link copied');
                  },
                  onMore: widget.onShareLink,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(AppSpace.s3),
      decoration: BoxDecoration(
        color: t.sunk,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            post.author.displayName,
            style: AppText.bodyStrong.copyWith(color: t.text),
          ),
          if (post.text.isNotEmpty)
            Text(
              post.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.meta.copyWith(color: t.muted),
            ),
        ],
      ),
    );
  }
}

class _TargetTile extends StatelessWidget {
  const _TargetTile({
    required this.target,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  final ShareTarget target;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      label: target.name,
      excludeSemantics: true,
      child: InkWell(
        key: Key('share-target-${target.key}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  TiltedAvatar(
                    userId: target.avatarSeed ?? target.id,
                    name: target.name,
                    photoUrl: target.photoUrl,
                    tiltIndex: index,
                  ),
                  if (selected)
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: Container(
                        decoration: BoxDecoration(
                          color: t.accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: t.surface, width: 2),
                        ),
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: t.onAccent,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpace.s1),
              Text(
                target.shortName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.meta.copyWith(color: t.text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// With nothing picked: Copy link and the phone's own share sheet. Tiles
/// for single apps need a list of installed apps, which the platform
/// settings don't declare yet (see docs/decisions.md).
class _AppRow extends StatelessWidget {
  const _AppRow({required this.onCopy, required this.onMore});

  final VoidCallback onCopy;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AppButton.quiet(
            key: const Key('share-copy-link'),
            label: 'Copy link',
            icon: Icons.link_rounded,
            inSheet: true,
            onPressed: onCopy,
          ),
        ),
        const SizedBox(width: AppSpace.s3),
        Expanded(
          child: AppButton.quiet(
            key: const Key('share-more'),
            label: 'More',
            icon: Icons.ios_share_rounded,
            inSheet: true,
            onPressed: onMore,
          ),
        ),
      ],
    );
  }
}
