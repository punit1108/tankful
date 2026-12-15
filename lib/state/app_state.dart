import 'dart:math';

import 'package:flutter/foundation.dart';

import '../logic/mileage.dart';
import '../models/fill_up.dart';
import '../models/settings.dart';
import '../models/vehicle.dart';
import '../services/fuel_store.dart';
import '../services/widget_sync.dart';
import '../sync/snapshot.dart';

/// Single source of truth for the app. Small enough that a ChangeNotifier
/// beats pulling in a state-management framework.
///
/// Every vehicle has its own log and its own [MileageReport]; fill-ups from
/// different vehicles are never mixed in a calculation.
///
/// Every change is time-stamped and deletions leave a tombstone, so the log
/// can be merged with a copy from Google Drive or a backup file (see
/// [Snapshot.merge]).
class AppState extends ChangeNotifier {
  AppState({
    required this._store,
    this._widgetSync = const WidgetSync(),
    AppSettings? defaultSettings,
    this.clock = _systemNow,
  }) : _settings = defaultSettings ?? const AppSettings();

  static DateTime _systemNow() => DateTime.now();

  final FuelStore _store;
  final WidgetSync _widgetSync;

  /// Injectable for tests.
  final DateTime Function() clock;

  /// Called after every change the user makes (not after applying a synced
  /// copy), so the backup service can schedule an upload.
  VoidCallback? onLocalChange;

  /// Called after a successful insert of a fill-up that did not previously exist.
  /// Edits of an id already in the log do not call this.
  Future<void> Function()? onNewFillUpCreated;

  AppSettings _settings;
  List<Vehicle> _vehicles = const [];
  List<FillUp> _fillUps = const [];
  Map<String, DateTime> _tombstones = {};
  Map<String, MileageReport> _reports = const {};
  bool _loaded = false;

  AppSettings get settings => _settings;
  bool get loaded => _loaded;
  List<Vehicle> get vehicles => _vehicles;
  bool get hasAnyFillUps => _fillUps.isNotEmpty;

  /// The vehicle on the dashboard and the home-screen widget.
  Vehicle get activeVehicle =>
      vehicleById(_settings.activeVehicleId) ?? _vehicles.first;

  Vehicle? vehicleById(String id) => _vehicles.where((v) => v.id == id).firstOrNull;

  /// Report for the active vehicle.
  MileageReport get report => reportFor(activeVehicle.id);

  MileageReport reportFor(String vehicleId) => _reports[vehicleId] ?? MileageReport.empty;

  /// Active vehicle's fill-ups, newest first, for lists.
  List<FillUp> get fillUpsNewestFirst => report.fillUps.reversed.toList();

  /// Every fill-up of every vehicle (for export).
  List<FillUp> get allFillUps => List.unmodifiable(_fillUps);

  Future<void> load() async {
    _vehicles = await _store.loadVehicles();
    _fillUps = await _store.loadFillUps();
    _tombstones = await _store.loadTombstones();
    _settings = await _store.loadSettings() ?? _settings;
    if (_normalise()) await _saveAll();
    _loaded = true;
    _recompute();
    notifyListeners();
    await _pushWidget();
  }

  FillUp? byId(String id) => _fillUps.where((f) => f.id == id).firstOrNull;

  /// Saves a fill-up. A fill-up without a known vehicle goes to the active one.
  ///
  /// [isNew] is captured before the list changes. Only a brand-new id notifies
  /// [onNewFillUpCreated], and only after the log has been committed. A
  /// tombstone means this id was deleted and is being restored, so undo does
  /// not consume another unlock.
  Future<void> upsert(FillUp fillUp) async {
    final isNew = byId(fillUp.id) == null && !_tombstones.containsKey(fillUp.id);
    final f = (vehicleById(fillUp.vehicleId) == null
            ? fillUp.copyWith(vehicleId: activeVehicle.id)
            : fillUp)
        .copyWith(updatedAt: clock());
    _fillUps = [..._fillUps.where((x) => x.id != f.id), f];
    _tombstones.remove(f.id);
    await _commit();
    if (isNew) await onNewFillUpCreated?.call();
  }

  /// Removes a fill-up and returns it so the UI can offer "Undo".
  Future<FillUp?> delete(String id) async {
    final removed = byId(id);
    if (removed == null) return null;
    _fillUps = _fillUps.where((f) => f.id != id).toList();
    _tombstones[id] = clock();
    await _commit();
    return removed;
  }

  /// [touch] marks the change for syncing. Switching the selected vehicle is
  /// a per-phone choice, so it doesn't.
  Future<void> updateSettings(AppSettings settings, {bool touch = true}) async {
    _settings = touch ? settings.copyWith(updatedAt: clock()) : settings;
    notifyListeners();
    await _store.saveSettings(_settings);
    await _pushWidget();
    if (touch) onLocalChange?.call();
  }

  // ---- Vehicles -----------------------------------------------------------

  Future<void> selectVehicle(String id) async {
    if (vehicleById(id) == null || id == activeVehicle.id) return;
    await updateSettings(_settings.copyWith(activeVehicleId: id), touch: false);
  }

  /// Adds a vehicle and makes it the active one.
  Future<Vehicle> addVehicle(String name, VehicleType type) async {
    final v = Vehicle(id: newId(), name: name, type: type, updatedAt: clock());
    _vehicles = [..._vehicles, v];
    _settings = _settings.copyWith(activeVehicleId: v.id);
    await _store.saveSettings(_settings);
    await _commit();
    return v;
  }

  Future<void> updateVehicle(Vehicle vehicle) async {
    final v = vehicle.copyWith(updatedAt: clock());
    _vehicles = [for (final x in _vehicles) x.id == v.id ? v : x];
    await _commit();
  }

  /// Deletes a vehicle and its whole log. The last vehicle can't be deleted.
  Future<bool> deleteVehicle(String id) async {
    if (_vehicles.length <= 1 || vehicleById(id) == null) return false;
    final now = clock();
    _vehicles = _vehicles.where((v) => v.id != id).toList();
    for (final f in _fillUps.where((f) => f.vehicleId == id)) {
      _tombstones[f.id] = now;
    }
    _tombstones[id] = now;
    _fillUps = _fillUps.where((f) => f.vehicleId != id).toList();
    if (_settings.activeVehicleId == id) {
      _settings = _settings.copyWith(activeVehicleId: _vehicles.first.id);
      await _store.saveSettings(_settings);
    }
    await _commit();
    return true;
  }

  // ---- Bulk ---------------------------------------------------------------

  /// Deletes every fill-up of every vehicle. Vehicles and settings stay.
  Future<void> clearAll() async {
    final now = clock();
    for (final f in _fillUps) {
      _tombstones[f.id] = now;
    }
    _fillUps = const [];
    await _commit();
  }

  /// A car and a bike with six months of realistic history, so the app can
  /// be explored before the first real fill-up. Replaces everything.
  Future<void> loadDemoData() async {
    final now = clock();
    final price = demoPricePerLitre(_settings.currencySymbol);
    final car = Vehicle(id: 'demo-car', name: 'My car', updatedAt: now);
    final bike = Vehicle(id: 'demo-bike', name: 'Weekend bike', type: VehicleType.bike, updatedAt: now);
    final demo = [
      ...demoFillUps(now, vehicleId: car.id, pricePerLitre: price),
      ...demoBikeFillUps(now, vehicleId: bike.id, pricePerLitre: price),
    ].map((f) => f.copyWith(updatedAt: now)).toList();
    final keep = {car.id, bike.id, ...demo.map((f) => f.id)};
    for (final id in [..._vehicles.map((v) => v.id), ..._fillUps.map((f) => f.id)]) {
      if (!keep.contains(id)) _tombstones[id] = now;
    }
    keep.forEach(_tombstones.remove);
    _vehicles = [car, bike];
    _fillUps = demo;
    _settings = _settings.copyWith(activeVehicleId: car.id);
    await _store.saveSettings(_settings);
    await _commit();
  }

  /// True when the log holds nothing but the built-in demo data.
  bool get isDemoOnly =>
      _fillUps.isNotEmpty &&
      _vehicles.every((v) => v.id.startsWith('demo-')) &&
      _fillUps.every((f) => f.id.startsWith('demo-'));

  /// Drops demo data without leaving deletion markers, so connecting a
  /// backup afterwards neither uploads demo data nor deletes anything.
  Future<void> discardDemoData() async {
    _vehicles = const [];
    _fillUps = const [];
    _tombstones = {};
    _normalise();
    await _saveAll();
    _recompute();
    notifyListeners();
    await _pushWidget();
  }

  // ---- Snapshots (backup, sync, import) -----------------------------------

  Snapshot toSnapshot() => Snapshot(
        vehicles: _vehicles,
        fillUps: _fillUps,
        tombstones: _tombstones,
        settings: _settings,
        savedAt: clock(),
      );

  /// Replaces local data with [s] (usually the result of a merge). Keeps this
  /// phone's own choices: the selected vehicle and the theme.
  Future<void> applySnapshot(Snapshot s) async {
    _vehicles = [...s.vehicles];
    _fillUps = [...s.fillUps];
    _tombstones = {...s.tombstones};
    final incoming = s.settings;
    if (incoming != null) {
      _settings = incoming.copyWith(
        activeVehicleId: _settings.activeVehicleId,
        theme: _settings.theme,
      );
    }
    _normalise();
    await _saveAll();
    _recompute();
    notifyListeners();
    await _pushWidget();
  }

  /// Merges a backup file into the log: nothing already here is lost.
  /// Returns how many fill-ups were added.
  Future<int> importSnapshot(Snapshot s) async {
    final before = _fillUps.length;
    await applySnapshot(Snapshot.merge(toSnapshot().withoutUnusedPlaceholder(s), s));
    onLocalChange?.call();
    return _fillUps.length - before;
  }

  /// Rolls the log back to exactly what [s] holds (a restore point). Its
  /// records are re-stamped so they win over later deletions, and anything
  /// added since is marked deleted, so the rollback also reaches Drive.
  Future<void> restoreSnapshot(Snapshot s) async {
    final now = clock();
    final keep = {...s.vehicles.map((v) => v.id), ...s.fillUps.map((f) => f.id)};
    final tombs = {..._tombstones, ...s.tombstones};
    for (final id in [..._vehicles.map((v) => v.id), ..._fillUps.map((f) => f.id)]) {
      if (!keep.contains(id)) tombs[id] = now;
    }
    keep.forEach(tombs.remove);
    await applySnapshot(Snapshot(
      vehicles: [for (final v in s.vehicles) v.copyWith(updatedAt: now)],
      fillUps: [for (final f in s.fillUps) f.copyWith(updatedAt: now)],
      tombstones: tombs,
      settings: _settings,
    ));
    onLocalChange?.call();
  }

  static String newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${Random().nextInt(1 << 20).toRadixString(36)}';

  /// Makes sure there is at least one vehicle, every fill-up belongs to one,
  /// and a valid vehicle is selected. Returns true when anything changed.
  bool _normalise() {
    var changed = false;
    if (_vehicles.isEmpty) {
      _vehicles = [
        Vehicle(id: '${Snapshot.placeholderPrefix}${newId()}', name: 'My car', updatedAt: clock()),
      ];
      changed = true;
    }
    final known = {for (final v in _vehicles) v.id};
    if (_fillUps.any((f) => !known.contains(f.vehicleId))) {
      _fillUps = [
        for (final f in _fillUps)
          known.contains(f.vehicleId) ? f : f.copyWith(vehicleId: _vehicles.first.id),
      ];
      changed = true;
    }
    if (!known.contains(_settings.activeVehicleId)) {
      _settings = _settings.copyWith(activeVehicleId: _vehicles.first.id);
      changed = true;
    }
    return changed;
  }

  Future<void> _saveAll() async {
    await _store.saveVehicles(_vehicles);
    await _store.saveFillUps(_fillUps);
    await _store.saveTombstones(_tombstones);
    await _store.saveSettings(_settings);
  }

  Future<void> _commit() async {
    _recompute();
    notifyListeners();
    await _store.saveVehicles(_vehicles);
    await _store.saveFillUps(_fillUps);
    await _store.saveTombstones(_tombstones);
    await _pushWidget();
    onLocalChange?.call();
  }

  void _recompute() {
    final byVehicle = <String, List<FillUp>>{};
    for (final f in _fillUps) {
      byVehicle.putIfAbsent(f.vehicleId, () => []).add(f);
    }
    _reports = {
      for (final v in _vehicles) v.id: MileageCalculator.compute(byVehicle[v.id] ?? const []),
    };
  }

  Future<void> _pushWidget() => _widgetSync.push(report, _settings, activeVehicle);
}

/// Rough pump prices so demo costs look plausible in the user's currency.
double demoPricePerLitre(String currencySymbol) => switch (currencySymbol) {
      r'$' || r'US$' => 1.02,
      '€' => 1.72,
      '£' => 1.42,
      '₹' => 104,
      '¥' || '￥' => 172,
      _ => 1.5,
    };

/// Builds a believable log from per-tank efficiencies. The fuel added at fill
/// i is what was burned since fill i-1, so the computed mileage matches
/// [kmPerL] (with the partial fill folded into the next tank).
List<FillUp> _demoLog({
  required DateTime now,
  required String vehicleId,
  required List<double> kmPerL,
  required double minLitres,
  required double maxLitres,
  required double startOdometer,
  required int partialIndex,
  required double partialLitres,
  required double pricePerLitre,
  required int seed,
  required int minGapDays,
}) {
  final rng = Random(seed);
  final litres = [
    for (var i = 0; i <= kmPerL.length; i++)
      i == partialIndex
          ? partialLitres
          : double.parse(
              (minLitres + rng.nextDouble() * (maxLitres - minLitres)).toStringAsFixed(2)),
  ];
  final gaps = [
    for (var i = 1; i < litres.length; i++)
      Duration(days: minGapDays + rng.nextInt(6), hours: rng.nextInt(10)),
  ];
  // Work backwards so the most recent fill-up was a few days ago.
  var date = now.subtract(gaps.fold(const Duration(days: 3), (a, b) => a + b));
  final fills = <FillUp>[];
  var odo = startOdometer;
  for (var i = 0; i < litres.length; i++) {
    if (i > 0) {
      odo += (litres[i] * kmPerL[i - 1]).roundToDouble();
      date = date.add(gaps[i - 1]);
    }
    final pricePerL = pricePerLitre * (0.98 + rng.nextDouble() * 0.04);
    fills.add(FillUp(
      id: '$vehicleId-$i',
      vehicleId: vehicleId,
      date: date,
      odometerKm: odo,
      volumeL: litres[i],
      isFullTank: i != partialIndex,
      totalCost:
          double.parse((litres[i] * pricePerL).toStringAsFixed(pricePerLitre > 50 ? 0 : 2)),
    ));
  }
  return fills;
}

@visibleForTesting
List<FillUp> demoFillUps(DateTime now,
        {String vehicleId = 'demo-car', double pricePerLitre = 104}) =>
    _demoLog(
      now: now,
      vehicleId: vehicleId,
      kmPerL: const [14.2, 15.1, 13.6, 16.0, 15.4, 12.9, 15.8, 16.3, 14.9, 15.6, 16.8, 15.9],
      minLitres: 30,
      maxLitres: 40,
      startOdometer: 18240,
      partialIndex: 6,
      partialLitres: 12,
      pricePerLitre: pricePerLitre,
      seed: 7,
      minGapDays: 12,
    );

@visibleForTesting
List<FillUp> demoBikeFillUps(DateTime now,
        {String vehicleId = 'demo-bike', double pricePerLitre = 104}) =>
    _demoLog(
      now: now,
      vehicleId: vehicleId,
      kmPerL: const [41.5, 44.0, 39.2, 45.1, 42.8, 46.3, 43.7, 47.2],
      minLitres: 7,
      maxLitres: 11,
      startOdometer: 6120,
      partialIndex: 4,
      partialLitres: 3.5,
      pricePerLitre: pricePerLitre,
      seed: 11,
      minGapDays: 18,
    );
