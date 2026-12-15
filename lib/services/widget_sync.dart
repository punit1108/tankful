import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../logic/format.dart';
import '../logic/insights.dart';
import '../logic/mileage.dart';
import '../models/settings.dart';
import '../models/vehicle.dart';

/// Keeps the native home-screen widgets in step with the app.
///
/// Values are pre-formatted strings (plus two 0..100 integers for the gauge)
/// so the Kotlin and Swift widgets stay dumb: they only lay out text and never
/// re-implement unit conversion.
class WidgetSync {
  const WidgetSync();

  /// Must match the App Group added to both the Runner and MileageWidget
  /// targets in Xcode (see ios/WIDGET_SETUP.md).
  static const appGroupId = 'group.com.techknights.tankful';
  static const androidProvider = 'com.techknights.tankful.MileageWidgetProvider';
  static const iOSKind = 'MileageWidget';

  /// The URL the widget opens. The `homeWidget` query item is how the
  /// home_widget plugin recognises widget taps on iOS.
  static const refuelUri = 'tankful://refuel?homeWidget';

  static bool isRefuelUri(Uri? uri) => uri != null && uri.host == 'refuel';

  static bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() async {
    if (!_supported) return;
    await HomeWidget.setAppGroupId(appGroupId);
  }

  Future<void> push(MileageReport report, AppSettings settings, Vehicle vehicle) async {
    if (!_supported) return;
    try {
      final payload = buildPayload(report, settings, vehicle: vehicle);
      await Future.wait([
        for (final e in payload.entries) HomeWidget.saveWidgetData<Object>(e.key, e.value),
      ]);
      await HomeWidget.updateWidget(
        qualifiedAndroidName: androidProvider,
        iOSName: iOSKind,
      );
    } catch (e, st) {
      // A widget that fails to refresh must never break saving a fill-up.
      debugPrint('Widget sync failed: $e\n$st');
    }
  }

  /// Pure function so it can be unit tested without a device.
  static Map<String, Object> buildPayload(
    MileageReport r,
    AppSettings settings, {
    Vehicle vehicle = const Vehicle(id: '', name: 'My car'),
  }) {
    final fmt = Fmt(settings);
    final latest = r.latest;
    final avg = r.averageKmPerL;
    final best = r.bestKmPerL;
    final vs = r.latestVsAverage;
    final insight = Insight.from(r, settings, type: vehicle.type);

    String trend;
    String trendText;
    if (latest == null) {
      trend = 'none';
      trendText = r.hasFillUps ? 'Next full tank unlocks it' : 'Tap to log a fill-up';
    } else if (vs == null) {
      trend = 'none';
      trendText = 'First tank measured';
    } else if (vs.abs() < 0.01) {
      trend = 'even';
      trendText = 'On your average';
    } else {
      trend = vs > 0 ? 'better' : 'worse';
      trendText = '${Fmt.percent(vs)} ${vs > 0 ? 'better' : 'worse'} than avg';
    }

    return {
      'tf_has_data': latest != null,
      'tf_value': latest == null ? '--' : fmt.efficiency(latest.kmPerL),
      'tf_unit': fmt.efficiencyUnit,
      'tf_trend': trend,
      'tf_trend_text': trendText,
      'tf_avg': avg == null ? 'Avg --' : 'Avg ${fmt.efficiency(avg)}',
      'tf_best': best == null ? 'Best --' : 'Best ${fmt.efficiency(best)}',
      // Fallback text; the native widgets prefer tf_last_ms so "today" turns
      // into "yesterday" without the app having to run.
      'tf_last': r.lastFillUp == null
          ? 'No fill-ups yet'
          : 'Filled ${Fmt.shortDate(r.lastFillUp!.date)}',
      'tf_last_ms': r.lastFillUp?.date.millisecondsSinceEpoch.toString() ?? '',
      'tf_headline': insight.title,
      'tf_vehicle': vehicle.name,
      'tf_vehicle_type': vehicle.type.name,
      'tf_gauge': (r.gaugeFraction * 100).round(),
      'tf_gauge_avg': ((r.averageGaugeFraction ?? 0) * 100).round(),
      'tf_updated': DateTime.now().toIso8601String(),
    };
  }
}
