import '../../../../core/error/result.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../library/domain/entities/track.dart';
import '../entities/mix_settings.dart';
import '../repositories/mix_creator_repository.dart';

class StartMixParams {
  const StartMixParams({required this.songs, required this.settings});

  final List<Track> songs;
  final MixSettings settings;
}

class StartMixUseCase implements UseCase<void, StartMixParams> {
  const StartMixUseCase(this._repository);

  final MixCreatorRepository _repository;

  @override
  Future<Result<void>> call(StartMixParams params) =>
      _repository.start(params.songs, params.settings);
}
