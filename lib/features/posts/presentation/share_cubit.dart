import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/analytics/analytics.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/domain/chat_repository.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';
import 'package:uuid/uuid.dart';

/// A chat or a person a post can be sent to.
class ShareTarget extends Equatable {
  const ShareTarget.chat({
    required this.id,
    required this.name,
    this.photoUrl,
    this.avatarSeed,
  }) : isChat = true;

  const ShareTarget.person({
    required this.id,
    required this.name,
    this.photoUrl,
  }) : isChat = false,
       avatarSeed = id;

  /// A conversation id for a chat, a user id for a person.
  final String id;
  final bool isChat;
  final String name;
  final String? photoUrl;

  /// Picks the avatar colour.
  final String? avatarSeed;

  String get key => isChat ? 'c:$id' : 'u:$id';

  /// The first word, for "Sent to Maria and 2 others".
  String get shortName => name.trim().split(' ').first;

  @override
  List<Object?> get props => [id, isChat, name, photoUrl, avatarSeed];
}

enum ShareStatus { loading, ready, failure }

class ShareState extends Equatable {
  const ShareState({
    this.status = ShareStatus.loading,
    this.recent = const [],
    this.query = '',
    this.results = const [],
    this.selected = const [],
    this.note = '',
    this.sending = false,
    this.sentMessage,
    this.failure,
  });

  final ShareStatus status;

  /// Recent chats, people and groups.
  final List<ShareTarget> recent;
  final String query;

  /// People matching [query].
  final List<ShareTarget> results;
  final List<ShareTarget> selected;
  final String note;
  final bool sending;

  /// "Sent to Maria and 2 others", once sent.
  final String? sentMessage;
  final Failure? failure;

  bool isSelected(ShareTarget target) =>
      selected.any((s) => s.key == target.key);

  /// What the grid shows: search results while searching, else recents.
  List<ShareTarget> get shown => query.trim().isEmpty ? recent : results;

  ShareState copyWith({
    ShareStatus? status,
    List<ShareTarget>? recent,
    String? query,
    List<ShareTarget>? results,
    List<ShareTarget>? selected,
    String? note,
    bool? sending,
    String? Function()? sentMessage,
    Failure? Function()? failure,
  }) {
    return ShareState(
      status: status ?? this.status,
      recent: recent ?? this.recent,
      query: query ?? this.query,
      results: results ?? this.results,
      selected: selected ?? this.selected,
      note: note ?? this.note,
      sending: sending ?? this.sending,
      sentMessage: sentMessage != null ? sentMessage() : this.sentMessage,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => [
    status,
    recent,
    query,
    results,
    selected,
    note,
    sending,
    sentMessage,
    failure,
  ];
}

/// The Send sheet for one post (spec F5).
class ShareCubit extends Cubit<ShareState> {
  ShareCubit({
    required this.postId,
    required PostRepository posts,
    required ChatRepository chats,
    required PeopleRepository people,
    String Function()? newKey,
    Analytics? analytics,
  }) : _analytics = analytics,
       _posts = posts,
       _chats = chats,
       _people = people,
       // One key for the life of the sheet: a retry never sends twice.
       _key = (newKey ?? const Uuid().v4)(),
       super(const ShareState());

  final String postId;
  final Analytics? _analytics;
  final PostRepository _posts;
  final ChatRepository _chats;
  final PeopleRepository _people;
  final String _key;
  int _searches = 0;

  /// How many recent chats the grid shows.
  static const int recentLimit = 12;

  Future<void> load() async {
    emit(state.copyWith(status: ShareStatus.loading, failure: () => null));
    try {
      final conversations = await _chats.getConversations();
      if (isClosed) return;
      final recent = [
        for (final c in conversations)
          if (!c.archived)
            ShareTarget.chat(
              id: c.id,
              name: c.title,
              photoUrl: c.kind == ConversationKind.direct
                  ? c.otherUser?.photoUrl
                  : c.groupAvatarUrl,
              avatarSeed: c.otherUser?.id ?? c.id,
            ),
      ].take(recentLimit).toList();
      emit(state.copyWith(status: ShareStatus.ready, recent: recent));
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: ShareStatus.failure,
            failure: () => asFailure(error),
          ),
        );
      }
    }
  }

  /// "Search people and groups": people from Find, chats by name.
  Future<void> search(String query) async {
    final ticket = ++_searches;
    emit(state.copyWith(query: query));
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      emit(state.copyWith(results: const []));
      return;
    }
    final chats = [
      for (final t in state.recent)
        if (t.name.toLowerCase().contains(q)) t,
    ];
    emit(state.copyWith(results: chats));
    try {
      final people = await _people.search(query.trim());
      if (isClosed || ticket != _searches) return;
      // Someone you already have a DM with shows once, as the chat.
      final names = {for (final c in chats) c.name};
      emit(
        state.copyWith(
          results: [
            ...chats,
            for (final p in people)
              if (!names.contains(p.user.displayName))
                ShareTarget.person(
                  id: p.user.id,
                  name: p.user.displayName,
                  photoUrl: p.user.photoUrl,
                ),
          ],
        ),
      );
    } catch (_) {
      // Chats that match are still shown.
    }
  }

  void toggle(ShareTarget target) {
    final selected = state.isSelected(target)
        ? [
            for (final s in state.selected)
              if (s.key != target.key) s,
          ]
        : [...state.selected, target];
    emit(state.copyWith(selected: selected));
  }

  void setNote(String note) => emit(state.copyWith(note: note));

  /// The phone's share sheet or Copy link (spec §8 `share_sent`).
  void sharedOutside(String channel) =>
      _analytics?.track('share_sent', {'channel': channel});

  /// Sends to everyone selected. Returns true when at least one got it.
  Future<bool> send() async {
    if (state.selected.isEmpty || state.sending) return false;
    emit(state.copyWith(sending: true, failure: () => null));
    final request = ShareRequest(
      key: _key,
      conversationIds: [
        for (final t in state.selected)
          if (t.isChat) t.id,
      ],
      userIds: [
        for (final t in state.selected)
          if (!t.isChat) t.id,
      ],
      note: state.note.trim().isEmpty ? null : state.note.trim(),
    );
    try {
      final result = await _posts.share(postId, request);
      if (result.sentCount > 0) {
        _analytics?.track('share_sent', {'channel': 'in_app'});
      }
      if (isClosed) return result.sentCount > 0;
      final failedIds = {for (final f in result.failed) f.target};
      final reached = [
        for (final t in state.selected)
          if (!failedIds.contains(t.id)) t,
      ];
      if (reached.isEmpty) {
        emit(
          state.copyWith(
            sending: false,
            failure: () => ValidationFailure(
              result.failed.isEmpty
                  ? "Couldn't send it."
                  : result.failed.first.message,
            ),
          ),
        );
        return false;
      }
      emit(
        state.copyWith(
          sending: false,
          sentMessage: () => sentToText(reached),
          // Keep only the ones that failed selected, so Send retries them.
          selected: [
            for (final t in state.selected)
              if (failedIds.contains(t.id)) t,
          ],
          failure: () => result.failed.isEmpty
              ? null
              : ValidationFailure(
                  "Couldn't send to ${result.failed.length == 1 ? 'one' : result.failed.length} of them.",
                ),
        ),
      );
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(sending: false, failure: () => asFailure(error)));
      }
      return false;
    }
  }
}

/// "Sent to Maria", "Sent to Maria and Kenny", "Sent to Maria and 2 others".
String sentToText(List<ShareTarget> to) {
  if (to.isEmpty) return '';
  final first = to.first.shortName;
  if (to.length == 1) return 'Sent to $first';
  if (to.length == 2) return 'Sent to $first and ${to[1].shortName}';
  return 'Sent to $first and ${to.length - 1} others';
}
