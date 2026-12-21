import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/dj_levels.dart';
import '../../domain/repositories/dj_engine_repository.dart';

/// Feeds the level meters. Deliberately separate from DjStudioBloc: levels
/// change ~30 times a second, and sending them through the main state would
/// rebuild every deck panel each time. Only the meter widgets listen here.
class DjMetersCubit extends Cubit<DjLevels> {
  DjMetersCubit(DjEngineRepository engine) : super(const DjLevels.silent()) {
    _subscription = engine.levels.listen(
      emit,
      // No native engine on this platform: the workspace says so itself, and
      // the meters just stay at zero.
      onError: (Object _) {},
    );
  }

  late final StreamSubscription<DjLevels> _subscription;

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
