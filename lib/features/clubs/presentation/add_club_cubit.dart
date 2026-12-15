import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';
import 'package:the_network_app/features/clubs/domain/club_repository.dart';

enum AddClubStatus { editing, saving, saved, failure }

class AddClubState extends Equatable {
  const AddClubState({
    this.draft = const ClubDraft(),
    this.errors = const {},
    this.status = AddClubStatus.editing,
    this.failure,
    this.created,
  });

  final ClubDraft draft;

  /// Field problems, shown after the first attempt to save.
  final Map<ClubField, String> errors;
  final AddClubStatus status;
  final Failure? failure;

  /// The club once it has been saved.
  final Club? created;

  bool get isSaving =>
      status == AddClubStatus.saving || status == AddClubStatus.saved;

  AddClubState copyWith({
    ClubDraft? draft,
    Map<ClubField, String>? errors,
    AddClubStatus? status,
    Failure? Function()? failure,
    Club? created,
  }) {
    return AddClubState(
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

/// Drives the "Start a club" form.
class AddClubCubit extends Cubit<AddClubState> {
  AddClubCubit(this._repository) : super(const AddClubState());

  final ClubRepository _repository;

  /// Records the form's values. Errors already on screen are re-checked so
  /// they clear as each field is fixed.
  void draftChanged(ClubDraft draft) {
    emit(
      state.copyWith(
        draft: draft,
        errors: state.errors.isEmpty ? null : draft.errors(),
      ),
    );
  }

  /// Saves the club, or shows what is missing.
  Future<void> submit() async {
    if (state.isSaving) {
      return;
    }
    final errors = state.draft.errors();
    if (errors.isNotEmpty) {
      emit(state.copyWith(errors: errors, status: AddClubStatus.editing));
      return;
    }
    emit(
      state.copyWith(
        errors: const {},
        status: AddClubStatus.saving,
        failure: () => null,
      ),
    );
    try {
      final club = await _repository.createClub(state.draft);
      if (isClosed) {
        return;
      }
      emit(state.copyWith(status: AddClubStatus.saved, created: club));
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          status: AddClubStatus.failure,
          failure: () => asFailure(error),
        ),
      );
    }
  }
}
