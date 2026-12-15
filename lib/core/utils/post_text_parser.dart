import 'package:equatable/equatable.dart';

/// A run of post text that is either plain or a single hashtag.
class TextSegment extends Equatable {
  const TextSegment(this.text, {this.isHashtag = false});

  final String text;
  final bool isHashtag;

  @override
  List<Object?> get props => [text, isHashtag];
}

// A hashtag must start the text or follow a character that is neither a word
// character nor another '#', so "a#b" and "##b" are left as plain text.
final RegExp _hashtagPattern = RegExp(r'(^|[^\w#])(#[A-Za-z0-9_]+)');

/// Splits [text] into plain and hashtag segments so hashtags can be styled.
/// Joining the segments' text always reproduces [text] exactly.
List<TextSegment> parsePostText(String text) {
  final segments = <TextSegment>[];
  var consumed = 0;

  for (final match in _hashtagPattern.allMatches(text)) {
    final lead = match.group(1) ?? '';
    final tag = match.group(2) ?? '';
    final tagStart = match.start + lead.length;

    if (tagStart > consumed) {
      segments.add(TextSegment(text.substring(consumed, tagStart)));
    }
    segments.add(TextSegment(tag, isHashtag: true));
    consumed = match.end;
  }

  if (consumed < text.length) {
    segments.add(TextSegment(text.substring(consumed)));
  }
  return segments;
}
