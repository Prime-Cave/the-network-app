import 'package:the_network_app/core/analytics/analytics.dart';
import 'package:the_network_app/core/network/authorized_api.dart';

/// `POST /analytics/events` (spec §8).
class LiveAnalyticsSink implements AnalyticsSink {
  LiveAnalyticsSink(this._api);

  final AuthorizedApi _api;

  @override
  Future<void> send(List<AnalyticsEvent> events) =>
      _api.post('/analytics/events', {
        'events': [for (final e in events) e.toJson()],
      });
}

/// Keeps events in memory, for the mock backend and tests.
class MemoryAnalyticsSink implements AnalyticsSink {
  final List<AnalyticsEvent> sent = [];

  @override
  Future<void> send(List<AnalyticsEvent> events) async => sent.addAll(events);
}
