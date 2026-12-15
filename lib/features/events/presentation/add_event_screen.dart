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
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/form_widgets.dart';
import 'package:the_network_app/core/widgets/primary_button.dart';
import 'package:the_network_app/features/events/domain/event.dart';
import 'package:the_network_app/features/events/presentation/add_event_cubit.dart';

/// Creates an event hosted by the signed-in student.
///
/// Expects an [AddEventCubit] to be provided above it.
class AddEventScreen extends StatefulWidget {
  const AddEventScreen({super.key});

  @override
  State<AddEventScreen> createState() => _AddEventScreenState();
}

class _AddEventScreenState extends State<AddEventScreen> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _description = TextEditingController();
  final TextEditingController _location = TextEditingController();
  final TextEditingController _capacity = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    _capacity.dispose();
    super.dispose();
  }

  void _onStateChanged(BuildContext context, AddEventState state) {
    final failure = state.failure;
    final created = state.created;
    if (state.status == AddEventStatus.saved && created != null) {
      showAppToast(context, 'Event created');
      context.pushReplacement(Routes.event(created.id));
    } else if (state.status == AddEventStatus.failure && failure != null) {
      showAppToast(context, failure.message);
    }
  }

  Future<void> _pickDay(BuildContext context) async {
    final cubit = context.read<AddEventCubit>();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: cubit.state.draft.startTime ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) {
      cubit.dayChanged(picked);
    }
  }

  Future<void> _pickStart(BuildContext context) async {
    final cubit = context.read<AddEventCubit>();
    final start = cubit.state.draft.startTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: start == null
          ? const TimeOfDay(hour: 18, minute: 0)
          : TimeOfDay.fromDateTime(start),
    );
    if (picked != null) {
      cubit.startTimeChanged(picked.hour, picked.minute);
    }
  }

  Future<void> _pickEnd(BuildContext context) async {
    final cubit = context.read<AddEventCubit>();
    final draft = cubit.state.draft;
    final initial =
        draft.endTime ??
        draft.startTime?.add(AppConfig.eventDefaultLength) ??
        DateTime.now();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (picked != null) {
      cubit.endTimeChanged((hour: picked.hour, minute: picked.minute));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AddEventCubit>();

    void update(EventDraft Function(EventDraft draft) change) {
      cubit.draftChanged(change(cubit.state.draft));
    }

    return BlocListener<AddEventCubit, AddEventState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: _onStateChanged,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Host an event'),
              Expanded(
                child: BlocBuilder<AddEventCubit, AddEventState>(
                  buildWhen: (previous, current) =>
                      previous.errors != current.errors ||
                      previous.draft.startTime != current.draft.startTime ||
                      previous.draft.endTime != current.draft.endTime,
                  builder: (context, state) {
                    final draft = state.draft;
                    final errors = state.errors;
                    final start = draft.startTime;
                    final end = draft.endTime;
                    final now = DateTime.now();
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.s4,
                        AppSpace.s3,
                        AppSpace.s4,
                        AppSpace.s5,
                      ),
                      children: [
                        LabeledField(
                          label: 'Title',
                          child: TextField(
                            controller: _title,
                            maxLength: AppConfig.eventTitleMaxLength,
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (value) =>
                                update((draft) => draft.copyWith(title: value)),
                            decoration: appInputDecoration(
                              context,
                              hintText: 'Study session, workshop, party…',
                              errorText: errors[EventField.title],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpace.s3),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: LabeledField(
                                label: 'Day',
                                child: _PickerField(
                                  label: 'Day',
                                  value: start == null
                                      ? null
                                      : formatEventDate(start, now: now),
                                  hint: 'Choose',
                                  icon: Icons.calendar_today_rounded,
                                  onTap: () => _pickDay(context),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpace.s3),
                            Expanded(
                              flex: 2,
                              child: LabeledField(
                                label: 'Starts',
                                child: _PickerField(
                                  label: 'Start time',
                                  value: start == null
                                      ? null
                                      : formatClockTime(start),
                                  hint: '18:00',
                                  icon: Icons.schedule_rounded,
                                  onTap: () => _pickStart(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (errors[EventField.start] case final error?)
                          _ErrorLine(error),
                        const SizedBox(height: AppSpace.s4),
                        LabeledField(
                          label: 'Ends (optional)',
                          child: _PickerField(
                            label: 'End time',
                            value: end == null ? null : formatClockTime(end),
                            hint: 'No end time',
                            icon: Icons.schedule_rounded,
                            onTap: () => _pickEnd(context),
                            onClear: end == null
                                ? null
                                : () => cubit.endTimeChanged(null),
                          ),
                        ),
                        if (errors[EventField.end] case final error?)
                          _ErrorLine(error),
                        const SizedBox(height: AppSpace.s4),
                        LabeledField(
                          label: 'Where',
                          child: TextField(
                            controller: _location,
                            maxLength: AppConfig.eventLocationMaxLength,
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (value) => update(
                              (draft) => draft.copyWith(location: value),
                            ),
                            decoration: appInputDecoration(
                              context,
                              hintText: 'Room, building or address',
                              errorText: errors[EventField.location],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpace.s3),
                        LabeledField(
                          label: 'What will happen?',
                          child: TextField(
                            controller: _description,
                            minLines: 3,
                            maxLines: 8,
                            maxLength: AppConfig.eventDescriptionMaxLength,
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (value) => update(
                              (draft) => draft.copyWith(description: value),
                            ),
                            decoration: appInputDecoration(
                              context,
                              hintText: 'What to expect and what to bring',
                              errorText: errors[EventField.description],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpace.s3),
                        LabeledField(
                          label: 'Seats (optional)',
                          child: TextField(
                            controller: _capacity,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(5),
                            ],
                            onChanged: (value) => update(
                              (draft) => draft.copyWith(capacity: value),
                            ),
                            decoration: appInputDecoration(
                              context,
                              hintText: 'No limit',
                              errorText: errors[EventField.capacity],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.s4,
                  AppSpace.s2,
                  AppSpace.s4,
                  AppSpace.s5,
                ),
                child: BlocSelector<AddEventCubit, AddEventState, bool>(
                  selector: (state) => state.isSaving,
                  builder: (context, isSaving) {
                    return PrimaryButton(
                      label: 'Create event',
                      isLoading: isSaving,
                      onPressed: cubit.submit,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Looks like a text field; opens a date or time picker when tapped.
class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.value,
    required this.hint,
    required this.icon,
    required this.onTap,
    this.onClear,
  });

  /// For screen readers.
  final String label;
  final String? value;
  final String hint;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final value = this.value;
    final onClear = this.onClear;

    return Semantics(
      button: true,
      label: '$label: ${value ?? hint}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: InputDecorator(
          decoration: appInputDecoration(
            context,
            prefixIcon: Icon(icon, size: 20, color: colors.outline),
            suffixIcon: onClear == null
                ? null
                : IconButton(
                    onPressed: onClear,
                    tooltip: 'Clear $label',
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
          child: Text(
            value ?? hint,
            style: context.textStyles.bodyLarge?.copyWith(
              color: value == null ? colors.outline : colors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s1, left: AppSpace.s3),
      child: Text(
        message,
        style: context.textStyles.bodySmall?.copyWith(
          color: context.colors.error,
        ),
      ),
    );
  }
}
