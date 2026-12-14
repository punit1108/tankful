import 'units.dart';

enum ThemePreference { system, dark, light }

class AppSettings {
  const AppSettings({
    this.distanceUnit = DistanceUnit.kilometers,
    this.volumeUnit = VolumeUnit.liters,
    this.efficiencyFormat = EfficiencyFormat.distancePerVolume,
    this.currencySymbol = '',
    this.theme = ThemePreference.dark,
    this.activeVehicleId = '',
    this.updatedAt,
  });

  /// Sensible defaults for a locale such as "en_US" or "en_GB".
  factory AppSettings.forLocale(String localeName, {String currencySymbol = ''}) {
    final country = localeName.split(RegExp('[_-]')).skip(1).firstOrNull?.toUpperCase();
    return switch (country) {
      // The US uses miles and US gallons.
      'US' || 'LR' || 'MM' => AppSettings(
          distanceUnit: DistanceUnit.miles,
          volumeUnit: VolumeUnit.usGallons,
          currencySymbol: currencySymbol,
        ),
      // The UK drives in miles but buys fuel in litres.
      'GB' => AppSettings(
          distanceUnit: DistanceUnit.miles,
          volumeUnit: VolumeUnit.liters,
          currencySymbol: currencySymbol,
        ),
      _ => AppSettings(currencySymbol: currencySymbol),
    };
  }

  final DistanceUnit distanceUnit;
  final VolumeUnit volumeUnit;
  final EfficiencyFormat efficiencyFormat;
  final String currencySymbol;
  final ThemePreference theme;

  /// The vehicle shown on the dashboard and the home-screen widget.
  final String activeVehicleId;

  /// When units/currency/theme last changed (for merging copies).
  final DateTime? updatedAt;

  DateTime get effectiveUpdatedAt => updatedAt ?? DateTime.utc(2000);

  EfficiencyUnits get efficiency =>
      EfficiencyUnits(distanceUnit, volumeUnit, efficiencyFormat);

  AppSettings copyWith({
    DistanceUnit? distanceUnit,
    VolumeUnit? volumeUnit,
    EfficiencyFormat? efficiencyFormat,
    String? currencySymbol,
    ThemePreference? theme,
    String? activeVehicleId,
    DateTime? updatedAt,
  }) {
    return AppSettings(
      distanceUnit: distanceUnit ?? this.distanceUnit,
      volumeUnit: volumeUnit ?? this.volumeUnit,
      efficiencyFormat: efficiencyFormat ?? this.efficiencyFormat,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      theme: theme ?? this.theme,
      activeVehicleId: activeVehicleId ?? this.activeVehicleId,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toJson() => {
        'distanceUnit': distanceUnit.name,
        'volumeUnit': volumeUnit.name,
        'efficiencyFormat': efficiencyFormat.name,
        'currencySymbol': currencySymbol,
        'theme': theme.name,
        'activeVehicleId': activeVehicleId,
        if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
      };

  factory AppSettings.fromJson(Map<String, Object?> json) {
    T byName<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.where((v) => v.name == name).firstOrNull ?? fallback;
    const d = AppSettings();
    return AppSettings(
      distanceUnit: byName(DistanceUnit.values, json['distanceUnit'], d.distanceUnit),
      volumeUnit: byName(VolumeUnit.values, json['volumeUnit'], d.volumeUnit),
      efficiencyFormat:
          byName(EfficiencyFormat.values, json['efficiencyFormat'], d.efficiencyFormat),
      currencySymbol: json['currencySymbol'] as String? ?? d.currencySymbol,
      theme: byName(ThemePreference.values, json['theme'], d.theme),
      activeVehicleId: json['activeVehicleId'] as String? ?? d.activeVehicleId,
      updatedAt: json['updatedAt'] == null ? null : DateTime.parse(json['updatedAt']! as String),
    );
  }
}
