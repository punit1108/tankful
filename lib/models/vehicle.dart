/// What kind of vehicle it is. Drives icons, copy, and what counts as a
/// believable mileage number (a 45 km/L bike is normal; a 45 km/L car is a
/// typo).
enum VehicleType {
  // Ranges are deliberately wide: they only catch typos, not bad driving.
  car('Car', 3, 40),
  bike('Bike', 8, 120),
  scooter('Scooter', 8, 120),
  truck('Truck', 1, 25);

  const VehicleType(this.label, this.minPlausibleKmPerL, this.maxPlausibleKmPerL);

  final String label;
  final double minPlausibleKmPerL;
  final double maxPlausibleKmPerL;

  bool get isTwoWheeler => this == bike || this == scooter;

  bool isPlausible(double kmPerL) =>
      kmPerL >= minPlausibleKmPerL && kmPerL <= maxPlausibleKmPerL;
}

class Vehicle {
  const Vehicle({
    required this.id,
    required this.name,
    this.type = VehicleType.car,
    this.updatedAt,
  });

  final String id;
  final String name;
  final VehicleType type;

  /// When this vehicle was last created or edited (for merging copies).
  final DateTime? updatedAt;

  DateTime get effectiveUpdatedAt => updatedAt ?? DateTime.utc(2000);

  Vehicle copyWith({String? name, VehicleType? type, DateTime? updatedAt}) => Vehicle(
        id: id,
        name: name ?? this.name,
        type: type ?? this.type,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
      };

  factory Vehicle.fromJson(Map<String, Object?> json) => Vehicle(
        id: json['id']! as String,
        name: json['name'] as String? ?? 'My vehicle',
        type: VehicleType.values.where((t) => t.name == json['type']).firstOrNull ??
            VehicleType.car,
        updatedAt: json['updatedAt'] == null ? null : DateTime.parse(json['updatedAt']! as String),
      );
}
