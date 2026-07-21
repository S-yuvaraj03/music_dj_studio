import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/media_permission_status.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/usecases/check_media_permission_status_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/get_all_tracks_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/open_app_settings_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/request_media_permission_usecase.dart';
import 'package:music_dj_studio/features/library/domain/usecases/scan_library_usecase.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_event.dart';
import 'package:music_dj_studio/features/library/presentation/bloc/library_state.dart';

class LibraryBloc extends Bloc<LibraryEvent, LibraryState> {
  LibraryBloc({
    required RequestMediaPermissionUseCase requestMediaPermission,
    required CheckMediaPermissionStatusUseCase checkMediaPermissionStatus,
    required OpenAppSettingsUseCase openAppSettings,
    required ScanLibraryUseCase scanLibrary,
    required GetAllTracksUseCase getAllTracks,
  })  : _requestMediaPermission = requestMediaPermission,
        _checkMediaPermissionStatus = checkMediaPermissionStatus,
        _openAppSettings = openAppSettings,
        _scanLibrary = scanLibrary,
        _getAllTracks = getAllTracks,
        super(const LibraryInitial()) {
    on<LibraryInitializeRequested>(_onInitialize);
    on<LibraryRescanRequested>(_onRescan);
    on<LibraryAppResumedRequested>(_onAppResumed);
    on<LibraryOpenSettingsRequested>(_onOpenSettings);
  }

  final RequestMediaPermissionUseCase _requestMediaPermission;
  final CheckMediaPermissionStatusUseCase _checkMediaPermissionStatus;
  final OpenAppSettingsUseCase _openAppSettings;
  final ScanLibraryUseCase _scanLibrary;
  final GetAllTracksUseCase _getAllTracks;

  Future<void> _onInitialize(
    LibraryInitializeRequested event,
    Emitter<LibraryState> emit,
  ) async {
    final Result<List<Track>> cached = await _getAllTracks(const NoParams());
    final List<Track> cachedTracks = cached.valueOrNull ?? <Track>[];
    emit(LibraryScanning(cachedTracks));

    // Check first, with no prompt - if already granted from a previous
    // session, we skip straight to scanning with zero dialogs.
    final MediaPermissionStatus current =
        (await _checkMediaPermissionStatus(const NoParams())).valueOrNull ??
            MediaPermissionStatus.denied;

    if (current == MediaPermissionStatus.granted) {
      await _runScanAndEmit(emit, incremental: true);
      return;
    }

    if (current == MediaPermissionStatus.permanentlyDenied) {
      // Never call .request() here - the OS will not show a dialog for
      // a permanently-denied permission; doing so anyway is what caused
      // "nothing happens, no songs" to look like a missing feature.
      emit(const LibraryPermissionDenied(isPermanentlyDenied: true));
      return;
    }

    final MediaPermissionStatus afterRequest =
        (await _requestMediaPermission(const NoParams())).valueOrNull ??
            MediaPermissionStatus.denied;

    if (afterRequest != MediaPermissionStatus.granted) {
      emit(
        LibraryPermissionDenied(
          isPermanentlyDenied:
              afterRequest == MediaPermissionStatus.permanentlyDenied,
        ),
      );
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

  /// Re-checks permission with no prompt when the app resumes from the
  /// background - catches the case where the user disabled the
  /// permission from system Settings while the app was backgrounded,
  /// which is otherwise invisible to the app until the next cold start.
  Future<void> _onAppResumed(
    LibraryAppResumedRequested event,
    Emitter<LibraryState> emit,
  ) async {
    final MediaPermissionStatus current =
        (await _checkMediaPermissionStatus(const NoParams())).valueOrNull ??
            MediaPermissionStatus.denied;

    switch (current) {
      case MediaPermissionStatus.granted:
        if (state is LibraryPermissionDenied) {
          await _runScanAndEmit(emit, incremental: true);
        }
      case MediaPermissionStatus.denied:
      case MediaPermissionStatus.permanentlyDenied:
        if (state is! LibraryPermissionDenied) {
          emit(
            LibraryPermissionDenied(
              isPermanentlyDenied:
                  current == MediaPermissionStatus.permanentlyDenied,
            ),
          );
        }
    }
  }

  Future<void> _onOpenSettings(
    LibraryOpenSettingsRequested event,
    Emitter<LibraryState> emit,
  ) async {
    await _openAppSettings(const NoParams());
    // No state emitted here - LibraryAppResumedRequested fires when the
    // user comes back from Settings and re-checks the real status.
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
