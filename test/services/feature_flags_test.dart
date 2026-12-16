import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ads/ads_config.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/services/feature_flags.dart';

/// The raw strings of [featureFlagDefaults], as Remote Config gives them.
Map<String, String> _rawDefaults() => {
  for (final MapEntry(:key, :value) in featureFlagDefaults.entries)
    key: '$value',
};

void main() {
  group('featureFlagDefaults', () {
    test('has the 45 keys, in snake_case', () {
      expect(featureFlagDefaults, hasLength(45));
      for (final key in featureFlagDefaults.keys) {
        expect(key, matches(RegExp(r'^[a-z][a-z0-9]*(_[a-z0-9]+)*$')));
      }
      expect(
        featureFlagDefaults.keys,
        containsAll(<String>[
          FeatureFlagKeys.minAppVersion,
          FeatureFlagKeys.backendProvider,
          FeatureFlagKeys.aiAssistantEnabled,
          FeatureFlagKeys.usageMarkersEnabled,
          ...AdsKeys.all,
          for (final plan in Plan.values)
            for (final limit in PlanLimit.values)
              FeatureFlagKeys.planLimit(plan, limit),
          ...AnnouncementKeys.all,
        ]),
      );
    });

    test('the announcement keys default to no banner for everyone', () {
      for (final key in AnnouncementKeys.all) {
        expect(
          featureFlagDefaults[key],
          key == AnnouncementKeys.audience ? 'all' : '',
        );
      }
      final values = FeatureFlagValues.defaults;
      expect(values.announcementValues, hasLength(AnnouncementKeys.all.length));
      expect(values.invalidKeys, isEmpty);
    });

    test('announcement values are read as text, trimmed', () {
      final values = FeatureFlagValues.fromRaw(const {
        AnnouncementKeys.id: ' sale_1 ',
        AnnouncementKeys.titleVi: 'Khuyến mãi',
      });
      expect(values.announcementValues[AnnouncementKeys.id], 'sale_1');
      expect(values.announcementValues[AnnouncementKeys.titleVi], 'Khuyến mãi');
      expect(values.announcementValues[AnnouncementKeys.audience], 'all');
      expect(values, isNot(FeatureFlagValues.defaults));
    });

    test('every value is a String, bool or int', () {
      for (final value in featureFlagDefaults.values) {
        expect(value, anyOf(isA<String>(), isA<bool>(), isA<int>()));
      }
    });
  });

  group('FeatureFlagValues.defaults', () {
    final values = FeatureFlagValues.defaults;

    test('never blocks and uses Firestore', () {
      expect(values.minAppVersion, const AppVersion(0));
      expect(values.defaultBackendProvider, BackendProvider.firestore);
      expect(values.householdBackendProviders, isEmpty);
      expect(values.backendProviderFor('h1'), BackendProvider.firestore);
    });

    test('switches off, ads off, ads values are the raw defaults', () {
      expect(values.aiAssistantEnabled, isFalse);
      expect(values.adsEnabled, isFalse);
      expect(values.planSourceEnabled, isFalse);
      expect(values.usageMarkersEnabled, isFalse);
      expect(values.adsValues.keys, AdsKeys.all);
      expect(values.adsValues['ads_interstitial_min_interval_minutes'], '10');
      expect(
        values.adsValues['ads_banner_screens'],
        'reports,accounts,book_periods',
      );
    });

    test('plan limits of PRD §5 (null is no limit)', () {
      expect(
        values.limitsOf(Plan.free),
        const PlanLimits(maxMembers: 3, aiTurnsPerDay: 5),
      );
      expect(
        values.limitsOf(Plan.premium),
        const PlanLimits(aiTurnsPerDay: 50),
      );
      expect(values.limitsOf(Plan.aiUltraPlus), const PlanLimits());
      expect(values.limitsOf(Plan.free)[PlanLimit.maxMembers], 3);
      expect(values.limitsOf(Plan.free)[PlanLimit.photoStorageMb], isNull);
    });

    test('nothing is invalid, and the raw defaults read the same', () {
      expect(values.invalidKeys, isEmpty);
      expect(FeatureFlagValues.fromRaw(_rawDefaults()), values);
      expect(
        FeatureFlagValues.fromRaw(_rawDefaults()).hashCode,
        values.hashCode,
      );
    });
  });

  group('FeatureFlagValues.fromRaw', () {
    test('reads every key', () {
      final values = FeatureFlagValues.fromRaw(const {
        'min_app_version': '1.2.3',
        'backend_provider': 'firestore',
        'ai_assistant_enabled': 'true',
        'ads_enabled': 'TRUE',
        'plan_source_enabled': 'true',
        'usage_markers_enabled': 'true',
        'ads_interstitial_min_interval_minutes': '20',
        'plan_free_max_members': '4',
        'plan_free_max_shared_funds': '2',
        'plan_free_photo_storage_mb': '100',
        'plan_free_ai_turns_per_day': '-1',
        'plan_premium_max_members': '10',
        'plan_premium_max_shared_funds': '-1',
        'plan_premium_photo_storage_mb': '1024',
        'plan_premium_ai_turns_per_day': '60',
        'plan_ai_ultra_plus_max_members': '20',
        'plan_ai_ultra_plus_max_shared_funds': '5',
        'plan_ai_ultra_plus_photo_storage_mb': '0',
        'plan_ai_ultra_plus_ai_turns_per_day': '500',
      });

      expect(values.invalidKeys, isEmpty);
      expect(values.minAppVersion, const AppVersion(1, 2, 3));
      expect(values.aiAssistantEnabled, isTrue);
      expect(values.adsEnabled, isTrue);
      expect(values.planSourceEnabled, isTrue);
      expect(values.usageMarkersEnabled, isTrue);
      expect(values.adsValues['ads_interstitial_min_interval_minutes'], '20');
      expect(
        values.limitsOf(Plan.free),
        const PlanLimits(maxMembers: 4, maxSharedFunds: 2, photoStorageMb: 100),
      );
      expect(
        values.limitsOf(Plan.premium),
        const PlanLimits(
          maxMembers: 10,
          photoStorageMb: 1024,
          aiTurnsPerDay: 60,
        ),
      );
      expect(
        values.limitsOf(Plan.aiUltraPlus),
        const PlanLimits(
          maxMembers: 20,
          maxSharedFunds: 5,
          photoStorageMb: 0,
          aiTurnsPerDay: 500,
        ),
      );
    });

    test('a missing key takes its default and is not invalid', () {
      final values = FeatureFlagValues.fromRaw(const {'ads_enabled': 'true'});

      expect(values.adsEnabled, isTrue);
      expect(values.limitsOf(Plan.free).maxMembers, 3);
      expect(values.invalidKeys, isEmpty);
    });

    test('surrounding spaces are ignored', () {
      final values = FeatureFlagValues.fromRaw(const {
        'min_app_version': ' 2.0 ',
        'ads_enabled': ' false ',
        'plan_free_max_members': ' 6 ',
      });

      expect(values.minAppVersion, const AppVersion(2));
      expect(values.adsEnabled, isFalse);
      expect(values.limitsOf(Plan.free).maxMembers, 6);
      expect(values.invalidKeys, isEmpty);
    });

    test('wrong values take the default of their key and are listed, other '
        'keys are kept', () {
      final values = FeatureFlagValues.fromRaw(const {
        'min_app_version': 'abc',
        'plan_free_max_members': 'x',
        'ads_enabled': 'yes',
        'ai_assistant_enabled': 'true',
        'plan_premium_ai_turns_per_day': '1.5',
        'plan_ai_ultra_plus_max_members': '-2',
        'plan_free_ai_turns_per_day': '7',
      });

      expect(values.minAppVersion, const AppVersion(0));
      expect(values.limitsOf(Plan.free).maxMembers, 3);
      expect(values.adsEnabled, isFalse);
      expect(values.limitsOf(Plan.premium).aiTurnsPerDay, 50);
      expect(values.limitsOf(Plan.aiUltraPlus).maxMembers, isNull);
      expect(values.aiAssistantEnabled, isTrue);
      expect(values.limitsOf(Plan.free).aiTurnsPerDay, 7);
      expect(values.invalidKeys, {
        'min_app_version',
        'plan_free_max_members',
        'ads_enabled',
        'plan_premium_ai_turns_per_day',
        'plan_ai_ultra_plus_max_members',
      });
    });

    test('an empty value is wrong', () {
      final values = FeatureFlagValues.fromRaw(const {
        'min_app_version': '',
        'ai_assistant_enabled': '',
        'plan_free_max_members': '',
      });

      expect(values.invalidKeys, {
        'min_app_version',
        'ai_assistant_enabled',
        'plan_free_max_members',
      });
    });

    test('keys the app does not know are ignored', () {
      final values = FeatureFlagValues.fromRaw(const {'something_new': 'x'});

      expect(values, FeatureFlagValues.defaults);
    });

    test('values differ when one key differs', () {
      expect(
        FeatureFlagValues.fromRaw(const {'min_app_version': '1.0.0'}),
        isNot(FeatureFlagValues.defaults),
      );
      expect(
        FeatureFlagValues.fromRaw(const {'plan_free_max_members': '9'}),
        isNot(FeatureFlagValues.defaults),
      );
      expect(
        FeatureFlagValues.fromRaw(const {'ads_enabled': 'x'}),
        isNot(FeatureFlagValues.defaults),
      );
    });
  });

  group('backend_provider', () {
    test('a provider name applies to every household', () {
      final values = FeatureFlagValues.fromRaw(const {
        'backend_provider': 'firestore',
      });

      expect(values.backendProviderFor('h1'), BackendProvider.firestore);
      expect(values.invalidKeys, isEmpty);
    });

    test('JSON names a default and single households', () {
      final values = FeatureFlagValues.fromRaw(const {
        'backend_provider':
            '{"default": "firestore", "households": {"h1": "firestore"}}',
      });

      expect(values.invalidKeys, isEmpty);
      expect(values.householdBackendProviders, {
        'h1': BackendProvider.firestore,
      });
      expect(values.backendProviderFor('h1'), BackendProvider.firestore);
      // A household not in the list gets the default.
      expect(values.backendProviderFor('h2'), BackendProvider.firestore);
    });

    test('JSON without default or households uses Firestore', () {
      expect(
        FeatureFlagValues.fromRaw(const {'backend_provider': '{}'}).invalidKeys,
        isEmpty,
      );
    });

    for (final (label, value) in [
      ('an unknown name', 'supabase'),
      ('an unknown default', '{"default": "supabase"}'),
      ('an unknown household provider', '{"households": {"h1": "sql"}}'),
      ('broken JSON', '{"default": '),
      ('JSON that is not an object', '["firestore"]'),
      ('households that is not an object', '{"households": ["h1"]}'),
      ('a provider that is not a string', '{"households": {"h1": 1}}'),
      ('an empty household id', '{"households": {"": "firestore"}}'),
    ]) {
      test('$label falls back to Firestore and is invalid', () {
        final values = FeatureFlagValues.fromRaw({'backend_provider': value});

        expect(values.backendProviderFor('h1'), BackendProvider.firestore);
        expect(values.householdBackendProviders, isEmpty);
        expect(values.invalidKeys, {'backend_provider'});
      });
    }
  });

  group('AppVersion', () {
    test('reads one to three numbers; missing parts are 0', () {
      expect(AppVersion.tryParse('1'), const AppVersion(1));
      expect(AppVersion.tryParse('1.2'), const AppVersion(1, 2));
      expect(AppVersion.tryParse('1.2.3'), const AppVersion(1, 2, 3));
      expect(AppVersion.tryParse('0.1'), AppVersion.tryParse('0.1.0'));
      expect(AppVersion.tryParse('010.2.0'), const AppVersion(10, 2));
    });

    test('ignores a +build suffix', () {
      expect(AppVersion.tryParse('0.1.0+1'), const AppVersion(0, 1));
      expect(AppVersion.tryParse('2.0+abc'), const AppVersion(2));
    });

    for (final text in [
      '',
      ' ',
      'abc',
      '1.2.3.4',
      '1..2',
      '1.2.',
      '.1',
      'v1.2.3',
      '1.2.3-beta',
      '-1.0.0',
      '1.a',
      '+5',
      '1234567890.0.0',
    ]) {
      test('"$text" is not a version', () {
        expect(AppVersion.tryParse(text), isNull);
      });
    }

    test('compares number by number', () {
      AppVersion v(String text) => AppVersion.tryParse(text)!;

      expect(v('0.10.0') > v('0.9.0'), isTrue);
      expect(v('1.0.0') > v('0.99.99'), isTrue);
      expect(v('0.1.1') > v('0.1.0'), isTrue);
      expect(v('0.1.0') < v('0.1.1'), isTrue);
      expect(v('0.1').compareTo(v('0.1.0')), 0);
      expect(v('2') > v('1.9.9'), isTrue);
    });

    test('prints three numbers', () {
      expect('${AppVersion.tryParse('1.2')}', '1.2.0');
    });
  });

  group('isUpdateRequired', () {
    final running = AppVersion.tryParse('0.1.0')!;

    test('only when the minimum is above the running version', () {
      expect(isUpdateRequired(AppVersion.tryParse('0.2.0')!, running), isTrue);
      expect(isUpdateRequired(AppVersion.tryParse('0.1.1')!, running), isTrue);
      expect(isUpdateRequired(AppVersion.tryParse('0.1')!, running), isFalse);
      expect(isUpdateRequired(AppVersion.tryParse('0.0.9')!, running), isFalse);
      expect(isUpdateRequired(const AppVersion(0), running), isFalse);
    });

    test('an unreadable min_app_version never blocks (fail open)', () {
      final values = FeatureFlagValues.fromRaw(const {
        'min_app_version': 'abc',
      });

      expect(isUpdateRequired(values.minAppVersion, running), isFalse);
    });
  });

  test('BundledFeatureFlags emits the defaults once', () async {
    expect(await const BundledFeatureFlags().watch().toList(), [
      FeatureFlagValues.defaults,
    ]);
  });

  test('InvalidRemoteConfigError holds the sorted keys only', () {
    final error = InvalidRemoteConfigError(const [
      'plan_free_max_members',
      'ads',
    ]);

    expect(error.keys, ['ads', 'plan_free_max_members']);
    expect(
      error,
      InvalidRemoteConfigError(const ['ads', 'plan_free_max_members']),
    );
    expect('$error', 'InvalidRemoteConfigError(ads, plan_free_max_members)');
  });
}
