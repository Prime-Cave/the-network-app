const List<String> _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Shortens large counts: 500 stays "500", 2600 becomes "2.6k", 1250000
/// becomes "1.3M".
String formatCompactCount(int count) {
  if (count < 1000) {
    return '$count';
  }
  // 999,950 and above would round to "1000.0k", so hand those to millions.
  if (count < 999950) {
    return '${_oneDecimal(count / 1000)}k';
  }
  return '${_oneDecimal(count / 1000000)}M';
}

String _oneDecimal(double value) {
  final text = value.toStringAsFixed(1);
  return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
}

/// "just now", "5 mins ago", "16 hrs ago", "3 days ago", then a plain date
/// once the moment is more than a week old.
String formatRelativeTime(DateTime time, {required DateTime now}) {
  final elapsed = now.difference(time);
  if (elapsed.inMinutes < 1) {
    return 'just now';
  }
  if (elapsed.inHours < 1) {
    return _plural(elapsed.inMinutes, 'min');
  }
  if (elapsed.inDays < 1) {
    return _plural(elapsed.inHours, 'hr');
  }
  if (elapsed.inDays <= 7) {
    return _plural(elapsed.inDays, 'day');
  }
  return formatDayMonthYear(time);
}

String _plural(int value, String unit) {
  return value == 1 ? '1 $unit ago' : '$value ${unit}s ago';
}

/// "January 2026".
String formatMonthYear(DateTime date) {
  return '${_monthNames[date.month - 1]} ${date.year}';
}

/// "5 Jan 2026".
String formatDayMonthYear(DateTime date) {
  final month = _monthNames[date.month - 1].substring(0, 3);
  return '${date.day} $month ${date.year}';
}

/// Compact time for chat lists: "now", "5m", "2h", "3d", then "5 Jan".
String formatChatTime(DateTime time, {required DateTime now}) {
  final elapsed = now.difference(time);
  if (elapsed.inMinutes < 1) {
    return 'now';
  }
  if (elapsed.inHours < 1) {
    return '${elapsed.inMinutes}m';
  }
  if (elapsed.inDays < 1) {
    return '${elapsed.inHours}h';
  }
  if (elapsed.inDays <= 7) {
    return '${elapsed.inDays}d';
  }
  return '${time.day} ${_monthNames[time.month - 1].substring(0, 3)}';
}

/// 24-hour clock time: "09:05".
String formatClockTime(DateTime time) {
  String twoDigits(int value) => value.toString().padLeft(2, '0');
  return '${twoDigits(time.hour)}:${twoDigits(time.minute)}';
}

const List<String> _weekdayNames = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

/// "Sat 14 Nov", with the year added when it is not [now]'s year.
String formatEventDate(DateTime date, {required DateTime now}) {
  final weekday = _weekdayNames[date.weekday - 1];
  final month = _monthNames[date.month - 1].substring(0, 3);
  final year = date.year == now.year ? '' : ' ${date.year}';
  return '$weekday ${date.day} $month$year';
}

/// "Sat 14 Nov · 10:00", "Sat 14 Nov · 10:00–13:00", or with both dates
/// when the event runs past midnight.
String formatEventTime(DateTime start, DateTime? end, {required DateTime now}) {
  final startText =
      '${formatEventDate(start, now: now)} · ${formatClockTime(start)}';
  if (end == null) {
    return startText;
  }
  final sameDay =
      start.year == end.year &&
      start.month == end.month &&
      start.day == end.day;
  if (sameDay) {
    return '$startText–${formatClockTime(end)}';
  }
  return '$startText – ${formatEventDate(end, now: now)} · '
      '${formatClockTime(end)}';
}

/// "NOV": the month for a calendar-style date badge.
String formatMonthBadge(DateTime date) {
  return _monthNames[date.month - 1].substring(0, 3).toUpperCase();
}
