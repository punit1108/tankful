/// One visit to the pump.
///
/// Values are canonical: [odometerKm] in kilometres and [volumeL] in litres.
class FillUp {
  const FillUp({
    required this.id,
    this.vehicleId = '',
    required this.date,
    required this.odometerKm,
    required this.volumeL,
    this.isFullTank = true,
    this.missedPrevious = false,
    this.totalCost,
    this.note,
    this.updatedAt,
  });

  final String id;

  /// The vehicle this fill-up belongs to. Mileage is only ever computed
  /// within one vehicle's fill-ups.
  final String vehicleId;

  final DateTime date;
  final double odometerKm;
  final double volumeL;

  /// True when the tank was filled to the brim. Mileage can only be measured
  /// exactly between two full tanks; partial fills are folded into the next
  /// full one.
  final bool isFullTank;

  /// True when the user forgot to log one or more fill-ups before this one.
  /// The distance since the previous entry is then unreliable, so the chain is
  /// restarted here instead of producing a wrong number.
  final bool missedPrevious;

  /// Total paid for this fill-up, in the user's currency. Optional.
  final double? totalCost;

  final String? note;

  /// When this entry was last created or edited, used to merge copies of the
  /// log (phone vs. Google Drive). Older data without it falls back to [date].
  final DateTime? updatedAt;

  DateTime get effectiveUpdatedAt => updatedAt ?? date;

  FillUp copyWith({
    String? vehicleId,
    DateTime? date,
    double? odometerKm,
    double? volumeL,
    bool? isFullTank,
    bool? missedPrevious,
    double? Function()? totalCost,
    String? Function()? note,
    DateTime? updatedAt,
  }) {
    return FillUp(
      id: id,
      vehicleId: vehicleId ?? this.vehicleId,
      date: date ?? this.date,
      odometerKm: odometerKm ?? this.odometerKm,
      volumeL: volumeL ?? this.volumeL,
      isFullTank: isFullTank ?? this.isFullTank,
      missedPrevious: missedPrevious ?? this.missedPrevious,
      totalCost: totalCost != null ? totalCost() : this.totalCost,
      note: note != null ? note() : this.note,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'vehicleId': vehicleId,
        'date': date.toIso8601String(),
        'odometerKm': odometerKm,
        'volumeL': volumeL,
        'isFullTank': isFullTank,
        'missedPrevious': missedPrevious,
        if (totalCost != null) 'totalCost': totalCost,
        if (note != null && note!.isNotEmpty) 'note': note,
        if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
      };

  factory FillUp.fromJson(Map<String, Object?> json) => FillUp(
        id: json['id']! as String,
        vehicleId: json['vehicleId'] as String? ?? '',
        date: DateTime.parse(json['date']! as String),
        odometerKm: (json['odometerKm']! as num).toDouble(),
        volumeL: (json['volumeL']! as num).toDouble(),
        isFullTank: json['isFullTank'] as bool? ?? true,
        missedPrevious: json['missedPrevious'] as bool? ?? false,
        totalCost: (json['totalCost'] as num?)?.toDouble(),
        note: json['note'] as String?,
        updatedAt: json['updatedAt'] == null ? null : DateTime.parse(json['updatedAt']! as String),
      );
}
