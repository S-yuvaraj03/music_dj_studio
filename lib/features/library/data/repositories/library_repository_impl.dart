import 'package:music_dj_studio/core/error/failures.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/features/library/data/datasources/library_local_datasource.dart';
import 'package:music_dj_studio/features/library/data/datasources/media_permission_datasource.dart';
import 'package:music_dj_studio/features/library/data/datasources/native_library_scanner.dart';
import 'package:music_dj_studio/features/library/data/models/track_hive_model.dart';
import 'package:music_dj_studio/features/library/domain/entities/media_permission_status.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/library/domain/repositories/library_repository.dart';

class LibraryRepositoryImpl implements LibraryRepository {
  const LibraryRepositoryImpl(
    this._scanner,
    this._local,
    this._permission,
  );

  final NativeLibraryScanner _scanner;
  final LibraryLocalDataSource _local;
  final MediaPermissionDataSource _permission;

  @override
  Future<Result<MediaPermissionStatus>> requestMediaPermission() async {
    try {
      final MediaPermissionStatus status =
          await _permission.requestPermission();
      return Success(status);
    } catch (_) {
      return const Error<MediaPermissionStatus>(PermissionFailure());
    }
  }

  @override
  Future<Result<MediaPermissionStatus>> checkMediaPermissionStatus() async {
    try {
      final MediaPermissionStatus status = await _permission.checkStatus();
      return Success(status);
    } catch (_) {
      return const Error<MediaPermissionStatus>(PermissionFailure());
    }
  }

  @override
  Future<Result<void>> openAppSettings() async {
    await _permission.openSettings();
    return const Success<void>(null);
  }

  @override
  Future<Result<int>> scanLibrary({bool incremental = true}) async {
    try {
      final List<TrackHiveModel> scanned = await _scanner.scanAudioFiles();
      final int changedCount = await _local.upsertTracks(
        scanned,
        incremental: incremental,
      );
      return Success(changedCount);
    } on Exception {
      return const Error<int>(NativeChannelFailure());
    }
  }

  @override
  Future<Result<List<Track>>> getAllTracks() async {
    final List<TrackHiveModel> models = await _local.getAllTracks();
    return Success(models.map((TrackHiveModel m) => m.toEntity()).toList());
  }
}
