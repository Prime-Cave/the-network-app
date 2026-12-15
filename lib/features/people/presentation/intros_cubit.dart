import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/analytics/analytics.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/people/domain/intro.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';

enum IntrosStatus { loading, ready, failure }

class IntrosState extends Equatable {
  const IntrosState({
    this.status = IntrosStatus.loading,
    this.intros = const [],
    this.log = const [],
    this.busyId,
    this.message,
    this.meetTodayLater = false,
  });

  final IntrosStatus status;

  /// Today's three, in rank order, with what happened to each.
  final List<Intro> intros;

  /// "You said hi to Maria", oldest first (spec F6).
  final List<String> log;

  /// The intro being skipped or greeted.
  final String? busyId;

  /// Why the last action failed.
  final String? message;

  /// Home's "Later" folded Meet today into a strip (spec F3).
  final bool meetTodayLater;

  /// Cards still to answer, in order.
  List<Intro> get deck => [
    for (final i in intros)
      if (i.isOpen) i,
  ];

  /// Home's card: the first of the three while it is unanswered.
  Intro? get meetToday {
    final first = intros.firstOrNull;
    return first != null && first.isOpen ? first : null;
  }

  /// All three answered: "That's today's three."
  bool get finished =>
      status == IntrosStatus.ready && intros.isNotEmpty && deck.isEmpty;

  IntrosState copyWith({
    IntrosStatus? status,
    List<Intro>? intros,
    List<String>? log,
    String? Function()? busyId,
    String? Function()? message,
    bool? meetTodayLater,
  }) {
    return IntrosState(
      status: status ?? this.status,
      intros: intros ?? this.intros,
      log: log ?? this.log,
      busyId: busyId != null ? busyId() : this.busyId,
      message: message != null ? message() : this.message,
      meetTodayLater: meetTodayLater ?? this.meetTodayLater,
    );
  }

  @override
  List<Object?> get props => [
    status,
    intros,
    log,
    busyId,
    message,
    meetTodayLater,
  ];
}

/// Today's three (spec F6), shared by People and Home's Meet today.
class IntrosCubit extends Cubit<IntrosState> {
  IntrosCubit(this._repository, {Analytics? analytics})
    : _analytics = analytics,
      super(const IntrosState());

  final PeopleRepository _repository;
  final Analytics? _analytics;

  /// Intros already counted as shown, so a reload doesn't count twice.
  final Set<String> _shown = {};

  Future<void> load() async {
    emit(state.copyWith(status: IntrosStatus.loading, message: () => null));
    try {
      final day = await _repository.today();
      for (final intro in day.items) {
        if (intro.isOpen && _shown.add(intro.id)) {
          _analytics?.track('intro_shown');
        }
      }
      emit(
        state.copyWith(
          status: IntrosStatus.ready,
          intros: day.items,
          log: [
            for (final i in day.items)
              if (_logLine(i) case final line?) line,
          ],
        ),
      );
    } on Failure catch (failure) {
      emit(
        state.copyWith(
          status: IntrosStatus.failure,
          message: () => failure.message,
        ),
      );
    }
  }

  /// "Not today". True when it went through.
  Future<bool> skip(Intro intro) => _act(intro, IntroState.skipped, () async {
    await _repository.skipIntro(intro.id);
    _analytics?.track('intro_skipped');
  });

  /// "Say hi". True when it went through; the screen then opens the chat.
  Future<bool> sayHi(Intro intro) => _act(intro, IntroState.saidHi, () async {
    await _repository.sayHi(intro.id);
    _analytics?.track('intro_said_hi');
  });

  /// Home's "Later".
  void later() => emit(state.copyWith(meetTodayLater: true));

  Future<bool> _act(
    Intro intro,
    IntroState next,
    Future<void> Function() call,
  ) async {
    if (state.busyId != null || !intro.isOpen) return false;
    final before = state;
    final updated = intro.copyWith(state: next);
    // Optimistic: the card flies out straight away.
    emit(
      state.copyWith(
        busyId: () => intro.id,
        message: () => null,
        intros: [for (final i in state.intros) i.id == intro.id ? updated : i],
        log: [...state.log, ?_logLine(updated)],
      ),
    );
    try {
      await call();
      emit(state.copyWith(busyId: () => null));
      return true;
    } on Failure catch (failure) {
      emit(before.copyWith(busyId: () => null, message: () => failure.message));
      return false;
    }
  }

  static String? _logLine(Intro intro) => switch (intro.state) {
    IntroState.saidHi => 'You said hi to ${intro.person.firstName}',
    IntroState.skipped => 'Not today for ${intro.person.firstName}',
    IntroState.shown => null,
  };
}
