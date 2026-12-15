import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/analytics/analytics.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';
import 'package:the_network_app/features/people/domain/qr_code.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';

class MyCodeState extends Equatable {
  const MyCodeState({this.code, this.message});

  final QrCode? code;
  final String? message;

  @override
  List<Object?> get props => [code, message];
}

/// "Show my code" (spec F9): fetches a code and swaps in a new one before
/// it runs out, for as long as the screen is open.
class MyCodeCubit extends Cubit<MyCodeState> {
  MyCodeCubit(
    this._repository, {
    DateTime Function()? clock,
    Analytics? analytics,
  }) : _clock = clock ?? DateTime.now,
       _analytics = analytics,
       super(const MyCodeState());

  final PeopleRepository _repository;
  final Analytics? _analytics;
  bool _counted = false;
  final DateTime Function() _clock;
  Timer? _timer;

  /// Refresh this long before the code expires.
  static const Duration refreshAhead = Duration(minutes: 2);

  Future<void> load() async {
    _timer?.cancel();
    try {
      final code = await _repository.myQrCode();
      if (isClosed) return;
      if (!_counted) {
        _counted = true;
        _analytics?.track('qr_shown');
      }
      emit(MyCodeState(code: code));
      var wait = code.expiresAt.difference(_clock()) - refreshAhead;
      if (wait < const Duration(seconds: 30)) {
        wait = const Duration(seconds: 30);
      }
      _timer = Timer(wait, load);
    } on Failure catch (failure) {
      if (isClosed) return;
      emit(MyCodeState(code: state.code, message: failure.message));
      _timer = Timer(const Duration(seconds: 30), load);
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}

enum ScanStatus { scanning, resolving, found, failed }

class ScanState extends Equatable {
  const ScanState({
    this.status = ScanStatus.scanning,
    this.person,
    this.message,
    this.followBusy = false,
  });

  final ScanStatus status;
  final ScannedPerson? person;
  final String? message;
  final bool followBusy;

  ScanState copyWith({
    ScanStatus? status,
    ScannedPerson? Function()? person,
    String? Function()? message,
    bool? followBusy,
  }) {
    return ScanState(
      status: status ?? this.status,
      person: person != null ? person() : this.person,
      message: message != null ? message() : this.message,
      followBusy: followBusy ?? this.followBusy,
    );
  }

  @override
  List<Object?> get props => [status, person, message, followBusy];
}

/// "Scan their code" (spec F9).
class ScanCubit extends Cubit<ScanState> {
  ScanCubit({
    required PeopleRepository people,
    required ProfileRepository profiles,
    Analytics? analytics,
  }) : _people = people,
       _profiles = profiles,
       _analytics = analytics,
       super(const ScanState());

  final Analytics? _analytics;
  final PeopleRepository _people;
  final ProfileRepository _profiles;

  /// Only our own codes are looked up; anything else is ignored.
  static bool isOurs(String raw) => raw.trim().startsWith(qrScheme);

  /// True when [raw] was taken (the scanner should pause).
  Future<bool> scanned(String raw) async {
    if (state.status != ScanStatus.scanning || !isOurs(raw)) return false;
    emit(state.copyWith(status: ScanStatus.resolving, message: () => null));
    try {
      final person = await _people.resolveQr(raw.trim());
      _analytics?.track('qr_scanned', {'result': 'found'});
      if (isClosed) return true;
      emit(state.copyWith(status: ScanStatus.found, person: () => person));
    } on Failure catch (failure) {
      _analytics?.track('qr_scanned', {'result': 'failed'});
      if (isClosed) return true;
      emit(
        state.copyWith(
          status: ScanStatus.failed,
          message: () => failure.message,
        ),
      );
    }
    return true;
  }

  Future<void> toggleFollow() async {
    final found = state.person;
    if (found == null || found.isMe || state.followBusy) return;
    emit(state.copyWith(followBusy: true));
    try {
      if (found.following) {
        await _profiles.unfollow(found.person.id);
      } else {
        await _profiles.follow(found.person.id);
      }
      if (isClosed) return;
      emit(
        state.copyWith(
          followBusy: false,
          person: () => ScannedPerson(
            person: found.person,
            club: found.club,
            isMe: found.isMe,
            following: !found.following,
          ),
        ),
      );
    } on Failure catch (failure) {
      if (isClosed) return;
      emit(state.copyWith(followBusy: false, message: () => failure.message));
    }
  }

  /// Back to the viewfinder.
  void again() => emit(const ScanState());
}
