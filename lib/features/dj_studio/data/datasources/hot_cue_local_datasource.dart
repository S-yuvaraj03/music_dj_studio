import 'package:hive_ce/hive.dart';

import '../../domain/entities/hot_cues.dart';

String _boxNameForUser(String userId) => 'hot_cues_$userId';

/// How a song's cues are stored: a list of [HotCues.slotCount] whole
/// numbers - each cue's position in MICROseconds (so it comes back exactly
/// where it was set), or -1 for an empty slot. Plain numbers, so no Hive
/// adapter is needed.
List<int> encodeHotCues(HotCues cues) => <int>[
      for (final Duration? slot in cues.slots) slot?.inMicroseconds ?? -1,
    ];

/// The reverse. Anything that is not a list of exactly [HotCues.slotCount]
/// entries (a damaged box, a format from some other version) gives empty
/// cues; an entry that is not a non-negative whole number is an empty slot.
HotCues decodeHotCues(Object? raw) {
  if (raw is! List<Object?> || raw.length != HotCues.slotCount) {
    return const HotCues();
  }
  return HotCues(<Duration?>[
    for (final Object? value in raw)
      (value is int && value >= 0) ? Duration(microseconds: value) : null,
  ]);
}

class HotCueLocalDataSource {
  const HotCueLocalDataSource();

  Future<Box<dynamic>> _box(String userId) =>
      Hive.openBox<dynamic>(_boxNameForUser(userId));

  Future<HotCues> load(String userId, String trackId) async {
    final Box<dynamic> box = await _box(userId);
    return decodeHotCues(box.get(trackId));
  }

  Future<void> save(String userId, String trackId, HotCues cues) async {
    final Box<dynamic> box = await _box(userId);
    if (cues.isEmpty) {
      await box.delete(trackId); // nothing worth keeping
    } else {
      await box.put(trackId, encodeHotCues(cues));
    }
  }
}
