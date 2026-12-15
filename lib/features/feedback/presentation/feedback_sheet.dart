import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/platform/screen_capture.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/switch_row.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/feedback/domain/feedback_repository.dart';
import 'package:the_network_app/features/feedback/presentation/feedback_cubit.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/settings/presentation/settings_cubit.dart';

T? _maybeRead<T>(BuildContext context) {
  try {
    return context.read<T>();
  } catch (_) {
    return null;
  }
}

/// The signed-in student's university's short name, for "Contact ALU
/// Student Support" and the like.
String universityNameOf(BuildContext context) {
  final user = _maybeRead<AuthCubit>(context)?.state.userOrNull;
  return (user == null
          ? null
          : Universities.byId(user.universityId)?.shortName) ??
      'your university';
}

/// Where the student is and what they're running, for the team (spec F14).
/// Never message contents.
FeedbackContext feedbackContextOf(BuildContext context) {
  String? route;
  try {
    route = GoRouter.maybeOf(
      context,
    )?.routerDelegate.currentConfiguration.uri.path;
  } catch (_) {
    route = null;
  }
  final palette = _maybeRead<SettingsCubit>(
    context,
  )?.state.settings.palette.name;
  return FeedbackContext(
    route: route,
    appVersion: AppConfig.appVersion,
    buildNumber: AppConfig.appBuild.isEmpty ? null : AppConfig.appBuild,
    os: kIsWeb
        ? 'web'
        : '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    theme: Theme.of(context).brightness.name,
    palette: palette,
  );
}

/// Opens the Feedback sheet (spec F14). The screenshot is taken first, so it
/// shows the screen the student was on.
Future<void> showFeedbackSheet(
  BuildContext context, {
  FeedbackType initialType = FeedbackType.bug,
  String? universityName,
}) async {
  final repository = context.read<FeedbackRepository>();
  final info = feedbackContextOf(context);
  final university = universityName ?? universityNameOf(context);
  // A failed screenshot must never stop the sheet opening.
  Uint8List? shot;
  try {
    shot = await _maybeRead<ScreenCapture>(context)?.capture();
  } catch (_) {
    shot = null;
  }
  if (!context.mounted) return;
  await showAppSheet<void>(
    context: context,
    builder: (_) => BlocProvider(
      create: (_) => FeedbackCubit(
        feedback: repository,
        context: info,
        screenshot: shot,
        initialType: initialType,
      ),
      child: FeedbackSheet(universityName: university),
    ),
  );
}

class FeedbackSheet extends StatelessWidget {
  const FeedbackSheet({super.key, this.universityName = 'your university'});

  final String universityName;

  @override
  Widget build(BuildContext context) {
    final sent = context.select<FeedbackCubit, bool>((c) => c.state.sent);
    return AppSheetBody(
      child: AppSheetSteps(
        step: sent,
        child: sent ? const _Sent() : _Compose(universityName: universityName),
      ),
    );
  }
}

class _Compose extends StatelessWidget {
  const _Compose({required this.universityName});

  final String universityName;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cubit = context.read<FeedbackCubit>();
    final state = context.watch<FeedbackCubit>().state;
    final report = state.type == FeedbackType.report;
    final phone = AppConfig.campusSecurityPhone;
    final error = state.problem ?? state.failure?.message;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Pilot', style: AppText.caption.copyWith(color: t.accent)),
        Semantics(
          header: true,
          child: Text(
            "Tell us how it's going",
            style: AppText.heading.copyWith(color: t.text),
          ),
        ),
        Text(
          'We read every one.',
          style: AppText.body.copyWith(color: t.muted),
        ),
        const SizedBox(height: AppSpace.s4),
        ChoiceChipRow(
          key: const Key('feedback-types'),
          padding: EdgeInsets.zero,
          labels: [for (final type in FeedbackType.values) type.label],
          selected: FeedbackType.values.indexOf(state.type),
          onSelected: (i) => cubit.setType(FeedbackType.values[i]),
        ),
        const SizedBox(height: AppSpace.s4),
        if (report) ...[
          Container(
            key: const Key('feedback-report-notice'),
            padding: const EdgeInsets.all(AppSpace.s3),
            decoration: BoxDecoration(
              color: t.accentSoft,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Text(
              'This goes straight to $universityName Student Support, not '
              "the app team. If you're in danger right now, "
              '${phone.isEmpty ? 'call campus security.' : 'call $phone.'}',
              style: AppText.body.copyWith(color: t.text),
            ),
          ),
          const SizedBox(height: AppSpace.s3),
        ],
        TextField(
          key: const Key('feedback-text'),
          minLines: 4,
          maxLines: 8,
          maxLength: feedbackMax,
          onChanged: cubit.setText,
          decoration: appInputDecoration(
            context,
            hintText: state.type.placeholder,
          ),
        ),
        SwitchRow(
          key: const Key('feedback-attach'),
          label: 'Attach screen and app version',
          subtitle: 'Never your messages.',
          value: state.attach,
          onChanged: cubit.setAttach,
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s2),
            child: Text(
              error,
              key: const Key('feedback-error'),
              style: AppText.meta.copyWith(color: t.danger),
            ),
          ),
        const SizedBox(height: AppSpace.s4),
        AppButton.primary(
          key: const Key('feedback-send'),
          label: state.sending
              ? 'Sending…'
              : report
              ? 'Send to Student Support'
              : 'Send',
          onPressed: state.canSend ? cubit.send : null,
          expand: true,
          inSheet: true,
        ),
      ],
    );
  }
}

class _Sent extends StatelessWidget {
  const _Sent();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final items = context.select<FeedbackCubit, List<FeedbackItem>>(
      (c) => c.state.items,
    );
    return Column(
      key: const Key('feedback-sent'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.check_circle_outline_rounded, size: 48, color: t.accent),
        const SizedBox(height: AppSpace.s3),
        Text(
          'Got it. Thank you.',
          textAlign: TextAlign.center,
          style: AppText.heading.copyWith(color: t.text),
        ),
        const SizedBox(height: AppSpace.s4),
        Text('Your feedback', style: AppText.section.copyWith(color: t.text)),
        const SizedBox(height: AppSpace.s2),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: items.length,
            separatorBuilder: (_, _) => Divider(color: t.line, height: 1),
            itemBuilder: (context, i) => _FeedbackRow(item: items[i]),
          ),
        ),
        const SizedBox(height: AppSpace.s3),
        Text(
          "We'll notify you when something you asked for ships.",
          style: AppText.meta.copyWith(color: t.muted),
        ),
        const SizedBox(height: AppSpace.s4),
        AppButton.primary(
          key: const Key('feedback-done'),
          label: 'Done',
          onPressed: () => Navigator.of(context).pop(),
          expand: true,
          inSheet: true,
        ),
      ],
    );
  }
}

class _FeedbackRow extends StatelessWidget {
  const _FeedbackRow({required this.item});

  final FeedbackItem item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      key: Key('feedback-item-${item.id}'),
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(color: t.text),
                ),
                Text(
                  '${item.type.label} · ${formatRelativeTime(item.createdAt, now: DateTime.now())}',
                  style: AppText.meta.copyWith(color: t.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.s3),
          FeedbackStatusPill(status: item.status),
        ],
      ),
    );
  }
}

/// Sent (grey), Read (accent-soft), Planned (warm), Shipped (accent).
class FeedbackStatusPill extends StatelessWidget {
  const FeedbackStatusPill({super.key, required this.status});

  final FeedbackStatus status;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (bg, fg) = switch (status) {
      FeedbackStatus.sent || FeedbackStatus.wontDo => (t.sunk, t.muted),
      FeedbackStatus.read => (t.accentSoft, t.text),
      FeedbackStatus.planned => (t.warm, t.text),
      FeedbackStatus.shipped => (t.accent, t.onAccent),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(color: bg, shape: const StadiumBorder()),
      child: Text(status.label, style: AppText.meta.copyWith(color: fg)),
    );
  }
}
