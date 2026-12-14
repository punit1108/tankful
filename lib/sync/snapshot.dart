import 'dart:convert';

import '../models/fill_up.dart';
import '../models/settings.dart';
import '../models/vehicle.dart';

/// A complete, portable copy of the user's data: what goes into Google Drive
/// and into exported backup files.
///
/// Every record carries an `updatedAt`, and deletions leave a tombstone
/// (id + time), so two copies can be merged without losing new entries or
/// bringing deleted ones back.
class Snapshot {
  Snapshot({
    required List<Vehicle> vehicles,
    required List<FillUp> fillUps,
    required Map<String, DateTime> tombstones,
    this.settings,
    this.savedAt,
  })  : vehicles = List.unmodifiable([...vehicles]..sort((a, b) => a.id.compareTo(b.id))),
        fillUps = List.unmodifiable([...fillUps]..sort((a, b) => a.id.compareTo(b.id))),
        tombstones = Map.unmodifiable(tombstones);

  static const format = 'tankful-backup';

  /// Id prefix of the "My car" created automatically on first launch.
  static const placeholderPrefix = 'default-';
  static const version = 1;

  final List<Vehicle> vehicles;
  final List<FillUp> fillUps;

  /// Deleted record id -> when it was deleted.
  final Map<String, DateTime> tombstones;
  final AppSettings? settings;
  final DateTime? savedAt;

  bool get isEmpty => vehicles.isEmpty && fillUps.isEmpty;

  /// Drops the auto-created first-launch vehicle when it was never used and
  /// [incoming] brings real vehicles, so restoring onto a fresh install
  /// doesn't leave an empty duplicate "My car" behind.
  Snapshot withoutUnusedPlaceholder(Snapshot incoming) {
    if (incoming.vehicles.isEmpty) return this;
    final used = {for (final f in fillUps) f.vehicleId};
    final keep = [
      for (final v in vehicles)
        if (!v.id.startsWith(placeholderPrefix) || used.contains(v.id)) v,
    ];
    if (keep.length == vehicles.length) return this;
    return Snapshot(
      vehicles: keep,
      fillUps: fillUps,
      tombstones: tombstones,
      settings: settings,
      savedAt: savedAt,
    );
  }

  Map<String, Object?> toJson({bool includeSavedAt = true}) {
    final tombIds = tombstones.keys.toList()..sort();
    return {
      'format': format,
      'version': version,
      if (includeSavedAt && savedAt != null) 'savedAt': savedAt!.toUtc().toIso8601String(),
      'vehicles': [for (final v in vehicles) v.toJson()],
      'fillUps': [for (final f in fillUps) f.toJson()],
      'tombstones': [
        for (final id in tombIds) {'id': id, 'deletedAt': tombstones[id]!.toUtc().toIso8601String()},
      ],
      if (settings != null) 'settings': settings!.toJson(),
    };
  }

  String encode({bool pretty = false}) =>
      pretty ? const JsonEncoder.withIndent('  ').convert(toJson()) : jsonEncode(toJson());

  /// True when both hold the same data (ignoring when they were saved).
  bool sameContentAs(Snapshot other) =>
      jsonEncode(toJson(includeSavedAt: false)) == jsonEncode(other.toJson(includeSavedAt: false));

  /// Parses a backup. Throws [FormatException] for anything that isn't one.
  static Snapshot decode(String source) {
    final Object? raw;
    try {
      raw = jsonDecode(source);
    } on FormatException {
      throw const FormatException('Not a Tankful backup (not valid JSON).');
    }
    if (raw is! Map || raw['format'] != format) {
      throw const FormatException('Not a Tankful backup file.');
    }
    final Map<Object?, Object?> json = raw;
    final v = json['version'];
    if (v is! int || v > version) {
      throw const FormatException('This backup was made by a newer version of Tankful.');
    }
    List<Map<String, Object?>> list(String key) => [
          for (final item in (json[key] as List?) ?? const []) (item as Map).cast<String, Object?>(),
        ];
    return Snapshot(
      vehicles: [for (final j in list('vehicles')) Vehicle.fromJson(j)],
      fillUps: [for (final j in list('fillUps')) FillUp.fromJson(j)],
      tombstones: {
        for (final j in list('tombstones'))
          j['id']! as String: DateTime.parse(j['deletedAt']! as String),
      },
      settings: json['settings'] == null
          ? null
          : AppSettings.fromJson((json['settings']! as Map).cast<String, Object?>()),
      savedAt: json['savedAt'] == null ? null : DateTime.parse(json['savedAt']! as String),
    );
  }

  /// Merges two copies of the log. The rules, per record:
  ///
  /// * the most recently changed version wins;
  /// * a deletion wins over any version changed before it, and loses to one
  ///   changed after it (so "undo" and restores work);
  /// * fill-ups of a deleted vehicle go with it;
  /// * ties are broken by content, so every device ends up with the same
  ///   result whichever side it merges from.
  static Snapshot merge(Snapshot a, Snapshot b) {
    final tombs = <String, DateTime>{...a.tombstones};
    b.tombstones.forEach((id, t) {
      final current = tombs[id];
      if (current == null || t.isAfter(current)) tombs[id] = t;
    });

    T newer<T>(T x, T y, DateTime Function(T) at, Object? Function(T) json) {
      final c = at(x).compareTo(at(y));
      if (c != 0) return c > 0 ? x : y;
      return jsonEncode(json(x)).compareTo(jsonEncode(json(y))) >= 0 ? x : y;
    }

    final vehicles = <String, Vehicle>{};
    for (final v in [...a.vehicles, ...b.vehicles]) {
      final existing = vehicles[v.id];
      vehicles[v.id] = existing == null
          ? v
          : newer(existing, v, (x) => x.effectiveUpdatedAt, (x) => x.toJson());
    }
    final fills = <String, FillUp>{};
    for (final f in [...a.fillUps, ...b.fillUps]) {
      final existing = fills[f.id];
      fills[f.id] = existing == null
          ? f
          : newer(existing, f, (x) => x.effectiveUpdatedAt, (x) => x.toJson());
    }

    bool alive(String id, DateTime changed) {
      final deleted = tombs[id];
      return deleted == null || changed.isAfter(deleted);
    }

    vehicles.removeWhere((id, v) => !alive(id, v.effectiveUpdatedAt));
    fills.removeWhere((id, f) =>
        !alive(id, f.effectiveUpdatedAt) ||
        (tombs.containsKey(f.vehicleId) && !vehicles.containsKey(f.vehicleId)));

    final sa = a.settings, sb = b.settings;
    final settings = sa == null
        ? sb
        : sb == null
            ? sa
            : newer(sa, sb, (x) => x.effectiveUpdatedAt, (x) => x.toJson());

    return Snapshot(
      vehicles: vehicles.values.toList(),
      fillUps: fills.values.toList(),
      tombstones: tombs,
      settings: settings,
      savedAt: DateTime.now(),
    );
  }
}
