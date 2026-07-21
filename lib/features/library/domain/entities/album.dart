import 'package:equatable/equatable.dart';

/// Pure business entity representing an album grouping.
///
/// [albumId] is the stable key (from MediaStore/MPMediaQuery) - never the
/// name. [displayName] may be a user-set override (see
/// `AlbumOverrideHiveModel`) or the original scanned name if never
/// renamed. Renaming only ever touches the override layer - the
/// underlying audio files and their MediaStore metadata are never
/// modified, satisfying "organize without modifying original files."
class Album extends Equatable {
  const Album({
    required this.albumId,
    required this.displayName,
    required this.artistName,
    required this.trackCount,
    required this.displayOrder,
    this.albumArtUri,
  });

  final String albumId;
  final String displayName;
  final String artistName;
  final int trackCount;

  /// Manual sort position - independent of [displayName], so renaming
  /// never reshuffles a user's chosen album order.
  final int displayOrder;
  final String? albumArtUri;

  @override
  List<Object?> get props => <Object?>[
        albumId,
        displayName,
        artistName,
        trackCount,
        displayOrder,
        albumArtUri,
      ];
}
