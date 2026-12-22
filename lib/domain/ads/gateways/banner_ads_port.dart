import '../entities/ads_entities.dart';

enum BannerLoadStatus { loaded, failed, unavailable }

class BannerLoadResult {
  const BannerLoadResult(this.status);
  final BannerLoadStatus status;
}

abstract interface class BannerAdsPort {
  Future<BannerLoadResult> load({required AdsBannerPlacement placement});
  void dispose();
}
