import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_all_tracks_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/request_media_permission_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/scan_library_usecase.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_event.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_state.dart';

class LibraryBloc extends Bloc<LibraryEvent, LibraryState> {
  LibraryBloc({
    required RequestMediaPermissionUseCase requestMediaPermission,
    required ScanLibraryUseCase scanLibrary,
    required GetAllTracksUseCase getAllTracks,
  })  : _requestMediaPermission = requestMediaPermission,
        _scanLibrary = scanLibrary,
        _getAllTracks = getAllTracks,
        super(const LibraryInitial()) {
    on<LibraryInitializeRequested>(_onInitialize);
    on<LibraryRescanRequested>(_onRescan);
  }

  final RequestMediaPermissionUseCase _requestMediaPermission;
  final ScanLibraryUseCase _scanLibrary;
  final GetAllTracksUseCase _getAllTracks;

  Future<void> _onInitialize(
    LibraryInitializeRequested event,
    Emitter<LibraryState> emit,
  ) async {
    // Show whatever is already cached immediately (fulfills the
    // "library loads in <500ms" target) while permission/scan happen
    // in the background.
    final Result<List<Track>> cached = await _getAllTracks(const NoParams());
    final List<Track> cachedTracks = cached.valueOrNull ?? <Track>[];
    emit(LibraryScanning(cachedTracks));

    final Result<bool> permissionResult =
        await _requestMediaPermission(const NoParams());
    final bool granted = permissionResult.valueOrNull ?? false;
    if (!granted) {
      emit(const LibraryPermissionDenied());
      return;
    }

    await _runScanAndEmit(emit, incremental: true);
  }

  Future<void> _onRescan(
    LibraryRescanRequested event,
    Emitter<LibraryState> emit,
  ) async {
    final Result<List<Track>> cached = await _getAllTracks(const NoParams());
    emit(LibraryScanning(cached.valueOrNull ?? <Track>[]));
    await _runScanAndEmit(emit, incremental: !event.fullRescan);
  }

  Future<void> _runScanAndEmit(
    Emitter<LibraryState> emit, {
    required bool incremental,
  }) async {
    final Result<int> scanResult = await _scanLibrary(
      ScanLibraryParams(incremental: incremental),
    );

    switch (scanResult) {
      case Error<int>(:final failure):
        emit(LibraryFailureState(failure));
      case Success<int>():
        final Result<List<Track>> tracksResult =
            await _getAllTracks(const NoParams());
        switch (tracksResult) {
          case Success<List<Track>>(:final data):
            emit(LibraryLoaded(data));
          case Error<List<Track>>(:final failure):
            emit(LibraryFailureState(failure));
        }
    }
  }
}
