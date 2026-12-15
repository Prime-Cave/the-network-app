import 'package:the_network_app/features/events/domain/event.dart';

/// Which events to list.
enum EventScope {
  /// Not yet over and not cancelled, soonest first.
  upcoming('Upcoming'),

  /// Events the signed-in student said they are going to, soonest first.
  going('Going'),

  /// Events the signed-in student hosts, soonest first.
  hosting('Hosting'),

  /// Ended or cancelled, most recent first.
  past('Past');

  const EventScope(this.label);

  final String label;
}

/// Campus events: hosting, going and talking about them.
///
/// Every method throws a `Failure` subtype on error.
abstract interface class EventRepository {
  /// Emits an event, as the signed-in user sees it, whenever it is created,
  /// cancelled, or someone says they are going or comments.
  Stream<Event> get eventUpdates;

  Future<List<Event>> getEvents({EventScope scope = EventScope.upcoming});

  Future<Event> getEvent(String eventId);

  /// Creates an event hosted by the signed-in user.
  Future<Event> createEvent(EventDraft draft);

  /// Says the signed-in user is going. Fails when the event is full, over
  /// or cancelled.
  Future<Event> rsvp(String eventId);

  /// Takes back the signed-in user's place.
  Future<Event> cancelRsvp(String eventId);

  /// Host only. Everyone sees the event as cancelled.
  Future<Event> cancelEvent(String eventId);

  /// Oldest first.
  Future<List<EventComment>> getComments(String eventId);

  Future<EventComment> addComment(String eventId, String content);
}
