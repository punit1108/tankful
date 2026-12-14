import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/logic/mileage.dart';
import 'package:tankful/models/fill_up.dart';
import 'package:tankful/models/settings.dart';
import 'package:tankful/models/units.dart';
import 'package:tankful/models/vehicle.dart';
import 'package:tankful/services/fuel_store.dart';
import 'package:tankful/services/widget_sync.dart';
import 'package:tankful/state/app_state.dart';
import 'package:tankful/sync/snapshot.dart';

DateTime t(int minute) => DateTime.utc(2026, 12, 1, 12, minute);

FillUp f(String id, double odo, {String vehicle = 'car', int at = 0, double litres = 30}) => FillUp(
      id: id,
      vehicleId: vehicle,
      date: DateTime.utc(2026, 11, 1).add(Duration(days: odo ~/ 100)),
      odometerKm: odo,
      volumeL: litres,
      updatedAt: t(at),
    );

Vehicle v(String id, {String name = 'Car', int at = 0}) =>
    Vehicle(id: id, name: name, updatedAt: t(at));

Snapshot snap({
  List<Vehicle>? vehicles,
  List<FillUp> fills = const [],
  Map<String, DateTime> tombs = const {},
  AppSettings? settings,
}) =>
    Snapshot(
      vehicles: vehicles ?? [v('car')],
      fillUps: fills,
      tombstones: tombs,
      settings: settings,
    );

class _NoSync extends WidgetSync {
  @override
  Future<void> push(MileageReport report, AppSettings settings, Vehicle vehicle) async {}
}

void main() {
  group('Snapshot.merge', () {
    test('union of records from both sides', () {
      final m = Snapshot.merge(
        snap(fills: [f('a', 0), f('b', 500)]),
        snap(fills: [f('b', 500), f('c', 1000)]),
      );
      expect(m.fillUps.map((x) => x.id), ['a', 'b', 'c']);
    });

    test('the most recently edited version wins', () {
      final m = Snapshot.merge(
        snap(fills: [f('a', 500, at: 1, litres: 30)]),
        snap(fills: [f('a', 500, at: 5, litres: 31)]),
      );
      expect(m.fillUps.single.volumeL, 31);
    });

    test('a deletion beats older versions but not newer ones', () {
      final deletedAt5 = {'a': t(5)};
      final older = Snapshot.merge(snap(fills: [f('a', 0, at: 1)]), snap(tombs: deletedAt5));
      expect(older.fillUps, isEmpty);

      final reAdded = Snapshot.merge(snap(fills: [f('a', 0, at: 9)]), snap(tombs: deletedAt5));
      expect(reAdded.fillUps, hasLength(1), reason: 'undo / restore after delete');
    });

    test('a fresh, empty install never erases the backup', () {
      final backup = snap(fills: [f('a', 0), f('b', 500)]);
      final fresh = snap(vehicles: [v('car', at: 30)]);
      final m = Snapshot.merge(fresh, backup);
      expect(m.fillUps, hasLength(2));
    });

    test('deleting a vehicle takes its fill-ups along', () {
      final m = Snapshot.merge(
        snap(vehicles: [v('car'), v('bike')], fills: [f('a', 0), f('b1', 0, vehicle: 'bike')]),
        snap(vehicles: [v('car')], tombs: {'bike': t(10)}),
      );
      expect(m.vehicles.map((x) => x.id), ['car']);
      expect(m.fillUps.map((x) => x.id), ['a']);
    });

    test('newer settings win', () {
      final m = Snapshot.merge(
        snap(settings: AppSettings(distanceUnit: DistanceUnit.kilometers, updatedAt: t(1))),
        snap(settings: AppSettings(distanceUnit: DistanceUnit.miles, updatedAt: t(2))),
      );
      expect(m.settings!.distanceUnit, DistanceUnit.miles);
    });

    test('order does not matter: every device converges', () {
      final a = snap(fills: [f('x', 0, at: 3, litres: 30), f('y', 500)], tombs: {'z': t(4)});
      final b = snap(fills: [f('x', 0, at: 3, litres: 32), f('z', 900, at: 1)]);
      expect(Snapshot.merge(a, b).sameContentAs(Snapshot.merge(b, a)), isTrue);
    });
  });

  group('Snapshot encode/decode', () {
    test('round-trips', () {
      final s = snap(
        vehicles: [v('car'), const Vehicle(id: 'bike', name: 'Bike', type: VehicleType.bike)],
        fills: [f('a', 0), f('b', 500)],
        tombs: {'gone': t(7)},
        settings: const AppSettings(currencySymbol: '₹'),
      );
      final back = Snapshot.decode(s.encode(pretty: true));
      expect(back.sameContentAs(s), isTrue);
      expect(back.vehicles.last.type, VehicleType.car); // sorted by id: bike, car
    });

    test('rejects files that are not Tankful backups', () {
      expect(() => Snapshot.decode('not json'), throwsFormatException);
      expect(() => Snapshot.decode('{"hello": 1}'), throwsFormatException);
      expect(() => Snapshot.decode('{"format":"tankful-backup","version":99}'), throwsFormatException);
    });
  });

  group('AppState snapshots', () {
    late MemoryFuelStore store;
    late AppState state;
    var minute = 0;

    setUp(() async {
      minute = 0;
      store = MemoryFuelStore();
      state = AppState(store: store, widgetSync: _NoSync(), clock: () => t(minute++));
      await state.load();
    });

    test('edits are time-stamped and deletions leave tombstones', () async {
      await state.upsert(FillUp(id: 'a', date: DateTime(2026), odometerKm: 0, volumeL: 30));
      expect(state.byId('a')!.updatedAt, isNotNull);
      await state.delete('a');
      expect(state.toSnapshot().tombstones.keys, contains('a'));
      expect(store.tombstones.keys, contains('a'));
    });

    test('local changes notify the backup; applying a synced copy does not', () async {
      var calls = 0;
      state.onLocalChange = () => calls++;
      await state.upsert(FillUp(id: 'a', date: DateTime(2026), odometerKm: 0, volumeL: 30));
      expect(calls, 1);
      await state.applySnapshot(state.toSnapshot());
      expect(calls, 1);
      await state.selectVehicle(state.activeVehicle.id); // no-op
      expect(calls, 1);
    });

    test('applying a copy keeps this phone\'s theme and selected vehicle', () async {
      await state.updateSettings(state.settings.copyWith(theme: ThemePreference.light));
      final bike = await state.addVehicle('Bike', VehicleType.bike);
      final remote = Snapshot(
        vehicles: [...state.vehicles],
        fillUps: const [],
        tombstones: const {},
        settings: AppSettings(
          theme: ThemePreference.dark,
          distanceUnit: DistanceUnit.miles,
          activeVehicleId: state.vehicles.first.id,
          updatedAt: t(999),
        ),
      );
      await state.applySnapshot(remote);
      expect(state.settings.theme, ThemePreference.light);
      expect(state.activeVehicle.id, bike.id);
      expect(state.settings.distanceUnit, DistanceUnit.miles);
    });

    test('import merges without losing anything', () async {
      final car = state.activeVehicle.id;
      await state.upsert(FillUp(id: 'local', vehicleId: car, date: DateTime(2026, 2), odometerKm: 600, volumeL: 40));
      final file = Snapshot(
        vehicles: [...state.vehicles],
        fillUps: [
          FillUp(id: 'old', vehicleId: car, date: DateTime(2026, 1), odometerKm: 0, volumeL: 40, updatedAt: t(0)),
        ],
        tombstones: const {},
      );
      final added = await state.importSnapshot(file);
      expect(added, 1);
      expect(state.report.latest!.kmPerL, closeTo(15, 1e-9));
    });

    test('restore point rolls back, including things added since', () async {
      final car = state.activeVehicle.id;
      await state.upsert(FillUp(id: 'a', vehicleId: car, date: DateTime(2026, 1), odometerKm: 0, volumeL: 40));
      final point = state.toSnapshot();
      await state.clearAll(); // oops
      await state.upsert(FillUp(id: 'late', vehicleId: car, date: DateTime(2026, 3), odometerKm: 900, volumeL: 40));

      await state.restoreSnapshot(point);
      expect(state.allFillUps.map((x) => x.id), ['a']);
      // And the rollback wins when merged with the (newer) cloud copy.
      final cloud = Snapshot(
        vehicles: [...state.vehicles],
        fillUps: const [],
        tombstones: {'a': t(3)}, // the accidental clear, as seen by Drive
      );
      final merged = Snapshot.merge(state.toSnapshot(), cloud);
      expect(merged.fillUps.map((x) => x.id), ['a']);
      expect(merged.tombstones.keys, contains('late'));
    });

    test('demo data marks the previous log as deleted', () async {
      await state.upsert(FillUp(id: 'mine', date: DateTime(2026), odometerKm: 0, volumeL: 30));
      await state.loadDemoData();
      expect(state.toSnapshot().tombstones.keys, contains('mine'));
      expect(state.vehicles, hasLength(2));
    });
  });
}
