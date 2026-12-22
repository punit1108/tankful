import 'package:flutter/widgets.dart';
import 'package:tankful/data/ads/gateways/admob_unit_ids.dart';
import 'package:tankful/data/ads/gateways/banner_ad_loader.dart';

import 'banner_ad_loader_stub.dart'
    if (dart.library.io) 'banner_ad_loader_io.dart';

import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/gateways/banner_ads_port.dart';

/// Banner inventory for Dashboard and History.
///
/// [BannerLoadResult] stays status-only. The platform widget is available
/// from [widgetFor] so the domain port does not import Flutter.
class AdMobBannerAdsPort implements BannerAdsPort {
  AdMobBannerAdsPort({AdMobUnitIds? ids, BannerAdLoader? loader})
    : _ids = ids ?? AdMobUnitIds.fromEnvironment(),
      _loader = loader ?? createBannerAdLoader();

  final AdMobUnitIds _ids;
  final BannerAdLoader _loader;
  final _handles = <AdsBannerPlacement, LoadedBannerHandle>{};

  /// True when a banner unit id is present. Rewarded configuration is
  /// separate; an empty banner unit collapses the slot.
  bool get isConfigured => _ids.bannerUnitId.isNotEmpty;

  /// The widget for a placement that has already loaded, if any.
  Widget? widgetFor(AdsBannerPlacement placement) =>
      _handles[placement]?.widget;

  @override
  Future<BannerLoadResult> load({required AdsBannerPlacement placement}) async {
    final unitId = _ids.bannerUnitId;
    if (unitId.isEmpty) {
      return const BannerLoadResult(BannerLoadStatus.unavailable);
    }
    _drop(placement);
    try {
      final status = await _loader.load(
        unitId: unitId,
        onLoaded: (handle) => _handles[placement] = handle,
      );
      if (status != BannerLoadStatus.loaded) _drop(placement);
      return BannerLoadResult(status);
    } catch (_) {
      _drop(placement);
      return const BannerLoadResult(BannerLoadStatus.failed);
    }
  }

  @override
  void dispose() {
    for (final placement in _handles.keys.toList()) {
      _drop(placement);
    }
  }

  void _drop(AdsBannerPlacement placement) {
    _handles.remove(placement)?.dispose();
  }
}
