import 'package:equatable/equatable.dart';

/// Pure business entity for a user-created playlist.
///
/// [trackIds] are references only (to `Track.id` from the Library
/// feature) - creating, reordering, or deleting a playlist never
/// touches the underlying audio files or their MediaStore metadata.
class Playlist extends Equatable {
  const Playlist({
    required this.id,
    required this.name,
    required this.trackIds,
    required this.isFavorite,
    required this.displayOrder,
    required this.createdAtEpochMs,
  });

  final String id;
  final String name;
  final List<String> trackIds;
  final bool isFavorite;
  final int displayOrder;
  final int createdAtEpochMs;

  int get trackCount => trackIds.length;

  Playlist copyWith({
    String? name,
    List<String>? trackIds,
    bool? isFavorite,
    int? displayOrder,
  }) {
    return Playlist(
      id: id,
      name: name ?? this.name,
      trackIds: trackIds ?? this.trackIds,
      isFavorite: isFavorite ?? this.isFavorite,
      displayOrder: displayOrder ?? this.displayOrder,
      createdAtEpochMs: createdAtEpochMs,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        name,
        trackIds,
        isFavorite,
        displayOrder,
        createdAtEpochMs,
      ];
}
