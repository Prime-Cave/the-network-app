import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/domain/chat_repository.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';
import 'package:the_network_app/features/people/domain/person.dart';

enum RequestsStatus { loading, loaded, failure }

class RequestsState extends Equatable {
  const RequestsState({
    this.status = RequestsStatus.loading,
    this.items = const [],
    this.failure,
    this.actionFailure,
  });

  final RequestsStatus status;
  final List<MessageRequest> items;
  final Failure? failure;
  final Failure? actionFailure;

  @override
  List<Object?> get props => [status, items, failure, actionFailure];
}

/// Message requests (spec F10.2): accept opens the chat, delete hides it.
class RequestsCubit extends Cubit<RequestsState> {
  RequestsCubit(this._repository) : super(const RequestsState());

  final ChatRepository _repository;

  Future<void> load() async {
    if (state.status != RequestsStatus.loaded) emit(const RequestsState());
    try {
      final items = await _repository.getRequests();
      if (isClosed) return;
      emit(RequestsState(status: RequestsStatus.loaded, items: items));
    } catch (error) {
      if (isClosed) return;
      emit(
        RequestsState(
          status: RequestsStatus.failure,
          failure: asFailure(error),
        ),
      );
    }
  }

  /// The conversation id, or null if it failed.
  Future<String?> accept(String requestId) async {
    try {
      final conversationId = await _repository.acceptRequest(requestId);
      if (isClosed) return conversationId;
      _remove(requestId);
      return conversationId;
    } catch (error) {
      if (!isClosed) _fail(error);
      return null;
    }
  }

  Future<void> delete(String requestId) async {
    try {
      await _repository.deleteRequest(requestId);
      if (!isClosed) _remove(requestId);
    } catch (error) {
      if (!isClosed) _fail(error);
    }
  }

  void _remove(String requestId) => emit(
    RequestsState(
      status: RequestsStatus.loaded,
      items: [
        for (final r in state.items)
          if (r.id != requestId) r,
      ],
    ),
  );

  void _fail(Object error) => emit(
    RequestsState(
      status: state.status,
      items: state.items,
      failure: state.failure,
      actionFailure: asFailure(error),
    ),
  );
}

enum CreateGroupStatus { editing, saving, created }

class CreateGroupState extends Equatable {
  const CreateGroupState({
    this.status = CreateGroupStatus.editing,
    this.name = '',
    this.open = true,
    this.members = const [],
    this.results = const [],
    this.nameError,
    this.failure,
    this.created,
  });

  final CreateGroupStatus status;
  final String name;

  /// Anyone can join (open) or members add people (closed).
  final bool open;
  final List<Person> members;

  /// People matching the search box.
  final List<Person> results;
  final String? nameError;
  final Failure? failure;
  final CreatedGroup? created;

  bool get canCreate =>
      status == CreateGroupStatus.editing &&
      name.trim().length >= groupNameMin &&
      name.trim().length <= groupNameMax;

  CreateGroupState copyWith({
    CreateGroupStatus? status,
    String? name,
    bool? open,
    List<Person>? members,
    List<Person>? results,
    String? Function()? nameError,
    Failure? Function()? failure,
    CreatedGroup? created,
  }) {
    return CreateGroupState(
      status: status ?? this.status,
      name: name ?? this.name,
      open: open ?? this.open,
      members: members ?? this.members,
      results: results ?? this.results,
      nameError: nameError != null ? nameError() : this.nameError,
      failure: failure != null ? failure() : this.failure,
      created: created ?? this.created,
    );
  }

  @override
  List<Object?> get props => [
    status,
    name,
    open,
    members,
    results,
    nameError,
    failure,
    created,
  ];
}

/// Create group (spec F10.5): a name, open or closed, and people to add.
class CreateGroupCubit extends Cubit<CreateGroupState> {
  CreateGroupCubit({
    required ChatRepository chat,
    required PeopleRepository people,
  }) : _chat = chat,
       _people = people,
       super(const CreateGroupState());

  final ChatRepository _chat;
  final PeopleRepository _people;
  int _searches = 0;

  void nameChanged(String name) =>
      emit(state.copyWith(name: name, nameError: () => null));

  void openChanged({required bool open}) => emit(state.copyWith(open: open));

  Future<void> search(String query) async {
    final ticket = ++_searches;
    try {
      final results = await _people.search(query);
      if (isClosed || ticket != _searches) return;
      emit(state.copyWith(results: results));
    } catch (_) {
      if (!isClosed) emit(state.copyWith(results: const []));
    }
  }

  void toggle(Person person) {
    final has = state.members.any((m) => m.user.id == person.user.id);
    emit(
      state.copyWith(
        members: has
            ? [
                for (final m in state.members)
                  if (m.user.id != person.user.id) m,
              ]
            : [...state.members, person],
      ),
    );
  }

  Future<void> create() async {
    if (!state.canCreate) return;
    emit(state.copyWith(status: CreateGroupStatus.saving, failure: () => null));
    try {
      final created = await _chat.createGroup(
        name: state.name,
        open: state.open,
        memberIds: [for (final m in state.members) m.user.id],
      );
      if (isClosed) return;
      emit(state.copyWith(status: CreateGroupStatus.created, created: created));
    } catch (error) {
      if (isClosed) return;
      final failure = asFailure(error);
      final taken =
          failure is ValidationFailure && failure.code == 'name_taken';
      emit(
        state.copyWith(
          status: CreateGroupStatus.editing,
          nameError: () => taken ? failure.message : null,
          failure: () => taken ? null : failure,
        ),
      );
    }
  }
}
