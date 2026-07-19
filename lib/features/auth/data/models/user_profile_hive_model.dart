import 'package:hive_ce/hive.dart';
import 'package:music_dj_studio/features/auth/domain/entities/sso_provider.dart';
import 'package:music_dj_studio/features/auth/domain/entities/user_profile.dart';

/// Hive-storable representation of [UserProfile].
///
/// Deliberately hand-written (no `@HiveType`/`build_runner` codegen) -
/// after today's history of codegen-tooling conflicts (Isar -> Hive ->
/// hive_ce), this model's TypeAdapter is written by hand below so the
/// Auth module's offline-cache path doesn't depend on a fourth generator
/// resolving cleanly. Only 5 fields; low maintenance cost either way.
class UserProfileHiveModel {
  const UserProfileHiveModel({
    required this.userId,
    required this.displayName,
    required this.email,
    required this.ssoProviderName,
    required this.lastSignedInAtEpochMs,
    this.photoUrl,
  });

  factory UserProfileHiveModel.fromEntity(UserProfile entity) {
    return UserProfileHiveModel(
      userId: entity.userId,
      displayName: entity.displayName,
      email: entity.email,
      photoUrl: entity.photoUrl,
      ssoProviderName: entity.ssoProvider.name,
      lastSignedInAtEpochMs: entity.lastSignedInAt.millisecondsSinceEpoch,
    );
  }

  final String userId;
  final String displayName;
  final String email;
  final String? photoUrl;
  final String ssoProviderName;
  final int lastSignedInAtEpochMs;

  UserProfile toEntity() {
    return UserProfile(
      userId: userId,
      displayName: displayName,
      email: email,
      photoUrl: photoUrl,
      ssoProvider: SsoProvider.values.byName(ssoProviderName),
      lastSignedInAt:
          DateTime.fromMillisecondsSinceEpoch(lastSignedInAtEpochMs),
    );
  }
}

/// Hive type ID `0` - reserved permanently for this model. Every future
/// Hive-cacheable model in any other feature must use a different,
/// never-reused typeId (tracked centrally as features are added).
const int userProfileHiveTypeId = 0;

class UserProfileHiveAdapter extends TypeAdapter<UserProfileHiveModel> {
  @override
  final int typeId = userProfileHiveTypeId;

  @override
  UserProfileHiveModel read(BinaryReader reader) {
    final int fieldCount = reader.readByte();
    final Map<int, dynamic> fields = <int, dynamic>{
      for (int i = 0; i < fieldCount; i++) reader.readByte(): reader.read(),
    };
    return UserProfileHiveModel(
      userId: fields[0] as String,
      displayName: fields[1] as String,
      email: fields[2] as String,
      photoUrl: fields[3] as String?,
      ssoProviderName: fields[4] as String,
      lastSignedInAtEpochMs: fields[5] as int,
    );
  }

  @override
  void write(BinaryWriter writer, UserProfileHiveModel obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.userId)
      ..writeByte(1)
      ..write(obj.displayName)
      ..writeByte(2)
      ..write(obj.email)
      ..writeByte(3)
      ..write(obj.photoUrl)
      ..writeByte(4)
      ..write(obj.ssoProviderName)
      ..writeByte(5)
      ..write(obj.lastSignedInAtEpochMs);
  }
}
