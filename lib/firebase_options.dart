// FlutterFire options for tankful-app-pal (api keys at build time only).
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
///
/// Client API keys are **not** committed (GitHub secret scanning). Pass them
/// with `--dart-define-from-file=firebase_config.json` (see
/// `firebase_config.example.json` and `docs/FIREBASE_SETUP.md`).
///
/// Native `google-services.json` / `GoogleService-Info.plist` (gitignored)
/// still carry the platform keys for the Android/iOS SDKs.
class DefaultFirebaseOptions {
  /// True when this repo has FlutterFire app ids for tankful-app-pal.
  /// A non-empty API key from dart-defines is still required for
  /// [Firebase.initializeApp] to succeed on device.
  static const bool isConfigured = true;

  static const _projectId = 'tankful-app-pal';
  static const _senderId = '267139862635';
  static const _storageBucket = 'tankful-app-pal.firebasestorage.app';
  static const _androidAppId = '1:267139862635:android:d782f04416867f5585212e';
  static const _iosAppId = '1:267139862635:ios:75e068b2b5398f3885212e';
  static const _iosBundleId = 'com.techknights.tankful';

  static const _apiKeyAndroid = String.fromEnvironment(
    'TANKFUL_FIREBASE_API_KEY_ANDROID',
  );
  static const _apiKeyIos = String.fromEnvironment(
    'TANKFUL_FIREBASE_API_KEY_IOS',
  );
  static const _apiKeyFallback = String.fromEnvironment(
    'TANKFUL_FIREBASE_API_KEY',
  );

  static String get _resolvedAndroidKey =>
      _apiKeyAndroid.isNotEmpty ? _apiKeyAndroid : _apiKeyFallback;

  static String get _resolvedIosKey =>
      _apiKeyIos.isNotEmpty ? _apiKeyIos : _apiKeyFallback;

  /// Full options from `--dart-define=TANKFUL_FIREBASE_*` (single-platform).
  /// Returns null when defines are incomplete.
  static FirebaseOptions? tryFromEnvironment() {
    const apiKey = String.fromEnvironment('TANKFUL_FIREBASE_API_KEY');
    const appId = String.fromEnvironment('TANKFUL_FIREBASE_APP_ID');
    const senderId = String.fromEnvironment('TANKFUL_FIREBASE_MESSAGING_SENDER_ID');
    const projectId = String.fromEnvironment('TANKFUL_FIREBASE_PROJECT_ID');
    if (apiKey.isEmpty || appId.isEmpty || senderId.isEmpty || projectId.isEmpty) {
      return null;
    }
    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: senderId,
      projectId: projectId,
      storageBucket: String.fromEnvironment(
        'TANKFUL_FIREBASE_STORAGE_BUCKET',
        defaultValue: '$_projectId.firebasestorage.app',
      ),
      iosBundleId: String.fromEnvironment(
        'TANKFUL_FIREBASE_IOS_BUNDLE_ID',
        defaultValue: _iosBundleId,
      ),
    );
  }

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web - '
        'you can reconfigure this by running the FlutterFire CLI again.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static FirebaseOptions get android => FirebaseOptions(
        apiKey: _resolvedAndroidKey,
        appId: _androidAppId,
        messagingSenderId: _senderId,
        projectId: _projectId,
        storageBucket: _storageBucket,
      );

  static FirebaseOptions get ios => FirebaseOptions(
        apiKey: _resolvedIosKey,
        appId: _iosAppId,
        messagingSenderId: _senderId,
        projectId: _projectId,
        storageBucket: _storageBucket,
        iosBundleId: _iosBundleId,
      );
}
