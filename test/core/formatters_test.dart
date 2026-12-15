import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/utils/formatters.dart';

void main() {
  group('formatCompactCount', () {
    test('leaves small counts alone', () {
      expect(formatCompactCount(0), '0');
      expect(formatCompactCount(500), '500');
      expect(formatCompactCount(999), '999');
    });

    test('abbreviates thousands', () {
      expect(formatCompactCount(1000), '1k');
      expect(formatCompactCount(2600), '2.6k');
      expect(formatCompactCount(12345), '12.3k');
    });

    test('abbreviates millions, never showing "1000k"', () {
      expect(formatCompactCount(999950), '1M');
      expect(formatCompactCount(1300000), '1.3M');
    });
  });

  group('formatRelativeTime', () {
    final now = DateTime(2026, 11, 11, 12);

    String ago(Duration duration) {
      return formatRelativeTime(now.subtract(duration), now: now);
    }

    test('describes recent moments', () {
      expect(ago(const Duration(seconds: 30)), 'just now');
      expect(ago(const Duration(minutes: 1)), '1 min ago');
      expect(ago(const Duration(minutes: 5)), '5 mins ago');
      expect(ago(const Duration(hours: 1)), '1 hr ago');
      expect(ago(const Duration(hours: 16)), '16 hrs ago');
      expect(ago(const Duration(days: 1)), '1 day ago');
      expect(ago(const Duration(days: 3)), '3 days ago');
    });

    test('falls back to a date after a week', () {
      expect(
        formatRelativeTime(DateTime(2026, 10, 20, 12), now: now),
        '20 Oct 2026',
      );
    });

    test('treats a time in the future as just now', () {
      expect(
        formatRelativeTime(now.add(const Duration(minutes: 5)), now: now),
        'just now',
      );
    });
  });

  test('formatMonthYear spells out the month', () {
    expect(formatMonthYear(DateTime(2026, 1, 12)), 'January 2026');
  });

  group('formatChatTime', () {
    final now = DateTime(2026, 11, 11, 12);

    test('counts minutes, hours and days, then shows the date', () {
      expect(formatChatTime(now, now: now), 'now');
      expect(
        formatChatTime(now.subtract(const Duration(minutes: 5)), now: now),
        '5m',
      );
      expect(
        formatChatTime(now.subtract(const Duration(hours: 2)), now: now),
        '2h',
      );
      expect(
        formatChatTime(now.subtract(const Duration(days: 3)), now: now),
        '3d',
      );
      expect(formatChatTime(DateTime(2026, 1, 5), now: now), '5 Jan');
    });
  });

  test('formatClockTime pads hours and minutes', () {
    expect(formatClockTime(DateTime(2026, 1, 1, 9, 5)), '09:05');
    expect(formatClockTime(DateTime(2026, 1, 1, 23, 40)), '23:40');
  });
}
