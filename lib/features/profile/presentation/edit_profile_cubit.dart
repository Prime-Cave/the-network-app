import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/utils/validators.dart';
import 'package:the_network_app/features/profile/domain/intake.dart';
import 'package:the_network_app/features/profile/domain/profile_inputs.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

enum EditProfileStatus { editing, saving, saved, failure }

enum UsernameStatus {
  /// Still the username the profile already has.
  unchanged,

  /// Empty or breaks the username rules; no lookup was made.
  invalid,

  /// Waiting for the availability lookup.
  checking,
  available,
  taken,

  /// The availability lookup failed (for example, offline).
  error,
}

class EditProfileState extends Equatable {
  const EditProfileState({
    required this.username,
    required this.universityId,
    required this.programme,
    required this.links,
    this.intake,
    this.countryCode,
    this.usernameStatus = UsernameStatus.unchanged,
    this.usernameMessage,
    this.linkError,
    this.status = EditProfileStatus.editing,
    this.failure,
  });

  /// The username as currently typed, lower-cased.
  final String username;
  final UsernameStatus usernameStatus;

  /// Result or error text shown under the username field.
  final String? usernameMessage;

  final String universityId;

  /// Null after the university changes, until a programme is picked again.
  final String? programme;
  final List<String> links;

  /// Intake id such as "2025-09". Null for an older profile that never set
  /// one, or after the university changes to one without that intake.
  final String? intake;

  /// Country code such as "NG". Null for an older profile that never set one.
  final String? countryCode;

  /// Validation message for the link input.
  final String? linkError;
  final EditProfileStatus status;
  final Failure? failure;

  bool get isSaving =>
      status == EditProfileStatus.saving || status == EditProfileStatus.saved;

  bool get canAddLink => links.length < AppConfig.maxProfileLinks;

  /// The profile can only be saved with its existing username or a new one
  /// that has been confirmed as available.
  bool get isUsernameReady =>
      usernameStatus == UsernameStatus.unchanged ||
      usernameStatus == UsernameStatus.available;

  EditProfileState copyWith({
    String? username,
    UsernameStatus? usernameStatus,
    String? Function()? usernameMessage,
    String? universityId,
    String? Function()? programme,
    List<String>? links,
    String? Function()? intake,
    String? countryCode,
    String? Function()? linkError,
    EditProfileStatus? status,
    Failure? Function()? failure,
  }) {
    return EditProfileState(
      username: username ?? this.username,
      usernameStatus: usernameStatus ?? this.usernameStatus,
      usernameMessage: usernameMessage != null
          ? usernameMessage()
          : this.usernameMessage,
      universityId: universityId ?? this.universityId,
      programme: programme != null ? programme() : this.programme,
      links: links ?? this.links,
      intake: intake != null ? intake() : this.intake,
      countryCode: countryCode ?? this.countryCode,
      linkError: linkError != null ? linkError() : this.linkError,
      status: status ?? this.status,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => [
    username,
    usernameStatus,
    usernameMessage,
    universityId,
    programme,
    links,
    intake,
    countryCode,
    linkError,
    status,
    failure,
  ];
}

/// Drives the edit-profile form. Text fields keep their own controllers; this
/// cubit owns the username check, the pickers, the link list and the save
/// request.
class EditProfileCubit extends Cubit<EditProfileState> {
  EditProfileCubit({
    required ProfileRepository profileRepository,
    required UserProfile profile,
    Duration debounce = AppConfig.inputDebounce,
    DateTime Function()? clock,
  }) : _profileRepository = profileRepository,
       _originalUsername = profile.username,
       _debounce = debounce,
       _clock = clock ?? DateTime.now,
       super(
         EditProfileState(
           username: profile.username,
           universityId: profile.universityId,
           programme: profile.programme.isEmpty ? null : profile.programme,
           links: profile.links,
           intake: profile.intake,
           countryCode: profile.countryCode,
         ),
       );

  final ProfileRepository _profileRepository;
  final String _originalUsername;
  final Duration _debounce;
  final DateTime Function() _clock;

  Timer? _debounceTimer;

  /// Incremented on every keystroke so a slow lookup for an old value can be
  /// recognised and ignored.
  int _lookupToken = 0;

  // -- Username -----------------------------------------------------------------

  /// Validates what was typed and, if it is a new and well-formed username,
  /// checks after a short pause whether anyone else has it.
  void usernameChanged(String input) {
    final username = input.trim().toLowerCase();
    _debounceTimer?.cancel();
    _lookupToken += 1;

    if (username == _originalUsername) {
      _setUsername(username, UsernameStatus.unchanged, null);
      return;
    }
    final error = Validators.username(username);
    if (error != null) {
      _setUsername(username, UsernameStatus.invalid, error);
      return;
    }

    _setUsername(username, UsernameStatus.checking, null);
    final token = _lookupToken;
    _debounceTimer = Timer(_debounce, () {
      unawaited(_checkAvailability(username, token));
    });
  }

  /// Repeats the availability lookup after it failed.
  void retryUsernameCheck() => usernameChanged(state.username);

  Future<void> _checkAvailability(String username, int token) async {
    bool isStale() => isClosed || token != _lookupToken;

    try {
      final isAvailable = await _profileRepository.isUsernameAvailable(
        username,
      );
      if (isStale()) {
        return;
      }
      _setUsername(
        username,
        isAvailable ? UsernameStatus.available : UsernameStatus.taken,
        isAvailable
            ? 'This username is available'
            : 'This username is not available',
      );
    } catch (error) {
      if (isStale()) {
        return;
      }
      _setUsername(username, UsernameStatus.error, asFailure(error).message);
    }
  }

  void _setUsername(String username, UsernameStatus status, String? message) {
    emit(
      state.copyWith(
        username: username,
        usernameStatus: status,
        usernameMessage: () => message,
      ),
    );
  }

  // -- University and programme -------------------------------------------------

  void universityChanged(String universityId) {
    if (universityId == state.universityId) {
      return;
    }
    // Programmes belong to a university, so the old choice no longer
    // applies. The intake stays only if the new university has it too.
    final intake = Intake.tryParse(state.intake);
    final keepsIntake =
        intake != null && _intakesOf(universityId).contains(intake);
    emit(
      state.copyWith(
        universityId: universityId,
        programme: () => null,
        intake: keepsIntake ? null : () => null,
      ),
    );
  }

  void programmeChanged(String programme) {
    emit(state.copyWith(programme: () => programme));
  }

  // -- Intake and country -------------------------------------------------------

  /// The intakes of the selected university, newest first.
  List<Intake> get intakeOptions => _intakesOf(state.universityId);

  List<Intake> _intakesOf(String universityId) =>
      Universities.byId(universityId)?.intakes(now: _clock()) ?? const [];

  void intakeChanged(String intake) {
    emit(state.copyWith(intake: () => intake));
  }

  /// Moving country also moves the student to that country's group chat.
  void countryChanged(String countryCode) {
    emit(state.copyWith(countryCode: countryCode));
  }

  // -- Links --------------------------------------------------------------------

  /// Adds [input] to the link list. Returns true when it was added, so the
  /// caller knows to clear the text field.
  bool addLink(String input) {
    if (!state.canAddLink) {
      emit(
        state.copyWith(
          linkError: () =>
              'You can add up to ${AppConfig.maxProfileLinks} links.',
        ),
      );
      return false;
    }
    final link = Validators.normalizeLink(input);
    if (link == null) {
      emit(
        state.copyWith(
          linkError: () => 'Enter a valid link, like https://example.com',
        ),
      );
      return false;
    }
    if (state.links.contains(link)) {
      emit(state.copyWith(linkError: () => 'You already added that link.'));
      return false;
    }
    emit(state.copyWith(links: [...state.links, link], linkError: () => null));
    return true;
  }

  /// Removes the link at [index]. Removing by position, not by value, means
  /// the row the user tapped is always the one that goes.
  void removeLinkAt(int index) {
    if (index < 0 || index >= state.links.length) {
      return;
    }
    final links = [...state.links]..removeAt(index);
    emit(state.copyWith(links: links, linkError: () => null));
  }

  void clearLinkError() {
    if (state.linkError != null) {
      emit(state.copyWith(linkError: () => null));
    }
  }

  // -- Save ---------------------------------------------------------------------

  /// Saves the form. Does nothing while the username is invalid, taken or
  /// still being checked.
  ///
  /// [pendingLink] is whatever is still sitting in the link input: it is
  /// added first so a link typed but not yet "added" is never silently
  /// dropped. If it is invalid, nothing is saved and the link error is shown
  /// instead.
  Future<void> save({
    required String firstName,
    required String lastName,
    required String bio,
    String pendingLink = '',
  }) async {
    if (state.isSaving || !state.isUsernameReady) {
      return;
    }
    if (pendingLink.trim().isNotEmpty && !addLink(pendingLink)) {
      return;
    }
    final programme = state.programme;
    if (programme == null) {
      return;
    }

    emit(state.copyWith(status: EditProfileStatus.saving, failure: () => null));
    try {
      await _profileRepository.updateProfile(
        ProfileUpdate(
          username: state.username,
          firstName: firstName.trim(),
          lastName: lastName.trim(),
          universityId: state.universityId,
          programme: programme,
          bio: bio.trim(),
          links: state.links,
          intake: state.intake,
          countryCode: state.countryCode,
        ),
      );
      if (isClosed) {
        return;
      }
      emit(state.copyWith(status: EditProfileStatus.saved));
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          status: EditProfileStatus.failure,
          failure: () => asFailure(error),
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    return super.close();
  }
}
