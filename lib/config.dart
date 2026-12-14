import 'package:flutter/foundation.dart';

/// Google OAuth client IDs for Drive backup, supplied at build time so they
/// never have to be edited into code:
///
///     flutter build apk --dart-define-from-file=google_config.json
///
/// See docs/GOOGLE_DRIVE_SETUP.md. Client IDs of mobile apps are public
/// identifiers, not secrets.
abstract final class GoogleConfig {
  /// The "Web application" client. Android sign-in needs it as the server
  /// client ID even though Tankful has no server.
  static const webClientId = String.fromEnvironment('TANKFUL_GOOGLE_WEB_CLIENT_ID');

  /// The "iOS" client.
  static const iosClientId = String.fromEnvironment('TANKFUL_GOOGLE_IOS_CLIENT_ID');

  /// Whether this build can offer Google Drive backup on this platform.
  static bool get driveBackupAvailable {
    if (kIsWeb) return false;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => webClientId.isNotEmpty,
      TargetPlatform.iOS => iosClientId.isNotEmpty,
      _ => false,
    };
  }
}
