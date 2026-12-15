import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';
import 'package:the_network_app/features/ventures/domain/venture_repository.dart';

enum VentureDetailStatus { loading, loaded, failure }

class VentureDetailState extends Equatable {
  const VentureDetailState({
    this.status = VentureDetailStatus.loading,
    this.venture,
    this.failure,
  });

  final VentureDetailStatus status;
  final Venture? venture;
  final Failure? failure;

  @override
  List<Object?> get props => [status, venture, failure];
}

/// Loads one venture's page.
class VentureDetailCubit extends Cubit<VentureDetailState> {
  VentureDetailCubit({
    required VentureRepository repository,
    required this.ventureId,
  }) : _repository = repository,
       super(const VentureDetailState());

  final VentureRepository _repository;
  final String ventureId;

  /// Loads the venture. A failed refresh keeps the page that is showing.
  Future<void> load() async {
    final shown = state.venture;
    if (shown == null) {
      emit(const VentureDetailState());
    }
    try {
      final venture = await _repository.getVenture(ventureId);
      if (isClosed) {
        return;
      }
      emit(
        VentureDetailState(
          status: VentureDetailStatus.loaded,
          venture: venture,
        ),
      );
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        VentureDetailState(
          status: shown == null
              ? VentureDetailStatus.failure
              : VentureDetailStatus.loaded,
          venture: shown,
          failure: asFailure(error),
        ),
      );
    }
  }
}
