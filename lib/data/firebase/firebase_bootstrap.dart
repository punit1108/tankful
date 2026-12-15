import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:tankful/firebase_options.dart';

/// Result of attempting to start Firebase at process launch.
class FirebaseBootstrapResult {
  const FirebaseBootstrapResult({required this.configured});

  /// True only after [Firebase.initializeApp] succeeded.
  final bool configured;
}

/// Starts Firebase once, when options exist.
///
/// Machines without `google-services.json`, a plist, or
/// `TANKFUL_FIREBASE_*` defines get [FirebaseBootstrapResult.configured]
/// false and the app keeps the fake ads path.
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _configured = false;
  static bool _hooksInstalled = false;

  /// True after a successful [init] in this process.
  static bool get configured => _configured;

  static Future<FirebaseBootstrapResult> init() async {
    try {
      final fromEnvironment = DefaultFirebaseOptions.tryFromEnvironment();
      final FirebaseOptions? options;
      if (fromEnvironment != null) {
        options = fromEnvironment;
      } else if (DefaultFirebaseOptions.isConfigured) {
        options = DefaultFirebaseOptions.currentPlatform;
      } else {
        _configured = false;
        return const FirebaseBootstrapResult(configured: false);
      }

      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: options);
      }
      if (Firebase.apps.isEmpty) {
        _configured = false;
        return const FirebaseBootstrapResult(configured: false);
      }
      await _activateTelemetry();
      _configured = true;
      return const FirebaseBootstrapResult(configured: true);
    } catch (_) {
      _configured = false;
      return const FirebaseBootstrapResult(configured: false);
    }
  }

  /// Analytics and Crashlytics collection is on outside debug builds.
  /// Debug builds still install the handlers when Firebase itself started.
  static Future<void> _activateTelemetry() async {
    final collect = !kDebugMode;
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(collect);
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(collect);
    if (_hooksInstalled) return;
    _hooksInstalled = true;
    final previousFlutterOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      previousFlutterOnError?.call(details);
      FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    };
    final previousPlatformOnError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      final previous = previousPlatformOnError?.call(error, stack) ?? false;
      return previous;
    };
  }
}
