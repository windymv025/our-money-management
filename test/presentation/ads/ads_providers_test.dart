import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ads_state_store.dart';
import 'package:our_money/domain/ads/ads_eligibility.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:our_money/services/impl/ads/no_ads_service.dart';
import 'package:our_money/services/impl/plan/free_household_plan.dart';

import '../../support/fake_ads_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_error_reporter.dart';
import '../../support/fake_feature_flags.dart';

/// A value that streams to each new listener first, then every change.
class _Feed<T> {
  late T _value;
  final StreamController<T> _changes = StreamController.broadcast();

  Stream<T> get stream async* {
    yield _value;
    yield* _changes.stream;
  }

  void add(T value) {
    _value = value;
    _changes.add(value);
  }

  Future<void> close() => _changes.close();
}

/// The inputs of the gate, driven by the test.
class _Harness {
  new({
    bool adsOn = true,
    bool isWeb = false,
    bool locked = false,
    int policyVersion = 1,
    Stream<NutritionSettings>? nutrition,
    Map<String, String> moreFlags = const {},
    Stream<HouseholdPlanTier>? planStream,
  }) {
    flags = FakeFeatureFlags(
      initial: _flags(adsEnabled: adsOn, more: moreFlags),
    );
    plan.add(HouseholdPlanTier.free);
    consent.add(acceptedConsent(policy: PolicyInfo(version: policyVersion)));
    container =
        ProviderContainer(
            overrides: [
              featureFlagsProvider.overrideWithValue(flags),
              isWebProvider.overrideWithValue(isWeb),
              updateRequiredProvider.overrideWithValue(locked),
              householdPlanProvider.overrideWith(
                (ref) => planStream ?? plan.stream,
              ),
              consentStateProvider.overrideWith((ref) => consent.stream),
              isOnlineProvider.overrideWith((ref) => Stream.value(true)),
              currentHouseholdIdProvider.overrideWithValue(
                const AsyncData('h1'),
              ),
              webAdsCheckProvider.overrideWithValue(check),
              if (nutrition != null)
                nutritionSettingsProvider.overrideWith((ref) => nutrition),
              errorReporterProvider.overrideWithValue(reporter),
              adsServiceProvider.overrideWithValue(ads),
            ],
          )
          ..listen(adsConfigProvider, (_, _) {})
          ..listen(adsEligibilityProvider, (_, _) {});
  }

  late final FakeFeatureFlags flags;
  late final ProviderContainer container;
  final _Feed<HouseholdPlanTier> plan = _Feed();
  final _Feed<ConsentState> consent = _Feed();
  final RecordingErrorReporter reporter = RecordingErrorReporter();
  final FakeAdsService ads = FakeAdsService();
  final FakeWebAdsCheck check = FakeWebAdsCheck();

  /// Lets the streams of the inputs deliver their first values.
  Future<void> settle() async {
    for (var i = 0; i < 3; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<AdsDecision> decision() =>
      settle().then((_) => container.read(adsEligibilityProvider));

  Future<void> close() async {
    container.dispose();
    await plan.close();
    await consent.close();
  }
}

const Map<String, String> _wrong = {
  'ads_book_native_every_days': '999',
  'ads_banner_screens': 'x',
};

FeatureFlagValues _flags({
  bool adsEnabled = true,
  Map<String, String> more = const {},
}) => FeatureFlagValues.fromRaw({'ads_enabled': '$adsEnabled', ...more});

/// Free for the first listener, then nothing.
Stream<HouseholdPlanTier> _freeThenSilent() {
  var first = true;
  return Stream.multi((controller) {
    if (first) controller.add(HouseholdPlanTier.free);
    first = false;
  });
}

void main() {
  test('adsServiceProvider is NoAdsService by default and the state store '
      'is in memory', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(adsServiceProvider), isA<NoAdsService>());
    expect(container.read(adsStateStoreProvider), isA<MemoryAdsStateStore>());
  });

  group('adsConfigProvider', () {
    test('reads the settings of Remote Config', () async {
      final harness = _Harness();
      addTearDown(harness.close);

      await harness.settle();

      expect(harness.container.read(adsConfigProvider).enabled, isTrue);
      expect(harness.container.read(adsConfigProvider).bookNativeEveryDays, 8);
      expect(harness.reporter.recorded, isEmpty);
    });

    test('wrong values give the defaults and one report without content, '
        'even when read again', () async {
      final harness = _Harness();
      addTearDown(harness.close);
      harness.flags.emit(_flags(more: _wrong));
      await harness.settle();

      final config = harness.container.read(adsConfigProvider);
      expect(config.bookNativeEveryDays, 8);
      expect(config.invalidKeys, {
        'ads_book_native_every_days',
        'ads_banner_screens',
      });
      // The same wrong values fetched again are not reported again.
      harness.flags.emit(_flags(more: _wrong));
      await harness.settle();
      harness.container.read(adsConfigProvider);

      expect(harness.reporter.recorded, hasLength(1));
      final report = harness.reporter.recorded.single;
      expect(report.error, isA<InvalidRemoteConfigError>());
      expect(report.reason, invalidAdsConfigReason);
      expect(
        report.error.toString(),
        isNot(contains('999')),
        reason: 'the value is never reported',
      );
    });
  });

  group('adsConfigProvider and ads_enabled', () {
    test('a bad ads_enabled is left to the Remote Config report', () async {
      final harness = _Harness();
      addTearDown(harness.close);
      await harness.settle();

      harness.flags.emit(
        FeatureFlagValues.fromRaw(const {'ads_enabled': 'yes'}),
      );
      await harness.settle();

      expect(harness.container.read(adsConfigProvider).enabled, isFalse);
      expect(harness.reporter.recorded, isEmpty);

      harness.flags.emit(
        FeatureFlagValues.fromRaw(const {
          'ads_enabled': 'yes',
          'ads_native_dismiss_hours': '0',
        }),
      );
      await harness.settle();

      expect(harness.reporter.recorded, hasLength(1));
      expect(
        (harness.reporter.recorded.single.error as InvalidRemoteConfigError)
            .keys,
        ['ads_native_dismiss_hours'],
      );
    });
  });

  group('adsEligibilityProvider', () {
    test('allows ads for a consenting Free household on mobile', () async {
      final harness = _Harness();
      addTearDown(harness.close);

      expect(await harness.decision(), const AdsAllowed());
    });

    test('blocks while ads_enabled is off (the default)', () async {
      final harness = _Harness(adsOn: false);
      addTearDown(harness.close);

      expect(
        await harness.decision(),
        const AdsBlocked(AdsBlockReason.disabled),
      );
    });

    test('blocks while the plan loads, and when it fails to load', () async {
      final loading = _Harness(
        planStream: StreamController<HouseholdPlanTier>().stream,
      );
      addTearDown(loading.close);
      final failing = _Harness(
        planStream: Stream<HouseholdPlanTier>.error(StateError('plan')),
      );
      addTearDown(failing.close);

      expect(
        await loading.decision(),
        const AdsBlocked(AdsBlockReason.paidPlan),
      );
      expect(
        await failing.decision(),
        const AdsBlocked(AdsBlockReason.paidPlan),
      );
    });

    test('a plan that reloads is not Free, though the last one was', () async {
      final harness = _Harness(planStream: _freeThenSilent());
      addTearDown(harness.close);
      expect(await harness.decision(), const AdsAllowed());

      harness.container.invalidate(householdPlanProvider);
      expect(
        harness.container.read(adsEligibilityProvider),
        const AdsBlocked(AdsBlockReason.paidPlan),
      );
    });

    test('blocks on web', () async {
      final harness = _Harness(isWeb: true);
      addTearDown(harness.close);

      expect(await harness.decision(), const AdsBlocked(AdsBlockReason.web));
    });

    group('with web ads on', () {
      Future<AdsDecision> decide({
        int policyVersion = 2,
        Stream<NutritionSettings>? nutrition,
        bool confirmed = true,
      }) {
        final harness = _Harness(
          isWeb: true,
          policyVersion: policyVersion,
          moreFlags: const {'ads_web_enabled': 'true'},
          nutrition: nutrition,
        );
        harness.check.clear = confirmed;
        addTearDown(harness.close);
        return harness.decision();
      }

      Stream<NutritionSettings> meals({required bool enabled}) => Stream.value(
        NutritionSettings(editedAt: DateTime.utc(2026), enabled: enabled),
      );

      test('allows ads after consent to the terms that name them', () async {
        expect(
          await decide(nutrition: meals(enabled: false)),
          const AdsAllowed(),
        );
      });

      test('blocks until the server confirms, whatever the device '
          'remembers', () async {
        expect(
          await decide(nutrition: meals(enabled: false), confirmed: false),
          const AdsBlocked(AdsBlockReason.unconfirmed),
        );
      });

      test('a consent to earlier terms does not count', () async {
        expect(
          await decide(policyVersion: 1, nutrition: meals(enabled: false)),
          const AdsBlocked(AdsBlockReason.noConsent),
        );
      });

      test('blocks with Ăn uống on, not known yet or failed', () async {
        for (final nutrition in [
          meals(enabled: true),
          const Stream<NutritionSettings>.empty(),
          Stream<NutritionSettings>.error(StateError('no access')),
        ]) {
          expect(
            await decide(nutrition: nutrition),
            const AdsBlocked(AdsBlockReason.healthData),
          );
        }
      });
    });

    test('blocks while the update screen shows', () async {
      final harness = _Harness(locked: true);
      addTearDown(harness.close);

      expect(await harness.decision(), const AdsBlocked(AdsBlockReason.locked));
    });

    test('blocks without the core consent', () async {
      final harness = _Harness();
      addTearDown(harness.close);
      await harness.decision();

      harness.consent.add(noConsent());

      expect(
        await harness.decision(),
        const AdsBlocked(AdsBlockReason.noConsent),
      );
    });

    test('is evaluated again at once when the plan or the setting '
        'changes', () async {
      final harness = _Harness();
      addTearDown(harness.close);
      await harness.settle();
      final seen = <AdsDecision>[];
      harness.container.listen(
        adsEligibilityProvider,
        (_, next) => seen.add(next),
        fireImmediately: true,
      );
      await harness.settle();

      harness.plan.add(HouseholdPlanTier.paid);
      await harness.settle();
      harness.plan.add(HouseholdPlanTier.free);
      await harness.settle();
      harness.flags.emit(_flags(adsEnabled: false));
      await harness.settle();

      expect(seen, [
        const AdsAllowed(),
        const AdsBlocked(AdsBlockReason.paidPlan),
        const AdsAllowed(),
        const AdsBlocked(AdsBlockReason.disabled),
      ]);
    });
  });

  group('adsLifecycleProvider', () {
    test('starts the SDK once, the first time the gate allows ads', () async {
      final harness = _Harness();
      addTearDown(harness.close);

      harness.container.listen(adsLifecycleProvider, (_, _) {});
      await harness.settle();

      expect(harness.ads.initializeCalls, hasLength(1));
      expect(harness.ads.initializeCalls.single.options.extras, {'npa': '1'});
      expect(harness.ads.disposeCalls, 0);
    });

    test('never starts the SDK while the gate blocks ads', () async {
      final harness = _Harness(adsOn: false);
      addTearDown(harness.close);

      harness.container.listen(adsLifecycleProvider, (_, _) {});
      await harness.settle();

      expect(harness.ads.initializeCalls, isEmpty);
      expect(harness.ads.disposeCalls, 0);
    });

    test('releases the loaded ads when the gate goes from allowed to '
        'blocked', () async {
      final harness = _Harness();
      addTearDown(harness.close);
      harness.container.listen(adsLifecycleProvider, (_, _) {});
      await harness.settle();

      harness.plan.add(HouseholdPlanTier.paid);
      await harness.settle();

      expect(harness.ads.disposeCalls, 1);

      harness.plan.add(HouseholdPlanTier.free);
      await harness.settle();

      expect(harness.ads.initializeCalls, hasLength(2));
      expect(harness.ads.disposeCalls, 1);
    });
  });

  test('the Free plan reader answers Free, the plan of P1 and P2', () async {
    expect(
      await const FreeHouseholdPlanReader().watch('h1').first,
      HouseholdPlanTier.free,
    );
  });
}
