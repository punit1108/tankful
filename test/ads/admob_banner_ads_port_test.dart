import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/data/ads/gateways/admob_banner_ads_port.dart';
import 'package:tankful/data/ads/gateways/admob_unit_ids.dart';
import 'package:tankful/data/ads/gateways/banner_ad_loader.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/gateways/banner_ads_port.dart';

const _ids = AdMobUnitIds(
  appId: 'app',
  rewardedUnitId: 'reward',
  bannerUnitId: 'banner-unit',
);

void main() {
  test('empty banner unit is unavailable and does not load', () async {
    final loader = _ScriptedBannerLoader(BannerLoadStatus.loaded);
    final port = AdMobBannerAdsPort(
      ids: const AdMobUnitIds(
        appId: 'app',
        rewardedUnitId: 'reward',
        bannerUnitId: '',
      ),
      loader: loader,
    );

    final result = await port.load(placement: AdsBannerPlacement.dashboard);

    expect(port.isConfigured, isFalse);
    expect(result.status, BannerLoadStatus.unavailable);
    expect(loader.loads, 0);
    expect(port.widgetFor(AdsBannerPlacement.dashboard), isNull);
  });

  test('a loaded banner keeps the widget the loader built', () async {
    const child = Text('ad-body');
    final port = AdMobBannerAdsPort(
      ids: _ids,
      loader: _ScriptedBannerLoader(BannerLoadStatus.loaded, widget: child),
    );

    final result = await port.load(placement: AdsBannerPlacement.history);

    expect(result.status, BannerLoadStatus.loaded);
    expect(port.widgetFor(AdsBannerPlacement.history), same(child));
    port.dispose();
  });

  test('a failed load drops any widget', () async {
    final port = AdMobBannerAdsPort(
      ids: _ids,
      loader: _ScriptedBannerLoader(
        BannerLoadStatus.failed,
        widget: const Text('should-drop'),
      ),
    );

    final result = await port.load(placement: AdsBannerPlacement.dashboard);

    expect(result.status, BannerLoadStatus.failed);
    expect(port.widgetFor(AdsBannerPlacement.dashboard), isNull);
  });
}

class _ScriptedBannerLoader implements BannerAdLoader {
  _ScriptedBannerLoader(this.status, {this.widget});

  final BannerLoadStatus status;
  final Widget? widget;
  int loads = 0;

  @override
  Future<BannerLoadStatus> load({
    required String unitId,
    required void Function(LoadedBannerHandle handle) onLoaded,
  }) async {
    loads++;
    final built = widget;
    if (status == BannerLoadStatus.loaded && built != null) {
      onLoaded(LoadedBannerHandle(widget: built, dispose: () {}));
    }
    return status;
  }
}
