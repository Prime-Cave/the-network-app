import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/analytics/analytics.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/domain/chat_repository.dart';

enum ChatListStatus { loading, loaded, failure }

class ChatListState extends Equatable {
  const ChatListState({
    this.status = ChatListStatus.loading,
    this.conversations = const [],
    this.tab = ChatTab.favourites,
    this.requestCount = 0,
    this.failure,
    this.refreshFailure,
    this.actionFailure,
  });

  final ChatListStatus status;

  /// Every conversation in every tab, latest activity first.
  final List<Conversation> conversations;

  /// Opens on Favourites (spec F10.1).
  final ChatTab tab;

  /// Message requests waiting (spec F10.2).
  final int requestCount;
  final Failure? failure;

  /// Why the latest refresh failed while the list was showing.
  final Failure? refreshFailure;

  /// Why the latest favourite, archive or mute didn't stick.
  final Failure? actionFailure;

  List<Conversation> inTab(ChatTab tab) => [
    for (final conversation in conversations)
      if (conversation.tab == tab) conversation,
  ];

  List<Conversation> get visible => inTab(tab);

  /// Tabs with something unread. Never Archived (spec F10.1), never muted.
  Set<ChatTab> get unreadTabs => {
    for (final conversation in conversations)
      if (conversation.unread &&
          !conversation.muted &&
          conversation.tab != ChatTab.archived)
        conversation.tab,
  };

  /// The Groups tab in sections, in [GroupKind] order.
  Map<GroupKind, List<Conversation>> get groupSections {
    final sections = <GroupKind, List<Conversation>>{};
    for (final kind in GroupKind.values) {
      final items = [
        for (final conversation in inTab(ChatTab.groups))
          if ((conversation.groupKind ?? GroupKind.custom) == kind)
            conversation,
      ];
      if (items.isNotEmpty) sections[kind] = items;
    }
    return sections;
  }

  ChatListState copyWith({
    ChatListStatus? status,
    List<Conversation>? conversations,
    ChatTab? tab,
    int? requestCount,
    Failure? Function()? failure,
    Failure? Function()? refreshFailure,
    Failure? Function()? actionFailure,
  }) {
    return ChatListState(
      status: status ?? this.status,
      conversations: conversations ?? this.conversations,
      tab: tab ?? this.tab,
      requestCount: requestCount ?? this.requestCount,
      failure: failure != null ? failure() : this.failure,
      refreshFailure: refreshFailure != null
          ? refreshFailure()
          : this.refreshFailure,
      actionFailure: actionFailure != null
          ? actionFailure()
          : this.actionFailure,
    );
  }

  @override
  List<Object?> get props => [
    status,
    conversations,
    tab,
    requestCount,
    failure,
    refreshFailure,
    actionFailure,
  ];
}

/// The Chat tab: four tabs, row actions and the requests count. Reloads
/// when the repository says something changed, and every
/// [pollInterval] while open (spec F10's no-socket fallback).
class ChatListCubit extends Cubit<ChatListState> {
  ChatListCubit(
    this._repository, {
    Duration? pollInterval = AppConfig.chatPollInterval,
    Analytics? analytics,
  }) : _analytics = analytics,
       super(const ChatListState()) {
    _updates = _repository.updates.listen((_) => _quietRefresh());
    if (pollInterval != null) {
      _poll = Timer.periodic(pollInterval, (_) => _quietRefresh());
    }
  }

  final ChatRepository _repository;
  final Analytics? _analytics;
  late final StreamSubscription<void> _updates;
  Timer? _poll;
  bool _loading = false;

  /// Loads the list. A failed refresh keeps what is showing.
  Future<void> load() => _load(quiet: false);

  void _quietRefresh() {
    if (state.status == ChatListStatus.loaded && !_loading) {
      unawaited(_load(quiet: true));
    }
  }

  Future<void> _load({required bool quiet}) async {
    if (state.status != ChatListStatus.loaded) {
      emit(ChatListState(tab: state.tab));
    }
    _loading = true;
    try {
      final results = await Future.wait([
        _repository.getConversations(),
        _repository.getRequests().then((r) => r.length, onError: (_) => 0),
      ]);
      if (isClosed) return;
      emit(
        state.copyWith(
          status: ChatListStatus.loaded,
          conversations: results[0] as List<Conversation>,
          requestCount: results[1] as int,
          failure: () => null,
          refreshFailure: () => null,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      if (state.status == ChatListStatus.loaded) {
        // A background poll failing says nothing; a pull to refresh does.
        if (!quiet) {
          emit(state.copyWith(refreshFailure: () => asFailure(error)));
        }
      } else {
        emit(
          ChatListState(
            status: ChatListStatus.failure,
            tab: state.tab,
            failure: asFailure(error),
          ),
        );
      }
    } finally {
      _loading = false;
    }
  }

  void selectTab(ChatTab tab) => emit(state.copyWith(tab: tab));

  Future<void> setFavourite(String id, {required bool favourite}) {
    if (favourite) _analytics?.track('chat_favourited');
    return _update(
      id,
      (c) => c.copyWith(favourite: favourite),
      favourite: favourite,
    );
  }

  /// Archiving also clears a mention, as the server does.
  Future<void> setArchived(String id, {required bool archived}) {
    if (archived) _analytics?.track('chat_archived');
    return _update(
      id,
      (c) => c.copyWith(archived: archived, mentioned: archived ? false : null),
      archived: archived,
    );
  }

  Future<void> setMuted(String id, {required bool muted}) =>
      _update(id, (c) => c.copyWith(muted: muted), muted: muted);

  /// Shows the change at once and puts it back if the server says no.
  Future<void> _update(
    String id,
    Conversation Function(Conversation) change, {
    bool? favourite,
    bool? archived,
    bool? muted,
  }) async {
    final before = state.conversations;
    emit(
      state.copyWith(
        conversations: [for (final c in before) c.id == id ? change(c) : c],
        actionFailure: () => null,
      ),
    );
    try {
      final saved = await _repository.updateConversation(
        id,
        favourite: favourite,
        archived: archived,
        muted: muted,
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          conversations: [
            for (final c in state.conversations) c.id == id ? saved : c,
          ],
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          conversations: before,
          actionFailure: () => asFailure(error),
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _poll?.cancel();
    unawaited(_updates.cancel());
    return super.close();
  }
}
