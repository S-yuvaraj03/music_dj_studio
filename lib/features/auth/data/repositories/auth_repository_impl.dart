import 'package:firebase_core/firebase_core.dart';
import 'package:music_dj_studio/core/error/failures.dart';
import 'package:music_dj_studio/core/error/result.dart';
import 'package:music_dj_studio/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:music_dj_studio/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:music_dj_studio/features/auth/data/models/user_profile_hive_model.dart';
import 'package:music_dj_studio/features/auth/domain/entities/user_profile.dart';
import 'package:music_dj_studio/features/auth/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._remote, this._local);

  final AuthRemoteDataSource _remote;
  final AuthLocalDataSource _local;

  @override
  Future<Result<UserProfile>> signInWithGoogle() =>
      _signIn(_remote.signInWithGoogle);

  @override
  Future<Result<UserProfile>> signInWithApple() =>
      _signIn(_remote.signInWithApple);

  /// Shared sign-in flow: call the SSO method, cache the result, mark it
  /// active, map any failure - one guard-clause chain, no nested
  /// if/else, per our SonarQube-backed readability rules.
  Future<Result<UserProfile>> _signIn(
    Future<UserProfileHiveModel> Function() ssoCall,
  ) async {
    try {
      final UserProfileHiveModel model = await ssoCall();
      await _local.cacheProfile(model);
      await _local.setActiveProfile(model.userId);
      return Success(model.toEntity());
    } on FirebaseException catch (e) {
      // Covers both FirebaseAuthException and Firestore errors (e.g.
      // "Cloud Firestore API has not been used..." or a rules-denied
      // write) - surfacing the real message instead of masking it as a
      // generic NetworkFailure, which was hiding the true cause.
      return Error<UserProfile>(
        AuthFailure(e.message ?? 'Firebase error (${e.code}).'),
      );
    } on StateError catch (e) {
      // e.g. user cancelled the SSO picker - not a "failure" worth
      // surfacing as an error banner, but still reported as AuthFailure
      // with its specific message so the BLoC/UI can decide how to show it.
      return Error<UserProfile>(AuthFailure(e.message));
    } catch (_) {
      return const Error<UserProfile>(NetworkFailure());
    }
  }

  @override
  Future<Result<void>> signOut() async {
    try {
      await _remote.signOut();
      await _local.clearActiveProfile();
      return const Success<void>(null);
    } catch (_) {
      return const Error<void>(UnknownFailure());
    }
  }

  @override
  Future<Result<UserProfile>> getCachedProfile() async {
    final UserProfileHiveModel? model = await _local.getActiveProfile();
    if (model == null) return const Error<UserProfile>(CacheFailure());
    return Success(model.toEntity());
  }

  @override
  Future<Result<List<UserProfile>>> getAllCachedProfiles() async {
    final List<UserProfileHiveModel> models = await _local.getAllProfiles();
    return Success(
      models.map((UserProfileHiveModel m) => m.toEntity()).toList(),
    );
  }

  @override
  Future<Result<UserProfile>> switchToProfile(String userId) async {
    final List<UserProfileHiveModel> models = await _local.getAllProfiles();
    final UserProfileHiveModel? match = models
        .where((UserProfileHiveModel m) => m.userId == userId)
        .cast<UserProfileHiveModel?>()
        .firstWhere((_) => true, orElse: () => null);

    if (match == null) return const Error<UserProfile>(CacheFailure());

    await _local.setActiveProfile(match.userId);
    return Success(match.toEntity());
  }
}
