import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/logic/mileage.dart';
import 'package:tankful/models/fill_up.dart';

int _seq = 0;
FillUp fill(
  double odo,
  double litres, {
  bool full = true,
  bool missed = false,
  double? cost,
  DateTime? date,
}) {
  _seq++;
  return FillUp(
    id: 'f$_seq',
    date: date ?? DateTime(2026, 1, 1).add(Duration(days: odo ~/ 100)),
    odometerKm: odo,
    volumeL: litres,
    isFullTank: full,
    missedPrevious: missed,
    totalCost: cost,
  );
}

void main() {
  group('MileageCalculator', () {
    test('no fill-ups gives an empty report', () {
      final r = MileageCalculator.compute([]);
      expect(r.hasFillUps, isFalse);
      expect(r.hasMileage, isFalse);
      expect(r.averageKmPerL, isNull);
      expect(r.gaugeFraction, 0);
    });

    test('a single full tank cannot produce a number yet', () {
      final r = MileageCalculator.compute([fill(1000, 40)]);
      expect(r.hasFillUps, isTrue);
      expect(r.hasMileage, isFalse);
    });

    test('two full tanks: distance over the fuel added at the second', () {
      final r = MileageCalculator.compute([fill(1000, 40), fill(1500, 25)]);
      expect(r.segments, hasLength(1));
      expect(r.latest!.distanceKm, 500);
      expect(r.latest!.fuelL, 25);
      expect(r.latest!.kmPerL, closeTo(20, 1e-9));
    });

    test('partial fills roll into the next full tank', () {
      final r = MileageCalculator.compute([
        fill(1000, 40),
        fill(1200, 10, full: false),
        fill(1500, 20),
      ]);
      expect(r.segments, hasLength(1));
      expect(r.latest!.fuelL, 30);
      expect(r.latest!.kmPerL, closeTo(500 / 30, 1e-9));
    });

    test('a leading partial fill is ignored until the first full tank', () {
      final r = MileageCalculator.compute([
        fill(1000, 15, full: false),
        fill(1300, 20),
        fill(1700, 25),
      ]);
      expect(r.segments, hasLength(1));
      expect(r.latest!.kmPerL, closeTo(16, 1e-9));
    });

    test('"missed previous" restarts the chain instead of inventing a number', () {
      final r = MileageCalculator.compute([
        fill(1000, 40),
        fill(1500, 25), // 20 km/L
        fill(2400, 30, missed: true), // unknown fuel in between: no segment
        fill(2800, 20), // 20 km/L, measured from 2400
      ]);
      expect(r.segments, hasLength(2));
      expect(r.segments.map((s) => s.kmPerL), everyElement(closeTo(20, 1e-9)));
      expect(r.segments.last.start.odometerKm, 2400);
    });

    test('input order does not matter; odometer order does', () {
      final a = fill(1000, 40), b = fill(1500, 25), c = fill(2000, 50);
      final r = MileageCalculator.compute([c, a, b]);
      expect(r.fillUps.map((f) => f.odometerKm), [1000, 1500, 2000]);
      expect(r.segments.map((s) => s.kmPerL), [closeTo(20, 1e-9), closeTo(10, 1e-9)]);
    });

    test('average is distance-weighted, not a mean of tanks', () {
      final r = MileageCalculator.compute([
        fill(0, 40),
        fill(100, 10), // 10 km/L over a short hop
        fill(1000, 45), // 20 km/L over a long trip
      ]);
      expect(r.averageKmPerL, closeTo(1000 / 55, 1e-9));
      expect(r.averageKmPerL, isNot(closeTo(15, 0.01)));
      expect(r.bestKmPerL, closeTo(20, 1e-9));
      expect(r.worstKmPerL, closeTo(10, 1e-9));
    });

    test('costs: per segment, null when any fill is unpriced, cost per km', () {
      final r = MileageCalculator.compute([
        fill(0, 40, cost: 4000),
        fill(500, 25, cost: 2500),
        fill(1000, 10, full: false), // no price
        fill(1300, 20, cost: 2000),
      ]);
      expect(r.segments[0].cost, 2500);
      expect(r.segments[1].cost, isNull);
      expect(r.costPerKm, closeTo(2500 / 500, 1e-9));
      expect(r.totalCost, 8500);
      expect(r.totalFuelL, 95);
      expect(r.trackedDistanceKm, 1300);
    });

    test('personal best, streaks and comparison with the average', () {
      final r = MileageCalculator.compute([
        fill(0, 40),
        fill(400, 40), // 10
        fill(1000, 40), // 15
        fill(1640, 40), // 16
        fill(2320, 40), // 17
      ]);
      expect(r.latestIsPersonalBest, isTrue);
      // avg = 2320 / 160 = 14.5; last three tanks are above it.
      expect(r.aboveAverageStreak, 3);
      expect(r.latestVsAverage, closeTo((17 - 14.5) / 14.5, 1e-9));
      expect(r.gaugeFraction, 1.0);
      expect(r.averageGaugeFraction, closeTo(14.5 / 17, 1e-9));
    });

    test('segmentEndingAt finds the tank a fill-up closed', () {
      final a = fill(0, 40), b = fill(300, 10, full: false), c = fill(600, 30);
      final r = MileageCalculator.compute([a, b, c]);
      expect(r.segmentEndingAt(c.id), isNotNull);
      expect(r.segmentEndingAt(b.id), isNull);
      expect(r.segmentEndingAt(a.id), isNull);
    });
  });

  group('preview', () {
    test('shows the tank a new fill-up would close and how it compares', () {
      final existing = [fill(0, 40), fill(500, 50)]; // 10 km/L
      final candidate = fill(1100, 40); // 15 km/L
      final p = MileageCalculator.preview(existing, candidate);
      expect(p.distanceSincePreviousKm, 600);
      expect(p.segment!.kmPerL, closeTo(15, 1e-9));
      expect(p.vsPreviousAverage, closeTo(0.5, 1e-9));
      expect(p.isNewBest, isTrue);
    });

    test('editing replaces the original instead of double counting', () {
      final a = fill(0, 40), b = fill(500, 50);
      final edited = b.copyWith(volumeL: 25);
      final p = MileageCalculator.preview([a, b], edited);
      expect(p.after.fillUps, hasLength(2));
      expect(p.segment!.kmPerL, closeTo(20, 1e-9));
    });

    test('a partial fill previews no number', () {
      final p = MileageCalculator.preview([fill(0, 40)], fill(200, 10, full: false));
      expect(p.segment, isNull);
      expect(p.distanceSincePreviousKm, 200);
    });
  });

  group('OdometerCheck', () {
    final jan = fill(1000, 40, date: DateTime(2026, 1, 1));
    final feb = fill(2000, 40, date: DateTime(2026, 2, 1));

    test('a newer reading must be higher than the previous one', () {
      final problem = OdometerCheck.check([jan, feb],
          odometerKm: 1900, date: DateTime(2026, 3, 1));
      expect(problem, isNotNull);
      expect(problem!.isPrevious, isTrue);
      expect(problem.neighbour.id, feb.id);
    });

    test('a back-dated reading must fit between its neighbours', () {
      expect(
        OdometerCheck.check([jan, feb], odometerKm: 1500, date: DateTime(2026, 1, 15)),
        isNull,
      );
      final tooHigh = OdometerCheck.check([jan, feb],
          odometerKm: 2100, date: DateTime(2026, 1, 15));
      expect(tooHigh!.isPrevious, isFalse);
    });

    test('editing an entry ignores its own old value', () {
      expect(
        OdometerCheck.check([jan, feb],
            odometerKm: 2050, date: feb.date, excludingId: feb.id),
        isNull,
      );
    });
  });
}
