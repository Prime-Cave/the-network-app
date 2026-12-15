import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/switch_row.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/feedback/presentation/feedback_sheet.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/domain/safety_repository.dart';
import 'package:the_network_app/features/safety/presentation/report_cubit.dart';

/// What the report sheet ended with.
class ReportOutcome {
  const ReportOutcome({this.receipt, this.contactSupport = false});

  /// Null if the student closed the sheet without sending.
  final ReportReceipt? receipt;

  /// They tapped "Contact … Student Support" on the confirmation.
  final bool contactSupport;
}

/// Opens the report sheet (spec F13.1) and, if the student asks, the
/// Feedback sheet with Report chosen. Returns the receipt once sent.
///
/// [ownerUsername] is who made it ("Post by @joel.ok"); null for things
/// with no one to block.
Future<ReportReceipt?> showReportSheet(
  BuildContext context, {
  required ReportTarget target,
  required String targetId,
  String? ownerUsername,
  String? universityName,
}) async {
  final university = universityName ?? universityNameOf(context);
  // Made here, not in the sheet, so a report sent and then swiped away
  // still reaches the caller.
  final cubit = ReportCubit(
    safety: context.read<SafetyRepository>(),
    target: target,
    targetId: targetId,
    hasOwner: ownerUsername != null,
  );
  final outcome = await showAppSheet<ReportOutcome>(
    context: context,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: ReportSheet(
        target: target,
        ownerUsername: ownerUsername,
        universityName: university,
      ),
    ),
  );
  final receipt = outcome?.receipt ?? cubit.state.receipt;
  await cubit.close();
  if (outcome?.contactSupport ?? false) {
    if (context.mounted) {
      await showFeedbackSheet(
        context,
        initialType: FeedbackType.report,
        universityName: university,
      );
    }
  }
  return receipt;
}

class ReportSheet extends StatelessWidget {
  const ReportSheet({
    super.key,
    required this.target,
    this.ownerUsername,
    this.universityName = 'your university',
  });

  final ReportTarget target;
  final String? ownerUsername;
  final String universityName;

  String get _subtitle {
    final who = ownerUsername == null ? null : '@$ownerUsername';
    return switch (target) {
      ReportTarget.post when who != null =>
        "Post by $who. They won't know who reported it.",
      ReportTarget.comment when who != null =>
        "Comment by $who. They won't know who reported it.",
      ReportTarget.message when who != null =>
        "Message from $who. They won't know who reported it.",
      ReportTarget.user when who != null =>
        "$who won't know who reported them.",
      _ => 'No one will know who reported it.',
    };
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReportCubit, ReportState>(
      builder: (context, state) {
        final title = switch (state.step) {
          ReportStep.reason => 'Report this ${target.noun}',
          ReportStep.bullying => 'Who is it aimed at?',
          ReportStep.details => "What's wrong with it?",
          ReportStep.done => null,
        };
        return AppSheetBody(
          title: title,
          child: AppSheetSteps(
            step: state.step,
            child: switch (state.step) {
              ReportStep.reason => _Reasons(subtitle: _subtitle),
              ReportStep.bullying => _Bullying(ownerUsername: ownerUsername),
              ReportStep.details => const _Details(),
              ReportStep.done => _Done(
                target: target,
                ownerUsername: ownerUsername,
                universityName: universityName,
              ),
            },
          ),
        );
      },
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure();

  @override
  Widget build(BuildContext context) {
    final failure = context.select<ReportCubit, String?>(
      (c) => c.state.failure?.message,
    );
    if (failure == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s3),
      child: Text(
        failure,
        key: const Key('report-error'),
        style: AppText.meta.copyWith(color: context.tokens.danger),
      ),
    );
  }
}

class _Reasons extends StatelessWidget {
  const _Reasons({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cubit = context.read<ReportCubit>();
    final state = context.watch<ReportCubit>().state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(subtitle, style: AppText.body.copyWith(color: t.muted)),
        const SizedBox(height: AppSpace.s4),
        for (final reason in ReportReason.values) ...[
          SheetOption(
            key: Key('report-reason-${reason.apiName}'),
            label: reason.label,
            selected: state.reason == reason,
            onTap: () => cubit.chooseReason(reason),
            trailing: reason.checkedFirst
                ? const Tag(label: 'Checked first')
                : null,
          ),
          const SizedBox(height: AppSpace.s2),
        ],
        const SizedBox(height: AppSpace.s3),
        const _Failure(),
        AppButton.primary(
          key: const Key('report-next'),
          label: state.sending ? 'Sending…' : 'Next',
          onPressed: state.reason == null || state.sending ? null : cubit.next,
          expand: true,
          inSheet: true,
        ),
      ],
    );
  }
}

class _Bullying extends StatelessWidget {
  const _Bullying({this.ownerUsername});

  final String? ownerUsername;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ReportCubit>();
    final state = context.watch<ReportCubit>().state;
    final who = ownerUsername;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceChipRow(
          key: const Key('report-aimed-at'),
          labels: [for (final a in AimedAt.values) a.label],
          selected: AimedAt.values.indexOf(state.aimedAt),
          onSelected: (i) => cubit.setAimedAt(AimedAt.values[i]),
        ),
        if (who != null) ...[
          const SizedBox(height: AppSpace.s4),
          SwitchRow(
            key: const Key('report-block'),
            label: 'Block @$who',
            subtitle: "They can't see your profile or message you.",
            value: state.block,
            onChanged: cubit.setBlock,
          ),
          SwitchRow(
            key: const Key('report-hide'),
            label: 'Hide their posts from me',
            value: state.block || state.hideAuthor,
            // Blocking already hides them.
            onChanged: state.block ? null : cubit.setHideAuthor,
          ),
        ],
        const SizedBox(height: AppSpace.s4),
        const _Failure(),
        _BackSend(enabled: true, sending: state.sending),
      ],
    );
  }
}

class _Details extends StatelessWidget {
  const _Details();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cubit = context.read<ReportCubit>();
    final state = context.watch<ReportCubit>().state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('report-details'),
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: reportDetailsMax,
          onChanged: cubit.setDetails,
          decoration: appInputDecoration(
            context,
            hintText: 'A few words is enough.',
          ),
        ),
        Text(
          'Only the review team sees this.',
          style: AppText.meta.copyWith(color: t.muted),
        ),
        const SizedBox(height: AppSpace.s4),
        const _Failure(),
        _BackSend(enabled: state.detailsOk, sending: state.sending),
      ],
    );
  }
}

class _BackSend extends StatelessWidget {
  const _BackSend({required this.enabled, required this.sending});

  final bool enabled;
  final bool sending;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ReportCubit>();
    return Row(
      children: [
        Expanded(
          child: AppButton.quiet(
            key: const Key('report-back'),
            label: 'Back',
            onPressed: sending ? null : cubit.back,
            expand: true,
            inSheet: true,
          ),
        ),
        const SizedBox(width: AppSpace.s3),
        Expanded(
          child: AppButton.primary(
            key: const Key('report-send'),
            label: sending ? 'Sending…' : 'Send report',
            onPressed: enabled && !sending ? cubit.send : null,
            expand: true,
            inSheet: true,
          ),
        ),
      ],
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({
    required this.target,
    required this.universityName,
    this.ownerUsername,
  });

  final ReportTarget target;
  final String? ownerUsername;
  final String universityName;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final state = context.watch<ReportCubit>().state;
    final receipt = state.receipt;
    final hours =
        receipt?.reviewWithinHours ??
        reviewHoursFor(state.reason ?? ReportReason.other);
    final bullying = state.reason == ReportReason.bullying;
    final selfHarm = state.reason == ReportReason.selfHarm;
    final who = ownerUsername == null ? null : '@$ownerUsername';
    final bullets = [
      if (target == ReportTarget.post) 'The post is hidden from you now.',
      if (receipt?.blocked ?? false) '$who is blocked.',
      if ((receipt?.hidden ?? false) && !(receipt?.blocked ?? false))
        "$who's posts are hidden from you.",
      'If it breaks the rules we remove it, and repeat bullying gets the '
          'account suspended.',
    ];
    final phone = AppConfig.campusSecurityPhone;
    return Column(
      key: const Key('report-done'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.shield_outlined, size: 48, color: t.accent),
        const SizedBox(height: AppSpace.s3),
        Semantics(
          header: true,
          child: Text(
            "Thanks. We're on it.",
            textAlign: TextAlign.center,
            style: AppText.heading.copyWith(color: t.text),
          ),
        ),
        const SizedBox(height: AppSpace.s2),
        Text(
          bullying
              ? 'Bullying reports go to the front of the queue. We aim to '
                    'review them within $hours hours.'
              : 'We aim to review it within $hours hours.',
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(color: t.muted),
        ),
        if (selfHarm) ...[
          const SizedBox(height: AppSpace.s4),
          Container(
            key: const Key('report-self-harm'),
            padding: const EdgeInsets.all(AppSpace.s3),
            decoration: BoxDecoration(
              color: t.accentSoft,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Text(
              phone.isEmpty
                  ? 'If someone is in danger right now, contact '
                        '$universityName Student Support.'
                  : 'If someone is in danger right now, call $phone or '
                        'contact $universityName Student Support.',
              style: AppText.bodyStrong.copyWith(color: t.text),
            ),
          ),
        ],
        const SizedBox(height: AppSpace.s4),
        for (final line in bullets)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s1),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•  ', style: AppText.body.copyWith(color: t.muted)),
                Expanded(
                  child: Text(
                    line,
                    style: AppText.body.copyWith(color: t.text),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpace.s4),
        AppButton.primary(
          key: const Key('report-done-button'),
          label: 'Done',
          onPressed: () =>
              Navigator.of(context).pop(ReportOutcome(receipt: receipt)),
          expand: true,
          inSheet: true,
        ),
        AppButton.ghost(
          key: const Key('report-contact-support'),
          label: 'Contact $universityName Student Support',
          onPressed: () => Navigator.of(
            context,
          ).pop(ReportOutcome(receipt: receipt, contactSupport: true)),
        ),
      ],
    );
  }
}
