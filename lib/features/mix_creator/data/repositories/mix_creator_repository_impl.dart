import 'package:flutter/services.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/result.dart';
import '../../../library/domain/entities/track.dart';
import '../../domain/entities/mix_progress.dart';
import '../../domain/entities/mix_settings.dart';
import '../../domain/repositories/mix_creator_repository.dart';
import '../datasources/native_mix_creator_datasource.dart';

class MixCreatorRepositoryImpl implements MixCreatorRepository {
  const MixCreatorRepositoryImpl(this._native);

  final NativeMixCreatorDataSource _native;

  @override
  Stream<MixProgress> get progress => _native.progress;

  @override
  Future<Result<void>> start(List<Track> songs, MixSettings settings) {
    return _guarded(
      () => _native.start(
        paths: songs.map((Track t) => t.filePath).toList(),
        titles: songs.map((Track t) => t.title).toList(),
        style: settings.style.index,
        transitionSeconds: settings.transitionSeconds,
        beatMatch: settings.beatMatch,
      ),
    );
  }

  @override
  Future<Result<void>> cancel() => _guarded(_native.cancel);

  Future<Result<void>> _guarded(Future<void> Function() action) async {
    try {
      await action();
      return const Success<void>(null);
    } on PlatformException catch (e) {
      return Error<void>(
        NativeChannelFailure(
          e.code == 'BUSY'
              ? 'A mix is already being made.'
              : (e.message ?? 'The mix could not be started.'),
        ),
      );
    } on MissingPluginException {
      return const Error<void>(
        NativeChannelFailure('Making mixes is only available on Android.'),
      );
    }
  }
}
