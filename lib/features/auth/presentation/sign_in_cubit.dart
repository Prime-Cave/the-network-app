import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/auth/domain/auth_repository.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

enum SignInStatus { idle, submitting, success, failure }

class SignInState extends Equatable {
  const SignInState({this.status = SignInStatus.idle, this.failure, this.user});

  final SignInStatus status;

  /// Set when [status] is [SignInStatus.failure].
  final Failure? failure;

  /// Set when [status] is [SignInStatus.success].
  final UserProfile? user;

  bool get isBusy =>
      status == SignInStatus.submitting || status == SignInStatus.success;

  @override
  List<Object?> get props => [status, failure, user];
}

/// Drives the sign-in screen.
class SignInCubit extends Cubit<SignInState> {
  SignInCubit(this._authRepository) : super(const SignInState());

  final AuthRepository _authRepository;

  Future<void> signInWithGoogle() async {
    if (state.isBusy) {
      return;
    }
    emit(const SignInState(status: SignInStatus.submitting));
    try {
      final user = await _authRepository.signInWithGoogle();
      if (isClosed) {
        return;
      }
      emit(SignInState(status: SignInStatus.success, user: user));
    } catch (error) {
      if (isClosed) {
        return;
      }
      final failure = asFailure(error);
      emit(
        // Closing the account chooser is not an error: just go back to idle.
        failure is CancelledFailure
            ? const SignInState()
            : SignInState(status: SignInStatus.failure, failure: failure),
      );
    }
  }
}
