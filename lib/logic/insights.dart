import '../models/settings.dart';
import '../models/vehicle.dart';
import 'format.dart';
import 'mileage.dart';

/// A short, human headline about the latest numbers. A little personality
/// goes a long way in a utility app; keep it warm, brief and never preachy.
class Insight {
  const Insight(this.title, this.body, this.mood);

  final String title;
  final String body;
  final InsightMood mood;

  static Insight from(MileageReport r, AppSettings settings, {VehicleType type = VehicleType.car}) {
    if (!r.hasFillUps) {
      return const Insight(
        "Roads? Where we're going, we need data.",
        'Log your first full tank to start the clock.',
        InsightMood.neutral,
      );
    }
    if (!r.hasMileage) {
      final fulls = r.fillUps.where((f) => f.isFullTank).length;
      return Insight(
        fulls == 0 ? 'Fill it to the brim next time' : 'One full tank down, one to go',
        'Mileage is measured from one full tank to the next. '
            'Your first number lands after the next full fill-up.',
        InsightMood.neutral,
      );
    }
    final vs = r.latestVsAverage;
    if (r.latestIsPersonalBest) {
      return const Insight(
        'Great Scott! A new personal best.',
        'Your most efficient tank yet. Whatever you did, do it again.',
        InsightMood.celebrate,
      );
    }
    if (r.aboveAverageStreak >= 3) {
      return Insight(
        'On a roll: ${r.aboveAverageStreak} tanks above average',
        'Consistency is the real cheat code.',
        InsightMood.good,
      );
    }
    if (vs == null) {
      return const Insight(
        'Your first number is in',
        'One more full tank and you will see how it compares to your average.',
        InsightMood.neutral,
      );
    }
    if (vs >= 0.03) {
      return Insight(
        'Smooth ${type.isTwoWheeler ? 'riding' : 'driving'}: ${Fmt.percent(vs)} better than usual',
        'Your last tank beat your average.',
        InsightMood.good,
      );
    }
    if (vs <= -0.08) {
      return Insight(
        'A thirsty tank: ${Fmt.percent(vs)} below average',
        switch (type) {
          VehicleType.bike || VehicleType.scooter =>
            'Traffic, headwind or a heavy right wrist? It happens. Check tyre pressure and chain if it sticks.',
          VehicleType.truck =>
            'Heavy load, hills or a heavy right foot? It happens. Check tyre pressure if it sticks.',
          VehicleType.car =>
            'Traffic, A/C or a heavy right foot? It happens. Check tyre pressure if it sticks.',
        },
        InsightMood.warn,
      );
    }
    return const Insight(
      'Right on your average',
      'Steady as she goes.',
      InsightMood.neutral,
    );
  }
}

enum InsightMood { neutral, good, celebrate, warn }
