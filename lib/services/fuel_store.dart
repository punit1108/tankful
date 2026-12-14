import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/fill_up.dart';
import '../models/settings.dart';
import '../models/vehicle.dart';

/// Persistence boundary. The app only talks to this interface, so tests can
/// use [MemoryFuelStore] and a future version can move to SQLite or a cloud
/// sync without touching the UI.
abstract interface class FuelStore {
  Future<List<FillUp>> loadFillUps();
  Future<List<Vehicle>> loadVehicles();
  Future<AppSettings?> loadSettings();
  Future<void> saveFillUps(List<FillUp> fillUps);
  Future<void> saveVehicles(List<Vehicle> vehicles);
  Future<void> saveSettings(AppSettings settings);

  /// Deleted record id -> deletion time, so deletions survive a merge.
  Future<Map<String, DateTime>> loadTombstones();
  Future<void> saveTombstones(Map<String, DateTime> tombstones);

  /// Small bag of backup state (enabled, account, last sync...).
  Future<Map<String, Object?>> loadBackupState();
  Future<void> saveBackupState(Map<String, Object?> state);
}

/// Stores everything as JSON in platform key-value storage. A car logs about
/// 50 fill-ups a year, so even a decade of history is a few hundred KB.
class PrefsFuelStore implements FuelStore {
  PrefsFuelStore([SharedPreferencesAsync? prefs])
      : _prefs = prefs ?? SharedPreferencesAsync();

  static const _fillUpsKey = 'tankful.fillups.v1';
  static const _settingsKey = 'tankful.settings.v1';
  static const _vehiclesKey = 'tankful.vehicles.v1';
  static const _tombstonesKey = 'tankful.tombstones.v1';
  static const _backupKey = 'tankful.backup.v1';

  final SharedPreferencesAsync _prefs;

  @override
  Future<List<FillUp>> loadFillUps() async {
    final raw = await _prefs.getString(_fillUpsKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List<Object?>;
    return [
      for (final item in list) FillUp.fromJson((item! as Map).cast<String, Object?>()),
    ];
  }

  @override
  Future<List<Vehicle>> loadVehicles() async {
    final raw = await _prefs.getString(_vehiclesKey);
    if (raw == null) return [];
    return [
      for (final item in jsonDecode(raw) as List<Object?>)
        Vehicle.fromJson((item! as Map).cast<String, Object?>()),
    ];
  }

  @override
  Future<void> saveVehicles(List<Vehicle> vehicles) =>
      _prefs.setString(_vehiclesKey, jsonEncode([for (final v in vehicles) v.toJson()]));

  @override
  Future<AppSettings?> loadSettings() async {
    final raw = await _prefs.getString(_settingsKey);
    if (raw == null) return null;
    return AppSettings.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
  }

  @override
  Future<void> saveFillUps(List<FillUp> fillUps) =>
      _prefs.setString(_fillUpsKey, jsonEncode([for (final f in fillUps) f.toJson()]));

  @override
  Future<void> saveSettings(AppSettings settings) =>
      _prefs.setString(_settingsKey, jsonEncode(settings.toJson()));

  @override
  Future<Map<String, DateTime>> loadTombstones() async {
    final raw = await _prefs.getString(_tombstonesKey);
    if (raw == null) return {};
    return (jsonDecode(raw) as Map).map(
      (k, v) => MapEntry(k as String, DateTime.parse(v as String)),
    );
  }

  @override
  Future<void> saveTombstones(Map<String, DateTime> tombstones) => _prefs.setString(
        _tombstonesKey,
        jsonEncode(tombstones.map((k, v) => MapEntry(k, v.toUtc().toIso8601String()))),
      );

  @override
  Future<Map<String, Object?>> loadBackupState() async {
    final raw = await _prefs.getString(_backupKey);
    return raw == null ? {} : (jsonDecode(raw) as Map).cast<String, Object?>();
  }

  @override
  Future<void> saveBackupState(Map<String, Object?> state) =>
      _prefs.setString(_backupKey, jsonEncode(state));
}

class MemoryFuelStore implements FuelStore {
  MemoryFuelStore({List<FillUp>? fillUps, List<Vehicle>? vehicles, this.settings})
      : fillUps = [...?fillUps],
        vehicles = [...?vehicles];

  List<FillUp> fillUps;
  List<Vehicle> vehicles;
  AppSettings? settings;
  Map<String, DateTime> tombstones = {};
  Map<String, Object?> backupState = {};

  @override
  Future<Map<String, DateTime>> loadTombstones() async => {...tombstones};

  @override
  Future<void> saveTombstones(Map<String, DateTime> value) async => tombstones = {...value};

  @override
  Future<Map<String, Object?>> loadBackupState() async => {...backupState};

  @override
  Future<void> saveBackupState(Map<String, Object?> value) async => backupState = {...value};

  @override
  Future<List<Vehicle>> loadVehicles() async => [...vehicles];

  @override
  Future<void> saveVehicles(List<Vehicle> value) async => vehicles = [...value];

  @override
  Future<List<FillUp>> loadFillUps() async => [...fillUps];

  @override
  Future<AppSettings?> loadSettings() async => settings;

  @override
  Future<void> saveFillUps(List<FillUp> value) async => fillUps = [...value];

  @override
  Future<void> saveSettings(AppSettings value) async => settings = value;
}
