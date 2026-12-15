import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/compass/domain/compass.dart';
import 'package:the_network_app/features/compass/domain/compass_repository.dart';

enum CompassStatus { loading, loaded, failure }

class CompassState extends Equatable {
  const CompassState({
    this.status = CompassStatus.loading,
    this.turns = const [],
    this.sending = false,
    this.failure,
    this.sendFailure,
  });

  final CompassStatus status;

  /// Oldest first.
  final List<CompassTurn> turns;
  final bool sending;
  final Failure? failure;

  /// Why the latest question didn't go (offline, the daily limit…).
  final Failure? sendFailure;

  CompassState copyWith({
    CompassStatus? status,
    List<CompassTurn>? turns,
    bool? sending,
    Failure? Function()? failure,
    Failure? Function()? sendFailure,
  }) {
    return CompassState(
      status: status ?? this.status,
      turns: turns ?? this.turns,
      sending: sending ?? this.sending,
      failure: failure != null ? failure() : this.failure,
      sendFailure: sendFailure != null ? sendFailure() : this.sendFailure,
    );
  }

  @override
  List<Object?> get props => [status, turns, sending, failure, sendFailure];
}

/// A conversation with Compass (spec F12).
class CompassCubit extends Cubit<CompassState> {
  CompassCubit(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      super(const CompassState());

  final CompassRepository _repository;
  final DateTime Function() _clock;
  int _local = 0;

  Future<void> load() async {
    emit(state.copyWith(status: CompassStatus.loading, failure: () => null));
    try {
      final turns = await _repository.history();
      if (!isClosed) {
        emit(state.copyWith(status: CompassStatus.loaded, turns: turns));
      }
    } catch (error) {
      if (!isClosed) {
        // History is a nicety: a fresh conversation still works.
        emit(
          state.copyWith(
            status: CompassStatus.loaded,
            failure: () => asFailure(error),
          ),
        );
      }
    }
  }

  /// Asks Compass. The question shows at once; the reply follows.
  Future<void> ask(String text) async {
    final question = text.trim();
    if (question.isEmpty || state.sending) return;
    final mine = CompassTurn.mine(
      id: 'local_${++_local}',
      text: question,
      createdAt: _clock(),
    );
    emit(
      state.copyWith(
        turns: [...state.turns, mine],
        sending: true,
        sendFailure: () => null,
      ),
    );
    try {
      final reply = await _repository.ask(question);
      if (!isClosed) {
        emit(state.copyWith(turns: [...state.turns, reply], sending: false));
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            turns: [
              for (final t in state.turns)
                if (t.id != mine.id) t,
            ],
            sending: false,
            sendFailure: () => asFailure(error),
          ),
        );
      }
    }
  }

  /// "Delete Compass history".
  Future<void> clearHistory() async {
    try {
      await _repository.clearHistory();
      if (!isClosed) emit(state.copyWith(turns: const []));
    } catch (error) {
      if (!isClosed) emit(state.copyWith(sendFailure: () => asFailure(error)));
    }
  }
}
