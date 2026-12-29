import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:our_money/domain/ads/ads_config.dart';
import 'package:our_money/domain/announcements/announcement.dart';

/// Settings the app reads from Remote Config (FR-36, AD-14, Story 1.10): the
/// lowest app version that may still run, the data backend of each
/// household, feature switches and the limits of each plan.
///
/// [watch] gives the values the app runs with: the bundled defaults
/// ([featureFlagDefaults]) until values were fetched once, then the last
/// fetched values, then every change while the app is open. It never waits
/// for the network and never fails. In P1 only `min_app_version` changes
/// what the app does (S7); the rest is read only, for later stories.
abstract interface class FeatureFlags {
  /// The current values, then every change. Emits at least once, at once.
  Stream<FeatureFlagValues> watch();
}

/// [FeatureFlags] that never reads Remote Config: always
/// [FeatureFlagValues.defaults]. Used on the Emulator and in tests.
class BundledFeatureFlags implements FeatureFlags {
  /// Creates the bundled flags.
  const new();

  @override
  Stream<FeatureFlagValues> watch() => Stream.value(FeatureFlagValues.defaults);
}

/// The Remote Config keys (`snake_case`).
abstract final class FeatureFlagKeys {
  /// Lowest app version that may run (`x.y.z`); a lower one shows S7.
  static const String minAppVersion = 'min_app_version';

  /// Data backend: a provider name for every household, or JSON
  /// `{"default": "<name>", "households": {"<household_id>": "<name>"}}`.
  static const String backendProvider = 'backend_provider';

  /// Whether the AI assistant is offered.
  static const String aiAssistantEnabled = 'ai_assistant_enabled';

  /// Whether ads are shown.
  static const String adsEnabled = 'ads_enabled';

  /// Whether the household's Plan is read from `households/{hid}/server/plan`
  /// (Story 18.1). Off: every household stays on the Free plan.
  static const String planSourceEnabled = 'plan_source_enabled';

  /// Whether the app writes the usage markers (Story 18.4, AD-34): the day
  /// of use, with no amount and no content. Off until the privacy policy
  /// names them (CR-11).
  static const String usageMarkersEnabled = 'usage_markers_enabled';

  /// The key of [limit] for [plan], `plan_<plan>_<limit>`.
  static String planLimit(Plan plan, PlanLimit limit) =>
      'plan_${plan.key}_${limit.key}';
}

/// The value of a plan limit that means "no limit".
const int unlimitedValue = -1;

/// The bundled default of every Remote Config key: what the app uses until
/// it has fetched once, and for a key whose value cannot be read. Also the
/// `defaultValue` of each parameter in `remoteconfig.template.json` (a test
/// keeps both equal). A `String` is a STRING parameter, a `bool` a BOOLEAN
/// and an `int` a NUMBER.
///
/// Plan limits follow PRD §5 and FR-40; `-1` is no limit, also for the
/// numbers not decided yet (Q3).
const Map<String, Object> featureFlagDefaults = {
  'min_app_version': '0.0.0',
  'backend_provider': 'firestore',
  'ai_assistant_enabled': false,
  'ads_enabled': false,
  'ads_web_enabled': false,
  'plan_source_enabled': false,
  'usage_markers_enabled': false,
  'ads_rewarded_enabled': false,
  'ads_home_native_enabled': true,
  'ads_book_native_enabled': true,
  'ads_banner_enabled': true,
  'ads_interstitial_enabled': true,
  'ads_book_native_every_days': 8,
  'ads_book_native_max_per_period': 3,
  'ads_native_dismiss_hours': 24,
  'ads_banner_screens': 'reports,accounts,book_periods',
  'ads_interstitial_min_saves': 4,
  'ads_interstitial_min_interval_minutes': 10,
  'ads_interstitial_max_per_day': 4,
  'ads_interstitial_grace_days': 3,
  'ads_interstitial_snackbar_ms': 800,
  'ads_rewarded_ai_uses': 5,
  'ads_rewarded_max_per_day': 3,
  'plan_free_max_members': 3,
  'plan_free_max_shared_funds': -1,
  'plan_free_photo_storage_mb': -1,
  'plan_free_ai_turns_per_day': 5,
  'plan_premium_max_members': -1,
  'plan_premium_max_shared_funds': -1,
  'plan_premium_photo_storage_mb': -1,
  'plan_premium_ai_turns_per_day': 50,
  'plan_ai_ultra_plus_max_members': -1,
  'plan_ai_ultra_plus_max_shared_funds': -1,
  'plan_ai_ultra_plus_photo_storage_mb': -1,
  'plan_ai_ultra_plus_ai_turns_per_day': -1,
  'announcement_id': '',
  'announcement_title_vi': '',
  'announcement_title_en': '',
  'announcement_body_vi': '',
  'announcement_body_en': '',
  'announcement_cta_label_vi': '',
  'announcement_cta_label_en': '',
  'announcement_route': '',
  'announcement_start': '',
  'announcement_end': '',
  'announcement_audience': 'all',
};

/// The plans of FR-40.
enum Plan {
  /// Free plan.
  free('free'),

  /// Paid plan.
  premium('premium'),

  /// Paid plan with the most AI turns.
  aiUltraPlus('ai_ultra_plus');

  new(this.key);

  /// The plan's part of the Remote Config key.
  final String key;
}

/// The limits each [Plan] has.
enum PlanLimit {
  /// Members in one household.
  maxMembers('max_members'),

  /// Shared funds in one household.
  maxSharedFunds('max_shared_funds'),

  /// Receipt photo storage, in MB.
  photoStorageMb('photo_storage_mb'),

  /// AI assistant turns per day.
  aiTurnsPerDay('ai_turns_per_day');

  new(this.key);

  /// The limit's part of the Remote Config key.
  final String key;
}

/// The limits of one plan; `null` is no limit.
@immutable
final class PlanLimits {
  /// Creates the limits; leave one out for no limit.
  const new({
    this.maxMembers,
    this.maxSharedFunds,
    this.photoStorageMb,
    this.aiTurnsPerDay,
  });

  /// Members in one household, or `null` for no limit.
  final int? maxMembers;

  /// Shared funds in one household, or `null` for no limit.
  final int? maxSharedFunds;

  /// Receipt photo storage in MB, or `null` for no limit.
  final int? photoStorageMb;

  /// AI assistant turns per day, or `null` for no limit.
  final int? aiTurnsPerDay;

  /// The value of [limit], or `null` for no limit.
  int? operator [](PlanLimit limit) => switch (limit) {
    PlanLimit.maxMembers => maxMembers,
    PlanLimit.maxSharedFunds => maxSharedFunds,
    PlanLimit.photoStorageMb => photoStorageMb,
    PlanLimit.aiTurnsPerDay => aiTurnsPerDay,
  };

  @override
  bool operator ==(Object other) =>
      other is PlanLimits &&
      other.maxMembers == maxMembers &&
      other.maxSharedFunds == maxSharedFunds &&
      other.photoStorageMb == photoStorageMb &&
      other.aiTurnsPerDay == aiTurnsPerDay;

  @override
  int get hashCode =>
      Object.hash(maxMembers, maxSharedFunds, photoStorageMb, aiTurnsPerDay);

  @override
  String toString() =>
      'PlanLimits($maxMembers, $maxSharedFunds, $photoStorageMb, '
      '$aiTurnsPerDay)';
}

/// Where a household's data lives (AD-14). Only Firestore exists so far.
enum BackendProvider {
  /// Cloud Firestore.
  firestore('firestore');

  new(this.key);

  /// The name used in `backend_provider`.
  final String key;

  /// The provider named [name], or `null` for an unknown name.
  static BackendProvider? fromKey(Object? name) {
    for (final provider in values) {
      if (provider.key == name) return provider;
    }
    return null;
  }
}

/// An app version of one to three numbers (`1`, `1.2`, `1.2.3`); missing
/// parts are 0 and a `+build` suffix is ignored. Compared number by number,
/// so `0.10.0` is above `0.9.0` and `0.1` equals `0.1.0`.
@immutable
final class AppVersion implements Comparable<AppVersion> {
  /// Creates the version [major].[minor].[patch].
  const new(this.major, [this.minor = 0, this.patch = 0]);

  /// The version written in [text], or `null` when it is not one.
  static AppVersion? tryParse(String text) {
    var value = text.trim();
    final plus = value.indexOf('+');
    if (plus >= 0) value = value.substring(0, plus);
    final parts = value.split('.');
    if (parts.length > 3) return null;
    final numbers = <int>[];
    for (final part in parts) {
      if (!_part.hasMatch(part)) return null;
      numbers.add(int.parse(part));
    }
    while (numbers.length < 3) {
      numbers.add(0);
    }
    return AppVersion(numbers[0], numbers[1], numbers[2]);
  }

  // At most 9 digits, so every part fits in an int on web too.
  static final RegExp _part = RegExp(r'^\d{1,9}$');

  /// The first number.
  final int major;

  /// The second number.
  final int minor;

  /// The third number.
  final int patch;

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  /// Whether this version is lower than [other].
  bool operator <(AppVersion other) => compareTo(other) < 0;

  /// Whether this version is higher than [other].
  bool operator >(AppVersion other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      other.major == major &&
      other.minor == minor &&
      other.patch == patch;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}

/// Whether the app running at version [running] must be updated before it
/// may be used: [minimum] is above it.
bool isUpdateRequired(AppVersion minimum, AppVersion running) =>
    minimum > running;

/// The values the app runs with, read from Remote Config.
///
/// Built by [FeatureFlagValues.fromRaw]: a value that cannot be read gives
/// the bundled default of its key, and the key (never the value) is listed
/// in [invalidKeys].
@immutable
final class FeatureFlagValues {
  /// Creates the values. Prefer [FeatureFlagValues.fromRaw].
  const new({
    required this.minAppVersion,
    required this.defaultBackendProvider,
    required this.householdBackendProviders,
    required this.aiAssistantEnabled,
    required this.adsEnabled,
    required this.planSourceEnabled,
    required this.usageMarkersEnabled,
    required this.adsValues,
    required this.planLimits,
    required this.announcementValues,
    required this.invalidKeys,
  });

  /// Reads the Remote Config values [raw] (key to string value). A missing
  /// key, or a value of the wrong type or form, gives the default of
  /// [featureFlagDefaults] for that key; the keys with a wrong value are in
  /// [invalidKeys].
  factory fromRaw(Map<String, String> raw) {
    final invalid = <String>{};
    final reader = _RawReader(raw, invalid);
    final (defaultProvider, householdProviders) = reader.backendProviders();
    return FeatureFlagValues(
      minAppVersion: reader.version(FeatureFlagKeys.minAppVersion),
      defaultBackendProvider: defaultProvider,
      householdBackendProviders: householdProviders,
      aiAssistantEnabled: reader.boolean(FeatureFlagKeys.aiAssistantEnabled),
      adsEnabled: reader.boolean(FeatureFlagKeys.adsEnabled),
      planSourceEnabled: reader.boolean(FeatureFlagKeys.planSourceEnabled),
      usageMarkersEnabled: reader.boolean(FeatureFlagKeys.usageMarkersEnabled),
      adsValues: {for (final key in AdsKeys.all) key: reader.rawText(key)},
      planLimits: {
        for (final plan in Plan.values)
          plan: PlanLimits(
            maxMembers: reader.limit(plan, PlanLimit.maxMembers),
            maxSharedFunds: reader.limit(plan, PlanLimit.maxSharedFunds),
            photoStorageMb: reader.limit(plan, PlanLimit.photoStorageMb),
            aiTurnsPerDay: reader.limit(plan, PlanLimit.aiTurnsPerDay),
          ),
      },
      announcementValues: {
        for (final key in AnnouncementKeys.all) key: reader.text(key),
      },
      invalidKeys: Set.unmodifiable(invalid),
    );
  }

  /// The bundled defaults ([featureFlagDefaults]).
  static final FeatureFlagValues defaults = FeatureFlagValues.fromRaw(const {});

  /// Lowest app version that may run; `0.0.0` (never blocks) by default and
  /// when the value cannot be read.
  final AppVersion minAppVersion;

  /// Backend of every household not in [householdBackendProviders].
  final BackendProvider defaultBackendProvider;

  /// Backend of single households, by household ID.
  final Map<String, BackendProvider> householdBackendProviders;

  /// Whether the AI assistant is offered (not used before P3).
  final bool aiAssistantEnabled;

  /// Whether ads are shown (not used before P3).
  final bool adsEnabled;

  /// Whether the Plan comes from the household's plan document (Story 18.1);
  /// off keeps every household on Free.
  final bool planSourceEnabled;

  /// Whether the usage markers are written (Story 18.4); off by default.
  final bool usageMarkersEnabled;

  /// The raw values of the ads keys ([AdsKeys.all]), as text: `parseAdsConfig`
  /// reads and checks them (Story 17.1).
  final Map<String, String> adsValues;

  /// The limits of each plan (not applied before P3).
  final Map<Plan, PlanLimits> planLimits;

  /// The raw values of the announcement keys ([AnnouncementKeys.all]), as
  /// text: `readAnnouncement` checks them (FR-61, Story 12.9).
  final Map<String, String> announcementValues;

  /// Keys whose value could not be read and fell back to the default.
  final Set<String> invalidKeys;

  /// The backend of household [householdId]: its own entry in
  /// `backend_provider`, otherwise [defaultBackendProvider].
  BackendProvider backendProviderFor(String householdId) =>
      householdBackendProviders[householdId] ?? defaultBackendProvider;

  /// The limits of [plan].
  PlanLimits limitsOf(Plan plan) => planLimits[plan]!;

  @override
  bool operator ==(Object other) =>
      other is FeatureFlagValues &&
      other.minAppVersion == minAppVersion &&
      other.defaultBackendProvider == defaultBackendProvider &&
      _mapEquals(other.householdBackendProviders, householdBackendProviders) &&
      other.aiAssistantEnabled == aiAssistantEnabled &&
      other.adsEnabled == adsEnabled &&
      other.planSourceEnabled == planSourceEnabled &&
      other.usageMarkersEnabled == usageMarkersEnabled &&
      _mapEquals(other.adsValues, adsValues) &&
      _mapEquals(other.planLimits, planLimits) &&
      _mapEquals(other.announcementValues, announcementValues) &&
      other.invalidKeys.length == invalidKeys.length &&
      other.invalidKeys.containsAll(invalidKeys);

  @override
  int get hashCode => Object.hash(
    minAppVersion,
    defaultBackendProvider,
    Object.hashAllUnordered(householdBackendProviders.entries.map(_entryHash)),
    aiAssistantEnabled,
    adsEnabled,
    planSourceEnabled,
    usageMarkersEnabled,
    Object.hashAllUnordered(adsValues.entries.map(_entryHash)),
    Object.hashAllUnordered(planLimits.entries.map(_entryHash)),
    Object.hashAllUnordered(announcementValues.entries.map(_entryHash)),
    Object.hashAllUnordered(invalidKeys),
  );

  @override
  String toString() =>
      'FeatureFlagValues(min_app_version: $minAppVersion, '
      'invalid: ${invalidKeys.toList()..sort()})';
}

int _entryHash(MapEntry<Object, Object> entry) =>
    Object.hash(entry.key, entry.value);

bool _mapEquals<K, V>(Map<K, V> a, Map<K, V> b) {
  if (a.length != b.length) return false;
  for (final MapEntry(:key, :value) in a.entries) {
    if (!b.containsKey(key) || b[key] != value) return false;
  }
  return true;
}

/// Reads typed values from the raw strings, falling back to
/// [featureFlagDefaults] and adding the key to [invalid] when a value is
/// wrong.
class _RawReader {
  new(this.raw, this.invalid);

  final Map<String, String> raw;
  final Set<String> invalid;

  static final RegExp _integer = RegExp(r'^-?\d{1,9}$');

  /// The raw value of [key], or `null` when missing.
  String? _value(String key) => raw[key]?.trim();

  T _fallback<T>(String key) {
    invalid.add(key);
    return featureFlagDefaults[key]! as T;
  }

  AppVersion version(String key) {
    final value = _value(key);
    final fallback = AppVersion.tryParse(featureFlagDefaults[key]! as String)!;
    if (value == null) return fallback;
    final version = AppVersion.tryParse(value);
    if (version != null) return version;
    invalid.add(key);
    return fallback;
  }

  /// A text value: the trimmed value, or the default when missing. Never
  /// invalid; the announcement reader checks what it needs.
  String text(String key) => _value(key) ?? featureFlagDefaults[key]! as String;

  /// The trimmed value of [key] as text, or its default written as text; for
  /// keys that another parser checks.
  String rawText(String key) => _value(key) ?? '${featureFlagDefaults[key]}';

  bool boolean(String key) {
    final value = _value(key)?.toLowerCase();
    if (value == null) return featureFlagDefaults[key]! as bool;
    if (value == 'true') return true;
    if (value == 'false') return false;
    return _fallback(key);
  }

  /// A whole number of at least [min].
  int _integerOf(String key, {required int min}) {
    final value = _value(key);
    if (value == null) return featureFlagDefaults[key]! as int;
    if (!_integer.hasMatch(value)) return _fallback(key);
    final number = int.parse(value);
    return number < min ? _fallback(key) : number;
  }

  /// A count: 0 or more.
  int count(String key) => _integerOf(key, min: 0);

  /// A plan limit: 0 or more, or `null` for [unlimitedValue].
  int? limit(Plan plan, PlanLimit limit) {
    final number = _integerOf(
      FeatureFlagKeys.planLimit(plan, limit),
      min: unlimitedValue,
    );
    return number == unlimitedValue ? null : number;
  }

  /// The default backend and the backends of single households.
  (BackendProvider, Map<String, BackendProvider>) backendProviders() {
    const key = FeatureFlagKeys.backendProvider;
    final fallback = (
      BackendProvider.fromKey(featureFlagDefaults[key])!,
      const <String, BackendProvider>{},
    );
    final value = _value(key);
    if (value == null) return fallback;
    final parsed = value.startsWith('{')
        ? _backendProvidersJson(value)
        : switch (BackendProvider.fromKey(value)) {
            final provider? => (provider, const <String, BackendProvider>{}),
            null => null,
          };
    if (parsed != null) return parsed;
    invalid.add(key);
    return fallback;
  }

  /// Reads `{"default": "<name>", "households": {"<id>": "<name>"}}`;
  /// `null` when it is not valid JSON of that form or names an unknown
  /// provider. Without `default`, the bundled default applies.
  (BackendProvider, Map<String, BackendProvider>)? _backendProvidersJson(
    String value,
  ) {
    final Object? json;
    try {
      json = jsonDecode(value);
    } on FormatException {
      return null;
    }
    if (json is! Map<String, Object?>) return null;
    final defaultName =
        json['default'] ?? featureFlagDefaults[FeatureFlagKeys.backendProvider];
    final defaultProvider = BackendProvider.fromKey(defaultName);
    if (defaultProvider == null) return null;
    final households = json['households'] ?? const <String, Object?>{};
    if (households is! Map<String, Object?>) return null;
    final byHousehold = <String, BackendProvider>{};
    for (final MapEntry(:key, :value) in households.entries) {
      final provider = BackendProvider.fromKey(value);
      if (key.isEmpty || provider == null) return null;
      byHousehold[key] = provider;
    }
    return (defaultProvider, Map.unmodifiable(byHousehold));
  }
}

/// Reported to the `ErrorReporter` when Remote Config holds values the app
/// cannot read, once per set of [keys]. Holds the keys only, never the
/// values.
@immutable
final class InvalidRemoteConfigError implements Exception {
  /// Creates the report for [keys].
  new(Iterable<String> keys) : keys = List.unmodifiable(keys.toList()..sort());

  /// The keys whose value could not be read, sorted.
  final List<String> keys;

  @override
  bool operator ==(Object other) =>
      other is InvalidRemoteConfigError &&
      other.keys.length == keys.length &&
      other.keys.indexed.every((entry) => keys[entry.$1] == entry.$2);

  @override
  int get hashCode => Object.hashAll(keys);

  @override
  String toString() => 'InvalidRemoteConfigError(${keys.join(', ')})';
}
