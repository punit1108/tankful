import '../models/fill_up.dart';

/// A measured stretch of driving between two full tanks.
class Segment {
  const Segment({
    required this.start,
    required this.end,
    required this.distanceKm,
    required this.fuelL,
    required this.cost,
  });

  /// The full fill-up that opened the segment.
  final FillUp start;

  /// The full fill-up that closed it. Its fuel (plus any partial fills in
  /// between) is what was burned over [distanceKm].
  final FillUp end;

  final double distanceKm;
  final double fuelL;

  /// Money spent on the fuel burned in this segment, or null when any fill-up
  /// in it has no price.
  final double? cost;

  double get kmPerL => distanceKm / fuelL;
}

/// Everything the UI and the home-screen widget need, computed in one pass.
class MileageReport {
  MileageReport._({
    required this.fillUps,
    required this.segments,
  }) : _byEndId = {for (final s in segments) s.end.id: s};

  static final empty = MileageReport._(fillUps: const [], segments: const []);

  /// All fill-ups, oldest (lowest odometer) first.
  final List<FillUp> fillUps;

  /// Measured segments, oldest first.
  final List<Segment> segments;

  final Map<String, Segment> _byEndId;

  bool get hasFillUps => fillUps.isNotEmpty;
  bool get hasMileage => segments.isNotEmpty;

  FillUp? get lastFillUp => fillUps.lastOrNull;
  Segment? get latest => segments.lastOrNull;

  /// The segment that a given fill-up closed, if it closed one.
  Segment? segmentEndingAt(String fillUpId) => _byEndId[fillUpId];

  /// Distance-weighted average: total measured distance over total measured
  /// fuel. Unlike averaging the per-tank numbers, a short tank can't skew it.
  double? get averageKmPerL {
    if (segments.isEmpty) return null;
    var distance = 0.0, fuel = 0.0;
    for (final s in segments) {
      distance += s.distanceKm;
      fuel += s.fuelL;
    }
    return distance / fuel;
  }

  double? get bestKmPerL => segments.isEmpty
      ? null
      : segments.map((s) => s.kmPerL).reduce((a, b) => a > b ? a : b);

  double? get worstKmPerL => segments.isEmpty
      ? null
      : segments.map((s) => s.kmPerL).reduce((a, b) => a < b ? a : b);

  /// Distance covered since the first logged fill-up.
  double get trackedDistanceKm =>
      fillUps.length < 2 ? 0 : fillUps.last.odometerKm - fillUps.first.odometerKm;

  /// All fuel logged, in litres.
  double get totalFuelL => fillUps.fold(0.0, (sum, f) => sum + f.volumeL);

  /// All money logged. Null when no fill-up has a price.
  double? get totalCost {
    final priced = fillUps.where((f) => f.totalCost != null);
    if (priced.isEmpty) return null;
    return priced.fold<double>(0, (sum, f) => sum + f.totalCost!);
  }

  /// Running cost per km over segments that are fully priced.
  double? get costPerKm {
    var cost = 0.0, distance = 0.0;
    for (final s in segments) {
      if (s.cost == null) continue;
      cost += s.cost!;
      distance += s.distanceKm;
    }
    return distance == 0 ? null : cost / distance;
  }

  /// Latest tank relative to the average, as a fraction in km/L terms.
  /// Positive means the latest tank was more efficient.
  double? get latestVsAverage {
    final avg = averageKmPerL, last = latest;
    if (avg == null || last == null || segments.length < 2) return null;
    return (last.kmPerL - avg) / avg;
  }

  /// True when the latest tank beat every earlier one.
  bool get latestIsPersonalBest {
    if (segments.length < 2) return false;
    final last = segments.last.kmPerL;
    return segments.take(segments.length - 1).every((s) => last > s.kmPerL);
  }

  /// How many of the most recent tanks in a row were at or above average.
  int get aboveAverageStreak {
    final avg = averageKmPerL;
    if (avg == null || segments.length < 2) return 0;
    var streak = 0;
    for (final s in segments.reversed) {
      if (s.kmPerL < avg) break;
      streak++;
    }
    return streak;
  }

  /// Where the latest tank sits on a 0..1 scale where 1 is the personal best.
  double get gaugeFraction {
    final best = bestKmPerL, last = latest;
    if (best == null || last == null || best <= 0) return 0;
    return (last.kmPerL / best).clamp(0.0, 1.0);
  }

  /// Where the average sits on the same scale as [gaugeFraction].
  double? get averageGaugeFraction {
    final best = bestKmPerL, avg = averageKmPerL;
    if (best == null || avg == null || best <= 0) return null;
    return (avg / best).clamp(0.0, 1.0);
  }
}

/// Turns a log of fill-ups into mileage using the full-tank-to-full-tank
/// method, the only way to measure consumption exactly at the pump:
///
/// * A segment runs from one full fill-up to the next full fill-up.
/// * The fuel burned over it is everything added after the opening fill-up,
///   up to and including the closing one (so partial top-ups are counted).
/// * A partial fill on its own produces no number; it waits for the next
///   full tank.
/// * A fill-up flagged as "missed previous" breaks the chain, because the
///   distance since the last logged entry includes fuel we never saw.
class MileageCalculator {
  const MileageCalculator._();

  static MileageReport compute(Iterable<FillUp> input) {
    if (input.isEmpty) return MileageReport.empty;
    final fills = sortedByOdometer(input);
    final segments = <Segment>[];

    FillUp? anchor; // last full tank that can open a segment
    var fuel = 0.0;
    var cost = 0.0;
    var costKnown = true;

    for (final f in fills) {
      if (anchor == null || f.missedPrevious) {
        anchor = f.isFullTank ? f : null;
        fuel = 0;
        cost = 0;
        costKnown = true;
        continue;
      }
      fuel += f.volumeL;
      if (f.totalCost == null) {
        costKnown = false;
      } else {
        cost += f.totalCost!;
      }
      if (f.isFullTank) {
        final distance = f.odometerKm - anchor.odometerKm;
        if (distance > 0 && fuel > 0) {
          segments.add(Segment(
            start: anchor,
            end: f,
            distanceKm: distance,
            fuelL: fuel,
            cost: costKnown ? cost : null,
          ));
        }
        anchor = f;
        fuel = 0;
        cost = 0;
        costKnown = true;
      }
    }
    return MileageReport._(fillUps: List.unmodifiable(fills), segments: segments);
  }

  static List<FillUp> sortedByOdometer(Iterable<FillUp> input) {
    return input.toList()
      ..sort((a, b) {
        final byOdo = a.odometerKm.compareTo(b.odometerKm);
        return byOdo != 0 ? byOdo : a.date.compareTo(b.date);
      });
  }

  /// What the report would look like if [candidate] were saved (replacing any
  /// existing fill-up with the same id). Used for the live preview in the
  /// refuel form.
  static FillUpPreview preview(Iterable<FillUp> existing, FillUp candidate) {
    final others = existing.where((f) => f.id != candidate.id).toList();
    final before = compute(others);
    final after = compute([...others, candidate]);

    // The closest earlier fill-up by odometer, for "distance since last fill".
    FillUp? previous;
    for (final f in others) {
      if (f.odometerKm < candidate.odometerKm &&
          (previous == null || f.odometerKm > previous.odometerKm)) {
        previous = f;
      }
    }
    return FillUpPreview(
      before: before,
      after: after,
      segment: after.segmentEndingAt(candidate.id),
      distanceSincePreviousKm:
          previous == null ? null : candidate.odometerKm - previous.odometerKm,
    );
  }
}

class FillUpPreview {
  const FillUpPreview({
    required this.before,
    required this.after,
    required this.segment,
    required this.distanceSincePreviousKm,
  });

  final MileageReport before;
  final MileageReport after;

  /// The segment this fill-up closes, if it closes one.
  final Segment? segment;
  final double? distanceSincePreviousKm;

  /// Fractional change versus the average before this fill-up (km/L terms).
  double? get vsPreviousAverage {
    final avg = before.averageKmPerL, s = segment;
    if (avg == null || s == null) return null;
    return (s.kmPerL - avg) / avg;
  }

  /// True when this fill-up sets a new best over at least one earlier tank.
  bool get isNewBest {
    final best = before.bestKmPerL, s = segment;
    return best != null && s != null && s.kmPerL > best;
  }
}

/// Checks a candidate odometer reading against its neighbours in time, so the
/// log can never contain a reading that goes backwards.
class OdometerCheck {
  const OdometerCheck._();

  /// Returns null when valid, otherwise a reason (values in km).
  static OdometerProblem? check(
    Iterable<FillUp> existing, {
    required double odometerKm,
    required DateTime date,
    String? excludingId,
  }) {
    FillUp? before, after;
    for (final f in existing) {
      if (f.id == excludingId) continue;
      if (!f.date.isAfter(date)) {
        if (before == null || f.date.isAfter(before.date)) before = f;
      } else {
        if (after == null || f.date.isBefore(after.date)) after = f;
      }
    }
    if (before != null && odometerKm <= before.odometerKm) {
      return OdometerProblem.notAfterPrevious(before);
    }
    if (after != null && odometerKm >= after.odometerKm) {
      return OdometerProblem.notBeforeNext(after);
    }
    return null;
  }
}

class OdometerProblem {
  const OdometerProblem._(this.neighbour, this.isPrevious);
  factory OdometerProblem.notAfterPrevious(FillUp f) => OdometerProblem._(f, true);
  factory OdometerProblem.notBeforeNext(FillUp f) => OdometerProblem._(f, false);

  final FillUp neighbour;

  /// True when the reading must be higher than [neighbour]'s; false when it
  /// must be lower.
  final bool isPrevious;
}
