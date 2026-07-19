import 'package:equatable/equatable.dart';
import 'package:music_dj_studio/features/auth/domain/entities/sso_provider.dart';

/// A signed-in user's profile.
///
/// This is a pure business entity - it has no knowledge of Firebase,
/// Hive, or any other data-layer concern. The `data` layer is responsible
/// for converting to/from this entity (see `UserProfileModel`).
class UserProfile extends Equatable {
  const UserProfile({
    required this.userId,
    required this.displayName,
    required this.email,
    required this.ssoProvider,
    required this.lastSignedInAt,
    this.photoUrl,
  });

  /// Firestore document ID - stable, permanent identity across devices
  /// and reinstalls. Immutable once created.
  final String userId;

  final String displayName;
  final String email;
  final String? photoUrl;
  final SsoProvider ssoProvider;
  final DateTime lastSignedInAt;

  @override
  List<Object?> get props => <Object?>[
        userId,
        displayName,
        email,
        photoUrl,
        ssoProvider,
        lastSignedInAt,
      ];
}
