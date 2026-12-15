import 'package:equatable/equatable.dart';

/// What is being reported (spec F13.1).
enum ReportTarget {
  post('post', 'post'),
  comment('comment', 'comment'),
  user('user', 'account'),
  message('message', 'message'),
  group('group', 'group'),
  compassOutput('compass_output', 'reply');

  const ReportTarget(this.apiName, this.noun);

  /// The server's name for it.
  final String apiName;

  /// "Report this post", "Report this account".
  final String noun;
}

/// Why, in the order the sheet lists them (spec F13.1).
enum ReportReason {
  bullying('bullying', 'Bullying or harassment', checkedFirst: true),
  hate('hate', 'Hate speech'),
  threats('threats', 'Threats or violence', checkedFirst: true),
  sexual('sexual', 'Nudity or sexual content'),
  selfHarm('self_harm', 'Self-harm or suicide', checkedFirst: true),
  spam('spam', 'Scam or spam'),
  other('other', 'Something else');

  const ReportReason(this.apiName, this.label, {this.checkedFirst = false});

  final String apiName;
  final String label;

  /// Shows the "Checked first" badge.
  final bool checkedFirst;
}

/// Bullying step 2: "Who is it aimed at?"
enum AimedAt {
  me('me', 'Me'),
  someoneIKnow('someone_i_know', 'Someone I know'),
  group('group', 'A group of people');

  const AimedAt(this.apiName, this.label);

  final String apiName;
  final String label;
}

/// Something Else needs 3 to 500 characters (spec F13.1).
const int reportDetailsMin = 3;
const int reportDetailsMax = 500;

class ReportRequest extends Equatable {
  const ReportRequest({
    required this.target,
    required this.targetId,
    required this.reason,
    this.aimedAt,
    this.details,
    this.block = false,
    this.hideAuthor = false,
  });

  final ReportTarget target;
  final String targetId;
  final ReportReason reason;
  final AimedAt? aimedAt;
  final String? details;
  final bool block;
  final bool hideAuthor;

  @override
  List<Object?> get props => [
    target,
    targetId,
    reason,
    aimedAt,
    details,
    block,
    hideAuthor,
  ];
}

/// What the server did with a report, for the confirmation.
class ReportReceipt extends Equatable {
  const ReportReceipt({
    required this.reportId,
    required this.reviewWithinHours,
    this.blocked = false,
    this.hidden = false,
  });

  final String reportId;
  final int reviewWithinHours;
  final bool blocked;

  /// Their posts are hidden from me (blocked or muted).
  final bool hidden;

  @override
  List<Object?> get props => [reportId, reviewWithinHours, blocked, hidden];
}

/// The hours we aim to review in: 24 for reasons checked first, else 48.
int reviewHoursFor(ReportReason reason) => reason.checkedFirst ? 24 : 48;

/// What the student did after the nudge (spec F4 step 5).
enum NudgeOutcome {
  edited('edited'),
  sentForReview('sent_for_review'),
  abandoned('abandoned');

  const NudgeOutcome(this.apiName);

  final String apiName;
}

/// Where the nudge came from: the phone's word list or the server.
enum NudgeSource { device, server }

/// The nudge card's words (spec F4 step 3).
const String nudgeMessage =
    'This could hurt someone. Familiar has zero tolerance for bullying. '
    'Posts like this get removed, and repeat bullying gets accounts '
    'suspended.';

/// The server's word list, already normalised (GET /moderation/wordlist).
class WordList extends Equatable {
  const WordList({
    required this.version,
    required this.words,
    required this.phrases,
  });

  static const WordList empty = WordList(version: '', words: {}, phrases: []);

  final String version;
  final Set<String> words;
  final List<String> phrases;

  bool get isEmpty => words.isEmpty && phrases.isEmpty;

  /// Whether [text] should show the nudge. Same rules as the server.
  bool flags(String text) => hits(text).isNotEmpty;

  /// The entries [text] hits.
  List<String> hits(String text) {
    final norm = normalizeForCheck(text);
    if (norm.isEmpty) return const [];
    final tokens = norm.split(' ').toSet();
    final padded = ' $norm ';
    return [
      for (final word in words)
        if (tokens.contains(word) ||
            tokens.contains('${word}s') ||
            tokens.contains('${word}es'))
          word,
      for (final phrase in phrases)
        if (padded.contains(' $phrase ')) phrase,
    ];
  }

  @override
  List<Object?> get props => [version, words, phrases];
}

const Map<String, String> _leet = {
  '0': 'o',
  '1': 'i',
  '3': 'e',
  '4': 'a',
  '5': 's',
  '7': 't',
  '@': 'a',
  r'$': 's',
};

const Map<String, String> _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', //
  'ç': 'c',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', //
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', //
  'ñ': 'n',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', //
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', //
  'ý': 'y', 'ÿ': 'y',
};

final RegExp _letter = RegExp('[a-z]');
final RegExp _repeats = RegExp(r'([a-z])\1+');
final RegExp _spaces = RegExp(r'\s+');

/// The server's `normalizeText`: lowercase, accents off, leetspeak mapped,
/// apostrophes joined, anything else not a letter becomes a space, and
/// repeated letters squeezed ("stuuupid" → "stupid").
String normalizeForCheck(String text) {
  final out = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    final ch = String.fromCharCode(rune);
    if (ch == "'" || ch == '’') continue;
    final mapped = _leet[ch] ?? _accents[ch] ?? ch;
    out.write(_letter.hasMatch(mapped) && mapped.length == 1 ? mapped : ' ');
  }
  return out
      .toString()
      .replaceAllMapped(_repeats, (m) => m[1]!)
      .replaceAll(_spaces, ' ')
      .trim();
}
