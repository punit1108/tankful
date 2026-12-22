import 'package:http/http.dart' as http;
import 'package:tankful/sync/backup_auth.dart';
import 'package:tankful/sync/backup_remote.dart';

/// A pretend Google account.
class FakeAuth implements BackupAuth {
  FakeAuth({this.available = true, this.silentEmail});

  bool available;
  String? silentEmail;
  bool cancel = false;
  int discarded = 0;
  bool signedOut = false;
  bool accountDeleted = false;
  String? _email;

  @override
  bool get isAvailable => available;
  @override
  String? get email => _email;
  String? lastEmailHint;

  @override
  Future<String?> restoreSession({String? emailHint}) async {
    lastEmailHint = emailHint;
    return _email = silentEmail;
  }
  @override
  Future<String> signIn() async {
    if (cancel) throw const BackupAuthException('Sign-in canceled.', canceled: true);
    return _email = 'driver@example.com';
  }

  @override
  Future<Map<String, String>?> authHeaders() async =>
      _email == null ? null : {'Authorization': 'Bearer token'};
  @override
  Future<void> discardToken(Map<String, String> headers) async => discarded++;
  @override
  Future<void> signOut() async {
    signedOut = true;
    _email = null;
  }

  @override
  Future<void> deleteAccount() async {
    accountDeleted = true;
    await signOut();
  }
}

/// An in-memory "Google Drive" that two phones can share.
class FakeRemote implements BackupRemote {
  String? current;
  final copies = <String, String>{};
  bool offline = false;
  int unauthorizedTimes = 0;
  int writes = 0;

  void _check() {
    if (offline) throw http.ClientException('No network');
    if (unauthorizedTimes > 0) {
      unauthorizedTimes--;
      throw const BackupUnauthorized();
    }
  }

  @override
  Future<String?> readCurrent() async {
    _check();
    return current;
  }

  @override
  Future<void> writeCurrent(String json) async {
    _check();
    writes++;
    current = json;
  }

  @override
  Future<List<BackupCopy>> listCopies() async {
    _check();
    final days = copies.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final d in days) BackupCopy(id: d, day: d)];
  }

  @override
  Future<void> writeCopy(String day, String json) async {
    _check();
    copies[day] = json;
  }

  @override
  Future<String> readCopy(BackupCopy copy) async => copies[copy.id]!;

  @override
  Future<void> deleteCopy(BackupCopy copy) async => copies.remove(copy.id);

  @override
  Future<void> deleteAll() async {
    _check();
    current = null;
    copies.clear();
  }
}

