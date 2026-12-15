import 'package:equatable/equatable.dart';
import 'package:the_network_app/features/profile/domain/intake.dart';

/// A university whose students can join The Network.
class University extends Equatable {
  const University({
    required this.id,
    required this.name,
    required this.shortName,
    required this.emailDomains,
    required this.programmes,
    required this.defaultLocation,
    required this.intakeMonths,
    required this.firstIntakeYear,
  });

  final String id;
  final String name;
  final String shortName;

  /// Lower-case email domains that identify a student of this university.
  final List<String> emailDomains;

  final List<String> programmes;

  /// Shown as the "account location" until a student sets their own.
  final String defaultLocation;

  /// The months in which new students start, such as 1, 5 and 9 for
  /// January, May and September.
  final List<int> intakeMonths;

  /// The earliest intake a current student can belong to.
  final int firstIntakeYear;

  /// Every intake a student can pick, newest first: from [firstIntakeYear]
  /// up to the last intake that starts within a year of [now], so admitted
  /// students can join before they arrive.
  List<Intake> intakes({required DateTime now}) {
    final latest = DateTime(now.year + 1, now.month);
    return [
      for (var year = latest.year; year >= firstIntakeYear; year--)
        for (final month in intakeMonths.reversed)
          if (!DateTime(year, month).isAfter(latest)) Intake(year, month),
    ];
  }

  bool acceptsEmail(String email) {
    final domain = email.trim().toLowerCase().split('@').last;
    return emailDomains.contains(domain);
  }

  @override
  List<Object?> get props => [id];
}

/// The universities currently open for sign-up.
///
/// The app is ALU-only for now. Opening it to another university means adding
/// one entry to [all]: sign-up validation, onboarding and profile editing all
/// read from this list.
abstract final class Universities {
  static const University alu = University(
    id: 'alu',
    name: 'African Leadership University',
    shortName: 'ALU',
    emailDomains: ['alustudent.com'],
    programmes: [
      'BSc. Software Engineering (BSE)',
      'Bachelor of Entrepreneurial Leadership (BEL)',
      'International Business and Trade (IBT)',
    ],
    defaultLocation: 'Kigali, Rwanda',
    intakeMonths: [1, 5, 9],
    firstIntakeYear: 2018,
  );

  static const List<University> all = [alu];

  static University? byId(String id, {List<University> universities = all}) {
    for (final university in universities) {
      if (university.id == id) {
        return university;
      }
    }
    return null;
  }

  static University? byName(
    String name, {
    List<University> universities = all,
  }) {
    for (final university in universities) {
      if (university.name == name) {
        return university;
      }
    }
    return null;
  }

  static University? forEmail(
    String email, {
    List<University> universities = all,
  }) {
    for (final university in universities) {
      if (university.acceptsEmail(email)) {
        return university;
      }
    }
    return null;
  }
}

/// "BSE" for "BSc. Software Engineering (BSE)": the code in brackets.
String programmeCode(String label) {
  final match = RegExp(r'\(([A-Z]{2,5})\)\s*$').firstMatch(label);
  return match?.group(1) ?? label;
}
