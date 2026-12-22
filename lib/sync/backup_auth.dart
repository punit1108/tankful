import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:googleapis/drive/v3.dart' show DriveApi;

import '../config.dart';

/// Signing in to Google for Drive backup. An interface so the backup logic
/// can be tested without a phone or a Google account.
abstract interface class BackupAuth {
  bool get isAvailable;

  /// The connected account's email, if any.
  String? get email;

  /// Reconnects to the account backup was set up with, **without showing
  /// anything**. Returns the email on success, null if the user has to sign
  /// in again.
  Future<String?> restoreSession({String? emailHint});

  /// Interactive sign-in plus the Drive permission. Returns the email.
  /// Throws [BackupAuthException].
  Future<String> signIn();

  /// Authorization headers for Drive calls, or null when access is gone.
  /// Never shows UI.
  Future<Map<String, String>?> authHeaders();

  /// Drops a token Google rejected, so the next call fetches a fresh one.
  Future<void> discardToken(Map<String, String> headers);

  /// Signs out and revokes Tankful's access to Drive. Data in Drive stays.
  Future<void> signOut();

  /// Deletes the Tankful sign-in, then revokes Drive access.
  ///
  /// The caller deletes the Drive backup first, while access is still valid.
  /// Throws [BackupAuthException] if the account cannot be deleted.
  Future<void> deleteAccount();
}

class BackupAuthException implements Exception {
  const BackupAuthException(this.message, {this.canceled = false});

  final String message;

  /// The user backed out of the sign-in; nothing to report.
  final bool canceled;

  @override
  String toString() => message;
}

/// [BackupAuth] on top of google_sign_in 7, asking only for the
/// `drive.appdata` permission: Tankful's own hidden folder in the user's
/// Drive, nothing else.
///
/// Background work never *authenticates*. On Android, authentication goes
/// through Credential Manager, whose "lightweight" sign-in flashes a bottom
/// sheet (and can fall back to the account picker) on every launch. Backup
/// doesn't need an identity, only a Drive token, so on Android it asks the
/// Authorization API for one silently, for the account the user connected.
/// That shows nothing unless access was revoked, in which case it returns
/// null and Settings offers "Sign in again". On iOS, restoring the previous
/// sign-in is already silent.
class GoogleBackupAuth implements BackupAuth {
  static const scopes = [DriveApi.driveAppdataScope];

  Future<void>? _init;
  GoogleSignInAccount? _account;
  String? _email;

  static bool get _authorizeOnly => defaultTargetPlatform == TargetPlatform.android;

  @override
  bool get isAvailable => GoogleConfig.driveBackupAvailable;

  @override
  String? get email => _email;

  Future<void> _ensureInitialised() => _init ??= GoogleSignIn.instance.initialize(
        clientId: defaultTargetPlatform == TargetPlatform.iOS ? GoogleConfig.iosClientId : null,
        serverClientId: GoogleConfig.webClientId.isEmpty ? null : GoogleConfig.webClientId,
      );

  /// A Drive token for [email] if the user already granted access. No UI.
  Future<String?> _silentToken(String email) async {
    try {
      final tokens = await GoogleSignInPlatform.instance.clientAuthorizationTokensForScopes(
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

  @override
  Future<String?> restoreSession({String? emailHint}) async {
    if (!isAvailable) return null;
    await _ensureInitialised();
    if (_authorizeOnly) {
      if (emailHint == null) return null;
      if (await _silentToken(emailHint) == null) return null;
      return _email = emailHint;
    }
    try {
      final account = await GoogleSignIn.instance.attemptLightweightAuthentication();
      if (account == null) return null;
      if (await account.authorizationClient.authorizationForScopes(scopes) == null) return null;
      _account = account;
      return _email = account.email;
    } on GoogleSignInException catch (e) {
      debugPrint('Silent Google sign-in failed: ${e.code} ${e.description}');
      return null;
    }
  }

  @override
  Future<String> signIn() async {
    if (!isAvailable) {
      throw const BackupAuthException('Google Drive backup is not set up in this build.');
    }
    try {
      await _ensureInitialised();
      final account = await GoogleSignIn.instance.authenticate(scopeHint: scopes);
      await account.authorizationClient.authorizeScopes(scopes);
      _account = account;
      return _email = account.email;
    } on GoogleSignInException catch (e) {
      throw switch (e.code) {
        GoogleSignInExceptionCode.canceled =>
          const BackupAuthException('Sign-in canceled.', canceled: true),
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          const BackupAuthException(
            "Google sign-in isn't configured correctly for this build "
            '(client IDs or signing-key fingerprint). See docs/GOOGLE_DRIVE_SETUP.md.',
          ),
        _ => BackupAuthException('Google sign-in failed (${e.code.name}).'),
      };
    }
  }

  @override
  Future<Map<String, String>?> authHeaders() async {
    final email = _email;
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
      await GoogleSignInPlatform.instance
          .clearAuthorizationToken(ClearAuthorizationTokenParams(accessToken: token));
    } on GoogleSignInException catch (e) {
      debugPrint('Clearing a rejected token failed: ${e.code}');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _ensureInitialised();
      // Make sure the plugin knows which account to revoke, even when this
      // launch only ever used silent authorization.
      final email = _email;
      if (_authorizeOnly && email != null) await _silentToken(email);
      await GoogleSignIn.instance.disconnect();
    } on GoogleSignInException catch (e) {
      debugPrint('Google disconnect failed: ${e.code}');
    } finally {
      _account = null;
      _email = null;
    }
  }

  @override
  Future<void> deleteAccount() => signOut();
}
