import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/playlist.dart';

sealed class PlaylistsState extends Equatable {
  const PlaylistsState();

  @override
  List<Object?> get props => <Object?>[];
}

final class PlaylistsInitial extends PlaylistsState {
  const PlaylistsInitial();
}

final class PlaylistsLoaded extends PlaylistsState {
  const PlaylistsLoaded(this.playlists);

  final List<Playlist> playlists;

  @override
  List<Object?> get props => <Object?>[playlists];
}

final class PlaylistsFailureState extends PlaylistsState {
  const PlaylistsFailureState(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => <Object?>[failure];
}
