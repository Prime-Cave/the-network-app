import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/confirm_sheet.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/moderation/domain/moderation.dart';
import 'package:the_network_app/features/moderation/presentation/moderation_cubits.dart';
import 'package:the_network_app/features/moderation/presentation/moderation_screen.dart';

/// One report, opened for review, with the actions that fit it (spec F13.3).
class ReportDetailScreen extends StatefulWidget {
  const ReportDetailScreen({super.key, this.now});

  final DateTime? now;

  @override
  State<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends State<ReportDetailScreen> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _act(ReportDetailCubit cubit, ModeratorAction action) async {
    int? days;
    if (action.needsDuration) {
      days = await _pickDays(action);
      if (days == null) return;
    }
    if (!mounted) return;
    final confirmed = await showConfirmSheet(
      context,
      title: '${action.label}?',
      message: switch (action) {
        ModeratorAction.removeContent =>
          'It goes for everyone. Repeat bullying adds a strike to the '
              'account.',
        ModeratorAction.suspend =>
          "They can't sign in for $days days, and the case goes to Student "
              'Support.',
        ModeratorAction.restrict =>
          "They can't post or send messages for $days days.",
        ModeratorAction.approve => 'It appears in feeds now.',
        _ => 'Every open report on this is closed with it.',
      },
      confirmLabel: action.label,
    );
    if (!confirmed) return;
    await cubit.act(action, durationDays: days, note: _note.text);
  }

  Future<int?> _pickDays(ModeratorAction action) {
    final options = action == ModeratorAction.restrict
        ? const [1, 7]
        : const [7, 30, 90];
    return showAppSheet<int>(
      context: context,
      builder: (sheetContext) => AppSheetBody(
        title: '${action.label} for how long?',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final days in options) ...[
              SheetOption(
                key: Key('days-$days'),
                label: days == 1 ? '24 hours' : '$days days',
                selected: false,
                onTap: () => Navigator.of(sheetContext).pop(days),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ReportDetailCubit>();
    final now = widget.now ?? DateTime.now();
    return BlocConsumer<ReportDetailCubit, ReportDetailState>(
      listenWhen: (a, b) =>
          (a.result == null && b.result != null) ||
          (b.actionFailure != null && a.actionFailure != b.actionFailure),
      listener: (context, state) {
        final result = state.result;
        if (result != null) {
          showAppToast(
            context,
            result.resolved == 1
                ? 'Done'
                : 'Done. ${result.resolved} reports closed.',
          );
          Navigator.of(context).maybePop();
          return;
        }
        showAppToast(context, state.actionFailure!.message);
      },
      builder: (context, state) {
        final Widget body;
        final detail = state.detail;
        if (state.status == LoadStatus.loading) {
          body = const LoadingView();
        } else if (state.status == LoadStatus.failure || detail == null) {
          body = ErrorView(
            message:
                state.failure?.message ??
                "This report didn't load. Check your connection and try again.",
            onRetry: cubit.load,
          );
        } else {
          body = _Detail(
            detail: detail,
            now: now,
            note: _note,
            acting: state.acting,
            onAct: (action) => _act(cubit, action),
          );
        }
        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                const ScreenHeader(title: 'Report'),
                Expanded(child: body),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({
    required this.detail,
    required this.now,
    required this.note,
    required this.acting,
    required this.onAct,
  });

  final ReportDetail detail;
  final DateTime now;
  final TextEditingController note;
  final bool acting;
  final ValueChanged<ModeratorAction> onAct;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final report = detail.report;
    final owner = report.owner;
    final open = report.state.isOpen;
    final actions = actionsFor(report);
    return ListView(
      padding: const EdgeInsets.all(AppSpace.s4),
      children: [
        QueuedReportCard(report: report, now: now),
        if (report.aimedAt != null || report.details != null) ...[
          const SizedBox(height: AppSpace.s3),
          if (report.aimedAt != null)
            Text(
              'Aimed at: ${report.aimedAt!.replaceAll('_', ' ')}',
              style: AppText.body.copyWith(color: t.text),
            ),
          if (report.details != null)
            Text(
              '"${report.details}"',
              style: AppText.body.copyWith(color: t.text),
            ),
        ],
        if (owner != null) ...[
          const SizedBox(height: AppSpace.s4),
          Text('The account', style: AppText.section.copyWith(color: t.text)),
          const SizedBox(height: AppSpace.s2),
          Text(
            '${owner.displayName} (@${owner.username})'
            '${report.ownerStatus == null || report.ownerStatus == 'active' ? '' : ' · ${report.ownerStatus}'}',
            style: AppText.body.copyWith(color: t.text),
          ),
          Text(
            '${detail.ownerActiveStrikes} active '
            '${detail.ownerActiveStrikes == 1 ? 'strike' : 'strikes'} '
            '(last 90 days)',
            key: const Key('report-strikes'),
            style: AppText.meta.copyWith(color: t.muted),
          ),
          for (final past in detail.ownerHistory.take(5))
            Text(
              '${past.action.label}'
              '${past.durationDays == null ? '' : ' (${past.durationDays} days)'}'
              ' · ${formatRelativeTime(past.createdAt, now: now)}',
              style: AppText.meta.copyWith(color: t.muted),
            ),
        ],
        if (detail.related.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s4),
          Text(
            'Other reports on this',
            style: AppText.section.copyWith(color: t.text),
          ),
          const SizedBox(height: AppSpace.s2),
          Wrap(
            spacing: AppSpace.s2,
            runSpacing: AppSpace.s2,
            children: [
              for (final r in detail.related)
                Tag(label: '${r.reason.label} · ${r.state.label}'),
            ],
          ),
        ],
        const SizedBox(height: AppSpace.s5),
        if (open) ...[
          TextField(
            key: const Key('report-note'),
            controller: note,
            maxLength: 1000,
            minLines: 2,
            maxLines: 4,
            decoration: appInputDecoration(
              context,
              hintText: 'Note for the audit log (which rule, why)',
            ),
          ),
          const SizedBox(height: AppSpace.s3),
          for (final action in actions) ...[
            action == actions.first
                ? AppButton.primary(
                    key: Key('action-${action.apiName}'),
                    label: action.label,
                    onPressed: acting ? null : () => onAct(action),
                    expand: true,
                  )
                : AppButton.quiet(
                    key: Key('action-${action.apiName}'),
                    label: action.label,
                    onPressed: acting ? null : () => onAct(action),
                    expand: true,
                  ),
            const SizedBox(height: AppSpace.s2),
          ],
        ] else
          Text(
            'Handled: ${report.state.label}.',
            style: AppText.body.copyWith(color: t.muted),
          ),
      ],
    );
  }
}
