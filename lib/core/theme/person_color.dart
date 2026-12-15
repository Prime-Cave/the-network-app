import 'dart:ui';

import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';

/// A student's profile colour (`person-1` … `person-12`): their choice when
/// [chosen] is 1 to 12, otherwise one picked from [seed] (their id), so it's
/// the same on every screen and every launch.
Color personColor({required int chosen, required String seed}) {
  if (chosen >= 1 && chosen <= AppColors.people.length) {
    return AppColors.people[chosen - 1];
  }
  return personColorFor(seed);
}

/// The colour picked from [seed] for a student who hasn't chosen one.
Color personColorFor(String seed) {
  // FNV-1a: stable across runs, unlike String.hashCode on some platforms.
  var hash = 0x811c9dc5;
  for (final unit in seed.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return AppColors.people[hash % AppColors.people.length];
}
