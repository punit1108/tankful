import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/repositories/unlock_quota_repository.dart';

class MemoryUnlockQuotaRepository implements UnlockQuotaRepository {
  UnlockQuota _quota = const UnlockQuota(remaining: 0, initialized: false);
  Future<void> _chain = Future.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final done = _chain.then((_) => action());
    _chain = done.then((_) {}, onError: (_) {});
    return done;
  }

  @override
  Future<UnlockQuota> read() => _serialized(() async => _quota);

  @override
  Future<void> write(UnlockQuota quota) => _serialized(() async {
    _quota = quota;
  });

  @override
  Future<UnlockQuota> update(
    UnlockQuota Function(UnlockQuota current) transform,
  ) => _serialized(() async {
    final next = transform(_quota);
    _quota = next;
    return next;
  });
}
