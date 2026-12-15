import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/events/domain/event.dart';
import 'package:the_network_app/features/events/domain/event_repository.dart';

enum AddEventStatus { editing, saving, saved, failure }

class AddEventState extends Equatable {
  const AddEventState({
    this.draft = const EventDraft(),
    this.errors = const {},
    this.status = AddEventStatus.editing,
    this.failure,
    this.created,
  });

  final EventDraft draft;

  /// Field problems, shown after the first attempt to save.
  final Map<EventField, String> errors;
  final AddEventStatus status;
  final Failure? failure;

  /// The event once it has been saved.
  final Event? created;

  bool get isSaving =>
      status == AddEventStatus.saving || status == AddEventStatus.saved;

  AddEventState copyWith({
    EventDraft? draft,
    Map<EventField, String>? errors,
    AddEventStatus? status,
    Failure? Function()? failure,
    Event? created,
  }) {
    return AddEventState(
      draft: draft ?? this.draft,
      errors: errors ?? this.errors,
      status: status ?? this.status,
      failure: failure != null ? failure() : this.failure,
      created: created ?? this.created,
    );
  }

  @override
  List<Object?> get props => [draft, errors, status, failure, created];
}

/// Drives the "Host an event" form.
class AddEventCubit extends Cubit<AddEventState> {
  AddEventCubit(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      super(const AddEventState());

  final EventRepository _repository;
  final DateTime Function() _clock;

  /// Records the form's values. Errors already on screen are re-checked so
  /// they clear as each field is fixed.
  void draftChanged(EventDraft draft) {
    emit(
      state.copyWith(
        draft: draft,
        errors: state.errors.isEmpty ? null : draft.errors(now: _clock()),
      ),
    );
  }

  /// Sets the day, keeping the chosen times (or 18:00 when none is set
  /// yet). The end moves with the start.
  void dayChanged(DateTime day) {
    final draft = state.draft;
    final start = draft.startTime;
    final end = draft.endTime;
    DateTime onDay(DateTime? time, {int hour = 18}) => DateTime(
      day.year,
      day.month,
      day.day,
      time?.hour ?? hour,
      time?.minute ?? 0,
    );
    draftChanged(
      draft.copyWith(
        startTime: onDay(start),
        endTime: end == null ? null : () => onDay(end),
      ),
    );
  }

  /// Sets the start time on the chosen day (today when none is set yet).
  void startTimeChanged(int hour, int minute) {
    final day = state.draft.startTime ?? _clock();
    draftChanged(
      state.draft.copyWith(
        startTime: DateTime(day.year, day.month, day.day, hour, minute),
      ),
    );
  }

  /// Sets the end time on the start's day, or clears it when null.
  void endTimeChanged(({int hour, int minute})? time) {
    if (time == null) {
      draftChanged(state.draft.copyWith(endTime: () => null));
      return;
    }
    final day = state.draft.startTime ?? _clock();
    draftChanged(
      state.draft.copyWith(
        endTime: () =>
            DateTime(day.year, day.month, day.day, time.hour, time.minute),
      ),
    );
  }

  /// Saves the event, or shows what is missing.
  Future<void> submit() async {
    if (state.isSaving) {
      return;
    }
    final errors = state.draft.errors(now: _clock());
    if (errors.isNotEmpty) {
      emit(state.copyWith(errors: errors, status: AddEventStatus.editing));
      return;
    }
    emit(
      state.copyWith(
        errors: const {},
        status: AddEventStatus.saving,
        failure: () => null,
      ),
    );
    try {
      final event = await _repository.createEvent(state.draft);
      if (isClosed) {
        return;
      }
      emit(state.copyWith(status: AddEventStatus.saved, created: event));
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          status: AddEventStatus.failure,
          failure: () => asFailure(error),
        ),
      );
    }
  }
}
