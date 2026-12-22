import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:http/http.dart' as http;

import '../data/firebase/tankful_telemetry.dart';
import '../services/fuel_store.dart';
import '../state/app_state.dart';
import 'backup_auth.dart';
import 'backup_remote.dart';
import 'snapshot.dart';

enum BackupStatus {
  /// This build has no Google client IDs, or the platform isn't supported.
  unavailable,
  off,
  signingIn,
  syncing,
  upToDate,

  /// No connection right now; will retry on the next change, resume or tap.
  offline,

  /// Was on, but Google access needs confirming again.
  needsSignIn,
  error,
}

/// Keeps the phone's log and the Google Drive copy in step.
///
/// Every sync downloads the Drive copy first, merges it with the phone's log
/// ([Snapshot.merge]) and only then uploads. So a fresh install restores
/// instead of overwriting, and two phones on one account converge. The phone
/// stays the working copy: everything works offline.
///
/// The first sync of each day also keeps a dated copy in Drive, and the last
/// [keepCopies] of those serve as restore points.
class BackupService extends ChangeNotifier {
  BackupService({
    required this.state,
    required this.store,
    required this.auth,
    BackupRemote? remote,
    this.debounce = const Duration(seconds: 3),
    this.keepCopies = 7,
    this.listenToLifecycle = true,
    DateTime Function()? clock,
  })  : remote = remote ?? DriveBackupRemote(auth.authHeaders),
        clock = clock ?? DateTime.now;

  final AppState state;
  final FuelStore store;
  final BackupAuth auth;
  final BackupRemote remote;
  final Duration debounce;
  final int keepCopies;
  final bool listenToLifecycle;
  final DateTime Function() clock;

  BackupStatus _status = BackupStatus.off;
  String? _email;
  DateTime? _lastSyncAt;
  String? _message;
  bool _enabled = false;
  String? _lastCopyDay;

  Timer? _pending;
  Future<void>? _running;
  bool _again = false;
  bool _deleting = false;
  AppLifecycleListener? _lifecycle;

  BackupStatus get status => _status;
  String? get email => _email;
  DateTime? get lastSyncAt => _lastSyncAt;

  /// A short explanation for the user when something needs attention.
  String? get message => _message;
  bool get enabled => _enabled;
  bool get isAvailable => auth.isAvailable;
  bool get isBusy => _status == BackupStatus.signingIn || _status == BackupStatus.syncing;

  Future<void> init() async {
    final saved = await store.loadBackupState();
    _enabled = saved['enabled'] == true;
    _email = saved['email'] as String?;
    _lastSyncAt = DateTime.tryParse(saved['lastSyncAt'] as String? ?? '');
    _lastCopyDay = saved['lastCopyDay'] as String?;
    state.onLocalChange = _onLocalChange;

    if (!auth.isAvailable) return _set(BackupStatus.unavailable);
    if (!_enabled) return _set(BackupStatus.off);
    if (listenToLifecycle) {
      _lifecycle = AppLifecycleListener(onResume: () {
        final last = _lastSyncAt;
        if (last == null || clock().difference(last) > const Duration(minutes: 1)) sync();
      });
    }
    // Silent: never shows a sign-in screen on launch.
    final email = await auth.restoreSession(emailHint: _email);
    if (email == null) {
      return _set(BackupStatus.needsSignIn, 'Sign in again to keep backing up.');
    }
    _email = email;
    unawaited(sync());
  }

  /// Signs in and turns backup on. On a fresh install this is also "restore":
  /// the first sync merges the Drive copy into the empty phone.
  Future<bool> connect() async {
    _set(BackupStatus.signingIn);
    final platform = defaultTargetPlatform.name;
    try {
      _email = await auth.signIn();
    } on BackupAuthException catch (e) {
      if (e.canceled) {
        unawaited(TankfulTelemetry.backupSignInCanceled(platform: platform));
      }
      _set(_enabled ? BackupStatus.needsSignIn : BackupStatus.off, e.canceled ? null : e.message);
      return false;
    }
    unawaited(TankfulTelemetry.backupSignInSuccess(platform: platform));
    if (state.isDemoOnly) await state.discardDemoData();
    _enabled = true;
    if (listenToLifecycle) {
      _lifecycle ??= AppLifecycleListener(onResume: () => sync());
    }
    await _persist();
    await sync();
    return _status == BackupStatus.upToDate;
  }

  /// Turns backup off and revokes Drive access. The copy in Drive stays, so
  /// turning it back on (on this or another phone) restores and merges.
  Future<void> disconnect() async {
    _pending?.cancel();
    await auth.signOut();
    _enabled = false;
    _email = null;
    await _persist();
    _set(BackupStatus.off);
  }

  /// Deletes the Tankful account and the Drive backup.
  ///
  /// The fill-up log on this phone stays. If backup is off, this signs in
  /// first so the Drive copy can be removed. Returns true when the account
  /// and the Drive backup are gone.
  Future<bool> deleteAccount() async {
    if (!auth.isAvailable || _deleting) return false;
    _deleting = true;
    final wasEnabled = _enabled;
    final previous = _status;
    _pending?.cancel();
    _set(BackupStatus.signingIn);
    try {
      final running = _running;
      if (running != null) await running;
      if (auth.email == null) _email = await auth.signIn();
      await remote.deleteAll();
      await auth.deleteAccount();
      _enabled = false;
      _email = null;
      _lastSyncAt = null;
      _lastCopyDay = null;
      await _persist();
      _set(BackupStatus.off);
      return true;
    } on BackupAuthException catch (e) {
      if (!wasEnabled) {
        await auth.signOut();
        _email = null;
        _set(BackupStatus.off, e.canceled ? null : e.message);
      } else {
        _set(previous == BackupStatus.signingIn ? BackupStatus.needsSignIn : previous,
            e.canceled ? null : e.message);
      }
      return false;
    } on BackupUnauthorized {
      _set(
        wasEnabled ? BackupStatus.needsSignIn : BackupStatus.off,
        'Sign in again to delete your account and the Drive backup.',
      );
      return false;
    } on http.ClientException {
      _restoreAfterFailedDelete(wasEnabled, previous, offline: true);
      return false;
    } on TimeoutException {
      _restoreAfterFailedDelete(wasEnabled, previous, offline: true);
      return false;
    } catch (e) {
      _restoreAfterFailedDelete(wasEnabled, previous, message: 'Could not delete the account: $e');
      return false;
    } finally {
      _deleting = false;
    }
  }

  void _restoreAfterFailedDelete(
    bool wasEnabled,
    BackupStatus previous, {
    bool offline = false,
    String? message,
  }) {
    if (!wasEnabled) {
      unawaited(auth.signOut());
      _email = null;
      _set(
        BackupStatus.off,
        offline ? 'Connect to the internet to delete your account and the Drive backup.' : message,
      );
      return;
    }
    if (offline) {
      _set(BackupStatus.offline);
      return;
    }
    _set(previous == BackupStatus.signingIn ? BackupStatus.error : previous, message);
  }

  void _onLocalChange() {
    if (_deleting || !_enabled || _status == BackupStatus.needsSignIn) return;
    _pending?.cancel();
    _pending = Timer(debounce, sync);
  }

  /// Syncs now. Calls made while a sync runs are folded into one more pass.
  Future<void> sync() {
    if (_deleting || !_enabled) return Future.value();
    _pending?.cancel();
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    return _running = _syncOnce().whenComplete(() {
      _running = null;
      if (_again) {
        _again = false;
        unawaited(sync());
      }
    });
  }

  Future<void> _syncOnce({bool retried = false}) async {
    _set(BackupStatus.syncing);
    try {
      final remoteJson = await remote.readCurrent();
      // An unreadable Drive copy throws here, before anything is uploaded,
      // so it is never overwritten.
      final cloud = remoteJson == null ? null : Snapshot.decode(remoteJson);

      // Taken after the download, with no await before applying, so edits
      // made while downloading are part of the merge.
      final local = state.toSnapshot();
      final merged =
          cloud == null ? local : Snapshot.merge(local.withoutUnusedPlaceholder(cloud), cloud);
      if (!merged.sameContentAs(local)) await state.applySnapshot(merged);
      if (cloud == null || !merged.sameContentAs(cloud)) {
        await remote.writeCurrent(merged.encode());
      }
      await _keepDailyCopy(merged);

      _lastSyncAt = clock();
      await _persist();
      _set(BackupStatus.upToDate);
    } on BackupUnauthorized {
      if (!retried) {
        final headers = await auth.authHeaders();
        if (headers != null) {
          await auth.discardToken(headers);
          return _syncOnce(retried: true);
        }
      }
      _set(BackupStatus.needsSignIn, 'Google access expired. Sign in again to keep backing up.');
    } on FormatException catch (e) {
      _set(
        BackupStatus.error,
        "The backup in your Google Drive couldn't be read, so it was left untouched. (${e.message})",
      );
    } on http.ClientException {
      _set(BackupStatus.offline);
    } on TimeoutException {
      _set(BackupStatus.offline);
    } catch (e) {
      _set(BackupStatus.error, 'Backup failed: $e');
    }
  }

  Future<void> _keepDailyCopy(Snapshot merged) async {
    final day = _day(clock());
    if (_lastCopyDay == day) return;
    await remote.writeCopy(day, merged.encode());
    final copies = await remote.listCopies();
    for (final old in copies.skip(keepCopies)) {
      await remote.deleteCopy(old);
    }
    _lastCopyDay = day;
  }

  /// Dated copies in Drive, newest first.
  Future<List<BackupCopy>> restorePoints() => remote.listCopies();

  /// Rolls the log back to a dated copy, on this phone and in Drive.
  Future<void> restoreFrom(BackupCopy copy) async {
    final snapshot = Snapshot.decode(await remote.readCopy(copy));
    await state.restoreSnapshot(snapshot);
    await sync();
  }

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _persist() => store.saveBackupState({
        'enabled': _enabled,
        if (_email != null) 'email': _email,
        if (_lastSyncAt != null) 'lastSyncAt': _lastSyncAt!.toIso8601String(),
        if (_lastCopyDay != null) 'lastCopyDay': _lastCopyDay,
      });

  void _set(BackupStatus status, [String? message]) {
    _status = status;
    _message = message;
    notifyListeners();
  }

  @override
  void dispose() {
    _pending?.cancel();
    _lifecycle?.dispose();
    if (state.onLocalChange == _onLocalChange) state.onLocalChange = null;
    super.dispose();
  }
}
