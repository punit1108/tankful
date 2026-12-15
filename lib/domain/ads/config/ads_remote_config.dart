import '../entities/ads_entities.dart';

abstract interface class AdsRemoteConfig {
  AdsPolicy get current;
  Stream<AdsPolicy> watch();
  Future<void> refresh();
}
