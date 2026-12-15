import 'package:equatable/equatable.dart';
import 'package:the_network_app/features/people/domain/person.dart';

/// What happened to an intro today.
enum IntroState { shown, skipped, saidHi }

/// The strongest true thing two students share (spec F6).
enum IntroReasonType { event, club, intake, country, interest }

/// One of today's three (spec F6).
class Intro extends Equatable {
  const Intro({
    required this.id,
    required this.rank,
    required this.person,
    required this.reasonType,
    required this.reason,
    this.sharedInterests = const [],
    this.state = IntroState.shown,
  });

  final String id;

  /// 1, 2 or 3.
  final int rank;
  final Person person;
  final IntroReasonType reasonType;

  /// "You were both at Debate night".
  final String reason;

  /// Up to three interest labels: "You both like".
  final List<String> sharedInterests;
  final IntroState state;

  bool get isOpen => state == IntroState.shown;

  Intro copyWith({IntroState? state}) => Intro(
    id: id,
    rank: rank,
    person: person,
    reasonType: reasonType,
    reason: reason,
    sharedInterests: sharedInterests,
    state: state ?? this.state,
  );

  @override
  List<Object?> get props => [
    id,
    rank,
    person,
    reasonType,
    reason,
    sharedInterests,
    state,
  ];
}

/// Today's intros, for the Kigali date [date] ("2026-11-13").
class IntroDay extends Equatable {
  const IntroDay({required this.date, required this.items});

  final String date;
  final List<Intro> items;

  @override
  List<Object?> get props => [date, items];
}
