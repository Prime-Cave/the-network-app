import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';
import 'package:the_network_app/features/ventures/domain/venture_repository.dart';

enum AddVentureStatus { editing, saving, saved, failure }

class AddVentureState extends Equatable {
  const AddVentureState({
    this.draft = const VentureDraft(),
    this.errors = const {},
    this.status = AddVentureStatus.editing,
    this.failure,
    this.created,
  });

  final VentureDraft draft;

  /// Field problems, shown after the first attempt to save.
  final Map<VentureField, String> errors;
  final AddVentureStatus status;
  final Failure? failure;

  /// The venture once it has been saved.
  final Venture? created;

  bool get isSaving =>
      status == AddVentureStatus.saving || status == AddVentureStatus.saved;

  AddVentureState copyWith({
    VentureDraft? draft,
    Map<VentureField, String>? errors,
    AddVentureStatus? status,
    Failure? Function()? failure,
    Venture? created,
  }) {
    return AddVentureState(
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

/// Drives the "Add a venture" form.
class AddVentureCubit extends Cubit<AddVentureState> {
  AddVentureCubit(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      super(const AddVentureState());

  final VentureRepository _repository;
  final DateTime Function() _clock;

  /// Records the form's values. Errors already on screen are re-checked so
  /// they clear as each field is fixed.
  void draftChanged(VentureDraft draft) {
    emit(
      state.copyWith(
        draft: draft,
        errors: state.errors.isEmpty ? null : draft.errors(now: _clock()),
      ),
    );
  }

  /// Saves the venture, or shows what is missing.
  Future<void> submit() async {
    if (state.isSaving) {
      return;
    }
    final errors = state.draft.errors(now: _clock());
    if (errors.isNotEmpty) {
      emit(state.copyWith(errors: errors, status: AddVentureStatus.editing));
      return;
    }
    emit(
      state.copyWith(
        errors: const {},
        status: AddVentureStatus.saving,
        failure: () => null,
      ),
    );
    try {
      final venture = await _repository.createVenture(state.draft);
      if (isClosed) {
        return;
      }
      emit(state.copyWith(status: AddVentureStatus.saved, created: venture));
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          status: AddVentureStatus.failure,
          failure: () => asFailure(error),
        ),
      );
    }
  }
}
