import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/logic/format.dart';
import 'package:tankful/logic/mileage.dart';
import 'package:tankful/models/fill_up.dart';
import 'package:tankful/models/settings.dart';
import 'package:tankful/models/units.dart';
import 'package:tankful/services/widget_sync.dart';

void main() {
  group('EfficiencyUnits', () {
    test('km/L is the identity', () {
      const u = EfficiencyUnits(DistanceUnit.kilometers, VolumeUnit.liters,
          EfficiencyFormat.distancePerVolume);
      expect(u.fromKmPerLitre(15), 15);
      expect(u.symbol, 'km/L');
      expect(u.higherIsBetter, isTrue);
    });

    test('US mpg', () {
      const u = EfficiencyUnits(DistanceUnit.miles, VolumeUnit.usGallons,
          EfficiencyFormat.distancePerVolume);
      expect(u.fromKmPerLitre(1), closeTo(2.352145, 1e-6));
      expect(u.symbol, 'mpg');
    });

    test('UK mpg', () {
      const u = EfficiencyUnits(DistanceUnit.miles, VolumeUnit.imperialGallons,
          EfficiencyFormat.distancePerVolume);
      expect(u.fromKmPerLitre(1), closeTo(2.824809, 1e-6));
      expect(u.symbol, 'mpg (UK)');
    });

    test('L/100km is the reciprocal and lower is better', () {
      const u = EfficiencyUnits(DistanceUnit.kilometers, VolumeUnit.liters,
          EfficiencyFormat.volumePer100Distance);
      expect(u.fromKmPerLitre(20), closeTo(5, 1e-9));
      expect(u.symbol, 'L/100km');
      expect(u.higherIsBetter, isFalse);
    });

    test('30 US mpg is about 7.84 L/100km', () {
      final kmPerL = 30 * kmPerMile / litresPerUsGallon;
      const u = EfficiencyUnits(DistanceUnit.kilometers, VolumeUnit.liters,
          EfficiencyFormat.volumePer100Distance);
      expect(u.fromKmPerLitre(kmPerL), closeTo(7.84, 0.005));
    });

    test('mixed units such as miles per litre', () {
      const u = EfficiencyUnits(DistanceUnit.miles, VolumeUnit.liters,
          EfficiencyFormat.distancePerVolume);
      expect(u.fromKmPerLitre(kmPerMile * 10), closeTo(10, 1e-9));
      expect(u.symbol, 'mi/L');
    });

    test('distance and volume round-trip', () {
      for (final d in DistanceUnit.values) {
        expect(d.fromKm(d.toKm(12345.6)), closeTo(12345.6, 1e-9));
      }
      for (final v in VolumeUnit.values) {
        expect(v.fromLitres(v.toLitres(42.42)), closeTo(42.42, 1e-9));
      }
    });
  });

  group('Fmt.parse', () {
    test('plain, grouped and decimal-comma input', () {
      expect(Fmt.parse('42'), 42);
      expect(Fmt.parse(' 42.5 '), 42.5);
      expect(Fmt.parse('12,345'), 12345);
      expect(Fmt.parse('45,5'), 45.5);
      expect(Fmt.parse('1,234.56'), 1234.56);
      expect(Fmt.parse('12.345,6'), 12345.6);
      expect(Fmt.parse('1 234 567'), 1234567);
      expect(Fmt.parse(''), isNull);
      expect(Fmt.parse('abc'), isNull);
    });
  });

  group('Fmt', () {
    test('formats into the chosen units', () {
      final fmt = Fmt(const AppSettings(
        distanceUnit: DistanceUnit.miles,
        volumeUnit: VolumeUnit.usGallons,
        currencySymbol: r'$',
      ));
      expect(fmt.distance(kmPerMile * 1000), '1,000 mi');
      expect(fmt.volume(litresPerUsGallon * 10.5), '10.5 gal');
      expect(fmt.efficiencyWithUnit(10), '23.5 mpg');
      expect(fmt.money(12.5), r'$12.50');
      expect(fmt.pricePerVolume(35, litresPerUsGallon * 10), r'$3.50/gal');
    });

    test('percent', () {
      expect(Fmt.percent(0.0612), '6%');
      expect(Fmt.percent(-0.052), '5%');
      expect(Fmt.percent(0.25), '25%');
      expect(Fmt.percent(0.004), '0.4%');
    });

    test('relative days', () {
      final now = DateTime(2026, 12, 14, 9);
      expect(Fmt.relativeDay(DateTime(2026, 12, 14, 7), now: now), 'Today');
      expect(Fmt.relativeDay(DateTime(2026, 12, 13, 23), now: now), 'Yesterday');
      expect(Fmt.relativeDay(DateTime(2026, 12, 10), now: now), '4 days ago');
    });
  });

  group('AppSettings', () {
    test('JSON round-trip', () {
      const s = AppSettings(
        distanceUnit: DistanceUnit.miles,
        volumeUnit: VolumeUnit.imperialGallons,
        efficiencyFormat: EfficiencyFormat.volumePer100Distance,
        currencySymbol: '£',
        theme: ThemePreference.light,
        activeVehicleId: 'rocinante',
      );
      final back = AppSettings.fromJson(s.toJson());
      expect(back.toJson(), s.toJson());
    });

    test('unknown values fall back to defaults', () {
      final s = AppSettings.fromJson({'distanceUnit': 'parsecs'});
      expect(s.distanceUnit, DistanceUnit.kilometers);
    });

    test('locale defaults', () {
      expect(AppSettings.forLocale('en_US').volumeUnit, VolumeUnit.usGallons);
      expect(AppSettings.forLocale('en_GB').distanceUnit, DistanceUnit.miles);
      expect(AppSettings.forLocale('en_GB').volumeUnit, VolumeUnit.liters);
      expect(AppSettings.forLocale('hi-IN').distanceUnit, DistanceUnit.kilometers);
      expect(AppSettings.forLocale('de').distanceUnit, DistanceUnit.kilometers);
    });
  });

  group('Widget payload', () {
    FillUp f(String id, double odo, double l) => FillUp(
        id: id, date: DateTime(2026, 12, 1).add(Duration(days: odo ~/ 500)),
        odometerKm: odo, volumeL: l);

    test('empty state invites the first fill-up', () {
      final p = WidgetSync.buildPayload(MileageReport.empty, const AppSettings());
      expect(p['tf_has_data'], false);
      expect(p['tf_value'], '--');
      expect(p['tf_trend'], 'none');
      expect(p['tf_last_ms'], '');
    });

    test('latest tank, unit and trend', () {
      final r = MileageCalculator.compute([
        f('a', 0, 40),
        f('b', 500, 50), // 10
        f('c', 1100, 40), // 15
      ]);
      final p = WidgetSync.buildPayload(r, const AppSettings());
      expect(p['tf_has_data'], true);
      expect(p['tf_value'], '15.0');
      expect(p['tf_unit'], 'km/L');
      expect(p['tf_trend'], 'better');
      expect(p['tf_trend_text'], contains('better'));
      expect(p['tf_gauge'], 100);
      expect(p['tf_gauge_avg'], inInclusiveRange(1, 99));
      expect(int.parse(p['tf_last_ms']! as String), r.lastFillUp!.date.millisecondsSinceEpoch);
    });

    test('per-100 units keep "better" meaning more efficient', () {
      final r = MileageCalculator.compute([
        f('a', 0, 40),
        f('b', 500, 50), // 10 km/L = 10 L/100km
        f('c', 1100, 40), // 15 km/L = 6.7 L/100km
      ]);
      final p = WidgetSync.buildPayload(
          r, const AppSettings(efficiencyFormat: EfficiencyFormat.volumePer100Distance));
      expect(p['tf_value'], '6.7');
      expect(p['tf_unit'], 'L/100km');
      expect(p['tf_trend'], 'better');
    });
  });
}
