import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:tankful/data/ads/repositories/prefs_unlock_quota_repository.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('codec round-trips remaining and initialized', () {
    const quota = UnlockQuota(remaining: 4, initialized: true);
    final json = UnlockQuotaCodec.toJson(quota);
    final back = UnlockQuotaCodec.fromJson(json);
    expect(back.remaining, 4);
    expect(back.initialized, isTrue);
    expect(json['version'], 1);
  });

  test('codec defaults missing fields', () {
    final quota = UnlockQuotaCodec.fromJson(const {});
    expect(quota.remaining, 0);
    expect(quota.initialized, isFalse);
  });

  test('read is empty until written', () async {
    final repo = PrefsUnlockQuotaRepository();
    final quota = await repo.read();
    expect(quota.remaining, 0);
    expect(quota.initialized, isFalse);
  });

  test('write then read through prefs', () async {
    final repo = PrefsUnlockQuotaRepository();
    await repo.write(const UnlockQuota(remaining: 5, initialized: true));
    final quota = await repo.read();
    expect(quota.remaining, 5);
    expect(quota.initialized, isTrue);
  });

  test('update applies transform and a new instance sees it', () async {
    final repo = PrefsUnlockQuotaRepository();
    final next = await repo.update(
      (current) => current.copyWith(remaining: 2, initialized: true),
    );
    expect(next.remaining, 2);

    final again = PrefsUnlockQuotaRepository();
    final stored = await again.read();
    expect(stored.remaining, 2);
    expect(stored.initialized, isTrue);
  });

  test('concurrent updates do not drop increments', () async {
    final repo = PrefsUnlockQuotaRepository();
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    await Future.wait([
      for (var i = 0; i < 20; i++)
        repo.update(
          (current) => current.copyWith(remaining: current.remaining + 1),
        ),
    ]);
    expect((await repo.read()).remaining, 20);
  });
}
