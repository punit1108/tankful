import 'dart:convert';

import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

/// One dated safety copy of the backup (a restore point).
class BackupCopy {
  const BackupCopy({required this.id, required this.day});

  final String id;

  /// The calendar day it was taken, "2026-12-14".
  final String day;
}

/// Where backups live. An interface so the sync logic can be tested with an
/// in-memory fake.
abstract interface class BackupRemote {
  /// The current backup, or null if there is none yet.
  Future<String?> readCurrent();
  Future<void> writeCurrent(String json);

  /// Dated copies, newest first.
  Future<List<BackupCopy>> listCopies();
  Future<void> writeCopy(String day, String json);
  Future<String> readCopy(BackupCopy copy);
  Future<void> deleteCopy(BackupCopy copy);

  /// Deletes the current backup and every dated copy.
  Future<void> deleteAll();
}

/// Thrown when the remote rejects our credentials (HTTP 401).
class BackupUnauthorized implements Exception {
  const BackupUnauthorized();
}

/// Backups in the user's Google Drive "application data" folder: a hidden
/// folder only Tankful can see. It survives uninstalling the app; it goes
/// away only if the user removes Tankful from their Drive.
class DriveBackupRemote implements BackupRemote {
  DriveBackupRemote(this._headers, {http.Client? httpClient}) : _http = httpClient ?? http.Client();

  /// Supplies fresh authorization headers for each request batch.
  final Future<Map<String, String>?> Function() _headers;
  final http.Client _http;

  static const currentName = 'tankful-backup.json';
  static const _copyPrefix = 'tankful-backup-';
  static const _space = 'appDataFolder';

  Future<drive.DriveApi> _api() async {
    final headers = await _headers();
    if (headers == null) throw const BackupUnauthorized();
    return drive.DriveApi(_AuthClient(_http, headers));
  }

  Future<T> _call<T>(Future<T> Function(drive.DriveApi api) body) async {
    try {
      return await body(await _api());
    } on drive.DetailedApiRequestError catch (e) {
      // 403 also covers rate limits and a full Drive, so only 401 means
      // "sign in again".
      if (e.status == 401) throw const BackupUnauthorized();
      rethrow;
    }
  }

  Future<drive.File?> _find(drive.DriveApi api, String name) async {
    final list = await api.files.list(
      spaces: _space,
      q: "name = '$name'",
      $fields: 'files(id,name,modifiedTime)',
      pageSize: 10,
    );
    return list.files?.firstOrNull;
  }

  Future<String> _download(drive.DriveApi api, String id) async {
    final media = await api.files.get(id, downloadOptions: drive.DownloadOptions.fullMedia)
        as drive.Media;
    return utf8.decode(await media.stream.expand((chunk) => chunk).toList());
  }

  drive.Media _media(String json) {
    final bytes = utf8.encode(json);
    return drive.Media(Stream.value(bytes), bytes.length, contentType: 'application/json');
  }

  @override
  Future<String?> readCurrent() => _call((api) async {
        final file = await _find(api, currentName);
        return file?.id == null ? null : _download(api, file!.id!);
      });

  @override
  Future<void> writeCurrent(String json) => _call((api) async {
        final existing = await _find(api, currentName);
        if (existing?.id != null) {
          await api.files.update(drive.File(), existing!.id!, uploadMedia: _media(json));
        } else {
          await api.files.create(
            drive.File(name: currentName, parents: [_space], mimeType: 'application/json'),
            uploadMedia: _media(json),
          );
        }
      });

  @override
  Future<List<BackupCopy>> listCopies() => _call((api) async {
        final list = await api.files.list(
          spaces: _space,
          q: "name contains '$_copyPrefix'",
          $fields: 'files(id,name)',
          orderBy: 'name desc',
          pageSize: 100,
        );
        final copies = <BackupCopy>[];
        for (final f in list.files ?? const <drive.File>[]) {
          final m = RegExp(r'^tankful-backup-(\d{4}-\d{2}-\d{2})\.json$').firstMatch(f.name ?? '');
          if (m != null && f.id != null) copies.add(BackupCopy(id: f.id!, day: m.group(1)!));
        }
        copies.sort((a, b) => b.day.compareTo(a.day));
        return copies;
      });

  @override
  Future<void> writeCopy(String day, String json) => _call((api) async {
        final name = '$_copyPrefix$day.json';
        final existing = await _find(api, name);
        if (existing?.id != null) {
          await api.files.update(drive.File(), existing!.id!, uploadMedia: _media(json));
        } else {
          await api.files.create(
            drive.File(name: name, parents: [_space], mimeType: 'application/json'),
            uploadMedia: _media(json),
          );
        }
      });

  @override
  Future<String> readCopy(BackupCopy copy) => _call((api) => _download(api, copy.id));

  @override
  Future<void> deleteCopy(BackupCopy copy) => _call((api) => api.files.delete(copy.id));

  @override
  Future<void> deleteAll() => _call((api) async {
        String? pageToken;
        do {
          final list = await api.files.list(
            spaces: _space,
            $fields: 'nextPageToken,files(id,name)',
            pageSize: 100,
            pageToken: pageToken,
          );
          for (final file in list.files ?? const <drive.File>[]) {
            final name = file.name ?? '';
            final ours = name == currentName ||
                RegExp(r'^tankful-backup-\d{4}-\d{2}-\d{2}\.json$').hasMatch(name);
            if (ours && file.id != null) await api.files.delete(file.id!);
          }
          pageToken = list.nextPageToken;
        } while (pageToken != null);
      });
}

/// Adds the Google authorization headers to every request.
class _AuthClient extends http.BaseClient {
  _AuthClient(this._inner, this._headers);

  final http.Client _inner;
  final Map<String, String> _headers;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }
}
