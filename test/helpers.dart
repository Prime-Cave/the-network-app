import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';

/// A backend with no artificial delay, so tests run instantly.
///
/// By default the seeded demo user is already signed in. Pass [now] to pin
/// the clock that the seed data is dated from.
MockBackend createBackend({bool signedIn = true, DateTime? now}) {
  final backend = MockBackend(
    latency: Duration.zero,
    clock: now == null ? null : () => now,
  );
  if (signedIn) {
    backend.currentUserId = MockBackend.demoUserId;
  }
  addTearDown(backend.dispose);
  return backend;
}

/// Lets queued timers, debounces and stream events run.
Future<void> settle() => pumpEventQueue();

const String demoUserId = MockBackend.demoUserId;
