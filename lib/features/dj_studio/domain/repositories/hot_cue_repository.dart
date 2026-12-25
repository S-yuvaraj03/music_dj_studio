import '../../../../core/error/result.dart';
import '../entities/hot_cues.dart';

/// Where a song's hot cues are kept between sessions.
abstract interface class HotCueRepository {
  /// The saved cues of the song (empty cues when there are none).
  Future<Result<HotCues>> load(String trackId);

  /// Saves the cues of the song; empty cues remove what was saved.
  Future<Result<void>> save(String trackId, HotCues cues);
}
