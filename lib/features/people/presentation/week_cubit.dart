import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';
import 'package:the_network_app/features/people/domain/place.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';

enum WeekStatus { loading, ready, failure, saving, saved }

/// "Where are you going this week?": this week's events and the open clubs.
/// Picking an event is Going (the event's RSVP); picking a club joins it.
/// Nothing changes until Done.
class WeekState extends Equatable {
  const WeekState({
    this.status = WeekStatus.loading,
    this.events = const [],
    this.clubs = const [],
    this.pickedEvents = const {},
    this.pickedClubs = const {},
    this.message,
  });

  final WeekStatus status;
  final List<PostEvent> events;

  /// Clubs the student is already in come back with `mine`, and stay picked.
  final List<Place> clubs;
  final Set<String> pickedEvents;

  /// New clubs to join on Done.
  final Set<String> pickedClubs;

  /// Why saving failed.
  final String? message;

  bool clubPicked(Place club) => club.mine || pickedClubs.contains(club.id);

  WeekState copyWith({
    WeekStatus? status,
    List<PostEvent>? events,
    List<Place>? clubs,
    Set<String>? pickedEvents,
    Set<String>? pickedClubs,
    String? Function()? message,
  }) => WeekState(
    status: status ?? this.status,
    events: events ?? this.events,
    clubs: clubs ?? this.clubs,
    pickedEvents: pickedEvents ?? this.pickedEvents,
    pickedClubs: pickedClubs ?? this.pickedClubs,
    message: message != null ? message() : this.message,
  );

  @override
  List<Object?> get props => [
    status,
    events,
    clubs,
    pickedEvents,
    pickedClubs,
    message,
  ];
}

class WeekCubit extends Cubit<WeekState> {
  WeekCubit({required PostRepository posts, required PeopleRepository people})
    : _posts = posts,
      _people = people,
      super(const WeekState());

  final PostRepository _posts;
  final PeopleRepository _people;

  static const notSaved = 'Not saved. Check your connection and try again.';

  Future<void> start() async {
    emit(state.copyWith(status: WeekStatus.loading, message: () => null));
    try {
      final (events, clubs) = await (
        _posts.upcomingEvents(),
        _people.places(PlaceCategory.club),
      ).wait;
      emit(
        state.copyWith(
          status: WeekStatus.ready,
          events: events,
          clubs: clubs,
          pickedEvents: {
            for (final e in events)
              if (e.going) e.id,
          },
          pickedClubs: const {},
        ),
      );
    } on ParallelWaitError<dynamic, dynamic> {
      emit(state.copyWith(status: WeekStatus.failure));
    } on Failure {
      emit(state.copyWith(status: WeekStatus.failure));
    }
  }

  void toggleEvent(String eventId) {
    if (state.status != WeekStatus.ready) return;
    final picked = {...state.pickedEvents};
    if (!picked.remove(eventId)) picked.add(eventId);
    emit(state.copyWith(pickedEvents: picked, message: () => null));
  }

  /// Clubs already joined stay picked: leaving happens in the group chat.
  void toggleClub(String clubId) {
    if (state.status != WeekStatus.ready) return;
    if (state.clubs.any((c) => c.id == clubId && c.mine)) return;
    final picked = {...state.pickedClubs};
    if (!picked.remove(clubId)) picked.add(clubId);
    emit(state.copyWith(pickedClubs: picked, message: () => null));
  }

  /// Applies only what changed. A failure keeps the picks for a retry.
  Future<void> save() async {
    if (state.status != WeekStatus.ready) return;
    emit(state.copyWith(status: WeekStatus.saving, message: () => null));
    var events = state.events;
    var clubs = state.clubs;
    try {
      for (final event in state.events) {
        final picked = state.pickedEvents.contains(event.id);
        if (picked == event.going) continue;
        final result = await _posts.setGoing(event.id, going: picked);
        events = [
          for (final e in events)
            e.id == event.id
                ? e.copyWith(going: result.going, goingCount: result.goingCount)
                : e,
        ];
      }
      for (final clubId in state.pickedClubs) {
        await _people.joinPlace(clubId);
        clubs = [
          for (final c in clubs)
            c.id == clubId
                ? Place(id: c.id, label: c.label, note: c.note, mine: true)
                : c,
        ];
      }
      emit(
        state.copyWith(
          status: WeekStatus.saved,
          events: events,
          clubs: clubs,
          pickedClubs: const {},
        ),
      );
    } on Failure {
      // What did go through is kept, so a retry doesn't repeat it.
      emit(
        state.copyWith(
          status: WeekStatus.ready,
          events: events,
          clubs: clubs,
          pickedClubs: {
            for (final id in state.pickedClubs)
              if (!clubs.any((c) => c.id == id && c.mine)) id,
          },
          message: () => notSaved,
        ),
      );
    }
  }
}
