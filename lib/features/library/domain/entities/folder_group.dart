import 'package:equatable/equatable.dart';

/// Pure business entity for folder-based browsing.
///
/// **Android-only.** iOS's `Track.filePath` is an `ipod-library://` asset
/// URL with no real folder structure (see Day 4's platform note), so
/// folder grouping is meaningless there - the repository returns an
/// empty list on iOS rather than fabricating fake folders.
class FolderGroup extends Equatable {
  const FolderGroup({required this.folderPath, required this.trackCount});

  final String folderPath;
  final int trackCount;

  @override
  List<Object?> get props => <Object?>[folderPath, trackCount];
}
