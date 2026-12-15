import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/repositories/unlock_quota_repository.dart';

class UnlockQuotaCodec {
  static Map<String, Object?> toJson(UnlockQuota quota) => {
    'remaining': quota.remaining,
    'initialized': quota.initialized,
    'version': 1,
  };

  static UnlockQuota fromJson(Map<String, Object?> json) => UnlockQuota(
    remaining: json['remaining'] as int? ?? 0,
    initialized: json['initialized'] as bool? ?? false,
  );
}

/// Persists [UnlockQuota] as JSON under [key] in [SharedPreferencesAsync].
///
/// Read-modify-write goes through the same serialized queue as
/// [MemoryUnlockQuotaRepository] so concurrent [update] calls cannot drop a write.
class PrefsUnlockQuotaRepository implements UnlockQuotaRepository {
  PrefsUnlockQuotaRepository([SharedPreferencesAsync? prefs])
    : _prefs = prefs ?? SharedPreferencesAsync();

  static const key = 'tankful.ads.quota.v1';

  final SharedPreferencesAsync _prefs;
  Future<void> _chain = Future.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final done = _chain.then((_) => action());
    _chain = done.then((_) {}, onError: (_) {});
    return done;
  }

  Future<UnlockQuota> _read() async {
    final raw = await _prefs.getString(key);
    if (raw == null) {
      return const UnlockQuota(remaining: 0, initialized: false);
    }
    return UnlockQuotaCodec.fromJson(
      (jsonDecode(raw) as Map).cast<String, Object?>(),
    );
  }

  Future<void> _write(UnlockQuota quota) =>
      _prefs.setString(key, jsonEncode(UnlockQuotaCodec.toJson(quota)));

  @override
  Future<UnlockQuota> read() => _serialized(_read);

  @override
  Future<void> write(UnlockQuota quota) => _serialized(() => _write(quota));

  @override
  Future<UnlockQuota> update(
    UnlockQuota Function(UnlockQuota current) transform,
  ) => _serialized(() async {
    final next = transform(await _read());
    await _write(next);
    return next;
  });
}
