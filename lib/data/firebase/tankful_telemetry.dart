import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import 'firebase_bootstrap.dart';

/// Thin Analytics / Crashlytics facade.
///
/// Never logs fill-up volumes, odometer, notes, or email. Unknown param keys
/// are dropped so call sites cannot accidentally ship PII.
abstract final class TankfulTelemetry {
  static const _allowedParamKeys = {
    'platform',
    'outcome',
    'source',
  };

  static FirebaseAnalytics? get _analytics {
    if (!FirebaseBootstrap.configured || Firebase.apps.isEmpty) return null;
    return FirebaseAnalytics.instance;
  }

  static FirebaseCrashlytics? get _crashlytics {
    if (!FirebaseBootstrap.configured || Firebase.apps.isEmpty) return null;
    return FirebaseCrashlytics.instance;
  }

  static Map<String, Object> _sanitize(Map<String, Object?>? params) {
    if (params == null || params.isEmpty) return const {};
    final out = <String, Object>{};
    for (final entry in params.entries) {
      if (!_allowedParamKeys.contains(entry.key)) continue;
      final value = entry.value;
      if (value == null) continue;
      if (value is String || value is num || value is bool) {
        out[entry.key] = value;
      }
    }
    return out;
  }

  static Future<void> logEvent(
    String name, {
    Map<String, Object?>? params,
  }) async {
    final analytics = _analytics;
    if (analytics == null) return;
    try {
      await analytics.logEvent(
        name: name,
        parameters: _sanitize(params),
      );
    } catch (e, st) {
      debugPrint('Analytics logEvent($name) failed: $e\n$st');
    }
  }

  static Future<void> recordError(
    Object error,
    StackTrace? stack, {
    bool fatal = false,
  }) async {
    final crashlytics = _crashlytics;
    if (crashlytics == null) return;
    try {
      await crashlytics.recordError(error, stack, fatal: fatal);
    } catch (e, st) {
      debugPrint('Crashlytics recordError failed: $e\n$st');
    }
  }

  static Future<void> adsRewardEarned({required String platform}) => logEvent(
        'ads_reward_earned',
        params: {'platform': platform, 'outcome': 'earned'},
      );

  static Future<void> adsRewardDismissed({required String platform}) =>
      logEvent(
        'ads_reward_dismissed',
        params: {'platform': platform, 'outcome': 'dismissed'},
      );

  static Future<void> adsRewardFailed({
    required String platform,
    required String outcome,
  }) =>
      logEvent(
        'ads_reward_failed',
        params: {'platform': platform, 'outcome': outcome},
      );

  static Future<void> adsGateShown({required String platform}) => logEvent(
        'ads_gate_shown',
        params: {'platform': platform},
      );

  static Future<void> backupSignInSuccess({required String platform}) =>
      logEvent(
        'backup_sign_in_success',
        params: {'platform': platform, 'outcome': 'success'},
      );

  static Future<void> backupSignInCanceled({required String platform}) =>
      logEvent(
        'backup_sign_in_canceled',
        params: {'platform': platform, 'outcome': 'canceled'},
      );
}
