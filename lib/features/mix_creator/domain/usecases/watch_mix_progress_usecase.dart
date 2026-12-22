import '../entities/mix_progress.dart';
import '../repositories/mix_creator_repository.dart';

/// The mix's progress as a stream (so it does not fit the one-answer
/// UseCase contract).
class WatchMixProgressUseCase {
  const WatchMixProgressUseCase(this._repository);

  final MixCreatorRepository _repository;

  Stream<MixProgress> call() => _repository.progress;
}
