import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/analytics/analytics.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';
import 'package:the_network_app/features/people/domain/person.dart';
import 'package:the_network_app/features/people/domain/place.dart';

enum LoadStatus { idle, loading, ready, failure }

class FindState extends Equatable {
  const FindState({
    this.query = '',
    this.searchStatus = LoadStatus.idle,
    this.results = const [],
    this.category = PlaceCategory.intake,
    this.placesStatus = LoadStatus.idle,
    this.places = const [],
    this.placeId,
    this.peopleStatus = LoadStatus.idle,
    this.people = const [],
    this.nextCursor,
    this.loadingMore = false,
    this.message,
  });

  final String query;
  final LoadStatus searchStatus;
  final List<Person> results;
  final PlaceCategory category;
  final LoadStatus placesStatus;
  final List<Place> places;

  /// The selected place.
  final String? placeId;
  final LoadStatus peopleStatus;
  final List<Person> people;
  final String? nextCursor;
  final bool loadingMore;

  /// Why the people list or search failed (an event you didn't go to).
  final String? message;

  /// Searching once two characters are typed (spec F7).
  bool get searching => FindCubit.termOf(query) != null;

  Place? get place => places.where((p) => p.id == placeId).firstOrNull;

  FindState copyWith({
    String? query,
    LoadStatus? searchStatus,
    List<Person>? results,
    PlaceCategory? category,
    LoadStatus? placesStatus,
    List<Place>? places,
    String? Function()? placeId,
    LoadStatus? peopleStatus,
    List<Person>? people,
    String? Function()? nextCursor,
    bool? loadingMore,
    String? Function()? message,
  }) {
    return FindState(
      query: query ?? this.query,
      searchStatus: searchStatus ?? this.searchStatus,
      results: results ?? this.results,
      category: category ?? this.category,
      placesStatus: placesStatus ?? this.placesStatus,
      places: places ?? this.places,
      placeId: placeId != null ? placeId() : this.placeId,
      peopleStatus: peopleStatus ?? this.peopleStatus,
      people: people ?? this.people,
      nextCursor: nextCursor != null ? nextCursor() : this.nextCursor,
      loadingMore: loadingMore ?? this.loadingMore,
      message: message != null ? message() : this.message,
    );
  }

  @override
  List<Object?> get props => [
    query,
    searchStatus,
    results,
    category,
    placesStatus,
    places,
    placeId,
    peopleStatus,
    people,
    nextCursor,
    loadingMore,
    message,
  ];
}

/// Find someone you've seen around (spec F7).
class FindCubit extends Cubit<FindState> {
  FindCubit(
    this._repository, {
    this.debounce = defaultDebounce,
    Analytics? analytics,
  }) : _analytics = analytics,
       super(const FindState());

  final PeopleRepository _repository;
  final Analytics? _analytics;
  final Duration debounce;

  static const Duration defaultDebounce = Duration(milliseconds: 250);

  Timer? _timer;
  int _searchRequest = 0;
  int _placesRequest = 0;
  int _peopleRequest = 0;

  /// The search term without a leading "@", or null if under 2 characters.
  static String? termOf(String query) {
    final term = query.trim().replaceFirst(RegExp('^@+'), '');
    return term.length >= 2 ? query.trim() : null;
  }

  /// Opens on the student's own intake.
  Future<void> start() => selectCategory(PlaceCategory.intake);

  void queryChanged(String query) {
    _timer?.cancel();
    final term = termOf(query);
    _searchRequest++;
    if (term == null) {
      emit(
        state.copyWith(
          query: query,
          searchStatus: LoadStatus.idle,
          results: const [],
        ),
      );
      return;
    }
    emit(state.copyWith(query: query, searchStatus: LoadStatus.loading));
    _timer = Timer(debounce, () => _search(term));
  }

  Future<void> _search(String term) async {
    final request = ++_searchRequest;
    try {
      final results = await _repository.search(term);
      if (request != _searchRequest || isClosed) return;
      emit(state.copyWith(searchStatus: LoadStatus.ready, results: results));
    } on Failure catch (failure) {
      if (request != _searchRequest || isClosed) return;
      emit(
        state.copyWith(
          searchStatus: LoadStatus.failure,
          message: () => failure.message,
        ),
      );
    }
  }

  Future<void> selectCategory(PlaceCategory category) async {
    final request = ++_placesRequest;
    _peopleRequest++;
    emit(
      state.copyWith(
        category: category,
        placesStatus: LoadStatus.loading,
        places: const [],
        placeId: () => null,
        peopleStatus: LoadStatus.idle,
        people: const [],
        nextCursor: () => null,
        message: () => null,
      ),
    );
    try {
      final places = await _repository.places(category);
      if (request != _placesRequest || isClosed) return;
      emit(state.copyWith(placesStatus: LoadStatus.ready, places: places));
      if (places.isNotEmpty) await selectPlace(places.first.id);
    } on Failure catch (failure) {
      if (request != _placesRequest || isClosed) return;
      emit(
        state.copyWith(
          placesStatus: LoadStatus.failure,
          message: () => failure.message,
        ),
      );
    }
  }

  Future<void> selectPlace(String placeId) async {
    _analytics?.track('find_place_opened', {'place': state.category.name});
    final request = ++_peopleRequest;
    emit(
      state.copyWith(
        placeId: () => placeId,
        peopleStatus: LoadStatus.loading,
        people: const [],
        nextCursor: () => null,
        loadingMore: false,
        message: () => null,
      ),
    );
    try {
      final page = await _repository.placePeople(placeId);
      if (request != _peopleRequest || isClosed) return;
      emit(
        state.copyWith(
          peopleStatus: LoadStatus.ready,
          people: page.items,
          nextCursor: () => page.nextCursor,
        ),
      );
    } on Failure catch (failure) {
      if (request != _peopleRequest || isClosed) return;
      emit(
        state.copyWith(
          peopleStatus: LoadStatus.failure,
          message: () => failure.message,
        ),
      );
    }
  }

  /// Joins the selected open group (Clubs tab), then shows it as yours.
  /// Someone tapped a face in a place's list (spec §8).
  void faceTapped() =>
      _analytics?.track('find_face_tapped', {'place': state.category.name});

  Future<bool> joinSelected() async {
    final place = state.place;
    if (place == null || place.mine || state.category != PlaceCategory.club) {
      return false;
    }
    try {
      await _repository.joinPlace(place.id);
      if (isClosed) return true;
      emit(
        state.copyWith(
          places: [
            for (final p in state.places)
              p.id == place.id
                  ? Place(id: p.id, label: p.label, note: p.note, mine: true)
                  : p,
          ],
        ),
      );
      return true;
    } on Failure catch (failure) {
      if (!isClosed) emit(state.copyWith(message: () => failure.message));
      return false;
    }
  }

  Future<void> loadMore() async {
    final cursor = state.nextCursor;
    final placeId = state.placeId;
    if (cursor == null || placeId == null || state.loadingMore) return;
    final request = _peopleRequest;
    emit(state.copyWith(loadingMore: true));
    try {
      final page = await _repository.placePeople(placeId, cursor: cursor);
      if (request != _peopleRequest || isClosed) return;
      emit(
        state.copyWith(
          loadingMore: false,
          people: [...state.people, ...page.items],
          nextCursor: () => page.nextCursor,
        ),
      );
    } on Failure catch (failure) {
      if (request != _peopleRequest || isClosed) return;
      emit(state.copyWith(loadingMore: false, message: () => failure.message));
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
