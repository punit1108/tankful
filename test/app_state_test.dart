import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/logic/mileage.dart';
import 'package:tankful/models/fill_up.dart';
import 'package:tankful/models/settings.dart';
import 'package:tankful/models/units.dart';
import 'package:tankful/models/vehicle.dart';
import 'package:tankful/services/fuel_store.dart';
import 'package:tankful/services/widget_sync.dart';
import 'package:tankful/state/app_state.dart';

class RecordingWidgetSync extends WidgetSync {
  int pushes = 0;
  Map<String, Object>? last;

  @override
  Future<void> push(MileageReport report, AppSettings settings, Vehicle vehicle) async {
    pushes++;
    last = WidgetSync.buildPayload(report, settings, vehicle: vehicle);
  }
}

void main() {
  test('saves, recomputes, persists and refreshes the widget', () async {
    final store = MemoryFuelStore();
    final sync = RecordingWidgetSync();
    final state = AppState(store: store, widgetSync: sync);
    await state.load();
    expect(sync.pushes, 1);

    await state.upsert(FillUp(id: 'a', date: DateTime(2026, 1, 1), odometerKm: 0, volumeL: 40));
    await state.upsert(FillUp(id: 'b', date: DateTime(2026, 1, 9), odometerKm: 600, volumeL: 40));
    expect(state.report.latest!.kmPerL, closeTo(15, 1e-9));
    expect(store.fillUps, hasLength(2));
    expect(sync.last!['tf_value'], '15.0');

    // A fresh state reading the same store sees the same data.
    final reloaded = AppState(store: store, widgetSync: RecordingWidgetSync());
    await reloaded.load();
    expect(reloaded.report.segments, hasLength(1));
  });

  test('delete returns the removed entry for undo', () async {
    final state = AppState(store: MemoryFuelStore(), widgetSync: RecordingWidgetSync());
    await state.load();
    final f = FillUp(id: 'x', date: DateTime(2026), odometerKm: 1, volumeL: 1);
    await state.upsert(f);
    final removed = await state.delete('x');
    expect(removed?.id, 'x');
    expect(state.report.hasFillUps, isFalse);
    await state.upsert(removed!);
    expect(state.report.hasFillUps, isTrue);
  });

  test('changing units changes display, never stored values', () async {
    final store = MemoryFuelStore();
    final sync = RecordingWidgetSync();
    final state = AppState(store: store, widgetSync: sync);
    await state.load();
    await state.upsert(FillUp(id: 'a', date: DateTime(2026, 1, 1), odometerKm: 0, volumeL: 40));
    await state.upsert(FillUp(id: 'b', date: DateTime(2026, 1, 9), odometerKm: 600, volumeL: 40));

    await state.updateSettings(state.settings.copyWith(
      distanceUnit: DistanceUnit.miles,
      volumeUnit: VolumeUnit.usGallons,
    ));
    expect(store.fillUps.last.odometerKm, 600);
    expect(sync.last!['tf_unit'], 'mpg');
    expect(sync.last!['tf_value'], '35.3'); // 15 km/L
    expect(store.settings!.distanceUnit, DistanceUnit.miles);
  });

  group('vehicles', () {
    test('first run creates a default car; legacy fill-ups are adopted', () async {
      final store = MemoryFuelStore(fillUps: [
        FillUp(id: 'old1', date: DateTime(2026, 1, 1), odometerKm: 0, volumeL: 40),
        FillUp(id: 'old2', date: DateTime(2026, 1, 9), odometerKm: 600, volumeL: 40),
      ]);
      final state = AppState(store: store, widgetSync: RecordingWidgetSync());
      await state.load();
      expect(state.vehicles, hasLength(1));
      expect(state.activeVehicle.name, 'My car');
      expect(state.report.latest!.kmPerL, closeTo(15, 1e-9));
      expect(store.fillUps.every((f) => f.vehicleId == state.activeVehicle.id), isTrue);
      expect(store.vehicles, hasLength(1));
    });

    test('a car and a bike never mix in a calculation', () async {
      final sync = RecordingWidgetSync();
      final state = AppState(store: MemoryFuelStore(), widgetSync: sync);
      await state.load();
      final car = state.activeVehicle;
      await state.upsert(FillUp(id: 'c1', vehicleId: car.id, date: DateTime(2026, 1, 1), odometerKm: 10000, volumeL: 40));
      await state.upsert(FillUp(id: 'c2', vehicleId: car.id, date: DateTime(2026, 1, 9), odometerKm: 10600, volumeL: 40));

      final bike = await state.addVehicle('Weekend bike', VehicleType.bike);
      expect(state.activeVehicle.id, bike.id); // adding selects it
      expect(sync.last!['tf_vehicle'], 'Weekend bike');
      expect(sync.last!['tf_has_data'], false);

      // Interleaved dates and a much lower odometer: must not affect the car.
      await state.upsert(FillUp(id: 'b1', vehicleId: bike.id, date: DateTime(2026, 1, 3), odometerKm: 2000, volumeL: 8));
      await state.upsert(FillUp(id: 'b2', vehicleId: bike.id, date: DateTime(2026, 1, 12), odometerKm: 2360, volumeL: 8));

      expect(state.reportFor(car.id).latest!.kmPerL, closeTo(15, 1e-9));
      expect(state.reportFor(bike.id).latest!.kmPerL, closeTo(45, 1e-9));
      expect(state.reportFor(car.id).fillUps, hasLength(2));
      expect(sync.last!['tf_value'], '45.0');
      expect(sync.last!['tf_vehicle_type'], 'bike');

      await state.selectVehicle(car.id);
      expect(sync.last!['tf_value'], '15.0');
      expect(sync.last!['tf_vehicle'], 'My car');
    });

    test('deleting a vehicle removes its log; the last one stays', () async {
      final store = MemoryFuelStore();
      final state = AppState(store: store, widgetSync: RecordingWidgetSync());
      await state.load();
      final car = state.activeVehicle;
      expect(await state.deleteVehicle(car.id), isFalse);

      final bike = await state.addVehicle('Bike', VehicleType.bike);
      await state.upsert(FillUp(id: 'b1', vehicleId: bike.id, date: DateTime(2026), odometerKm: 1, volumeL: 5));
      expect(await state.deleteVehicle(bike.id), isTrue);
      expect(state.vehicles.map((v) => v.id), [car.id]);
      expect(state.activeVehicle.id, car.id);
      expect(store.fillUps, isEmpty);
      expect(store.vehicles, hasLength(1));
    });

    test('demo data: a car and a bike, each believable for its type', () async {
      final state = AppState(store: MemoryFuelStore(), widgetSync: RecordingWidgetSync());
      await state.load();
      await state.loadDemoData();
      expect(state.vehicles.map((v) => v.type), [VehicleType.car, VehicleType.bike]);
      for (final v in state.vehicles) {
        final r = state.reportFor(v.id);
        expect(r.segments, isNotEmpty);
        expect(r.segments.every((s) => v.type.isPlausible(s.kmPerL)), isTrue, reason: v.name);
      }
    });

    test('plausibility depends on the vehicle type', () {
      expect(VehicleType.car.isPlausible(45), isFalse);
      expect(VehicleType.bike.isPlausible(45), isTrue);
      expect(VehicleType.truck.isPlausible(4), isTrue);
      expect(VehicleType.scooter.isPlausible(150), isFalse);
    });
  });

  test('onNewFillUpCreated runs after a new fill-up, not an edit', () async {
    final state = AppState(store: MemoryFuelStore(), widgetSync: RecordingWidgetSync());
    await state.load();
    var calls = 0;
    state.onNewFillUpCreated = () async {
      calls++;
      expect(state.byId('a'), isNotNull);
    };

    await state.upsert(FillUp(id: 'a', date: DateTime(2026, 1, 1), odometerKm: 0, volumeL: 40));
    await state.upsert(FillUp(id: 'b', date: DateTime(2026, 1, 9), odometerKm: 600, volumeL: 40));
    expect(calls, 2);

    await state.upsert(FillUp(id: 'a', date: DateTime(2026, 1, 1), odometerKm: 10, volumeL: 41));
    expect(calls, 2);
    expect(state.byId('a')!.volumeL, 41);
  });

  test('onNewFillUpCreated skips a tombstoned restore and runs for a new id', () async {
    final state = AppState(store: MemoryFuelStore(), widgetSync: RecordingWidgetSync());
    await state.load();
    final original = FillUp(id: 'a', date: DateTime(2026, 1, 1), odometerKm: 0, volumeL: 40);
    await state.upsert(original);

    var calls = 0;
    state.onNewFillUpCreated = () async {
      calls++;
    };

    final removed = await state.delete('a');
    await state.upsert(removed!);
    expect(calls, 0);
    expect(state.byId('a'), isNotNull);

    await state.upsert(FillUp(id: 'b', date: DateTime(2026, 1, 9), odometerKm: 600, volumeL: 40));
    expect(calls, 1);
  });

  test('demo data is realistic and exercises partial fills', () {
    final fills = demoFillUps(DateTime(2026, 12, 14));
    final r = MileageCalculator.compute(fills);
    expect(fills.where((f) => !f.isFullTank), hasLength(1));
    expect(r.segments, hasLength(11));
    for (final s in r.segments) {
      expect(s.kmPerL, inInclusiveRange(12, 17.5));
    }
    expect(fills.last.date.isBefore(DateTime(2026, 12, 14)), isTrue);
  });
}
