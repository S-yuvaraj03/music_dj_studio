import 'package:equatable/equatable.dart';

import '../../../library/domain/entities/track.dart';
import '../../domain/entities/mix_limits.dart';
import '../../domain/entities/mix_progress.dart';
import '../../domain/entities/mix_settings.dart';
import '../../domain/entities/mix_song.dart';

enum MixPhase { editing, working, done, failed }

class MixCreatorState extends Equatable {
  const MixCreatorState({
    this.availableTracks = const <Track>[],
    this.songs = const <MixSong>[],
    this.settings = const MixSettings(),
    this.phase = MixPhase.editing,
    this.progress,
    this.result,
    this.message,
  });

  /// Everything in the library (the song picker's choices).
  final List<Track> availableTracks;

  /// The songs of the mix, in play order.
  final List<MixSong> songs;
  final MixSettings settings;
  final MixPhase phase;

  /// While working: the latest update.
  final MixProgress? progress;

  /// When done: the finished mix.
  final MixResult? result;

  /// When failed: what went wrong.
  final String? message;

  bool get canAddSong =>
      phase == MixPhase.editing && songs.length < MixLimits.maxSongs;

  bool get canCreate =>
      phase == MixPhase.editing && songs.length >= MixLimits.minSongs;

  MixCreatorState copyWith({
    List<Track>? availableTracks,
    List<MixSong>? songs,
    MixSettings? settings,
    MixPhase? phase,
    MixProgress? progress,
    MixResult? result,
    String? message,
  }) {
    return MixCreatorState(
      availableTracks: availableTracks ?? this.availableTracks,
      songs: songs ?? this.songs,
      settings: settings ?? this.settings,
      phase: phase ?? this.phase,
      progress: progress ?? this.progress,
      result: result ?? this.result,
      message: message ?? this.message,
    );
  }

  /// Back to choosing songs: no progress, result or error. [clearSongs] starts
  /// a fresh mix; otherwise the songs and settings are kept.
  MixCreatorState backToEditing({required bool clearSongs}) {
    return MixCreatorState(
      availableTracks: availableTracks,
      songs: clearSongs ? const <MixSong>[] : songs,
      settings: settings,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        availableTracks,
        songs,
        settings,
        phase,
        progress,
        result,
        message,
      ];
}
