import 'package:the_network_app/features/people/domain/intro.dart';
import 'package:the_network_app/features/people/domain/person.dart';
import 'package:the_network_app/features/people/domain/place.dart';
import 'package:the_network_app/features/people/domain/qr_code.dart';

/// Meeting people: today's intros (F6), Find (F7) and QR codes (F9).
///
/// Every method throws a `Failure` subtype on error. Blocked students never
/// come back from any of these, either way round.
abstract interface class PeopleRepository {
  /// Today's three, made on first ask if the 06:00 job hasn't.
  Future<IntroDay> today();

  /// "Not today": they stay away for 30 days.
  Future<void> skipIntro(String introId);

  /// Records the hello; the caller then opens the conversation.
  Future<void> sayHi(String introId);

  /// Name or @username, at least 2 characters.
  Future<List<Person>> search(String query);

  /// The student's own place first.
  Future<List<Place>> places(PlaceCategory category);

  /// Throws `ForbiddenFailure` for an event the student didn't go to.
  Future<PeoplePage> placePeople(String placeId, {String? cursor});

  /// Joins an open group listed in Find's Clubs (spec F10.4). Throws for a
  /// place that isn't an open group.
  Future<void> joinPlace(String placeId);

  Future<QrCode> myQrCode();

  /// Throws `NotFoundFailure` with [qrExpiredMessage] for an old code.
  Future<ScannedPerson> resolveQr(String payload);
}
