import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/features/auth/domain/auth_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

/// The app has just launched and has not yet checked for a saved session.
final class AuthUnknown extends AuthState {
  const AuthUnknown();
}

final class AuthSignedOut extends AuthState {
  const AuthSignedOut();
}

final class AuthSignedIn extends AuthState {
  const AuthSignedIn(this.user);

  final UserProfile user;

  @override
  List<Object?> get props => [user];
}

extension AuthStateUser on AuthState {
  /// The signed-in user, or null when nobody is signed in.
  UserProfile? get userOrNull {
    final state = this;
    return state is AuthSignedIn ? state.user : null;
  }
}

/// Holds the session for the whole app. The router redirects off this state,
/// and any screen can read the signed-in user's profile from it.
class AuthCubit extends Cubit<AuthState> {
  AuthCubit({
    required AuthRepository authRepository,
    required ProfileRepository profileRepository,
  }) : _authRepository = authRepository,
       super(const AuthUnknown()) {
    // Keeps the signed-in user's profile current when onboarding, profile
    // editing or a follow changes it.
    _profileSubscription = profileRepository.profileUpdates.listen(
      _onProfileUpdated,
    );
  }

  final AuthRepository _authRepository;
  late final StreamSubscription<UserProfile> _profileSubscription;

  Future<void> restoreSession() async {
    try {
      final user = await _authRepository.restoreSession();
      if (isClosed) {
        return;
      }
      emit(user == null ? const AuthSignedOut() : AuthSignedIn(user));
    } catch (_) {
      if (isClosed) {
        return;
      }
      // A failed restore must never strand the user on the splash screen.
      emit(const AuthSignedOut());
    }
  }

  void setSignedIn(UserProfile user) => emit(AuthSignedIn(user));

  Future<void> signOut() async {
    try {
      await _authRepository.signOut();
    } catch (_) {
      // Sign the user out locally even if the server could not be told.
    }
    if (!isClosed) {
      emit(const AuthSignedOut());
    }
  }

  void _onProfileUpdated(UserProfile profile) {
    final current = state.userOrNull;
    if (current != null && current.id == profile.id) {
      emit(AuthSignedIn(profile));
    }
  }

  @override
  Future<void> close() async {
    await _profileSubscription.cancel();
    return super.close();
  }
}
