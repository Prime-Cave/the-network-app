import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/utils/post_text_parser.dart';

void main() {
  group('parsePostText', () {
    test('returns nothing for empty text', () {
      expect(parsePostText(''), isEmpty);
    });

    test('returns one plain segment when there are no hashtags', () {
      expect(parsePostText('Just words.'), const [TextSegment('Just words.')]);
    });

    test('splits out a trailing hashtag', () {
      expect(parsePostText('Sprint done. #kickstart'), const [
        TextSegment('Sprint done. '),
        TextSegment('#kickstart', isHashtag: true),
      ]);
    });

    test('handles several hashtags, including one at the very start', () {
      expect(parsePostText('#a and #b!'), const [
        TextSegment('#a', isHashtag: true),
        TextSegment(' and '),
        TextSegment('#b', isHashtag: true),
        TextSegment('!'),
      ]);
    });

    test('does not treat a # inside a word, or a bare #, as a hashtag', () {
      expect(parsePostText('a#b'), const [TextSegment('a#b')]);
      expect(parsePostText('C# is fun'), const [TextSegment('C# is fun')]);
    });

    test('never loses or reorders characters', () {
      const text = 'Mix #one, then two#three and #four_4 #';
      final rebuilt = parsePostText(text).map((s) => s.text).join();

      expect(rebuilt, text);
    });
  });
}
