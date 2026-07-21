import 'package:equatable/equatable.dart';

/// Pure business entity representing an artist grouping. Artists have no
/// stable ID in MediaStore/MPMediaQuery the way albums do (via
/// `albumId`), so [name] is the natural grouping key here.
class Artist extends Equatable {
  const Artist({
    required this.name,
    required this.trackCount,
    required this.albumCount,
  });

  final String name;
  final int trackCount;
  final int albumCount;

  @override
  List<Object?> get props => <Object?>[name, trackCount, albumCount];
}
