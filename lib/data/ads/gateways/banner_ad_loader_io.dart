import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:tankful/data/ads/gateways/banner_ad_loader.dart';
import 'package:tankful/domain/ads/gateways/banner_ads_port.dart';

/// Mobile Ads SDK banner loader. Linked only on dart:io targets.
BannerAdLoader createBannerAdLoader() => MobileAdsBannerLoader();

class MobileAdsBannerLoader implements BannerAdLoader {
  @override
  Future<BannerLoadStatus> load({
    required String unitId,
    required void Function(LoadedBannerHandle handle) onLoaded,
  }) async {
    final completer = Completer<BannerLoadStatus>();
    late final BannerAd ad;
    ad = BannerAd(
      size: AdSize.banner,
      adUnitId: unitId,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (loaded) {
          if (completer.isCompleted) return;
          onLoaded(
            LoadedBannerHandle(
              widget: AdWidget(ad: loaded as BannerAd),
              dispose: loaded.dispose,
            ),
          );
          completer.complete(BannerLoadStatus.loaded);
        },
        onAdFailedToLoad: (failed, error) {
          failed.dispose();
          if (!completer.isCompleted) {
            completer.complete(BannerLoadStatus.failed);
          }
        },
      ),
    );
    try {
      await ad.load();
    } catch (_) {
      if (!completer.isCompleted) completer.complete(BannerLoadStatus.failed);
    }
    try {
      return await completer.future.timeout(const Duration(seconds: 15));
    } catch (_) {
      ad.dispose();
      return BannerLoadStatus.failed;
    }
  }
}
