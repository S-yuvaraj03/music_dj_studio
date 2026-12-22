import '../../../../core/error/result.dart';
import '../../../library/domain/entities/track.dart';
import '../entities/mix_progress.dart';
import '../entities/mix_settings.dart';

abstract interface class MixCreatorRepository {
  /// Updates from the mix being made (progress, then done / failed /
  /// cancelled).
  Stream<MixProgress> get progress;

  /// Starts making a mix of [songs], in this order. Returns once it has
  /// STARTED; everything after that arrives on [progress].
  Future<Result<void>> start(List<Track> songs, MixSettings settings);

  Future<Result<void>> cancel();
}
