import '../../../../core/error/result.dart';
import '../../../player/domain/entities/playback_status.dart';
import '../../../player/domain/repositories/player_repository.dart';
import '../../domain/repositories/main_player_gateway.dart';

/// Binds the DJ feature's [MainPlayerGateway] to the app's real player.
class MainPlayerGatewayImpl implements MainPlayerGateway {
  const MainPlayerGatewayImpl(this._player);

  final PlayerRepository _player;

  @override
  Stream<bool> get isPlaying => _player.statusStream
      .map((PlaybackStatus status) => status == PlaybackStatus.playing)
      .distinct();

  @override
  Future<Result<void>> pause() => _player.pause();
}
