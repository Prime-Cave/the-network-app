import 'package:equatable/equatable.dart';

/// The term a student started in, such as September 2025.
class Intake extends Equatable implements Comparable<Intake> {
  const Intake(this.year, this.month);

  /// Parses an [id] such as "2025-09". Null if it is malformed.
  static Intake? tryParse(String? id) {
    if (id == null) {
      return null;
    }
    final parts = id.split('-');
    if (parts.length != 2) {
      return null;
    }
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year == null || month == null || month < 1 || month > 12) {
      return null;
    }
    return Intake(year, month);
  }

  final int year;
  final int month;

  /// Stable identifier stored on a profile: "2025-09".
  String get id => '$year-${month.toString().padLeft(2, '0')}';

  /// "September 2025".
  String get label => '${_monthNames[month - 1]} $year';

  static const List<String> _monthNames = [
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

  @override
  int compareTo(Intake other) {
    final byYear = year.compareTo(other.year);
    return byYear != 0 ? byYear : month.compareTo(other.month);
  }

  @override
  List<Object?> get props => [year, month];
}
