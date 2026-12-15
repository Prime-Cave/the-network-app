import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/auth/data/mock_auth_repository.dart';
import 'package:the_network_app/features/auth/presentation/sign_in_cubit.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;

  /// A cubit whose Google account chooser "picks" [email]. Null means the
  /// student closed the chooser.
  SignInCubit cubitPicking(String? email) {
    final cubit = SignInCubit(
      MockAuthRepository(backend, pickAccount: () async => email),
    );
    addTearDown(cubit.close);
    return cubit;
  }

  setUp(() {
    backend = createBackend(signedIn: false);
  });

  test('creates an account for a new ALU Google account', () async {
    final cubit = cubitPicking('A.Student@alustudent.com');

    await cubit.signInWithGoogle();

    final user = cubit.state.user;
    expect(cubit.state.status, SignInStatus.success);
    expect(user, isNotNull);
    expect(user!.email, 'a.student@alustudent.com');
    expect(user.universityId, 'alu');
    expect(user.onboardingComplete, isFalse);
    expect(backend.currentUserId, user.id);
  });

  test('gives a new account a username taken from its email', () async {
    final cubit = cubitPicking('a.student@alustudent.com');

    await cubit.signInWithGoogle();

    expect(cubit.state.user?.username, 'a.student');
  });

  test('a new account gets its name like a Google account', () async {
    final cubit = cubitPicking('fresh.student@alustudent.com');

    await cubit.signInWithGoogle();

    expect(cubit.state.user?.firstName, 'Fresh');
    expect(cubit.state.user?.lastName, 'Student');
  });

  test('nameFromEmail handles one word and separators', () {
    expect(nameFromEmail('kenny@alustudent.com'), ('Kenny', ''));
    expect(nameFromEmail('a_b-c@alustudent.com'), ('A', 'B C'));
  });

  test('signs back into the same account when it is used again', () async {
    final repository = MockAuthRepository(
      backend,
      pickAccount: () async => 'again@alustudent.com',
    );

    final first = await repository.signInWithGoogle();
    await repository.signOut();
    final second = await repository.signInWithGoogle();

    expect(second.id, first.id);
  });

  test('opens the seeded demo account, already onboarded', () async {
    final cubit = cubitPicking(MockBackend.demoEmail);

    await cubit.signInWithGoogle();

    expect(cubit.state.status, SignInStatus.success);
    expect(cubit.state.user?.id, demoUserId);
    expect(cubit.state.user?.onboardingComplete, isTrue);
  });

  test('uses the demo account when no chooser is supplied', () async {
    final user = await MockAuthRepository(backend).signInWithGoogle();

    expect(user.id, demoUserId);
    expect(backend.users[demoUserId]!.email, MockBackend.demoEmail);
  });

  test('turns away Google accounts from outside ALU', () async {
    final cubit = cubitPicking('someone@gmail.com');

    await cubit.signInWithGoogle();

    expect(cubit.state.status, SignInStatus.failure);
    expect(cubit.state.failure, isA<ValidationFailure>());
    expect(cubit.state.failure?.message, contains('@alustudent.com'));
    expect(backend.currentUserId, isNull);
  });

  test('quietly returns to idle when the chooser is closed', () async {
    final cubit = cubitPicking(null);

    await cubit.signInWithGoogle();

    expect(cubit.state.status, SignInStatus.idle);
    expect(cubit.state.failure, isNull);
    expect(backend.currentUserId, isNull);
  });

  test('reports a network failure when offline', () async {
    backend.offline = true;
    final cubit = cubitPicking('student@alustudent.com');

    await cubit.signInWithGoogle();

    expect(cubit.state.status, SignInStatus.failure);
    expect(cubit.state.failure, isA<NetworkFailure>());
    expect(backend.currentUserId, isNull);
  });

  group('MockBackend.uniqueUsername', () {
    test('keeps a free username as it is', () {
      expect(backend.uniqueUsername('brand.new'), 'brand.new');
    });

    test('adds the lowest free number to a taken username', () {
      expect(backend.uniqueUsername('hita_poppa'), 'hita_poppa.2');
    });
  });
}
