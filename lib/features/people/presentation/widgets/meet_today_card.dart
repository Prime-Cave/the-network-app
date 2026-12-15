import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/theme/tokens/app_tilt.g.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/features/people/presentation/intros_cubit.dart';
import 'package:the_network_app/features/people/presentation/people_screen.dart';
import 'package:the_network_app/features/people/presentation/widgets/person_face.dart';

/// Home's "Meet today" (spec F3): the first of today's three, or the strip
/// it folds into after "Later". Nothing once it's answered.
class MeetTodayCard extends StatelessWidget {
  const MeetTodayCard({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return BlocBuilder<IntrosCubit, IntrosState>(
      builder: (context, state) {
        final intro = state.meetToday;
        if (intro == null) return const SizedBox.shrink();
        final person = intro.person;
        if (state.meetTodayLater) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Material(
              color: t.sunk,
              borderRadius: BorderRadius.circular(AppRadius.input),
              child: InkWell(
                key: const Key('meet-today-strip'),
                borderRadius: BorderRadius.circular(AppRadius.input),
                onTap: () => context.go(Routes.people),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Text.rich(
                    TextSpan(
                      text:
                          '${person.firstName} stays in People until tonight. ',
                      children: [
                        TextSpan(
                          text: 'See all three',
                          style: TextStyle(
                            color: t.accent,
                            fontWeight: AppText.bodyStrong.fontWeight,
                          ),
                        ),
                      ],
                    ),
                    style: AppText.meta.copyWith(color: t.text),
                  ),
                ),
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: DecoratedBox(
            key: const Key('meet-today'),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: t.line),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Transform.rotate(
                    angle: AppTilt.badge * 3.1415926535 / 180,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: t.warm,
                        borderRadius: BorderRadius.circular(AppRadius.chip),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Text(
                          'Meet today',
                          style: AppText.caption.copyWith(color: t.onWarm),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      PersonFace(person: person, size: 58),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              link: true,
                              child: GestureDetector(
                                onTap: () =>
                                    context.push(Routes.user(person.id)),
                                child: Text(
                                  person.user.displayName,
                                  style: AppText.heading.copyWith(
                                    color: t.text,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              intro.reason,
                              style: AppText.meta.copyWith(color: t.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      // Say hi is the wider one (canvas 1 : 1.5).
                      Expanded(
                        flex: 2,
                        child: AppButton.quiet(
                          label: 'Later',
                          expand: true,
                          onPressed: context.read<IntrosCubit>().later,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: AppButton.primary(
                          label: 'Say hi',
                          expand: true,
                          onPressed: state.busyId != null
                              ? null
                              : () => PeopleScreen.sayHi(context, intro),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
