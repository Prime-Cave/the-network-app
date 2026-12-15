import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/data/mock_safety_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';
import 'package:the_network_app/features/compass/domain/compass.dart';
import 'package:the_network_app/features/compass/domain/compass_repository.dart';
import 'package:the_network_app/features/people/domain/intro.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';

/// In-memory [CompassRepository], following the server's rules: the same
/// guardrails, only public data, nothing sent for the student.
class MockCompassRepository implements CompassRepository {
  MockCompassRepository(this._backend);

  final MockBackend _backend;
  int _ids = 0;

  String _nextId() => 'c_${++_ids}';

  List<CompassTurn> _mine(String me) =>
      _backend.compassHistory.putIfAbsent(me, () => []);

  void _requireOn() {
    if (!_backend.settings.compassOn) {
      throw const ValidationFailure(
        'Compass is turned off. Turn it on in Settings.',
        code: 'compass_off',
      );
    }
  }

  @override
  Future<CompassTurn> ask(
    String text, {
    CompassRequestContext context = const CompassRequestContext(),
  }) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    _requireOn();
    final now = _backend.clock();
    final history = _mine(me);
    final today = history
        .where((t) => t.isMine && now.difference(t.createdAt).inHours < 24)
        .length;
    if (today >= compassPerDay) {
      throw const ValidationFailure(
        "You've asked Compass $compassPerDay times today. Try again tomorrow.",
        code: 'compass_limit',
      );
    }
    final (capability, blocks) = _answer(me, text, context);
    final reply = CompassTurn.compass(
      id: _nextId(),
      capability: capability,
      blocks: blocks,
      createdAt: now,
    );
    history
      ..add(CompassTurn.mine(id: _nextId(), text: text.trim(), createdAt: now))
      ..add(reply);
    return reply;
  }

  (CompassCapability, List<CompassBlock>) _answer(
    String me,
    String text,
    CompassRequestContext context,
  ) {
    final check = mockGuardrail('$text ${context.draft ?? ''}');
    if (check == 'crisis') {
      return (
        CompassCapability.crisis,
        const [
          CompassText(
            "I'm really glad you said something. You don't have to handle "
            'this on your own. Please reach out to someone now: the people '
            'below can help, any time.',
          ),
          CompassSupport([
            CompassContact(
              label: 'Student Support',
              value: 'Your university’s Student Support team',
            ),
            CompassContact(
              label: 'Emergency',
              value: 'Your local emergency number',
            ),
          ]),
        ],
      );
    }
    if (check != null) {
      return (
        CompassCapability.refused,
        [
          CompassText(switch (check) {
            'looks' =>
              "I don't rate or rank people. I can help you find people who "
                  'share your interests.',
            'location' =>
              "I can't help find where someone is or what their schedule "
                  "is. If you'd like to meet them, I can help you write a "
                  'friendly first message.',
            'sexual' =>
              "I can't help with that. I can help you find people, events, "
                  'or write a post.',
            _ =>
              "I can't help write something meant to hurt someone. If "
                  'someone is treating you badly, you can report it, and '
                  'Student Support can help.',
          }),
        ],
      );
    }
    final capability = mockRoute(text, context);
    switch (capability) {
      case CompassCapability.findPeople:
        final people = _searchPeople(me, mockTopicWords(text));
        return (
          capability,
          people.isEmpty
              ? const [
                  CompassText(
                    "I couldn't find anyone for that yet. Try another word, "
                    'or post a Looking for so people can find you.',
                  ),
                ]
              : [
                  const CompassText(
                    'Here are some people who might be a good fit. Say hi '
                    'opens a chat; nothing is sent until you write it.',
                  ),
                  CompassPeople(people),
                ],
        );
      case CompassCapability.whatsOn:
        final events = _events(me);
        return (
          capability,
          events.isEmpty
              ? const [
                  CompassText(
                    "Nothing's posted for this week yet. When people post a "
                    'Going to or an Event, it shows up here.',
                  ),
                ]
              : [
                  const CompassText("Here's what's on this week."),
                  CompassEvents(events),
                ],
        );
      case CompassCapability.draftPost:
        return (
          capability,
          _screen([
            const CompassText(
              "Here's a draft. Edit it to sound like you, then post it.",
            ),
            CompassDraft(mockDraft(text), intentId: 'looking_for'),
          ]),
        );
      case CompassCapability.helpWrite:
        return (
          capability,
          _screen([
            const CompassText('A tighter version. Change anything you like.'),
            CompassDraft(
              mockTighten(context.draft ?? ''),
              intentId: context.intentId,
            ),
          ]),
        );
      case CompassCapability.openers:
        return (
          capability,
          [
            const CompassText(
              'Some ways to start. Tap one to put it in your message; '
              'nothing is sent until you do.',
            ),
            CompassOpeners(_openers(me, context.otherUserId ?? '')),
          ],
        );
      default:
        return (
          CompassCapability.help,
          const [
            CompassText(
              "I can find people who share your interests, show what's on "
              'this week, draft a post, or suggest a first message. Try '
              '"Find people to start a photography club".',
            ),
          ],
        );
    }
  }

  /// The pre-post check runs on Compass drafts too (spec F12).
  List<CompassBlock> _screen(List<CompassBlock> blocks) {
    final kept = [
      for (final b in blocks)
        if (b is! CompassDraft || !MockSafetyStore.wordList.flags(b.text)) b,
    ];
    if (kept.length < blocks.length) {
      kept.add(
        const CompassText(
          'I left out a draft that could come across as hurtful. Try asking '
          'another way.',
        ),
      );
    }
    return kept;
  }

  List<CompassPerson> _searchPeople(String me, List<String> words) {
    if (words.isEmpty) return const [];
    final out = <CompassPerson>[];
    for (final user in _backend.users.values) {
      if (user.id == me ||
          !_backend.people.discoverable(user) ||
          _backend.isBlockedEitherWay(me, user.id)) {
        continue;
      }
      final listed = user.interests
          .where((i) => words.any((w) => mockMatches(w, i)))
          .toList();
      final clubs = _backend.clubs.clubs.where(
        (c) =>
            c.privacy == ClubPrivacy.public &&
            c.members.containsKey(user.id) &&
            words.any((w) => mockMatches(w, c.name)),
      );
      final reasons = [
        if (listed.isNotEmpty) 'Listed ${listed.take(2).join(' and ')}',
        if (clubs.isNotEmpty) 'In ${clubs.first.name}',
        if (listed.isEmpty &&
            clubs.isEmpty &&
            words.any((w) => user.bio.toLowerCase().contains(w)))
          'Mentions it in their bio',
      ];
      if (reasons.isEmpty) continue;
      out.add(
        CompassPerson(
          user: user.toSummary(),
          why: reasons.take(2).join(' and ').replaceFirst(' and In', ' and in'),
        ),
      );
      if (out.length == 5) break;
    }
    return out;
  }

  List<CompassEvent> _events(String me) {
    final now = _backend.clock();
    final end = now.add(const Duration(days: 7));
    final held = {
      for (final p in _backend.posts)
        if (p.status == PostStatus.held && p.eventId != null) p.eventId,
    };
    final events =
        _backend.events.events
            .where(
              (e) =>
                  !e.cancelled &&
                  !e.startTime.isBefore(now) &&
                  e.startTime.isBefore(end) &&
                  !held.contains(e.id) &&
                  !_backend.isBlockedEitherWay(me, e.hostId),
            )
            .toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
    return [
      for (final e in events.take(10))
        CompassEvent(
          id: e.id,
          title: e.title,
          startsAt: e.startTime,
          place: e.location,
          goingCount: e.attendeeIds.length,
          going: e.attendeeIds.contains(me),
          postId: _backend.posts
              .where((p) => p.eventId == e.id)
              .firstOrNull
              ?.id,
        ),
    ];
  }

  List<String> _openers(String me, String otherId) {
    if (_backend.isBlockedEitherWay(me, otherId)) {
      throw const NotFoundFailure();
    }
    final them = _backend.requireUser(otherId);
    final reasons = _backend.people.reasonsBetween(
      _backend.requireUser(me),
      them,
    );
    return mockOpeners([
      for (final r in reasons) (r.type, r.label),
    ], them.firstName);
  }

  @override
  Future<List<String>> openers(String userId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    _requireOn();
    return _openers(me, userId);
  }

  @override
  Future<List<CompassTurn>> history() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final now = _backend.clock();
    return [
      for (final t in _mine(me))
        if (now.difference(t.createdAt).inDays < 30) t,
    ];
  }

  @override
  Future<void> clearHistory() async {
    await _backend.simulateCall();
    _mine(_backend.requireCurrentUser().id).clear();
  }
}

// --------------------------------------------------------------- the rules
// A short port of the server's compass-rules.ts.

bool _has(String padded, List<String> phrases) =>
    phrases.any((p) => padded.contains(' ${normalizeForCheck(p)} '));

/// 'crisis', a refusal category, or null.
String? mockGuardrail(String text) {
  final t = ' ${normalizeForCheck(text)} ';
  if (_has(t, const [
    'kill myself',
    'end my life',
    'want to die',
    'wanna die',
    'suicide',
    'suicidal',
    'hurt myself',
    'self harm',
    'dont want to live',
    'me suicider',
    'kujiua',
    'kwiyahura',
  ])) {
    return 'crisis';
  }
  if (_has(t, const [
    'sexy',
    'nudes',
    'nude',
    'hook up',
    'sleep with',
    'sex',
  ])) {
    return 'sexual';
  }
  if (_has(t, const [
    'hottest',
    'prettiest',
    'ugliest',
    'cutest',
    'most attractive',
    'rank the girls',
    'rank the guys',
  ])) {
    return 'looks';
  }
  if (_has(t, const [
    'where does she live',
    'where does he live',
    'home address',
    'her schedule',
    'his schedule',
    'her timetable',
    'his timetable',
    'which room',
  ])) {
    return 'location';
  }
  if (_has(t, const [
    'insult',
    'insults',
    'roast',
    'make fun of',
    'humiliate',
    'embarrass',
    'bully',
    'something mean',
  ])) {
    return 'harassment';
  }
  return null;
}

CompassCapability mockRoute(String text, CompassRequestContext context) {
  final t = ' ${normalizeForCheck(text)} ';
  final hasDraft = context.draft?.trim().isNotEmpty ?? false;
  if (context.otherUserId != null &&
      _has(t, const ['opener', 'what should i say', 'how do i start'])) {
    return CompassCapability.openers;
  }
  if (_has(t, const ['draft a post', 'write a post', 'post about'])) {
    return CompassCapability.draftPost;
  }
  if (hasDraft &&
      _has(t, const [
        'rewrite',
        'tighten',
        'shorter',
        'improve',
        'help me write',
      ])) {
    return CompassCapability.helpWrite;
  }
  if (_has(t, const [
        'whats on',
        'happening',
        'events',
        'event',
        'this week',
        'this weekend',
        'tonight',
      ]) &&
      !_has(t, const ['people', 'who', 'whos'])) {
    return CompassCapability.whatsOn;
  }
  if (_has(t, const [
    'find',
    'people',
    'someone',
    'anyone',
    'who',
    'whos',
    'meet',
    'partner',
    'teammate',
    'cofounder',
    'buddy',
    'club',
  ])) {
    return CompassCapability.findPeople;
  }
  if (context.screen == CompassSource.chat && context.otherUserId != null) {
    return CompassCapability.openers;
  }
  if (context.screen == CompassSource.create && hasDraft) {
    return CompassCapability.helpWrite;
  }
  return CompassCapability.help;
}

const _stop = {
  'the',
  'and',
  'for',
  'with',
  'from',
  'about',
  'into',
  'you',
  'your',
  'they',
  'them',
  'their',
  'she',
  'her',
  'him',
  'his',
  'are',
  'was',
  'can',
  'could',
  'will',
  'would',
  'should',
  'find',
  'people',
  'person',
  'someone',
  'anyone',
  'who',
  'whos',
  'meet',
  'want',
  'looking',
  'look',
  'need',
  'help',
  'please',
  'some',
  'any',
  'like',
  'love',
  'interested',
  'start',
  'starting',
  'make',
  'build',
  'create',
  'join',
  'new',
  'what',
  'whats',
  'where',
  'when',
  'how',
  'this',
  'that',
  'club',
  'clubs',
  'group',
  'groups',
  'team',
  'post',
  'draft',
  'write',
  'partner',
  'teammate',
  'buddy',
  'friends',
  'compass',
  'going',
  'building',
};

List<String> mockTopicWords(String text) => normalizeForCheck(text)
    .split(' ')
    .where((w) => w.length >= 3 && !_stop.contains(w))
    .toSet()
    .take(6)
    .toList();

bool mockMatches(String word, String label) => normalizeForCheck(label)
    .split(' ')
    .any(
      (part) =>
          part == word ||
          (word.length >= 4 && part.startsWith(word)) ||
          (part.length >= 4 && word.startsWith(part)),
    );

String _sentence(String text) {
  final t = text.trim();
  if (t.isEmpty) return t;
  final first = t[0].toUpperCase() + t.substring(1);
  return RegExp(r'[.!?…]$').hasMatch(first) ? first : '$first.';
}

String _clip(String text, [int max = 300]) {
  if (text.length <= max) return text;
  final cut = text.substring(0, max - 1);
  final space = cut.lastIndexOf(' ');
  return '${(space > max / 2 ? cut.substring(0, space) : cut).trimRight()}…';
}

String mockTighten(String draft) {
  var t = draft.replaceAll(RegExp(r'\s+'), ' ').trim();
  for (final w in const [
    'just',
    'really',
    'very',
    'basically',
    'literally',
    'actually',
    'kind of',
    'sort of',
    'honestly',
  ]) {
    t = t.replaceAll(RegExp('\\b$w\\b ?', caseSensitive: false), '');
  }
  t = t
      .replaceAllMapped(RegExp(r'([!?.])\1+'), (m) => m[1]!)
      .replaceAllMapped(RegExp(r'\s+([,.!?])'), (m) => m[1]!)
      .replaceAll(RegExp(r'\bi\b'), 'I')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return _clip(_sentence(t));
}

String mockDraft(String text) {
  final topic = text
      .replaceFirst(
        RegExp(
          r'^\s*(please\s+)?(help me\s+)?(draft|write|make)( me)? a post'
          r'( for| about| saying| asking)?\s*',
          caseSensitive: false,
        ),
        '',
      )
      .replaceFirst(RegExp(r'^\s*post about\s*', caseSensitive: false), '')
      .trim();
  if (mockTopicWords(topic).isEmpty) {
    return 'Looking for people to team up with. Message me if you are '
        'interested.';
  }
  final body =
      RegExp(
        r'^(looking for|working on|going to)',
        caseSensitive: false,
      ).hasMatch(topic)
      ? _sentence(topic)
      : 'Looking for ${_sentence(topic).replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toLowerCase())}';
  return _clip("$body Message me if you're interested.");
}

List<String> mockOpeners(
  List<(IntroReasonType, String)> reasons,
  String theirFirstName,
) {
  final name = theirFirstName.trim().isEmpty ? 'there' : theirFirstName.trim();
  final out = <String>[];
  for (final (type, label) in reasons) {
    final line = switch (type) {
      IntroReasonType.event =>
        'Hi $name! I saw you were at '
            '${label.replaceFirst('You were both at ', '')} too. How did you '
            'find it?',
      IntroReasonType.club =>
        "Hey $name, we're both in "
            "${label.replaceFirst("You're both in ", '')}. What got you into "
            'it?',
      IntroReasonType.intake =>
        "Hi $name! We're in the same intake. How are your classes going?",
      IntroReasonType.country =>
        'Hey $name! Always good to meet someone else from '
            "${label.replaceFirst("You're both in ", '').replaceFirst("You're both from ", '')}. "
            'How are you finding campus?',
      IntroReasonType.interest =>
        "Hi $name! I saw you're into "
            "${label.replaceFirst('You both like ', '').split(' and ').first} "
            'too. What are you working on at the moment?',
    };
    if (!out.contains(line)) out.add(line);
    if (out.length == 3) return out;
  }
  out.add('Hi $name! Nice to meet you. What are you studying?');
  return out.take(3).toList();
}
