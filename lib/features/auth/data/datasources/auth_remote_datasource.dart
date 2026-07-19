import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:music_dj_studio/features/auth/data/models/user_profile_hive_model.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// Firestore collection storing one document per user, keyed by the
/// Firebase Auth UID (== our permanent `userId`).
const String usersCollection = 'users';

/// The only class in the app that talks to Google Sign-In, Sign in with
/// Apple, Firebase Auth, or Firestore for authentication purposes.
class AuthRemoteDataSource {
  AuthRemoteDataSource({
    fb_auth.FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
    GoogleSignIn? googleSignIn,
  })  : _firebaseAuth = firebaseAuth ?? fb_auth.FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn();

  final fb_auth.FirebaseAuth _firebaseAuth;
  final FirebaseFirestore _firestore;
  final GoogleSignIn _googleSignIn;

  Future<UserProfileHiveModel> signInWithGoogle() async {
    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) {
      throw StateError('Google sign-in was cancelled by the user.');
    }

    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;
    final fb_auth.AuthCredential credential =
        fb_auth.GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final fb_auth.UserCredential userCredential =
        await _firebaseAuth.signInWithCredential(credential);

    return _upsertUserDocument(
      userCredential: userCredential,
      ssoProviderName: 'google',
    );
  }

  Future<UserProfileHiveModel> signInWithApple() async {
    final AuthorizationCredentialAppleID appleCredential =
        await SignInWithApple.getAppleIDCredential(
      scopes: <AppleIDAuthorizationScopes>[
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
    );

    final fb_auth.OAuthProvider oAuthProvider =
        fb_auth.OAuthProvider('apple.com');
    final fb_auth.AuthCredential credential = oAuthProvider.credential(
      idToken: appleCredential.identityToken,
      accessToken: appleCredential.authorizationCode,
    );

    final fb_auth.UserCredential userCredential =
        await _firebaseAuth.signInWithCredential(credential);

    // Apple only returns the name on first authorization ever - fall back
    // to whatever Firebase already has cached for returning users.
    final String? appleFullName = _joinNonEmpty(<String?>[
      appleCredential.givenName,
      appleCredential.familyName,
    ]);

    return _upsertUserDocument(
      userCredential: userCredential,
      ssoProviderName: 'apple',
      fallbackDisplayName: appleFullName,
    );
  }

  Future<void> signOut() async {
    await Future.wait(<Future<void>>[
      _firebaseAuth.signOut(),
      _googleSignIn.signOut(),
    ]);
  }

  String? _joinNonEmpty(List<String?> parts) {
    final String joined = parts
        .where((String? part) => part != null && part.isNotEmpty)
        .join(' ');
    return joined.isEmpty ? null : joined;
  }

  Future<UserProfileHiveModel> _upsertUserDocument({
    required fb_auth.UserCredential userCredential,
    required String ssoProviderName,
    String? fallbackDisplayName,
  }) async {
    final fb_auth.User firebaseUser = userCredential.user!;
    final DocumentReference<Map<String, dynamic>> docRef =
        _firestore.collection(usersCollection).doc(firebaseUser.uid);

    final String displayName = firebaseUser.displayName ??
        fallbackDisplayName ??
        firebaseUser.email?.split('@').first ??
        'Music Fan';

    final Map<String, dynamic> data = <String, dynamic>{
      'displayName': displayName,
      'email': firebaseUser.email ?? '',
      'photoUrl': firebaseUser.photoURL,
      'ssoProvider': ssoProviderName,
      'lastSignedInAt': FieldValue.serverTimestamp(),
    };

    await docRef.set(data, SetOptions(merge: true));

    return UserProfileHiveModel(
      userId: firebaseUser.uid,
      displayName: displayName,
      email: firebaseUser.email ?? '',
      photoUrl: firebaseUser.photoURL,
      ssoProviderName: ssoProviderName,
      lastSignedInAtEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
  }
}
