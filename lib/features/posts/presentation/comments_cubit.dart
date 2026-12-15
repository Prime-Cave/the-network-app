import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/posts/domain/post_comment.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';

enum CommentsStatus { loading, ready, failure }

class CommentsState extends Equatable {
  const CommentsState({
    this.status = CommentsStatus.loading,
    this.items = const [],
    this.nextCursor,
    this.loadingMore = false,
    this.commentCount = 0,
    this.commentsOff = false,
    this.sending = false,
    this.nudge,
    this.problem,
    this.failure,
  });

  final CommentsStatus status;
  final List<PostComment> items;
  final String? nextCursor;
  final bool loadingMore;
  final int commentCount;
  final bool commentsOff;
  final bool sending;

  /// The bullying check turned the last comment back: rewrite it.
  final String? nudge;

  /// What's wrong with the draft, or why it couldn't be sent.
  final String? problem;

  /// Why the list couldn't load.
  final Failure? failure;

  bool get hasMore => nextCursor != null;

  CommentsState copyWith({
    CommentsStatus? status,
    List<PostComment>? items,
    String? Function()? nextCursor,
    bool? loadingMore,
    int? commentCount,
    bool? commentsOff,
    bool? sending,
    String? Function()? nudge,
    String? Function()? problem,
    Failure? Function()? failure,
  }) => CommentsState(
    status: status ?? this.status,
    items: items ?? this.items,
    nextCursor: nextCursor != null ? nextCursor() : this.nextCursor,
    loadingMore: loadingMore ?? this.loadingMore,
    commentCount: commentCount ?? this.commentCount,
    commentsOff: commentsOff ?? this.commentsOff,
    sending: sending ?? this.sending,
    nudge: nudge != null ? nudge() : this.nudge,
    problem: problem != null ? problem() : this.problem,
    failure: failure != null ? failure() : this.failure,
  );

  @override
  List<Object?> get props => [
    status,
    items,
    nextCursor,
    loadingMore,
    commentCount,
    commentsOff,
    sending,
    nudge,
    problem,
    failure,
  ];
}

/// A post's public comments: load, page, add, delete (owner decision, 13
/// November).
class CommentsCubit extends Cubit<CommentsState> {
  CommentsCubit({
    required PostRepository posts,
    required this.postId,
    bool commentsOff = false,
    int commentCount = 0,
  }) : _posts = posts,
       super(
         CommentsState(commentsOff: commentsOff, commentCount: commentCount),
       );

  final PostRepository _posts;
  final String postId;

  Future<void> load() async {
    emit(state.copyWith(status: CommentsStatus.loading, failure: () => null));
    try {
      final page = await _posts.getComments(postId);
      if (isClosed) return;
      emit(
        state.copyWith(
          status: CommentsStatus.ready,
          items: page.items,
          nextCursor: () => page.nextCursor,
          commentCount: page.commentCount,
          commentsOff: page.commentsOff,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: CommentsStatus.failure,
          failure: () => asFailure(error),
        ),
      );
    }
  }

  Future<void> loadMore() async {
    final cursor = state.nextCursor;
    if (cursor == null || state.loadingMore) return;
    emit(state.copyWith(loadingMore: true));
    try {
      final page = await _posts.getComments(postId, cursor: cursor);
      if (isClosed) return;
      final seen = {for (final c in state.items) c.id};
      emit(
        state.copyWith(
          loadingMore: false,
          items: [
            ...state.items,
            ...page.items.where((c) => !seen.contains(c.id)),
          ],
          nextCursor: () => page.nextCursor,
          commentCount: page.commentCount,
          commentsOff: page.commentsOff,
        ),
      );
    } catch (_) {
      if (!isClosed) emit(state.copyWith(loadingMore: false));
    }
  }

  /// Clears the nudge and any problem once the draft changes.
  void draftChanged() {
    if (state.nudge != null || state.problem != null) {
      emit(state.copyWith(nudge: () => null, problem: () => null));
    }
  }

  /// Returns true when the comment was posted, so the field can clear.
  Future<bool> send(String text) async {
    if (state.sending) return false;
    final problem = commentDraftProblem(text);
    if (problem != null) {
      emit(state.copyWith(problem: () => problem));
      return false;
    }
    emit(state.copyWith(sending: true, nudge: () => null, problem: () => null));
    try {
      final comment = await _posts.addComment(postId, text);
      if (isClosed) return true;
      emit(
        state.copyWith(
          sending: false,
          items: [...state.items, comment],
          commentCount: state.commentCount + 1,
        ),
      );
      return true;
    } on ValidationFailure catch (failure) {
      if (isClosed) return false;
      emit(
        state.copyWith(
          sending: false,
          nudge: failure.code == 'nudge' ? () => failure.message : null,
          problem: failure.code == 'nudge' ? null : () => failure.message,
          commentsOff: failure.code == 'comments_off' ? true : null,
        ),
      );
      return false;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            sending: false,
            problem: () => asFailure(error).message,
          ),
        );
      }
      return false;
    }
  }

  /// Returns true when it was deleted.
  Future<bool> delete(String commentId) async {
    try {
      await _posts.deleteComment(postId, commentId);
      if (!isClosed) _drop(commentId, countDrops: true);
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(problem: () => asFailure(error).message));
      }
      return false;
    }
  }

  /// After a report: hide it here without changing the count.
  void hide(String commentId) => _drop(commentId, countDrops: false);

  void _drop(String commentId, {required bool countDrops}) {
    final before = state.items.length;
    final items = state.items.where((c) => c.id != commentId).toList();
    emit(
      state.copyWith(
        items: items,
        commentCount: countDrops && items.length < before
            ? (state.commentCount - 1).clamp(0, 1 << 30)
            : null,
      ),
    );
  }
}
