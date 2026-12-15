import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/empty_state.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/presentation/requests_cubit.dart';

/// Message requests (spec F10.2): who, why you might know them, their
/// message, and Accept or Delete.
///
/// Expects a [RequestsCubit] to be provided above it.
class RequestsScreen extends StatelessWidget {
  const RequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const ScreenHeader(title: 'Message requests'),
      body: BlocConsumer<RequestsCubit, RequestsState>(
        listenWhen: (previous, current) =>
            current.actionFailure != null &&
            previous.actionFailure != current.actionFailure,
        listener: (context, state) =>
            showAppToast(context, state.actionFailure!.message),
        builder: (context, state) {
          final cubit = context.read<RequestsCubit>();
          switch (state.status) {
            case RequestsStatus.loading:
              return const LoadingView();
            case RequestsStatus.failure:
              return ErrorView(
                message:
                    state.failure?.message ??
                    "Your requests didn't load. Check your connection and try again.",
                onRetry: cubit.load,
              );
            case RequestsStatus.loaded:
              if (state.items.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(AppSpace.s4),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: EmptyState(
                      message:
                          'No requests. When someone you don\'t follow '
                          'messages you first, it waits here.',
                    ),
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: cubit.load,
                child: ListView.separated(
                  padding: const EdgeInsets.all(AppSpace.s4),
                  itemCount: state.items.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpace.s4),
                  itemBuilder: (context, index) =>
                      _RequestCard(request: state.items[index]),
                ),
              );
          }
        },
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request});

  final MessageRequest request;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = context.textStyles;
    final cubit = context.read<RequestsCubit>();
    final sender = request.sender;
    final context0 = request.sharedContext;
    return Container(
      key: ValueKey('request-${request.id}'),
      padding: const EdgeInsets.all(AppSpace.s4),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: t.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => context.push(Routes.user(sender.id)),
            child: Row(
              children: [
                TiltedAvatar(
                  userId: sender.id,
                  name: sender.displayName,
                  photoUrl: sender.photoUrl,
                  size: 42,
                ),
                const SizedBox(width: AppSpace.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(sender.displayName, style: text.titleSmall),
                      Text(
                        [
                          if (request.programme.isNotEmpty) request.programme,
                          formatRelativeTime(
                            request.sentAt,
                            now: DateTime.now(),
                          ),
                        ].join(' · '),
                        style: text.bodySmall?.copyWith(color: t.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (context0.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s3),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpace.s3),
              decoration: BoxDecoration(
                color: t.accentSoft,
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (request.fromIntro)
                    Text(
                      'From today\'s intros',
                      style: text.labelMedium?.copyWith(color: t.accent),
                    ),
                  for (final reason
                      in request.fromIntro ? context0 : context0.take(1))
                    Text(reason, style: text.bodyMedium),
                ],
              ),
            ),
          ],
          if (request.message.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s3),
            Text(request.message, style: text.bodyLarge),
          ],
          const SizedBox(height: AppSpace.s4),
          AppButtonPair(
            quiet: AppButton.quiet(
              label: 'Delete',
              onPressed: () => cubit.delete(request.id),
            ),
            primary: AppButton.primary(
              label: 'Accept',
              onPressed: () async {
                final id = await cubit.accept(request.id);
                if (id != null && context.mounted) {
                  await context.push(Routes.conversation(id));
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
