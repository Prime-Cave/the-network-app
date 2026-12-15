import 'dart:math';

import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/auth/data/user_json.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';
import 'package:the_network_app/features/people/domain/intro.dart';
import 'package:the_network_app/features/profile/domain/country.dart';
import 'package:the_network_app/features/profile/domain/intake.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

/// A stored intro.
class IntroRecord {
  IntroRecord({
    required this.id,
    required this.userId,
    required this.candidateId,
    required this.date,
    required this.rank,
    required this.reasonType,
    required this.reason,
    required this.sharedInterests,
  });

  final String id;
  final String userId;
  final String candidateId;
  final String date;
  final int rank;
  final IntroReasonType reasonType;
  final String reason;
  final List<String> sharedInterests;
  IntroState state = IntroState.shown;
  DateTime? actedAt;
}

/// One true shared context, as the server scores it (spec F6).
class SharedReason {
  const SharedReason(this.type, this.label, this.score);

  final IntroReasonType type;
  final String label;
  final int score;
}

/// Intros, Find and QR codes for the mock backend; mirrors the server's
/// rules so the mock app behaves the same.
class MockPeopleStore {
  MockPeopleStore(this._backend);

  final MockBackend _backend;
  final List<IntroRecord> intros = [];

  /// token -> (user id, expiry).
  final Map<String, ({String userId, DateTime expiresAt})> qrTokens = {};
  int _created = 0;
  final Random _random = Random.secure();

  static const int skipDays = 30;
  static const int eventWindowDays = 14;
  static const Duration qrLife = Duration(minutes: 10);

  /// "2026-11-13" in Kigali (UTC+2, no daylight saving).
  String kigaliDate(DateTime at) {
    final k = at.toUtc().add(const Duration(hours: 2));
    return '${k.year}-${_two(k.month)}-${_two(k.day)}';
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// "BSE · Jan 2026", or null without an intake.
  static String? intakeLabel(UserProfile user) {
    final intake = Intake.tryParse(user.intake);
    if (intake == null || user.programme.isEmpty) return null;
    return '${programmeCode(user.programme)} · '
        '${intake.label.substring(0, 3)} ${intake.year}';
  }

  /// Students who can be found or introduced.
  bool discoverable(UserProfile user) =>
      user.onboardingComplete && _backend.discoveryOn(user.id);

  /// Every true thing [a] and [b] share, strongest first.
  List<SharedReason> reasonsBetween(UserProfile a, UserProfile b) {
    final now = _backend.clock();
    final reasons = <SharedReason>[];
    for (final event in _backend.events.events) {
      final recent =
          !event.startTime.isAfter(now) &&
          now.difference(event.startTime).inDays < eventWindowDays;
      if (recent &&
          event.attendeeIds.contains(a.id) &&
          event.attendeeIds.contains(b.id)) {
        reasons.add(
          SharedReason(
            IntroReasonType.event,
            'You were both at ${event.title}',
            50,
          ),
        );
      }
    }
    for (final club in _backend.clubs.clubs) {
      if (club.privacy == ClubPrivacy.public &&
          club.members.containsKey(a.id) &&
          club.members.containsKey(b.id)) {
        reasons.add(
          SharedReason(IntroReasonType.club, "You're both in ${club.name}", 30),
        );
      }
    }
    final intake = intakeLabel(a);
    if (intake != null && intake == intakeLabel(b)) {
      reasons.add(
        SharedReason(
          IntroReasonType.intake,
          "You're both in the $intake intake",
          25,
        ),
      );
    }
    if (a.countryCode != null && a.countryCode == b.countryCode) {
      final name = Countries.byCode(a.countryCode)?.name ?? a.countryCode!;
      reasons.add(
        SharedReason(IntroReasonType.country, "You're both in $name", 15),
      );
    }
    final shared = sharedInterests(a, b);
    if (shared.isNotEmpty) {
      reasons.add(
        SharedReason(
          IntroReasonType.interest,
          'You both like ${shared.take(2).join(' and ')}',
          min(shared.length * 5, 15),
        ),
      );
    }
    reasons.sort((x, y) => y.score.compareTo(x.score));
    return reasons;
  }

  List<String> sharedInterests(UserProfile a, UserProfile b) => [
    for (final i in a.interests)
      if (b.interests.contains(i)) i,
  ];

  /// Today's intros for [userId], made on first ask.
  List<IntroRecord> today(String userId) {
    final now = _backend.clock();
    final date = kigaliDate(now);
    final existing = intros
        .where((i) => i.userId == userId && i.date == date)
        .toList();
    if (existing.isNotEmpty) return existing;

    final me = _backend.requireUser(userId);
    final skipped = {
      for (final i in intros)
        if (i.userId == userId &&
            i.state == IntroState.skipped &&
            now.difference(i.actedAt!).inDays < skipDays)
          i.candidateId,
    };
    final candidates = <(UserProfile, List<SharedReason>)>[];
    for (final other in _backend.users.values) {
      if (other.id == userId ||
          !discoverable(other) ||
          _backend.isBlockedEitherWay(userId, other.id) ||
          skipped.contains(other.id) ||
          _connected(userId, other.id)) {
        continue;
      }
      final reasons = reasonsBetween(me, other);
      if (reasons.isNotEmpty) candidates.add((other, reasons));
    }
    int score(List<SharedReason> r) => r.fold(0, (sum, x) => sum + x.score);
    candidates.sort((x, y) {
      final byScore = score(y.$2).compareTo(score(x.$2));
      return byScore != 0 ? byScore : x.$1.id.compareTo(y.$1.id);
    });
    // Not all three for the same reason when another reason is there.
    final picked = <(UserProfile, List<SharedReason>)>[];
    final perType = <IntroReasonType, int>{};
    for (final c in candidates) {
      if (picked.length == 3) break;
      final type = c.$2.first.type;
      if ((perType[type] ?? 0) >= 2) continue;
      picked.add(c);
      perType[type] = (perType[type] ?? 0) + 1;
    }
    for (final c in candidates) {
      if (picked.length == 3) break;
      if (!picked.contains(c)) picked.add(c);
    }
    final made = [
      for (final (i, (other, reasons)) in picked.indexed)
        IntroRecord(
          id: 'i_${++_created}',
          userId: userId,
          candidateId: other.id,
          date: date,
          rank: i + 1,
          reasonType: reasons.first.type,
          reason: reasons.first.label,
          sharedInterests: sharedInterests(me, other).take(3).toList(),
        ),
    ];
    intros.addAll(made);
    return made;
  }

  /// Mutual follow or an existing chat with messages.
  bool _connected(String a, String b) {
    final mutual =
        (_backend.following[a]?.contains(b) ?? false) &&
        (_backend.following[b]?.contains(a) ?? false);
    if (mutual) return true;
    return _backend.chat.hasMessagesBetween(a, b);
  }

  String newQrToken(String userId) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
    final token = String.fromCharCodes(
      List.generate(32, (_) => chars.codeUnitAt(_random.nextInt(64))),
    );
    qrTokens[token] = (userId: userId, expiresAt: _backend.clock().add(qrLife));
    return token;
  }
}
