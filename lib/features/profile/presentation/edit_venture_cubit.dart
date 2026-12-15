import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_venture.dart';

enum EditVentureStatus { editing, saving, saved }

class EditVentureState extends Equatable {
  const EditVentureState({
    required this.venture,
    this.status = EditVentureStatus.editing,
    this.isExisting = false,
    this.failure,
  });

  final ProfileVenture venture;
  final EditVentureStatus status;

  /// Editing a venture that's already saved, so it can be removed.
  final bool isExisting;
  final Failure? failure;

  /// Why it can't be saved yet, or null.
  String? get problem => venture.problem;

  EditVentureState copyWith({
    ProfileVenture? venture,
    EditVentureStatus? status,
    Failure? Function()? failure,
  }) {
    return EditVentureState(
      venture: venture ?? this.venture,
      status: status ?? this.status,
      isExisting: isExisting,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => [venture, status, isExisting, failure];
}

/// Adds, edits or removes the signed-in student's venture (spec F18).
class EditVentureCubit extends Cubit<EditVentureState> {
  EditVentureCubit({
    required ProfileRepository profileRepository,
    ProfileVenture? existing,

    /// Starts a new venture with this name, e.g. one from the older
    /// directory that has no stage or one-liner yet.
    String? draftName,
  }) : _repository = profileRepository,
       super(
         EditVentureState(
           venture:
               existing ??
               ProfileVenture(name: draftName ?? '', stage: VentureStage.idea),
           isExisting: existing != null,
         ),
       );

  final ProfileRepository _repository;

  void edit({
    String? name,
    String? oneLiner,
    VentureStage? stage,
    String? url,
    String? lookingFor,
  }) {
    final v = state.venture;
    emit(
      state.copyWith(
        venture: ProfileVenture(
          id: v.id,
          name: name ?? v.name,
          oneLiner: oneLiner ?? v.oneLiner,
          stage: stage ?? v.stage,
          logoUrl: v.logoUrl,
          url: url ?? v.url,
          lookingFor: lookingFor ?? v.lookingFor,
        ),
        failure: () => null,
      ),
    );
  }

  Future<void> save() => _run(() => _repository.saveVenture(state.venture));

  Future<void> remove() => _run(_repository.deleteVenture);

  Future<void> _run(Future<Object?> Function() action) async {
    if (state.status == EditVentureStatus.saving) {
      return;
    }
    emit(state.copyWith(status: EditVentureStatus.saving, failure: () => null));
    try {
      await action();
      if (!isClosed) {
        emit(state.copyWith(status: EditVentureStatus.saved));
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: EditVentureStatus.editing,
            failure: () => asFailure(error),
          ),
        );
      }
    }
  }
}
