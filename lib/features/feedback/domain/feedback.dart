import 'dart:typed_data';

import 'package:equatable/equatable.dart';

/// The type chips on the Feedback sheet, in order (spec F14).
enum FeedbackType {
  bug('bug', 'Something broke', 'What happened? What were you trying to do?'),
  idea('idea', 'An idea', 'What would make Familiar better for you?'),
  praise('praise', 'I like this', 'What do you like? We want to keep it.'),
  confusing('confusing', 'Confusing', 'What was hard to understand?'),
  report('report', 'Report', 'Tell Student Support what happened.');

  const FeedbackType(this.apiName, this.label, this.placeholder);

  final String apiName;
  final String label;
  final String placeholder;

  static FeedbackType fromApi(String? name) =>
      values.where((t) => t.apiName == name).firstOrNull ?? bug;
}

/// Where a feedback item is (spec F14 status pills).
enum FeedbackStatus {
  sent('sent', 'Sent'),
  read('read', 'Read'),
  planned('planned', 'Planned'),
  shipped('shipped', 'Shipped'),
  wontDo('wont_do', "Won't do");

  const FeedbackStatus(this.apiName, this.label);

  final String apiName;
  final String label;

  static FeedbackStatus fromApi(String? name) =>
      values.where((s) => s.apiName == name).firstOrNull ?? sent;
}

/// 3 to 1000 characters (spec F14).
const int feedbackMin = 3;
const int feedbackMax = 1000;

/// What "Attach screen and app version" adds (spec F14). Never message
/// contents.
class FeedbackContext extends Equatable {
  const FeedbackContext({
    this.route,
    this.appVersion,
    this.buildNumber,
    this.os,
    this.device,
    this.theme,
    this.palette,
  });

  final String? route;
  final String? appVersion;
  final String? buildNumber;
  final String? os;

  /// The phone model. Needs a device-info package (a blocker); null until
  /// then.
  final String? device;
  final String? theme;
  final String? palette;

  Map<String, String> toJson() => {
    'route': ?route,
    'appVersion': ?appVersion,
    'buildNumber': ?buildNumber,
    'os': ?os,
    'device': ?device,
    'theme': ?theme,
    'palette': ?palette,
  };

  @override
  List<Object?> get props => [
    route,
    appVersion,
    buildNumber,
    os,
    device,
    theme,
    palette,
  ];
}

class NewFeedback extends Equatable {
  const NewFeedback({
    required this.type,
    required this.text,
    this.context,
    this.screenshot,
  });

  final FeedbackType type;
  final String text;

  /// Null when the switch is off.
  final FeedbackContext? context;

  /// PNG bytes taken before the sheet opened; null when off.
  final Uint8List? screenshot;

  @override
  List<Object?> get props => [type, text, context, screenshot];
}

/// One of my feedback items, for the "Your feedback" list.
class FeedbackItem extends Equatable {
  const FeedbackItem({
    required this.id,
    required this.type,
    required this.text,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final FeedbackType type;
  final String text;
  final FeedbackStatus status;
  final DateTime createdAt;

  @override
  List<Object?> get props => [id, type, text, status, createdAt];
}

/// What's wrong with the text, or null.
String? feedbackProblem(String text) {
  final length = text.trim().length;
  if (length < feedbackMin) return 'Tell us a little more.';
  if (length > feedbackMax) return 'Keep it under $feedbackMax characters.';
  return null;
}
