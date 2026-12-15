import 'package:equatable/equatable.dart';
import 'package:the_network_app/features/people/domain/person.dart';

/// "Where did you see them?" (spec F7).
enum PlaceCategory {
  intake('Intakes'),
  club('Clubs'),
  country('Country'),
  event('Events');

  const PlaceCategory(this.label);

  final String label;
}

/// An intake, open club, country group or recent event.
class Place extends Equatable {
  const Place({
    required this.id,
    required this.label,
    this.note = '',
    this.mine = false,
  });

  /// Opaque; pass back to `placePeople`.
  final String id;

  /// "BSE · Jan 2025 intake", "Debate night · Thu".
  final String label;

  /// The line under the chips.
  final String note;

  /// The student belongs to it (their own intake is the default).
  final bool mine;

  @override
  List<Object?> get props => [id, label, note, mine];
}

/// One page of people in a place.
class PeoplePage extends Equatable {
  const PeoplePage({required this.items, this.nextCursor});

  final List<Person> items;

  /// Null on the last page.
  final String? nextCursor;

  @override
  List<Object?> get props => [items, nextCursor];
}
