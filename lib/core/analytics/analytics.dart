import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One pilot analytics event (spec §8). Props are short tokens only, never
/// names, ids or message contents; the server drops anything else too.
class AnalyticsEvent extends Equatable {
  const AnalyticsEvent(this.name, this.properties, this.at);

  final String name;
  final Map<String, String> properties;
  final DateTime at;

  Map<String, Object?> toJson() => {
    'name': name,
    if (properties.isNotEmpty) 'props': properties,
    'at': at.toUtc().toIso8601String(),
  };

  @override
  List<Object?> get props => [name, properties, at];
}

/// Where batches go: the API, or the mock backend.
abstract interface class AnalyticsSink {
  Future<void> send(List<AnalyticsEvent> events);
}

/// Collects events and sends them in batches every 30 seconds and when the
/// app goes to the background (spec §8). A failed send keeps the events for
/// the next try, up to [maxBuffered].
class Analytics {
  Analytics(
    this._sink, {
    this.interval = const Duration(seconds: 30),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const int maxBuffered = 200;
  static const int batchSize = 50;
  static final RegExp _token = RegExp(r'^[a-z0-9_]{1,40}$');

  final AnalyticsSink _sink;
  final Duration interval;
  final DateTime Function() _clock;
  final List<AnalyticsEvent> _buffer = [];
  Timer? _timer;
  bool _sending = false;

  /// Events waiting to be sent.
  List<AnalyticsEvent> get pending => List.unmodifiable(_buffer);

  void track(String name, [Map<String, String> props = const {}]) {
    if (!_token.hasMatch(name)) return;
    _buffer.add(
      AnalyticsEvent(name, {
        for (final e in props.entries)
          if (_token.hasMatch(e.key) && _token.hasMatch(e.value))
            e.key: e.value,
      }, _clock()),
    );
    if (_buffer.length > maxBuffered) {
      _buffer.removeRange(0, _buffer.length - maxBuffered);
    }
    _timer ??= Timer(interval, () {
      _timer = null;
      unawaited(flush());
    });
  }

  /// Sends what's waiting, in batches of [batchSize].
  Future<void> flush() async {
    if (_sending || _buffer.isEmpty) return;
    _sending = true;
    try {
      while (_buffer.isNotEmpty) {
        final batch = _buffer.take(batchSize).toList();
        await _sink.send(batch);
        _buffer.removeRange(0, batch.length);
      }
    } catch (_) {
      // Kept for the next flush.
    } finally {
      _sending = false;
    }
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}

/// The app's [Analytics], or null where none is provided (some tests).
Analytics? analyticsOf(BuildContext context) {
  try {
    return context.read<Analytics>();
  } catch (_) {
    return null;
  }
}
