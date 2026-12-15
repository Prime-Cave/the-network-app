import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_menu_button.dart';
import 'package:the_network_app/core/widgets/cg/app_row.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/confirm_sheet.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/compass/domain/compass.dart';
import 'package:the_network_app/features/compass/presentation/compass_cubit.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/presentation/report_sheet.dart';
import 'package:the_network_app/features/settings/presentation/settings_cubit.dart';

/// Whether Use Compass is on (spec F12: off hides every way in). True when
/// there are no settings to read, as in a screen tested on its own.
bool compassEnabledOf(BuildContext context) {
  try {
    return context.select<SettingsCubit, bool>(
      (c) => c.state.settings.compassOn,
    );
  } catch (_) {
    return true;
  }
}

/// Tries to get the conversation going: shown before the first question.
const List<String> compassStarters = [
  'Find people to start a photography club',
  "What's on this week?",
  'Draft a post looking for a study buddy',
];

/// Compass, the AI partner (spec F12, board D-Compass).
class CompassScreen extends StatefulWidget {
  const CompassScreen({super.key, this.now});

  final DateTime? now;

  @override
  State<CompassScreen> createState() => _CompassScreenState();
}

class _CompassScreenState extends State<CompassScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send(CompassCubit cubit, [String? text]) {
    final question = (text ?? _input.text).trim();
    if (question.isEmpty) return;
    _input.clear();
    cubit.ask(question);
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _clear(CompassCubit cubit) async {
    final confirmed = await showConfirmSheet(
      context,
      title: 'Delete Compass history?',
      message:
          'Your conversations with Compass are deleted now instead of after '
          '30 days.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (confirmed) await cubit.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CompassCubit>();
    final t = context.tokens;
    final now = widget.now ?? DateTime.now();
    return Scaffold(
      body: SafeArea(
        child: BlocConsumer<CompassCubit, CompassState>(
          listenWhen: (a, b) =>
              a.turns.length != b.turns.length ||
              (b.sendFailure != null && a.sendFailure != b.sendFailure),
          listener: (context, state) {
            _toEnd();
            final failure = state.sendFailure;
            if (failure != null) showAppToast(context, failure.message);
          },
          builder: (context, state) {
            return Column(
              children: [
                _Header(onClear: () => _clear(cubit)),
                Expanded(
                  child: switch (state.status) {
                    CompassStatus.loading => const LoadingView(),
                    _ when state.turns.isEmpty => _Starters(
                      onTap: (text) => _send(cubit, text),
                    ),
                    _ => ListView.builder(
                      key: const Key('compass-turns'),
                      controller: _scroll,
                      padding: const EdgeInsets.all(AppSpace.s4),
                      itemCount: state.turns.length + (state.sending ? 1 : 0),
                      itemBuilder: (context, i) {
                        if (i == state.turns.length) {
                          return Padding(
                            key: const Key('compass-thinking'),
                            padding: const EdgeInsets.all(AppSpace.s3),
                            child: Text(
                              'Compass is thinking…',
                              style: AppText.meta.copyWith(color: t.muted),
                            ),
                          );
                        }
                        final turn = state.turns[i];
                        return turn.isMine
                            ? _MyTurn(text: turn.text!)
                            : _CompassReply(turn: turn, now: now);
                      },
                    ),
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
                  child: Text(
                    compassFooter,
                    key: const Key('compass-footer'),
                    textAlign: TextAlign.center,
                    style: AppText.meta.copyWith(color: t.muted),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.s4,
                    AppSpace.s2,
                    AppSpace.s2,
                    AppSpace.s3,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('compass-input'),
                          controller: _input,
                          maxLength: compassTextMax,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(cubit),
                          decoration: const InputDecoration(
                            hintText: 'Ask Compass',
                            counterText: '',
                          ),
                        ),
                      ),
                      ValueListenableBuilder(
                        valueListenable: _input,
                        builder: (context, value, _) => IconButton(
                          key: const Key('compass-send'),
                          tooltip: 'Ask',
                          onPressed: value.text.trim().isEmpty || state.sending
                              ? null
                              : () => _send(cubit),
                          icon: const Icon(Icons.arrow_upward_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s2,
        AppSpace.s2,
        AppSpace.s2,
        AppSpace.s2,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          Icon(Icons.auto_awesome_outlined, color: t.accent),
          const SizedBox(width: AppSpace.s2),
          Expanded(
            child: Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Compass',
                    style: AppText.heading.copyWith(color: t.text),
                  ),
                  Text(
                    compassTagline,
                    style: AppText.meta.copyWith(color: t.muted),
                  ),
                ],
              ),
            ),
          ),
          AppMenuButton<String>(
            key: const Key('compass-menu'),
            tooltip: 'More',
            onSelected: (_) => onClear(),
            items: const [
              AppMenuItem(
                key: Key('compass-clear'),
                value: 'clear',
                label: 'Delete Compass history',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Starters extends StatelessWidget {
  const _Starters({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListView(
      padding: const EdgeInsets.all(AppSpace.s4),
      children: [
        Text(
          'I can point you to people, groups and events, and help you '
          'write. I never send anything for you.',
          style: AppText.body.copyWith(color: t.text),
        ),
        const SizedBox(height: AppSpace.s4),
        for (final (i, text) in compassStarters.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s2),
            child: SheetOption(
              key: Key('compass-starter-$i'),
              label: text,
              selected: false,
              onTap: () => onTap(text),
            ),
          ),
      ],
    );
  }
}

class _MyTurn extends StatelessWidget {
  const _MyTurn({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(left: AppSpace.s6, bottom: AppSpace.s3),
        padding: const EdgeInsets.all(AppSpace.s3),
        decoration: BoxDecoration(
          color: t.accent,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Text(text, style: AppText.body.copyWith(color: t.onAccent)),
      ),
    );
  }
}

/// A reply, each block a native widget. The ••• button (or a long press,
/// or the screen reader's actions menu) reports it.
class _CompassReply extends StatelessWidget {
  const _CompassReply({required this.turn, required this.now});

  final CompassTurn turn;
  final DateTime now;

  Future<void> _report(BuildContext context) async {
    final receipt = await showReportSheet(
      context,
      target: ReportTarget.compassOutput,
      targetId: turn.id,
    );
    if (receipt != null && context.mounted) {
      showAppToast(context, 'Thanks. We review reported replies.');
    }
  }

  Future<void> _more(BuildContext context) {
    return showAppSheet<void>(
      context: context,
      builder: (sheetContext) => AppSheetBody(
        child: SheetOption(
          key: const Key('compass-reply-report'),
          label: 'Report',
          selected: false,
          onTap: () {
            Navigator.of(sheetContext).pop();
            _report(context);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Report'): () => _report(context),
      },
      child: GestureDetector(
        key: Key('compass-reply-${turn.id}'),
        onLongPress: () => _report(context),
        child: Container(
          margin: const EdgeInsets.only(
            right: AppSpace.s5,
            bottom: AppSpace.s3,
          ),
          padding: const EdgeInsets.all(AppSpace.s3),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final block in turn.blocks)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.s2),
                  child: switch (block) {
                    CompassText(:final text) => Text(
                      text,
                      style: AppText.body.copyWith(color: t.text),
                    ),
                    CompassPeople(:final people) => Column(
                      children: [
                        for (final p in people) _PersonCard(person: p),
                      ],
                    ),
                    CompassEvents(:final events) => Column(
                      children: [
                        for (final e in events) _EventCard(event: e, now: now),
                      ],
                    ),
                    final CompassDraft draft => _DraftCard(
                      draft: draft,
                      turnId: turn.id,
                    ),
                    CompassOpeners(:final openers) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final o in openers)
                          Text(
                            '“$o”',
                            style: AppText.body.copyWith(color: t.text),
                          ),
                      ],
                    ),
                    CompassSupport(:final contacts) => Container(
                      key: const Key('compass-support'),
                      padding: const EdgeInsets.all(AppSpace.s3),
                      decoration: BoxDecoration(
                        color: t.accentSoft,
                        borderRadius: BorderRadius.circular(AppRadius.input),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final c in contacts)
                            Text(
                              '${c.label}: ${c.value}',
                              style: AppText.bodyStrong.copyWith(color: t.text),
                            ),
                        ],
                      ),
                    ),
                  },
                ),
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  key: Key('compass-reply-more-${turn.id}'),
                  tooltip: 'More',
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => _more(context),
                  icon: Icon(Icons.more_horiz_rounded, color: t.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({required this.person});

  final CompassPerson person;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final user = person.user;
    return AppRow(
      key: Key('compass-person-${user.id}'),
      contentPadding: EdgeInsets.zero,
      onTap: () => context.push(Routes.user(user.id)),
      leading: TiltedAvatar(
        userId: user.id,
        name: user.displayName,
        photoUrl: user.photoUrl,
        size: 42,
      ),
      title: Text(user.displayName, style: AppText.bodyStrong),
      subtitle: Text(person.why, style: AppText.meta.copyWith(color: t.muted)),
      // Opens a first conversation; Compass sends nothing (spec F12).
      trailing: AppButton.ghost(
        key: Key('compass-say-hi-${user.id}'),
        label: 'Say hi',
        onPressed: () => context.push(Routes.directChat(user.id)),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, required this.now});

  final CompassEvent event;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppRow(
      key: Key('compass-event-${event.id}'),
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.event_outlined, color: t.accent),
      title: Text(event.title, style: AppText.bodyStrong),
      subtitle: Text(
        '${formatEventTime(event.startsAt, null, now: now)} · ${event.place}'
        '${event.goingCount > 0 ? ' · ${event.goingCount} going' : ''}',
        style: AppText.meta.copyWith(color: t.muted),
      ),
      trailing: event.going
          ? Text('Going', style: AppText.meta.copyWith(color: t.accent))
          : null,
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({required this.draft, required this.turnId});

  final CompassDraft draft;
  final String turnId;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: Key('compass-draft-$turnId'),
      padding: const EdgeInsets.all(AppSpace.s3),
      decoration: BoxDecoration(
        border: Border.all(color: t.line),
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(draft.text, style: AppText.body.copyWith(color: t.text)),
          Align(
            alignment: Alignment.centerRight,
            child: AppButton.ghost(
              key: Key('compass-edit-post-$turnId'),
              label: 'Edit and post',
              // Opens Create with the draft; the student edits and posts.
              onPressed: () => context.push(Routes.create, extra: draft),
            ),
          ),
        ],
      ),
    );
  }
}
