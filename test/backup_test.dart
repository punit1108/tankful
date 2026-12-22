import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tankful/logic/mileage.dart';
import 'package:tankful/models/fill_up.dart';
import 'package:tankful/models/settings.dart';
import 'package:tankful/models/vehicle.dart';
import 'package:tankful/services/fuel_store.dart';
import 'package:tankful/services/widget_sync.dart';
import 'package:tankful/state/app_state.dart';
import 'package:tankful/sync/backup_remote.dart';
import 'package:tankful/sync/backup_service.dart';
import 'package:tankful/sync/snapshot.dart';

import 'fakes.dart';

class _NoSync extends WidgetSync {
  @override
  Future<void> push(MileageReport report, AppSettings settings, Vehicle vehicle) async {}
}

class Phone {
  Phone(this.remote, {DateTime Function()? clock, String? silentEmail})
      : store = MemoryFuelStore(),
        auth = FakeAuth(silentEmail: silentEmail),
        clock = clock ?? DateTime.now;

  final FakeRemote remote;
  final MemoryFuelStore store;
  final FakeAuth auth;
  final DateTime Function() clock;
  late final AppState state;
  late final BackupService backup;

  Future<Phone> start() async {
    state = AppState(store: store, widgetSync: _NoSync(), clock: clock);
    await state.load();
    backup = BackupService(
      state: state,
      store: store,
      auth: auth,
      remote: remote,
      debounce: const Duration(milliseconds: 5),
      listenToLifecycle: false,
      clock: clock,
    );
    await backup.init();
    return this;
  }

  Future<void> log(String id, double odo, double litres, {DateTime? date}) => state.upsert(FillUp(
        id: id,
        vehicleId: state.activeVehicle.id,
        date: date ?? DateTime(2026, 1, 1).add(Duration(days: odo ~/ 100)),
        odometerKm: odo,
        volumeL: litres,
      ));
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 60));

void main() {
  test('turning backup on uploads the log', () async {
    final drive = FakeRemote();
    final phone = await Phone(drive).start();
    await phone.log('a', 0, 40);
    await phone.log('b', 600, 40);

    expect(await phone.backup.connect(), isTrue);
    expect(phone.backup.status, BackupStatus.upToDate);
    expect(phone.backup.email, 'driver@example.com');
    expect(Snapshot.decode(drive.current!).fillUps, hasLength(2));
    expect(drive.copies, hasLength(1), reason: 'a dated restore point for today');
  });

  test('reinstall: signing in on a fresh install restores everything, no duplicate car', () async {
    final drive = FakeRemote();
    final old = await Phone(drive).start();
    await old.log('a', 0, 40);
    await old.log('b', 600, 40);
    await old.backup.connect();

    final fresh = await Phone(drive).start(); // uninstall + reinstall
    expect(fresh.state.hasAnyFillUps, isFalse);
    await fresh.backup.connect();

    expect(fresh.state.allFillUps, hasLength(2));
    expect(fresh.state.vehicles, hasLength(1), reason: 'empty placeholder car dropped');
    expect(fresh.state.report.latest!.kmPerL, closeTo(15, 1e-9));
  });

  test('changes upload automatically after a short pause', () async {
    final drive = FakeRemote();
    final phone = await Phone(drive).start();
    await phone.backup.connect();
    await phone.log('a', 0, 40);
    await settle();
    expect(Snapshot.decode(drive.current!).fillUps.map((f) => f.id), ['a']);

    await phone.state.delete('a');
    await settle();
    final cloud = Snapshot.decode(drive.current!);
    expect(cloud.fillUps, isEmpty);
    expect(cloud.tombstones.keys, contains('a'));
  });

  test('offline: keeps working locally and catches up later', () async {
    final drive = FakeRemote();
    final phone = await Phone(drive).start();
    await phone.backup.connect();
    drive.offline = true;
    await phone.log('a', 0, 40);
    await settle();
    expect(phone.backup.status, BackupStatus.offline);
    expect(phone.state.allFillUps, hasLength(1));

    drive.offline = false;
    await phone.backup.sync();
    expect(phone.backup.status, BackupStatus.upToDate);
    expect(Snapshot.decode(drive.current!).fillUps, hasLength(1));
  });

  test('an unreadable Drive copy is never overwritten', () async {
    final drive = FakeRemote()..current = '{"broken":';
    final phone = await Phone(drive).start();
    await phone.log('a', 0, 40);
    await phone.backup.connect();
    expect(phone.backup.status, BackupStatus.error);
    expect(phone.backup.message, contains("couldn't be read"));
    expect(drive.current, '{"broken":');
    expect(drive.writes, 0);
  });

  test('an expired token is refreshed once, then sync continues', () async {
    final drive = FakeRemote();
    final phone = await Phone(drive).start();
    await phone.backup.connect();
    drive.unauthorizedTimes = 1;
    await phone.backup.sync();
    expect(phone.auth.discarded, 1);
    expect(phone.backup.status, BackupStatus.upToDate);

    drive.unauthorizedTimes = 2; // refresh doesn't help
    await phone.backup.sync();
    expect(phone.backup.status, BackupStatus.needsSignIn);
  });

  test('two phones on one account converge', () async {
    final drive = FakeRemote();
    final a = await Phone(drive).start();
    await a.log('a1', 0, 40);
    await a.backup.connect();

    final b = await Phone(drive).start();
    await b.backup.connect();
    await b.log('b1', 600, 40);
    await settle();

    await a.backup.sync();
    expect(a.state.allFillUps.map((f) => f.id).toSet(), {'a1', 'b1'});
    expect(b.state.allFillUps.map((f) => f.id).toSet(), {'a1', 'b1'});
  });

  test('keeps one dated copy per day, at most 7', () async {
    final drive = FakeRemote();
    var day = DateTime(2026, 12, 1, 9);
    final phone = await Phone(drive, clock: () => day).start();
    await phone.backup.connect();
    for (var i = 0; i < 9; i++) {
      day = day.add(const Duration(days: 1));
      await phone.log('f$i', i * 500.0, 30, date: day);
      await phone.backup.sync();
      await phone.backup.sync(); // a second sync the same day adds no copy
    }
    expect(drive.copies, hasLength(7));
    expect(drive.copies.keys, contains('2026-12-10'));
    expect(drive.copies.keys, isNot(contains('2026-12-03')));
  });

  test('restore point rolls back on the phone and in Drive', () async {
    final drive = FakeRemote();
    var day = DateTime(2026, 12, 1, 9);
    final phone = await Phone(drive, clock: () => day).start();
    await phone.log('keep', 0, 40, date: day);
    await phone.backup.connect(); // copy for Dec 1 includes "keep"

    day = DateTime(2026, 12, 2, 9);
    await phone.state.clearAll(); // oops
    await phone.backup.sync();
    expect(Snapshot.decode(drive.current!).fillUps, isEmpty);

    final points = await phone.backup.restorePoints();
    expect(points.map((p) => p.day), ['2026-12-02', '2026-12-01']);
    day = DateTime(2026, 12, 2, 10);
    await phone.backup.restoreFrom(points.last);
    expect(phone.state.allFillUps.map((f) => f.id), ['keep']);
    expect(Snapshot.decode(drive.current!).fillUps.map((f) => f.id), ['keep']);
  });

  test('demo data is discarded, not uploaded, when connecting', () async {
    final drive = FakeRemote();
    final phone = await Phone(drive).start();
    await phone.state.loadDemoData();
    await phone.backup.connect();
    final cloud = Snapshot.decode(drive.current!);
    expect(cloud.fillUps, isEmpty);
    expect(cloud.tombstones, isEmpty);
  });

  test('canceling sign-in leaves backup off, quietly', () async {
    final phone = await Phone(FakeRemote()).start();
    phone.auth.cancel = true;
    expect(await phone.backup.connect(), isFalse);
    expect(phone.backup.status, BackupStatus.off);
    expect(phone.backup.message, isNull);
  });

  test('state survives restarts; a lost Google session asks to sign in again', () async {
    final drive = FakeRemote();
    final phone = await Phone(drive).start();
    await phone.backup.connect();

    final again = BackupService(
      state: phone.state,
      store: phone.store,
      auth: FakeAuth(silentEmail: null),
      remote: drive,
      listenToLifecycle: false,
    );
    final relaunchAuth = again.auth as FakeAuth;
    await again.init();
    expect(again.enabled, isTrue);
    expect(again.status, BackupStatus.needsSignIn);
    expect(relaunchAuth.lastEmailHint, 'driver@example.com',
        reason: 'relaunch reconnects silently to the account backup was set up with');
  });

  test('builds without Google client IDs show backup as unavailable', () async {
    final phone = Phone(FakeRemote());
    phone.auth.available = false;
    await phone.start();
    expect(phone.backup.status, BackupStatus.unavailable);
  });

  test('deleting the account removes the Drive backup and keeps the phone log', () async {
    final drive = FakeRemote();
    final phone = await Phone(drive).start();
    await phone.log('a', 0, 40);
    await phone.backup.connect();
    expect(drive.current, isNotNull);
    expect(drive.copies, isNotEmpty);

    expect(await phone.backup.deleteAccount(), isTrue);
    expect(phone.auth.accountDeleted, isTrue);
    expect(phone.backup.status, BackupStatus.off);
    expect(phone.backup.email, isNull);
    expect(drive.current, isNull);
    expect(drive.copies, isEmpty);
    expect(phone.state.allFillUps, hasLength(1));
  });

  test('deleting the account while backup is off signs in, then removes the Drive copy', () async {
    final drive = FakeRemote();
    final phone = await Phone(drive).start();
    await phone.log('a', 0, 40);
    await phone.backup.connect();
    await phone.backup.disconnect();
    expect(drive.current, isNotNull);

    expect(await phone.backup.deleteAccount(), isTrue);
    expect(phone.auth.accountDeleted, isTrue);
    expect(drive.current, isNull);
    expect(phone.backup.status, BackupStatus.off);
  });

  test('a failed Drive delete leaves the account in place', () async {
    final drive = FakeRemote();
    final phone = await Phone(drive).start();
    await phone.backup.connect();
    drive.offline = true;

    expect(await phone.backup.deleteAccount(), isFalse);
    expect(phone.auth.accountDeleted, isFalse);
    expect(phone.backup.enabled, isTrue);
    expect(drive.current, isNotNull);
  });

  test('turning backup off revokes access and keeps the Drive copy', () async {
    final drive = FakeRemote();
    final phone = await Phone(drive).start();
    await phone.log('a', 0, 40);
    await phone.backup.connect();
    await phone.backup.disconnect();
    expect(phone.auth.signedOut, isTrue);
    expect(phone.backup.status, BackupStatus.off);
    expect(drive.current, isNotNull);
    await phone.log('b', 500, 40);
    await settle();
    expect(Snapshot.decode(drive.current!).fillUps, hasLength(1));
  });

  group('DriveBackupRemote (against a mocked Drive REST API)', () {
    test('uses the hidden app-data folder and the auth header', () async {
      final requests = <http.Request>[];
      String? stored;
      final mock = MockClient((req) async {
        requests.add(req);
        expect(req.headers['Authorization'], 'Bearer t');
        final path = req.url.path;
        if (req.method == 'GET' && path == '/drive/v3/files') {
          final files = stored == null
              ? []
              : [
                  {'id': 'f1', 'name': 'tankful-backup.json'},
                ];
          return http.Response(jsonEncode({'files': files}), 200,
              headers: {'content-type': 'application/json'});
        }
        if (req.method == 'POST' && path == '/upload/drive/v3/files') {
          stored = req.body;
          return http.Response(jsonEncode({'id': 'f1'}), 200,
              headers: {'content-type': 'application/json'});
        }
        if (req.method == 'PATCH' && path == '/upload/drive/v3/files/f1') {
          stored = req.body;
          return http.Response(jsonEncode({'id': 'f1'}), 200,
              headers: {'content-type': 'application/json'});
        }
        if (req.method == 'GET' && path == '/drive/v3/files/f1') {
          expect(req.url.queryParameters['alt'], 'media');
          // Real Drive returns the file's MIME type; the client requires it.
          return http.Response('{"format":"tankful-backup"}', 200,
              headers: {'content-type': 'application/json'});
        }
        return http.Response('unexpected ${req.method} $path', 500);
      });
      final remote = DriveBackupRemote(() async => {'Authorization': 'Bearer t'}, httpClient: mock);

      expect(await remote.readCurrent(), isNull);
      final list = requests.first.url.queryParameters;
      expect(list['spaces'], 'appDataFolder');
      expect(list['q'], "name = 'tankful-backup.json'");

      await remote.writeCurrent('{"format":"tankful-backup"}');
      expect(requests.last.method, 'POST');
      expect(stored, contains('"parents":["appDataFolder"]'));
      expect(stored, contains('"name":"tankful-backup.json"'));
      // The client library sends the file part base64-encoded (valid for
      // Drive's multipart upload).
      expect(stored, contains('Content-Transfer-Encoding: base64'));
      expect(stored, contains(base64.encode(utf8.encode('{"format":"tankful-backup"}'))));

      await remote.writeCurrent('{"format":"tankful-backup","v":2}');
      expect(requests.last.method, 'PATCH', reason: 'updates the existing file');

      expect(await remote.readCurrent(), '{"format":"tankful-backup"}');
    });

    test('deleteAll removes the current backup and dated copies', () async {
      final deleted = <String>[];
      final mock = MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/drive/v3/files') {
          return http.Response(
            jsonEncode({
              'files': [
                {'id': 'current', 'name': 'tankful-backup.json'},
                {'id': 'copy', 'name': 'tankful-backup-2026-12-01.json'},
                {'id': 'other', 'name': 'notes.txt'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.method == 'DELETE') {
          deleted.add(req.url.path.split('/').last);
          return http.Response('', 204);
        }
        return http.Response('unexpected ${req.method} ${req.url.path}', 500);
      });
      final remote = DriveBackupRemote(() async => {'Authorization': 'Bearer t'}, httpClient: mock);
      await remote.deleteAll();
      expect(deleted, ['current', 'copy']);
    });

    test('a 401 from Google becomes BackupUnauthorized', () async {
      final mock = MockClient((req) async => http.Response(
            jsonEncode({
              'error': {'code': 401, 'message': 'Invalid Credentials'},
            }),
            401,
            headers: {'content-type': 'application/json'},
          ));
      final remote = DriveBackupRemote(() async => {'Authorization': 'Bearer t'}, httpClient: mock);
      expect(remote.readCurrent(), throwsA(isA<BackupUnauthorized>()));
    });

    test('no Google session means unauthorized, without any request', () async {
      var calls = 0;
      final mock = MockClient((req) async {
        calls++;
        return http.Response('', 500);
      });
      final remote = DriveBackupRemote(() async => null, httpClient: mock);
      await expectLater(remote.readCurrent(), throwsA(isA<BackupUnauthorized>()));
      expect(calls, 0);
    });
  });
}
