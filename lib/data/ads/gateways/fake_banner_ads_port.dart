import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/gateways/banner_ads_port.dart';

/// Banner port for tests and previews. Never reports a loaded banner.
class FakeBannerAdsPort implements BannerAdsPort {
  @override
  Future<BannerLoadResult> load({required AdsBannerPlacement placement}) async {
    return const BannerLoadResult(BannerLoadStatus.unavailable);
  }

  @override
  void dispose() {}
}
