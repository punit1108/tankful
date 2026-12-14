/// Unit handling for Tankful.
///
/// Everything is stored canonically in kilometres and litres. Conversion to
/// the user's chosen units happens only at the edges (input parsing and
/// display), so switching units never rewrites or degrades stored history.
library;

const double kmPerMile = 1.609344;
const double litresPerUsGallon = 3.785411784;
const double litresPerImperialGallon = 4.54609;

enum DistanceUnit {
  kilometers('km', 'Kilometres', 1.0),
  miles('mi', 'Miles', kmPerMile);

  const DistanceUnit(this.symbol, this.label, this.kmPerUnit);

  final String symbol;
  final String label;

  /// How many kilometres one of this unit is.
  final double kmPerUnit;

  double fromKm(double km) => km / kmPerUnit;
  double toKm(double value) => value * kmPerUnit;
}

enum VolumeUnit {
  liters('L', 'Litres', 1.0),
  usGallons('gal', 'US gallons', litresPerUsGallon),
  imperialGallons('gal (UK)', 'Imperial gallons', litresPerImperialGallon);

  const VolumeUnit(this.symbol, this.label, this.litresPerUnit);

  final String symbol;
  final String label;

  /// How many litres one of this unit is.
  final double litresPerUnit;

  double fromLitres(double l) => l / litresPerUnit;
  double toLitres(double value) => value * litresPerUnit;
}

/// How fuel economy is expressed.
enum EfficiencyFormat {
  /// Distance per volume, e.g. km/L or mpg. Higher is better.
  distancePerVolume,

  /// Volume per 100 distance units, e.g. L/100km. Lower is better.
  volumePer100Distance,
}

/// Converts canonical km-per-litre efficiency into the user's display units.
class EfficiencyUnits {
  const EfficiencyUnits(this.distance, this.volume, this.format);

  final DistanceUnit distance;
  final VolumeUnit volume;
  final EfficiencyFormat format;

  bool get higherIsBetter => format == EfficiencyFormat.distancePerVolume;

  /// Converts km/L into the display value for these units.
  double fromKmPerLitre(double kmPerL) {
    // Distance-per-volume in the chosen units.
    final perVolume = distance.fromKm(kmPerL) * volume.litresPerUnit;
    if (format == EfficiencyFormat.distancePerVolume) return perVolume;
    if (perVolume == 0) return double.infinity;
    return 100 / perVolume;
  }

  /// Short label like "km/L", "mpg", "L/100km".
  String get symbol {
    if (format == EfficiencyFormat.volumePer100Distance) {
      return '${volume == VolumeUnit.liters ? 'L' : 'gal'}/100${distance.symbol}';
    }
    if (distance == DistanceUnit.miles && volume == VolumeUnit.usGallons) {
      return 'mpg';
    }
    if (distance == DistanceUnit.miles && volume == VolumeUnit.imperialGallons) {
      return 'mpg (UK)';
    }
    final vol = switch (volume) {
      VolumeUnit.liters => 'L',
      VolumeUnit.usGallons => 'gal',
      VolumeUnit.imperialGallons => 'UK gal',
    };
    return '${distance.symbol}/$vol';
  }

  /// Human description used in settings, e.g. "Kilometres per litre".
  String get description {
    if (format == EfficiencyFormat.volumePer100Distance) {
      return '${volume.label} per 100 ${distance.label.toLowerCase()}';
    }
    final singularVolume = switch (volume) {
      VolumeUnit.liters => 'litre',
      VolumeUnit.usGallons => 'US gallon',
      VolumeUnit.imperialGallons => 'imperial gallon',
    };
    return '${distance.label} per $singularVolume';
  }
}
