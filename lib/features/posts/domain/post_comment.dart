import 'package:equatable/equatable.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// Longest comment, in characters (the server's limit).
const int commentMaxLength = 500;

/// A public comment under a post (owner decision, 13 November: the spec
/// had private replies only).
class PostComment extends Equatable {
  const PostComment({
    required this.id,
    required this.author,
    required this.text,
    required this.createdAt,
    this.mine = false,
    this.canDelete = false,
  });

  final String id;
  final UserSummary author;
  final String text;
  final DateTime createdAt;

  /// The signed-in student wrote it.
  final bool mine;

  /// Its author or the post's author can delete it.
  final bool canDelete;

  @override
  List<Object?> get props => [id, author, text, createdAt, mine, canDelete];
}

/// One page of a post's comments, oldest first.
class CommentPage extends Equatable {
  const CommentPage({
    required this.items,
    this.nextCursor,
    this.commentCount = 0,
    this.commentsOff = false,
  });

  final List<PostComment> items;
  final String? nextCursor;
  final int commentCount;

  /// The post's author turned comments off. Existing ones stay readable.
  final bool commentsOff;

  @override
  List<Object?> get props => [items, nextCursor, commentCount, commentsOff];
}

/// What's wrong with a comment draft, or null when it can be sent.
String? commentDraftProblem(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return 'Write something first.';
  if (trimmed.length > commentMaxLength) {
    return 'Comments can be up to $commentMaxLength characters.';
  }
  return null;
}
