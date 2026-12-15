import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';
import 'package:the_network_app/features/clubs/domain/club_repository.dart';

enum ClubDetailStatus { loading, loaded, failure }

class ClubDetailState extends Equatable {
  const ClubDetailState({
    this.status = ClubDetailStatus.loading,
    this.club,
    this.announcements = const [],
    this.requests = const [],
    this.failure,
    this.actionFailure,
    this.isPosting = false,
  });

  final ClubDetailStatus status;
  final Club? club;

  /// Newest first. Empty when the student may not see them.
  final List<ClubAnnouncement> announcements;

  /// Students waiting to join. Only loaded for admins.
  final List<ClubJoinRequest> requests;

  /// Why the page could not load, or why a refresh failed.
  final Failure? failure;

  /// Why the latest action (joining, approving, posting) failed. Shown once.
  final Failure? actionFailure;

  /// An announcement is on its way.
  final bool isPosting;

  ClubDetailState copyWith({
    ClubDetailStatus? status,
    Club? club,
    List<ClubAnnouncement>? announcements,
    List<ClubJoinRequest>? requests,
    Failure? Function()? failure,
    Failure? Function()? actionFailure,
    bool? isPosting,
  }) {
    return ClubDetailState(
      status: status ?? this.status,
      club: club ?? this.club,
      announcements: announcements ?? this.announcements,
      requests: requests ?? this.requests,
      failure: failure != null ? failure() : this.failure,
      actionFailure: actionFailure != null
          ? actionFailure()
          : this.actionFailure,
      isPosting: isPosting ?? this.isPosting,
    );
  }

  @override
  List<Object?> get props => [
    status,
    club,
    announcements,
    requests,
    failure,
    actionFailure,
    isPosting,
  ];
}

/// One club's page: joining and leaving, announcements, and for admins the
/// students waiting to join.
class ClubDetailCubit extends Cubit<ClubDetailState> {
  ClubDetailCubit({required ClubRepository repository, required this.clubId})
    : _repository = repository,
      super(const ClubDetailState()) {
    _updates = _repository.clubUpdates
        .where((club) => club.id == clubId)
        .listen(_onClubChanged);
  }

  final ClubRepository _repository;
  final String clubId;
  late final StreamSubscription<Club> _updates;

  /// Loads the club, then what the student may see of it. A failed refresh
  /// keeps the page that is showing.
  Future<void> load() async {
    final shown = state.club;
    if (shown == null) {
      emit(const ClubDetailState());
    }
    try {
      final club = await _repository.getClub(clubId);
      final announcements = club.canSeeAnnouncements
          ? await _repository.getAnnouncements(clubId)
          : const <ClubAnnouncement>[];
      final requests = club.membership == ClubMembership.admin
          ? await _repository.getJoinRequests(clubId)
          : const <ClubJoinRequest>[];
      if (isClosed) {
        return;
      }
      emit(
        ClubDetailState(
          status: ClubDetailStatus.loaded,
          club: club,
          announcements: announcements,
          requests: requests,
        ),
      );
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          status: shown == null
              ? ClubDetailStatus.failure
              : ClubDetailStatus.loaded,
          failure: () => asFailure(error),
        ),
      );
    }
  }

  /// Joins a public club or asks to join a private one, straight away on
  /// screen. Undone if the server says no.
  Future<void> join() async {
    final club = state.club;
    if (club == null || club.membership != ClubMembership.none) {
      return;
    }
    final optimistic = club.isPrivate
        ? club.copyWith(membership: ClubMembership.requested)
        : club.copyWith(
            membership: ClubMembership.member,
            memberCount: club.memberCount + 1,
          );
    await _changeMembership(club, optimistic, () => _repository.join(clubId));
  }

  /// Leaves the club or withdraws a request, straight away on screen.
  /// Undone if the server says no.
  Future<void> leave() async {
    final club = state.club;
    if (club == null || club.membership == ClubMembership.none) {
      return;
    }
    final optimistic = club.copyWith(
      membership: ClubMembership.none,
      memberCount: club.membership.isMember
          ? club.memberCount - 1
          : club.memberCount,
      pendingRequestCount: 0,
      conversationId: () => null,
    );
    await _changeMembership(club, optimistic, () => _repository.leave(clubId));
  }

  Future<void> _changeMembership(
    Club before,
    Club optimistic,
    Future<Club> Function() request,
  ) async {
    final announcementsBefore = state.announcements;
    final requestsBefore = state.requests;
    emit(
      state.copyWith(
        club: optimistic,
        announcements: optimistic.canSeeAnnouncements
            ? null
            : const <ClubAnnouncement>[],
        requests: optimistic.membership == ClubMembership.admin
            ? null
            : const <ClubJoinRequest>[],
        actionFailure: () => null,
      ),
    );
    try {
      final club = await request();
      if (isClosed) {
        return;
      }
      emit(state.copyWith(club: club));
      if (club.canSeeAnnouncements && !before.canSeeAnnouncements) {
        await _reloadAnnouncements();
      }
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          club: before,
          announcements: announcementsBefore,
          requests: requestsBefore,
          actionFailure: () => asFailure(error),
        ),
      );
    }
  }

  Future<void> _reloadAnnouncements() async {
    try {
      final announcements = await _repository.getAnnouncements(clubId);
      if (!isClosed) {
        emit(state.copyWith(announcements: announcements));
      }
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(actionFailure: () => asFailure(error)));
      }
    }
  }

  /// Lets a student in, straight away on screen. Undone if the server says
  /// no.
  Future<void> approve(String userId) {
    return _answerRequest(userId, approve: true);
  }

  /// Turns a student away, straight away on screen. Undone if the server
  /// says no.
  Future<void> decline(String userId) {
    return _answerRequest(userId, approve: false);
  }

  Future<void> _answerRequest(String userId, {required bool approve}) async {
    final club = state.club;
    final requests = state.requests;
    if (club == null || !requests.any((request) => request.user.id == userId)) {
      return;
    }
    emit(
      state.copyWith(
        club: club.copyWith(
          memberCount: approve ? club.memberCount + 1 : null,
          pendingRequestCount: club.pendingRequestCount > 0
              ? club.pendingRequestCount - 1
              : 0,
        ),
        requests: [
          for (final request in requests)
            if (request.user.id != userId) request,
        ],
        actionFailure: () => null,
      ),
    );
    try {
      final updated = approve
          ? await _repository.approveRequest(clubId, userId)
          : await _repository.declineRequest(clubId, userId);
      if (!isClosed) {
        emit(state.copyWith(club: updated));
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            club: club,
            requests: requests,
            actionFailure: () => asFailure(error),
          ),
        );
      }
    }
  }

  /// Posts an announcement to the club. Returns whether it was posted, so
  /// the form can close; when it was not, the reason is in
  /// [ClubDetailState.actionFailure] and the form keeps what was written.
  Future<bool> postAnnouncement({
    required String title,
    required String content,
  }) async {
    if (state.isPosting) {
      return false;
    }
    final problem = announcementError(title: title, content: content);
    if (problem != null) {
      emit(state.copyWith(actionFailure: () => ValidationFailure(problem)));
      return false;
    }
    emit(state.copyWith(isPosting: true, actionFailure: () => null));
    try {
      final announcement = await _repository.postAnnouncement(
        clubId,
        title: title,
        content: content,
      );
      if (isClosed) {
        return true;
      }
      emit(
        state.copyWith(
          isPosting: false,
          announcements: [announcement, ...state.announcements],
        ),
      );
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isPosting: false,
            actionFailure: () => asFailure(error),
          ),
        );
      }
      return false;
    }
  }

  /// Forgets the last action's failure, for example when a form opens.
  void clearActionFailure() {
    if (state.actionFailure != null) {
      emit(state.copyWith(actionFailure: () => null));
    }
  }

  void _onClubChanged(Club club) {
    if (state.status == ClubDetailStatus.loaded) {
      emit(state.copyWith(club: club));
    }
  }

  @override
  Future<void> close() {
    unawaited(_updates.cancel());
    return super.close();
  }
}
