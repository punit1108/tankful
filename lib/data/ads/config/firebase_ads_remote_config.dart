import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:tankful/data/ads/config/ads_policy_mapper.dart';
import 'package:tankful/domain/ads/config/ads_remote_config.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';

/// Ads policy backed by Firebase Remote Config.
///
/// [isConfigured] is true only when a Firebase app is already initialized.
/// Until then [current] stays on [AdsPolicy.defaults] and [refresh] is a
/// no-op, so dogfood builds do not need a Firebase project.
class FirebaseAdsRemoteConfig implements AdsRemoteConfig {
  FirebaseAdsRemoteConfig({this._remoteConfig});

  final FirebaseRemoteConfig? _remoteConfig;
  final _controller = StreamController<AdsPolicy>.broadcast();
  StreamSubscription<RemoteConfigUpdate>? _updates;
  AdsPolicy _policy = AdsPolicy.defaults;
  var _listening = false;

  /// True when [Firebase.initializeApp] has produced an app in this process.
  bool get isConfigured {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  AdsPolicy get current => _policy;

  @override
  Stream<AdsPolicy> watch() {
    _listenForUpdates();
    return _emit();
  }

  Stream<AdsPolicy> _emit() async* {
    yield _policy;
    yield* _controller.stream;
  }

  @override
  Future<void> refresh() async {
    final remoteConfig = _instance;
    if (remoteConfig == null) return;
    try {
      await remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: const Duration(hours: 1),
        ),
      );
      await remoteConfig.setDefaults(AdsPolicyMapper.remoteDefaults);
      await remoteConfig.fetchAndActivate();
      _publish(_read(remoteConfig));
    } catch (_) {
      // Keep the last policy. Defaults stand until a fetch succeeds.
    }
  }

  FirebaseRemoteConfig? get _instance {
    if (!isConfigured) return null;
    return _remoteConfig ?? FirebaseRemoteConfig.instance;
  }

  void _listenForUpdates() {
    if (_listening || !isConfigured) return;
    final remoteConfig = _instance;
    if (remoteConfig == null) return;
    _listening = true;
    try {
      _updates = remoteConfig.onConfigUpdated.listen((_) async {
        try {
          await remoteConfig.activate();
          _publish(_read(remoteConfig));
        } catch (_) {}
      }, onError: (_, _) {});
    } catch (_) {
      _listening = false;
    }
  }

  AdsPolicy _read(FirebaseRemoteConfig remoteConfig) {
    return AdsPolicyMapper.fromRemote(
      adsEnabled: remoteConfig.getBool(AdsPolicyMapper.adsEnabledKey),
      bannerEnabled: remoteConfig.getBool(AdsPolicyMapper.bannerEnabledKey),
      nFree: remoteConfig.getInt(AdsPolicyMapper.nFreeKey),
      nPerReward: remoteConfig.getInt(AdsPolicyMapper.nPerRewardKey),
      rewardTimeoutMs: remoteConfig.getInt(AdsPolicyMapper.rewardTimeoutMsKey),
    );
  }

  void _publish(AdsPolicy policy) {
    _policy = policy;
    if (!_controller.isClosed) _controller.add(policy);
  }

  /// Stops the real-time config listener. The ads graph lives for the
  /// process, so callers usually skip this.
  Future<void> dispose() async {
    await _updates?.cancel();
    _updates = null;
    await _controller.close();
  }
}
