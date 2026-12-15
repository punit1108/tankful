import 'dart:async';

import 'package:tankful/domain/ads/config/ads_remote_config.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';

class StaticAdsRemoteConfig implements AdsRemoteConfig {
  StaticAdsRemoteConfig([AdsPolicy? initial])
    : _policy = initial ?? AdsPolicy.defaults;

  AdsPolicy _policy;
  final _controller = StreamController<AdsPolicy>.broadcast();

  @override
  AdsPolicy get current => _policy;

  @override
  Stream<AdsPolicy> watch() async* {
    yield _policy;
    yield* _controller.stream;
  }

  @override
  Future<void> refresh() async {}

  void setPolicy(AdsPolicy policy) {
    _policy = policy;
    _controller.add(policy);
  }
}
