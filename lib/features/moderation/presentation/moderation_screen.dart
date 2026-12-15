import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/cg/app_row.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/segmented_tabs.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/feedback/presentation/feedback_sheet.dart';
import 'package:the_network_app/features/moderation/domain/moderation.dart';
import 'package:the_network_app/features/moderation/presentation/moderation_cubits.dart';

/// The moderation home for moderators and admins (spec F13.3, F14):
/// the report queue, the feedback inbox, and review times.
class ModerationScreen extends StatefulWidget {
  const ModerationScreen({super.key, this.now});

  final DateTime? now;

  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Moderation'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
              child: SegmentedTabs(
                key: const Key('moderation-tabs'),
                labels: const ['Reports', 'Feedback', 'Review times'],
                selected: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
            ),
            const SizedBox(height: AppSpace.s3),
            Expanded(
              child: IndexedStack(
                index: _tab,
                children: [
                  _QueueTab(now: widget.now),
                  _InboxTab(now: widget.now),
                  const _StatsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ queue

class _QueueTab extends StatelessWidget {
  const _QueueTab({this.now});

  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<QueueCubit>();
    return BlocBuilder<QueueCubit, QueueState>(
      builder: (context, state) {
        final Widget body;
        if (state.status == LoadStatus.loading && state.items.isEmpty) {
          body = const LoadingView();
        } else if (state.status == LoadStatus.failure) {
          body = ErrorView(
            message:
                state.failure?.message ??
                "Reports didn't load. Check your connection and try again.",
            onRetry: cubit.load,
          );
        } else if (state.items.isEmpty) {
          body = EmptyView(
            icon: Icons.verified_user_outlined,
            message: state.closed
                ? 'Nothing handled yet.'
                : 'No open reports. All clear.',
          );
        } else {
          body = RefreshIndicator(
            onRefresh: cubit.load,
            child: NotificationListener<ScrollEndNotification>(
              onNotification: (n) {
                if (n.metrics.extentAfter < 400) cubit.loadMore();
                return false;
              },
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.s4,
                  0,
                  AppSpace.s4,
                  AppSpace.s5,
                ),
                itemCount: state.items.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpace.s3),
                itemBuilder: (context, i) => QueuedReportCard(
                  report: state.items[i],
                  now: now ?? DateTime.now(),
                  onTap: () async {
                    await context.push(
                      Routes.moderationReport(state.items[i].id),
                    );
                    await cubit.load();
                  },
                ),
              ),
            ),
          );
        }
        return Column(
          children: [
            ChoiceChipRow(
              key: const Key('queue-filter'),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
              labels: const ['Open', 'Handled'],
              selected: state.closed ? 1 : 0,
              onSelected: (i) => cubit.showClosed(closed: i == 1),
            ),
            const SizedBox(height: AppSpace.s3),
            Expanded(child: body),
          ],
        );
      },
    );
  }
}

/// One report in the queue.
class QueuedReportCard extends StatelessWidget {
  const QueuedReportCard({
    super.key,
    required this.report,
    required this.now,
    this.onTap,
  });

  final QueuedReport report;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final owner = report.owner;
    final urgent = report.priority == 0;
    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(AppRadius.tile),
      child: InkWell(
        key: Key('queue-${report.id}'),
        borderRadius: BorderRadius.circular(AppRadius.tile),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpace.s4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: urgent ? t.danger : t.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      report.reason.label,
                      style: AppText.bodyStrong.copyWith(
                        color: urgent ? t.danger : t.text,
                      ),
                    ),
                  ),
                  if (report.targetReportCount > 1)
                    Tag(label: '${report.targetReportCount} reports'),
                ],
              ),
              const SizedBox(height: AppSpace.s1),
              Text(
                [
                  'A ${report.targetType.replaceAll('_', ' ')}',
                  if (owner != null) 'by @${owner.username}',
                  formatRelativeTime(report.createdAt, now: now),
                  if (report.state != ReportState.open) report.state.label,
                ].join(' · '),
                style: AppText.meta.copyWith(color: t.muted),
              ),
              if (report.preview != null && report.preview!.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s2),
                Text(
                  report.preview!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(color: t.text),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ inbox

class _InboxTab extends StatelessWidget {
  const _InboxTab({this.now});

  final DateTime? now;

  Future<void> _pickStatus(
    BuildContext context,
    InboxCubit cubit,
    AdminFeedback item,
  ) async {
    final status = await showAppSheet<FeedbackStatus>(
      context: context,
      builder: (sheetContext) => AppSheetBody(
        title: 'Set status',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in FeedbackStatus.values)
              AppRow(
                key: Key('feedback-status-${s.apiName}'),
                title: Text(s.label),
                subtitle:
                    s == FeedbackStatus.planned || s == FeedbackStatus.shipped
                    ? const Text('The student is notified')
                    : null,
                trailing: item.item.status == s
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(s),
              ),
          ],
        ),
      ),
    );
    if (status != null && status != item.item.status) {
      await cubit.setStatus(item.item.id, status);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<InboxCubit>();
    return BlocConsumer<InboxCubit, InboxState>(
      listenWhen: (a, b) =>
          b.actionFailure != null && a.actionFailure != b.actionFailure,
      listener: (context, state) =>
          showAppToast(context, state.actionFailure!.message),
      builder: (context, state) {
        final types = [null, ...FeedbackType.values];
        final counts = state.inbox.countsByType;
        final Widget body;
        if (state.status == LoadStatus.loading) {
          body = const LoadingView();
        } else if (state.status == LoadStatus.failure) {
          body = ErrorView(
            message:
                state.failure?.message ??
                "Feedback didn't load. Check your connection and try again.",
            onRetry: cubit.load,
          );
        } else if (state.inbox.items.isEmpty) {
          final hiddenReports =
              state.type == FeedbackType.report &&
              (counts[FeedbackType.report] ?? 0) > 0;
          body = EmptyView(
            icon: Icons.inbox_outlined,
            message: hiddenReports
                ? 'Report feedback goes to Student Support. You can see '
                      'how many there are, not what they say.'
                : 'No feedback here yet.',
          );
        } else {
          body = RefreshIndicator(
            onRefresh: cubit.load,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.s4,
                0,
                AppSpace.s4,
                AppSpace.s5,
              ),
              itemCount: state.inbox.items.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.s3),
              itemBuilder: (context, i) {
                final item = state.inbox.items[i];
                return _AdminFeedbackCard(
                  item: item,
                  now: now ?? DateTime.now(),
                  onTap: () => _pickStatus(context, cubit, item),
                );
              },
            ),
          );
        }
        return Column(
          children: [
            ChoiceChipRow(
              key: const Key('inbox-filter'),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
              labels: [
                for (final type in types)
                  type == null ? 'All' : '${type.label} (${counts[type] ?? 0})',
              ],
              selected: types.indexOf(state.type),
              onSelected: (i) => cubit.filter(types[i]),
            ),
            const SizedBox(height: AppSpace.s3),
            Expanded(child: body),
          ],
        );
      },
    );
  }
}

class _AdminFeedbackCard extends StatelessWidget {
  const _AdminFeedbackCard({
    required this.item,
    required this.now,
    required this.onTap,
  });

  final AdminFeedback item;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final from = item.from;
    final context_ = item.context;
    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(AppRadius.tile),
      child: InkWell(
        key: Key('inbox-${item.item.id}'),
        borderRadius: BorderRadius.circular(AppRadius.tile),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.item.type.label,
                      style: AppText.bodyStrong.copyWith(color: t.text),
                    ),
                  ),
                  FeedbackStatusPill(status: item.item.status),
                ],
              ),
              const SizedBox(height: AppSpace.s2),
              Text(item.item.text, style: AppText.body.copyWith(color: t.text)),
              const SizedBox(height: AppSpace.s2),
              Text(
                [
                  if (from != null) '@${from.username}',
                  formatRelativeTime(item.item.createdAt, now: now),
                  ?context_['route'],
                  ?context_['appVersion'],
                  ?context_['os'],
                  if (item.hasScreenshot) 'screenshot',
                ].join(' · '),
                style: AppText.meta.copyWith(color: t.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ stats

class _StatsTab extends StatelessWidget {
  const _StatsTab();

  static const _names = {
    0: 'Bullying, threats, self-harm, held posts',
    1: 'Hate and sexual content',
    2: 'Everything else',
  };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cubit = context.read<StatsCubit>();
    return BlocBuilder<StatsCubit, StatsState>(
      builder: (context, state) {
        if (state.status == LoadStatus.loading) return const LoadingView();
        if (state.status == LoadStatus.failure) {
          return ErrorView(
            message:
                state.failure?.message ??
                "Review times didn't load. Check your connection and try again.",
            onRetry: cubit.load,
          );
        }
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.s4,
              0,
              AppSpace.s4,
              AppSpace.s5,
            ),
            children: [
              Text(
                'Time to first review, last 30 days',
                style: AppText.meta.copyWith(color: t.muted),
              ),
              const SizedBox(height: AppSpace.s3),
              for (final row in state.rows) ...[
                Container(
                  key: Key('stats-${row.priority}'),
                  padding: const EdgeInsets.all(AppSpace.s4),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(AppRadius.tile),
                    border: Border.all(color: t.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _names[row.priority] ?? 'Priority ${row.priority}',
                        style: AppText.bodyStrong.copyWith(color: t.text),
                      ),
                      const SizedBox(height: AppSpace.s2),
                      Text(
                        'Target ${formatMinutes(row.targetMinutes)} · '
                        'median ${formatMinutes(row.medianMinutes)} · '
                        '90% within ${formatMinutes(row.p90Minutes)}',
                        style: AppText.body.copyWith(color: t.text),
                      ),
                      Text(
                        '${row.withinTarget} of ${row.reviewed} reviewed in '
                        'time · ${row.received} received · ${row.open} open'
                        '${row.oldestOpenMinutes == null ? '' : ', oldest '
                                  '${formatMinutes(row.oldestOpenMinutes)}'}',
                        style: AppText.meta.copyWith(color: t.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.s3),
              ],
            ],
          ),
        );
      },
    );
  }
}
