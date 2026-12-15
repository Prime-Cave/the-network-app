import 'package:equatable/equatable.dart';

/// One row of the "Help people know it's you" checklist (spec F8.3).
enum ChecklistItem {
  photo('Add a photo'),
  bio('Write one line about you'),
  interests('Pick 3 interests'),
  venture('Add your venture'),
  groups('Join your intake and clubs');

  const ChecklistItem(this.label);

  final String label;

  static ChecklistItem? fromId(Object? id) {
    for (final item in values) {
      if (item.name == id) {
        return item;
      }
    }
    return null;
  }
}

/// How complete the signed-in student's profile is. Computed on the server.
class ProfileCompleteness extends Equatable {
  const ProfileCompleteness({required this.done, required this.hidden});

  /// Every item, in checklist order, with whether it is done.
  final Map<ChecklistItem, bool> done;

  /// True once all five were done at some point: the checklist then never
  /// comes back, even if something is later removed.
  final bool hidden;

  int get doneCount => done.values.where((d) => d).length;

  int get total => ChecklistItem.values.length;

  bool isDone(ChecklistItem item) => done[item] ?? false;

  /// Whether the profile shows the empty state with the checklist.
  bool get showChecklist => !hidden && doneCount < total;

  @override
  List<Object?> get props => [done, hidden];
}
