import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/auth/data/mock_auth_repository.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_cubit.dart';
import 'package:the_network_app/features/onboarding/presentation/onboarding_state.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/profile/domain/intake.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late OnboardingCubit cubit;
  late String newUserId;

  final now = DateTime(2026, 11, 11, 12);
  final programme = Universities.alu.programmes.first;
  const validVenture = VentureDraft(
    name: 'Campus Compost',
    type: VentureType.ngo,
    category: 'Energy & Environment',
    description: 'Turns dining-hall food waste into compost for local farms.',
    website: 'example.com/compost',
  );

  setUp(() async {
    backend = createBackend(signedIn: false, now: now);
    final user = await MockAuthRepository(
      backend,
      pickAccount: () async => 'fresh.student@alustudent.com',
    ).signInWithGoogle();
    newUserId = user.id;

    cubit = OnboardingCubit(
      profileRepository: MockProfileRepository(backend),
      universityId: user.universityId,
      clock: () => now,
    );
    addTearDown(cubit.close);
  });

  const pickedInterests = ['Coding', 'Design', 'Startups'];

  void fillDetails({String? intake = '2025-09', String? country = 'NG'}) {
    cubit.detailsChanged(
      firstName: 'Fresh',
      lastName: 'Student',
      universityId: Universities.alu.id,
      programme: programme,
      intake: intake,
      countryCode: country,
      bio: 'Hello',
    );
  }

  /// Fills steps 1 and 2 and arrives at the venture question.
  void reachVentureQuestion() {
    fillDetails();
    cubit.continueFromDetails();
    for (final interest in pickedInterests) {
      cubit.toggleInterest(interest);
    }
    cubit.continueFromInterests();
  }

  group('moving between steps', () {
    test('starts on personal details', () {
      expect(cubit.state.step, OnboardingStep.details);
    });

    test('cannot leave the details step until the required fields are set', () {
      cubit.continueFromDetails();
      expect(cubit.state.step, OnboardingStep.details);

      fillDetails();
      cubit.continueFromDetails();
      expect(cubit.state.step, OnboardingStep.interests);
    });

    test('requires a programme, not just a name', () {
      cubit.detailsChanged(
        firstName: 'Fresh',
        lastName: 'Student',
        universityId: Universities.alu.id,
        programme: null,
        intake: '2025-09',
        countryCode: 'NG',
        bio: '',
      );

      cubit.continueFromDetails();

      expect(cubit.state.step, OnboardingStep.details);
    });

    test('requires an intake', () {
      fillDetails(intake: null);

      cubit.continueFromDetails();

      expect(cubit.state.step, OnboardingStep.details);
    });

    test('requires a country', () {
      fillDetails(country: null);

      cubit.continueFromDetails();

      expect(cubit.state.step, OnboardingStep.details);
    });

    test('starts with the name from the Google account', () {
      final fromGoogle = OnboardingCubit(
        profileRepository: MockProfileRepository(backend),
        universityId: Universities.alu.id,
        firstName: 'Tomi',
        lastName: 'Mensah',
        clock: () => now,
      );
      addTearDown(fromGoogle.close);

      fromGoogle.detailsChanged(
        firstName: fromGoogle.state.firstName,
        lastName: fromGoogle.state.lastName,
        universityId: Universities.alu.id,
        programme: programme,
        intake: '2025-09',
        countryCode: 'NG',
        bio: '',
      );
      fromGoogle.continueFromDetails();

      expect(fromGoogle.state.firstName, 'Tomi');
      expect(fromGoogle.state.lastName, 'Mensah');
      expect(fromGoogle.state.step, OnboardingStep.interests);
    });

    test('a last name is optional, as on some Google accounts', () {
      cubit.detailsChanged(
        firstName: 'Fresh',
        lastName: '',
        universityId: Universities.alu.id,
        programme: programme,
        intake: '2025-09',
        countryCode: 'NG',
        bio: '',
      );

      cubit.continueFromDetails();

      expect(cubit.state.step, OnboardingStep.interests);
    });

    test("can't continue with fewer than 3 interests (F2)", () {
      fillDetails();
      cubit.continueFromDetails();

      cubit.continueFromInterests();
      expect(cubit.state.step, OnboardingStep.interests);
      expect(cubit.state.interestsMissing, 3);

      // Skills don't count.
      cubit.toggleSkill('Coding');
      cubit.toggleInterest('Coding');
      cubit.toggleInterest('Design');
      cubit.continueFromInterests();
      expect(cubit.state.step, OnboardingStep.interests);
      expect(cubit.state.interestsMissing, 1);

      cubit.toggleInterest('Startups');
      cubit.continueFromInterests();
      expect(cubit.state.step, OnboardingStep.ventureQuestion);
    });

    test('back returns one step at a time and keeps the answers', () {
      reachVentureQuestion();
      cubit.answerHasVenture(true);
      cubit.continueFromVentureQuestion();
      cubit.ventureChanged(validVenture);
      expect(cubit.state.step, OnboardingStep.ventureDetails);

      cubit.back();
      expect(cubit.state.step, OnboardingStep.ventureQuestion);
      cubit.back();
      expect(cubit.state.step, OnboardingStep.interests);
      cubit.back();
      expect(cubit.state.step, OnboardingStep.details);
      cubit.back();
      expect(cubit.state.step, OnboardingStep.details);

      expect(cubit.state.firstName, 'Fresh');
      expect(cubit.state.programme, programme);
      expect(cubit.state.intake, '2025-09');
      expect(cubit.state.countryCode, 'NG');
      expect(cubit.state.interests, pickedInterests.toSet());
      expect(cubit.state.hasVenture, isTrue);
      expect(cubit.state.venture, validVenture);
    });

    test('has three steps, or four for students with a venture', () {
      expect(cubit.state.totalSteps, 3);

      reachVentureQuestion();
      cubit.answerHasVenture(true);
      expect(cubit.state.totalSteps, 4);

      cubit.answerHasVenture(false);
      expect(cubit.state.totalSteps, 3);
    });

    test('the venture question needs an answer before moving on', () async {
      reachVentureQuestion();

      await cubit.continueFromVentureQuestion();

      expect(cubit.state.step, OnboardingStep.ventureQuestion);
      expect(cubit.state.submitStatus, SubmitStatus.idle);
    });
  });

  group('intake options', () {
    test('runs from the newest intake back to the first, three a year', () {
      final options = cubit.intakeOptions;

      // Within a year of November 2026: up to September 2027.
      expect(options.first, const Intake(2027, 9));
      expect(options.last, const Intake(2018, 1));
      expect(options, contains(const Intake(2025, 5)));
      expect(options.map((intake) => intake.month).toSet(), {1, 5, 9});
    });

    test('shows each intake by month and year', () {
      expect(const Intake(2025, 9).label, 'September 2025');
      expect(const Intake(2025, 9).id, '2025-09');
      expect(Intake.tryParse('2025-09'), const Intake(2025, 9));
      expect(Intake.tryParse('2025-13'), isNull);
      expect(Intake.tryParse('soon'), isNull);
    });
  });

  group('interests step', () {
    test('toggles interests and skills on and off', () {
      cubit.toggleInterest('Art');
      cubit.toggleSkill('Coding');
      expect(cubit.state.interests, {'Art'});
      expect(cubit.state.skills, {'Coding'});

      cubit.toggleInterest('Art');
      cubit.toggleSkill('Coding');
      expect(cubit.state.interests, isEmpty);
      expect(cubit.state.skills, isEmpty);
    });

    test('the tray shows students who share a picked interest (F2)', () async {
      cubit.toggleInterest('Debate');
      // Within 300 ms of the tap, counting the mock's simulated latency
      // separately: the debounce itself is under 300 ms.
      expect(OnboardingCubit.trayDebounce.inMilliseconds, lessThan(300));
      await Future<void>.delayed(
        OnboardingCubit.trayDebounce +
            backend.latency +
            const Duration(milliseconds: 50),
      );
      final names = cubit.state.tray.map((u) => u.username).toSet();
      expect(names, containsAll(['kenny_larry', 'maria_hope']));
      expect(cubit.state.tray.length, lessThanOrEqualTo(4));
    });
  });

  group('submit without a venture', () {
    Future<void> finishWithoutVenture() async {
      reachVentureQuestion();
      cubit.answerHasVenture(false);
      await cubit.continueFromVentureQuestion();
    }

    test('does nothing until an interest or skill is chosen', () async {
      fillDetails();
      cubit.answerHasVenture(false);

      await cubit.submit();

      expect(cubit.state.submitStatus, SubmitStatus.idle);
      expect(backend.users[newUserId]!.onboardingComplete, isFalse);
    });

    test('saves every answer and marks onboarding complete', () async {
      await finishWithoutVenture();

      final saved = backend.users[newUserId]!;
      expect(cubit.state.submitStatus, SubmitStatus.success);
      expect(saved.onboardingComplete, isTrue);
      expect(saved.displayName, 'Fresh Student');
      expect(saved.programme, programme);
      expect(saved.intake, '2025-09');
      expect(saved.countryCode, 'NG');
      expect(saved.bio, 'Hello');
      expect(saved.interests, pickedInterests);
      expect(
        backend.ventures.where((record) => record.ownerId == newUserId),
        isEmpty,
      );
    });

    test('leaves the username from the email untouched', () async {
      await finishWithoutVenture();

      expect(backend.users[newUserId]!.username, 'fresh.student');
      expect(backend.users[newUserId]!.usernameChangeCount, 0);
    });

    test(
      'announces the completed profile so the app can leave onboarding',
      () async {
        final update = MockProfileRepository(
          backend,
        ).profileUpdates.firstWhere((profile) => profile.onboardingComplete);

        await finishWithoutVenture();

        expect((await update).id, newUserId);
      },
    );

    test('keeps the answers and reports the failure when offline', () async {
      reachVentureQuestion();
      cubit.answerHasVenture(false);
      backend.offline = true;

      await cubit.continueFromVentureQuestion();

      expect(cubit.state.submitStatus, SubmitStatus.failure);
      expect(cubit.state.submitFailure, isNotNull);
      expect(cubit.state.interests, pickedInterests.toSet());
      expect(cubit.state.countryCode, 'NG');
      expect(backend.users[newUserId]!.onboardingComplete, isFalse);
    });
  });

  group('submit with a venture', () {
    void reachVentureDetails() {
      reachVentureQuestion();
      cubit.answerHasVenture(true);
      cubit.continueFromVentureQuestion();
    }

    test('"Yes" opens the venture form instead of finishing', () {
      reachVentureDetails();

      expect(cubit.state.step, OnboardingStep.ventureDetails);
      expect(cubit.state.submitStatus, SubmitStatus.idle);
    });

    test('shows what is missing and saves nothing', () async {
      reachVentureDetails();
      cubit.ventureChanged(const VentureDraft(name: 'Half done'));

      await cubit.submit();

      expect(cubit.state.submitStatus, SubmitStatus.idle);
      expect(
        cubit.state.ventureErrors.keys,
        containsAll([
          VentureField.type,
          VentureField.category,
          VentureField.description,
        ]),
      );
      expect(backend.users[newUserId]!.onboardingComplete, isFalse);
    });

    test('errors clear as the fields are fixed', () async {
      reachVentureDetails();
      await cubit.submit();
      expect(cubit.state.ventureErrors, isNotEmpty);

      cubit.ventureChanged(validVenture);

      expect(cubit.state.ventureErrors, isEmpty);
    });

    test('creates the venture and lists it on the profile', () async {
      reachVentureDetails();
      cubit.ventureChanged(validVenture);

      await cubit.submit();

      expect(cubit.state.submitStatus, SubmitStatus.success);
      final record = backend.ventures.singleWhere(
        (venture) => venture.ownerId == newUserId,
      );
      expect(record.name, 'Campus Compost');
      expect(record.type, VentureType.ngo);
      expect(record.website, 'https://example.com/compost');
      final profile = backend.profileFor(newUserId);
      expect(profile.onboardingComplete, isTrue);
      expect(profile.ventures.single.name, 'Campus Compost');
    });

    test('a failed save creates no venture and keeps the form', () async {
      reachVentureDetails();
      cubit.ventureChanged(validVenture);
      backend.offline = true;

      await cubit.submit();

      expect(cubit.state.submitStatus, SubmitStatus.failure);
      expect(cubit.state.venture, validVenture);
      expect(
        backend.ventures.where((record) => record.ownerId == newUserId),
        isEmpty,
      );
    });

    test('answering "No" after filling the form saves no venture', () async {
      reachVentureDetails();
      cubit.ventureChanged(validVenture);
      cubit.back();
      cubit.answerHasVenture(false);

      await cubit.continueFromVentureQuestion();

      expect(cubit.state.submitStatus, SubmitStatus.success);
      expect(
        backend.ventures.where((record) => record.ownerId == newUserId),
        isEmpty,
      );
    });
  });
}
