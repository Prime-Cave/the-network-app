import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_safety_store.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';

void main() {
  group('normalizeForCheck (same steps as the server)', () {
    test('lowercases, strips accents, maps leetspeak, squeezes repeats', () {
      expect(normalizeForCheck('STUUUPID'), 'stupid');
      expect(normalizeForCheck('5tup1d'), 'stupid');
      expect(normalizeForCheck('Débile!!'), 'debile');
      expect(normalizeForCheck("you're"), 'youre');
      expect(normalizeForCheck('you’re'), 'youre');
      expect(normalizeForCheck('  a\n\tb  '), 'a b');
      expect(normalizeForCheck(r'$1@'), 'sia');
      expect(normalizeForCheck('kill'), 'kil');
    });
  });

  group('WordList', () {
    const list = MockSafetyStore.wordList;

    test('flags "you\'re so stupid" (spec F4 AC)', () {
      expect(list.flags("you're so stupid"), isTrue);
    });

    test('sees through tricks and plurals', () {
      expect(list.flags('ur so STUUUPIIID'), isTrue);
      expect(list.flags('1d10t'), isTrue);
      expect(list.flags('idiots, all of you'), isTrue);
      expect(list.flags('KILLLL YOURSELF'), isTrue);
      expect(list.hits('nobody likes you'), ['nobody likes you']);
    });

    test('leaves ordinary posts alone', () {
      for (final fine in [
        'Anyone up for football at 5?',
        'Skills workshop in Hall A',
        'Killing it at the debate tonight',
        'Stupendous sunset over Kigali',
      ]) {
        expect(list.flags(fine), isFalse, reason: fine);
      }
    });

    test('an empty list flags nothing', () {
      expect(WordList.empty.flags("you're so stupid"), isFalse);
      expect(WordList.empty.isEmpty, isTrue);
    });
  });

  test('reasons checked first get 24 hours, the rest 48', () {
    expect(reviewHoursFor(ReportReason.bullying), 24);
    expect(reviewHoursFor(ReportReason.threats), 24);
    expect(reviewHoursFor(ReportReason.selfHarm), 24);
    expect(reviewHoursFor(ReportReason.spam), 48);
    expect(
      ReportReason.values.where((r) => r.checkedFirst).map((r) => r.label),
      ['Bullying or harassment', 'Threats or violence', 'Self-harm or suicide'],
    );
  });
}
