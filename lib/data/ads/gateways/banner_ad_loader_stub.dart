import 'package:tankful/data/ads/gateways/banner_ad_loader.dart';
import 'package:tankful/domain/ads/gateways/banner_ads_port.dart';

/// Used where the Mobile Ads SDK is not linked (web).
BannerAdLoader createBannerAdLoader() => const UnavailableBannerAdLoader();

class UnavailableBannerAdLoader implements BannerAdLoader {
  const UnavailableBannerAdLoader();

  @override
  Future<BannerLoadStatus> load({
    required String unitId,
    required void Function(LoadedBannerHandle handle) onLoaded,
  }) async {
    return BannerLoadStatus.unavailable;
  }
}
