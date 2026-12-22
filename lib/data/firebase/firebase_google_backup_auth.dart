import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:googleapis/drive/v3.dart' show DriveApi;

import '../../config.dart';
import '../../sync/backup_auth.dart';
import 'firebase_bootstrap.dart';

/// [BackupAuth] that signs the same Google account into Firebase Auth and
/// authorizes Drive `appdata` for backup.
///
/// When Firebase is not running, callers should keep using [GoogleBackupAuth].
class FirebaseGoogleBackupAuth implements BackupAuth {
  FirebaseGoogleBackupAuth({
    FirebaseAuth? auth,
    GoogleSignIn? googleSignIn,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  static const scopes = [DriveApi.driveAppdataScope];

  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;

  Future<void>? _init;
  GoogleSignInAccount? _account;
  String? _email;

  static bool get _authorizeOnly =>
      defaultTargetPlatform == TargetPlatform.android;

  /// Prefer this when Firebase started; otherwise fall back to legacy Google.
  static BackupAuth createForBootstrap({required bool firebaseConfigured}) {
    if (firebaseConfigured &&
        FirebaseBootstrap.configured &&
        Firebase.apps.isNotEmpty) {
      return FirebaseGoogleBackupAuth();
    }
    return GoogleBackupAuth();
  }

  @override
  bool get isAvailable => GoogleConfig.driveBackupAvailable;

  @override
  String? get email => _email ?? _auth.currentUser?.email;

  Future<void> _ensureInitialised() => _init ??= _googleSignIn.initialize(
        clientId: defaultTargetPlatform == TargetPlatform.iOS
            ? GoogleConfig.iosClientId
            : null,
        serverClientId:
            GoogleConfig.webClientId.isEmpty ? null : GoogleConfig.webClientId,
      );

  Future<String?> _silentToken(String email) async {
    try {
      final tokens =
          await GoogleSignInPlatform.instance.clientAuthorizationTokensForScopes(
        ClientAuthorizationTokensForScopesParameters(
          request: AuthorizationRequestDetails(
            scopes: scopes,
            userId: null,
            email: email,
            promptIfUnauthorized: false,
          ),
        ),
      );
      return tokens?.accessToken;
    } on GoogleSignInException catch (e) {
      debugPrint('Silent Drive authorization failed: ${e.code} ${e.description}');
      return null;
    }
  }

  Future<void> _linkFirebase(GoogleSignInAccount account) async {
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const BackupAuthException(
        'Google sign-in did not return an ID token for Firebase Auth.',
      );
    }
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    await _auth.signInWithCredential(credential);
  }

  @override
  Future<String?> restoreSession({String? emailHint}) async {
    if (!isAvailable) return null;
    await _ensureInitialised();

    final firebaseEmail = _auth.currentUser?.email;
    final hint = firebaseEmail ?? emailHint;

    if (_authorizeOnly) {
      if (hint == null) return null;
      if (await _silentToken(hint) == null) return null;
      return _email = hint;
    }

    try {
      final account = await _googleSignIn.attemptLightweightAuthentication();
      if (account == null) {
        if (hint != null && await _silentToken(hint) != null) {
          return _email = hint;
        }
        return null;
      }
      if (await account.authorizationClient.authorizationForScopes(scopes) ==
          null) {
        return null;
      }
      if (_auth.currentUser == null) {
        await _linkFirebase(account);
      }
      _account = account;
      return _email = account.email;
    } on GoogleSignInException catch (e) {
      debugPrint('Silent Google sign-in failed: ${e.code} ${e.description}');
      return null;
    } on FirebaseAuthException catch (e) {
      debugPrint('Silent Firebase Auth failed: ${e.code}');
      return null;
    }
  }

  @override
  Future<String> signIn() async {
    if (!isAvailable) {
      throw const BackupAuthException(
        'Google Drive backup is not set up in this build.',
      );
    }
    try {
      await _ensureInitialised();
      final account = await _googleSignIn.authenticate(scopeHint: scopes);
      await account.authorizationClient.authorizeScopes(scopes);
      await _linkFirebase(account);
      _account = account;
      return _email = account.email;
    } on BackupAuthException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw BackupAuthException('Firebase sign-in failed (${e.code}).');
    } on GoogleSignInException catch (e) {
      throw switch (e.code) {
        GoogleSignInExceptionCode.canceled =>
          const BackupAuthException('Sign-in canceled.', canceled: true),
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          const BackupAuthException(
            "Google sign-in isn't configured correctly for this build "
            '(client IDs or signing-key fingerprint). See docs/FIREBASE_SETUP.md.',
          ),
        _ => BackupAuthException('Google sign-in failed (${e.code.name}).'),
      };
    }
  }

  @override
  Future<Map<String, String>?> authHeaders() async {
    final email = this.email;
    if (email == null) return null;
    if (_authorizeOnly) {
      final token = await _silentToken(email);
      return token == null ? null : {'Authorization': 'Bearer $token'};
    }
    try {
      return await _account?.authorizationClient.authorizationHeaders(scopes);
    } on GoogleSignInException {
      return null;
    }
  }

  @override
  Future<void> discardToken(Map<String, String> headers) async {
    final token = headers['Authorization']?.replaceFirst('Bearer ', '');
    if (token == null) return;
    try {
      await GoogleSignInPlatform.instance.clearAuthorizationToken(
        ClearAuthorizationTokenParams(accessToken: token),
      );
    } on GoogleSignInException catch (e) {
      debugPrint('Clearing a rejected token failed: ${e.code}');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _ensureInitialised();
      final email = this.email;
      if (_authorizeOnly && email != null) await _silentToken(email);
      await _googleSignIn.disconnect();
    } on GoogleSignInException catch (e) {
      debugPrint('Google disconnect failed: ${e.code}');
    }
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase sign-out failed: ${e.code}');
    } finally {
      _account = null;
      _email = null;
    }
  }

  @override
  Future<void> deleteAccount() async {
    try {
      var user = _auth.currentUser;
      if (user == null) {
        await signIn();
        user = _auth.currentUser;
      }
      if (user == null) {
        throw const BackupAuthException('Sign in again to delete your account.');
      }
      await _deleteFirebaseUser(user);
    } on BackupAuthException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw BackupAuthException('Could not delete the account (${e.code}).');
    }
    await signOut();
  }

  Future<void> _deleteFirebaseUser(User user) async {
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code != 'requires-recent-login') rethrow;
      await _reauthenticate(user);
      await user.delete();
    }
  }

  Future<void> _reauthenticate(User user) async {
    await _ensureInitialised();
    final account = _account ?? await _googleSignIn.authenticate(scopeHint: scopes);
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const BackupAuthException(
        'Google sign-in did not return an ID token for Firebase Auth.',
      );
    }
    await user.reauthenticateWithCredential(GoogleAuthProvider.credential(idToken: idToken));
    _account = account;
  }
}
