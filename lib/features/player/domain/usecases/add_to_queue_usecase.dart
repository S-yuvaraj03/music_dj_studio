import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/core/usecase/usecase.dart';
import 'package:music_dj_studio/features/library/domain/entities/track.dart';
import 'package:music_dj_studio/features/player/domain/repositories/player_repository.dart';

class AddToQueueParams {
  const AddToQueueParams(this.track);

  final Track track;
}

class AddToQueueUseCase implements UseCase<void, AddToQueueParams> {
  const AddToQueueUseCase(this._repository);

  final PlayerRepository _repository;

  @override
  Future<Result<void>> call(AddToQueueParams params) =>
      _repository.addToQueue(params.track);
}
