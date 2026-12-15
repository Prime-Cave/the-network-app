import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/switch_row.dart';
import 'package:the_network_app/features/compass/domain/compass.dart';
import 'package:the_network_app/features/feed/presentation/create_post_cubit.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';
import 'package:the_network_app/features/media/presentation/photo_alt_field.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';

/// Create a post (spec F4), a full-screen sheet over the app.
class CreateScreen extends StatefulWidget {
  const CreateScreen({
    super.key,
    this.universityName = 'your university',
    this.now,
  });

  /// For the audience label "To everyone at" and the university.
  final String universityName;
  final DateTime? now;

  @override
  State<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends State<CreateScreen> {
  final _text = TextEditingController();
  final _alt = TextEditingController();
  final _textFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // A Compass draft opens Create with its text ("Edit and post").
    _text.text = context.read<CreatePostCubit>().state.text;
  }

  @override
  void dispose() {
    _text.dispose();
    _alt.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(CreatePostCubit cubit) async {
    final picker = context.read<PhotoPicker>();
    try {
      final bytes = await picker.pickPhoto(
        maxEdge: CreatePostCubit.photoMaxEdge,
        quality: CreatePostCubit.photoQuality,
      );
      if (bytes != null) cubit.setPhoto(bytes);
    } catch (_) {
      if (mounted) showAppToast(context, "Your photos couldn't be opened.");
    }
  }

  Future<void> _pickWhen(CreatePostCubit cubit, DateTime? current) async {
    final now = widget.now ?? DateTime.now();
    final start = current ?? now.add(const Duration(days: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(start),
    );
    if (time == null) return;
    cubit.setEventStartsAt(
      DateTime(date.year, date.month, date.day, time.hour, time.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cubit = context.read<CreatePostCubit>();
    return BlocConsumer<CreatePostCubit, CreatePostState>(
      listenWhen: (a, b) =>
          (a.created == null && b.created != null) ||
          (b.failure != null && a.failure != b.failure),
      listener: (context, state) {
        final created = state.created;
        if (created != null) {
          showAppToast(
            context,
            created.held ? "Held for review. We'll let you know." : 'Posted',
          );
          context.pop();
          return;
        }
        final failure = state.failure;
        if (failure != null) showAppToast(context, failure.message);
      },
      builder: (context, state) {
        final intent = state.intent;
        final length = state.text.trim().length;
        return PopScope(
          // Leaving while the nudge shows counts as abandoning the post.
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) cubit.abandon();
          },
          child: Scaffold(
            backgroundColor: t.bg,
            appBar: ScreenHeader(
              leading: AppButton.ghost(
                label: 'Cancel',
                onPressed: () => context.pop(),
              ),
              titleWidget: Text(
                'To everyone at ${widget.universityName}',
                style: AppText.meta.copyWith(color: t.muted),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                AppButton.primary(
                  key: const Key('create-post'),
                  label: 'Post',
                  loading: state.submitting,
                  onPressed: state.canPost && state.nudge == null
                      ? cubit.submit
                      : null,
                ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
              children: [
                if (state.intents.isNotEmpty)
                  ChoiceChipRow(
                    key: const Key('create-intents'),
                    labels: [for (final i in state.intents) i.label],
                    selected: intent == null
                        ? null
                        : state.intents.indexWhere((i) => i.id == intent.id),
                    onSelected: (index) =>
                        cubit.toggleIntent(state.intents[index]),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpace.s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (intent != null && intent.lead.isNotEmpty)
                        Text(
                          intent.lead,
                          key: const Key('create-lead'),
                          style: AppText.heading.copyWith(color: t.text),
                        ),
                      TextField(
                        key: const Key('create-text'),
                        controller: _text,
                        focusNode: _textFocus,
                        onChanged: cubit.setText,
                        autofocus: true,
                        minLines: 4,
                        maxLines: null,
                        style: AppText.body.copyWith(color: t.text),
                        // The page is the field: no edge, resting or focused.
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          hintText: intent?.placeholder.isNotEmpty == true
                              ? intent!.placeholder
                              : 'Looking for someone? Say it here.',
                          hintStyle: AppText.body.copyWith(color: t.muted),
                        ),
                      ),
                      if (length >= AppConfig.postCounterFrom)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            '$length / ${AppConfig.postMaxLength}',
                            key: const Key('create-counter'),
                            style: AppText.meta.copyWith(
                              color: length > AppConfig.postMaxLength
                                  ? t.danger
                                  : t.muted,
                            ),
                          ),
                        ),
                      if (state.photo != null) ...[
                        const SizedBox(height: AppSpace.s3),
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppRadius.input,
                              ),
                              child: AspectRatio(
                                aspectRatio: 4 / 3,
                                child: Image.memory(
                                  state.photo!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) =>
                                      ColoredBox(color: t.sunk),
                                ),
                              ),
                            ),
                            Positioned(
                              top: AppSpace.s1,
                              right: AppSpace.s1,
                              child: IconButton.filledTonal(
                                tooltip: 'Remove photo',
                                onPressed: () {
                                  _alt.clear();
                                  cubit.removePhoto();
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.s2),
                        PhotoAltField(
                          key: const Key('create-photo-alt'),
                          controller: _alt,
                          onChanged: cubit.setPhotoAlt,
                        ),
                      ],
                      if (state.showsEvent) ...[
                        const SizedBox(height: AppSpace.s4),
                        _EventFields(
                          state: state,
                          now: widget.now ?? DateTime.now(),
                          onPickWhen: () =>
                              _pickWhen(cubit, state.eventStartsAt),
                        ),
                      ],
                      if (state.nudge != null) ...[
                        const SizedBox(height: AppSpace.s3),
                        _NudgeCard(
                          sending: state.submitting,
                          onEdit: () {
                            cubit.editAfterNudge();
                            _textFocus.requestFocus();
                          },
                          onSendForReview: cubit.sendForReview,
                        ),
                      ],
                      if (state.suggestion != null ||
                          state.helpNote != null) ...[
                        const SizedBox(height: AppSpace.s3),
                        _SuggestionCard(
                          suggestion: state.suggestion,
                          note: state.helpNote,
                          onUse: () {
                            _text.text = state.suggestion ?? _text.text;
                            cubit.useSuggestion();
                            _textFocus.requestFocus();
                          },
                          onDismiss: cubit.dismissSuggestion,
                        ),
                      ],
                      if (state.problem != null) ...[
                        const SizedBox(height: AppSpace.s3),
                        Text(
                          state.problem!,
                          key: const Key('create-problem'),
                          style: AppText.meta.copyWith(color: t.danger),
                        ),
                      ],
                      const SizedBox(height: AppSpace.s4),
                      Row(
                        children: [
                          IconButton(
                            key: const Key('create-photo'),
                            tooltip: 'Add a photo',
                            onPressed: state.photo == null
                                ? () => _pickPhoto(cubit)
                                : null,
                            icon: Icon(Icons.image_outlined, color: t.text),
                          ),
                          if (cubit.canHelp)
                            AppButton.ghost(
                              key: const Key('create-help-write'),
                              icon: Icons.auto_awesome_outlined,
                              label: state.helping
                                  ? 'Thinking…'
                                  : 'Help me write',
                              onPressed: state.helping
                                  ? null
                                  : cubit.helpMeWrite,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.s2),
                      SwitchRow(
                        key: const Key('create-allow-comments'),
                        label: 'Allow comments',
                        subtitle: state.allowComments
                            ? 'Anyone who can see it can comment. Reply '
                                  'still opens a private chat.'
                            : 'Only Reply, in a private chat.',
                        value: state.allowComments,
                        onChanged: cubit.setAllowComments,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Compass's suggestion for the draft: used only if the student taps Use
/// this (spec F12: every output is a suggestion).
class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.suggestion,
    required this.note,
    required this.onUse,
    required this.onDismiss,
  });

  final String? suggestion;
  final String? note;
  final VoidCallback onUse;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = suggestion;
    return Container(
      key: const Key('create-suggestion'),
      padding: const EdgeInsets.all(AppSpace.s4),
      decoration: BoxDecoration(
        color: t.accentSoft,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_outlined, size: 16, color: t.accent),
              const SizedBox(width: AppSpace.s2),
              Text(
                'Compass suggests',
                style: AppText.caption.copyWith(color: t.accent),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s2),
          Text(text ?? note ?? '', style: AppText.body.copyWith(color: t.text)),
          const SizedBox(height: AppSpace.s2),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton.ghost(
                key: const Key('suggestion-dismiss'),
                label: text == null ? 'OK' : 'Keep mine',
                onPressed: onDismiss,
              ),
              if (text != null)
                AppButton.ghost(
                  key: const Key('suggestion-use'),
                  label: 'Use this',
                  onPressed: onUse,
                ),
            ],
          ),
          Text(compassFooter, style: AppText.meta.copyWith(color: t.muted)),
        ],
      ),
    );
  }
}

/// The anti-bullying nudge (spec F4 step 3): role alert, danger ring.
class _NudgeCard extends StatelessWidget {
  const _NudgeCard({
    required this.sending,
    required this.onEdit,
    required this.onSendForReview,
  });

  final bool sending;
  final VoidCallback onEdit;
  final VoidCallback onSendForReview;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      liveRegion: true,
      label: 'Alert',
      child: Container(
        key: const Key('create-nudge'),
        padding: const EdgeInsets.all(AppSpace.s4),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: t.danger, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.shield_outlined, color: t.danger),
                const SizedBox(width: AppSpace.s2),
                Expanded(
                  child: Text(
                    'This could hurt someone',
                    style: AppText.bodyStrong.copyWith(color: t.text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s2),
            Text(nudgeMessage, style: AppText.body.copyWith(color: t.text)),
            const SizedBox(height: AppSpace.s4),
            AppButton.primary(
              key: const Key('nudge-edit'),
              label: 'Edit post',
              onPressed: onEdit,
              expand: true,
            ),
            const SizedBox(height: AppSpace.s2),
            AppButton.quiet(
              key: const Key('nudge-review'),
              label: 'Send for review',
              onPressed: sending ? null : onSendForReview,
              expand: true,
            ),
          ],
        ),
      ),
    );
  }
}

/// Title, date and time, and place for Going to and Event posts (spec F17).
class _EventFields extends StatelessWidget {
  const _EventFields({
    required this.state,
    required this.now,
    required this.onPickWhen,
  });

  final CreatePostState state;
  final DateTime now;
  final VoidCallback onPickWhen;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cubit = context.read<CreatePostCubit>();
    final when = state.eventStartsAt;
    return Container(
      key: const Key('create-event'),
      padding: const EdgeInsets.all(AppSpace.s3),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: t.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('The event', style: AppText.bodyStrong.copyWith(color: t.text)),
          const SizedBox(height: AppSpace.s2),
          TextField(
            key: const Key('create-event-title'),
            onChanged: cubit.setEventTitle,
            maxLength: 80,
            decoration: appInputDecoration(context, hintText: 'What is it?'),
          ),
          AppButton.quiet(
            key: const Key('create-event-when'),
            icon: Icons.event_rounded,
            label: when == null
                ? 'Choose date and time'
                : formatEventTime(when, null, now: now),
            onPressed: onPickWhen,
          ),
          const SizedBox(height: AppSpace.s2),
          TextField(
            key: const Key('create-event-place'),
            onChanged: cubit.setEventPlace,
            maxLength: 80,
            decoration: appInputDecoration(context, hintText: 'Where?'),
          ),
        ],
      ),
    );
  }
}
