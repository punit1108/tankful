import '../entities/ads_entities.dart';

abstract interface class UnlockQuotaRepository {
  Future<UnlockQuota> read();
  Future<void> write(UnlockQuota quota);

  /// Applies [transform] to the stored quota and persists the result.
  /// Implementations must run the read-modify-write inside one critical section
  /// so concurrent callers cannot lose updates.
  Future<UnlockQuota> update(UnlockQuota Function(UnlockQuota current) transform);
}
