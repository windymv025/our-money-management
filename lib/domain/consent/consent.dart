import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

/// What a user consents to (CR-1, CR-2, AD-24). Each purpose has its own
/// `consents/{id}` record, written only by the `recordConsent` Command.
enum ConsentPurpose {
  /// Processing the user's data to provide the service. Required to use the
  /// app.
  core('core'),

  /// Sending anonymous usage statistics (Analytics). Optional.
  analytics('analytics'),

  /// Sending error reports (Crashlytics on Android, Sentry on web).
  /// Optional.
  errorReports('error_reports'),

  /// Letting an AI client the member chooses read the ledger (MCP, FR-58,
  /// AD-26). Asked on its own, before the first connection code.
  mcp('mcp');

  new(this.wireName);

  /// The `purpose` value stored in Firestore and sent to the Command.
  final String wireName;

  /// The purpose whose [wireName] is [value], or `null`.
  static ConsentPurpose? fromWire(Object? value) {
    for (final purpose in values) {
      if (purpose.wireName == value) return purpose;
    }
    return null;
  }
}

/// One stored consent record of the signed-in user.
@immutable
final class ConsentRecord {
  /// Creates a record.
  const new({
    required this.id,
    required this.purpose,
    required this.accepted,
    required this.policyVersion,
    this.serverTime,
  });

  /// The record ID (a UUID v7 chosen by the server).
  final String id;

  /// What the record is about.
  final ConsentPurpose purpose;

  /// Whether the user accepted [purpose].
  final bool accepted;

  /// The terms version the user saw.
  final int policyVersion;

  /// When the server wrote the record; `null` while the server time is not
  /// known yet. Such a record is ignored.
  final DateTime? serverTime;

  @override
  bool operator ==(Object other) =>
      other is ConsentRecord &&
      other.id == id &&
      other.purpose == purpose &&
      other.accepted == accepted &&
      other.policyVersion == policyVersion &&
      other.serverTime == serverTime;

  @override
  int get hashCode =>
      Object.hash(id, purpose, accepted, policyVersion, serverTime);

  @override
  String toString() =>
      'ConsentRecord($id, ${purpose.wireName}, accepted: $accepted, '
      'v$policyVersion)';
}

/// The optional choices of the consent screen. The core purpose is accepted
/// by tapping "Đồng ý và tiếp tục", so it is not a choice.
@immutable
final class ConsentChoices {
  /// Creates the choices. Both are off by default: silence is not consent.
  const new({this.analytics = false, this.errorReports = false});

  /// Whether usage statistics may be sent.
  final bool analytics;

  /// Whether error reports may be sent.
  final bool errorReports;

  @override
  bool operator ==(Object other) =>
      other is ConsentChoices &&
      other.analytics == analytics &&
      other.errorReports == errorReports;

  @override
  int get hashCode => Object.hash(analytics, errorReports);

  @override
  String toString() =>
      'ConsentChoices(analytics: $analytics, errorReports: $errorReports)';
}

/// The terms version used when `config/app.policy_version` is missing or
/// not valid. The Command uses the same default.
const int defaultPolicyVersion = 1;

/// The first terms version that names the ads of the web app (AdSense, CR-4).
/// A consent to earlier terms never allows them.
const int webAdsPolicyVersion = 2;

/// The current terms, from `config/app`.
@immutable
final class PolicyInfo {
  /// Creates the terms info.
  const new({this.version = defaultPolicyVersion, this.privacyPolicyUrl});

  /// The current terms version (`config/app.policy_version`).
  final int version;

  /// Where the privacy policy is published (`config/app.privacy_policy_url`),
  /// always `https`; `null` when not set or not valid.
  final Uri? privacyPolicyUrl;

  /// Whether these terms name the ads of the web app.
  bool get namesWebAds => version >= webAdsPolicyVersion;

  @override
  bool operator ==(Object other) =>
      other is PolicyInfo &&
      other.version == version &&
      other.privacyPolicyUrl == privacyPolicyUrl;

  @override
  int get hashCode => Object.hash(version, privacyPolicyUrl);

  @override
  String toString() => 'PolicyInfo(v$version)';
}

/// Largest integer both Dart and JavaScript represent exactly.
const int _maxSafeInteger = 9007199254740991;

/// The terms version from a `config/app.policy_version` [value]: the value
/// when it is a positive whole number, otherwise [defaultPolicyVersion].
///
/// Same rule as `currentPolicyVersion` in the `recordConsent` Command, so the
/// app and the server always agree on the current version.
int policyVersionFrom(Object? value) {
  // no-double-check: a stored number may arrive as a double; not money.
  if (value is! num || !value.isFinite) return defaultPolicyVersion;
  if (value != value.truncateToDouble() || value <= 0) {
    return defaultPolicyVersion;
  }
  if (value > _maxSafeInteger) return defaultPolicyVersion;
  return value.toInt();
}

/// The privacy policy address from a `config/app.privacy_policy_url`
/// [value]: only an absolute `https` URL with a host, otherwise `null`.
Uri? privacyPolicyUrlFrom(Object? value) {
  if (value is! String) return null;
  final uri = Uri.tryParse(value.trim());
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
  return uri;
}

/// What the signed-in user has consented to, for the current terms.
@immutable
final class ConsentState {
  /// Creates the state.
  const new({
    required this.policy,
    this.coreAccepted = false,
    this.analyticsEnabled = false,
    this.errorReportsEnabled = false,
    this.mcpAccepted = false,
    this.previousChoices = const ConsentChoices(),
  });

  /// The current terms.
  final PolicyInfo policy;

  /// Whether the latest core record accepts the current terms version. The
  /// app opens only when it does.
  final bool coreAccepted;

  /// Whether usage statistics may be sent now.
  final bool analyticsEnabled;

  /// Whether error reports may be sent now.
  final bool errorReportsEnabled;

  /// Whether the user consented to AI connections (MCP) under the current
  /// terms.
  final bool mcpAccepted;

  /// The latest optional choices, whatever their terms version: filled in
  /// when the user consents again.
  final ConsentChoices previousChoices;

  @override
  bool operator ==(Object other) =>
      other is ConsentState &&
      other.policy == policy &&
      other.coreAccepted == coreAccepted &&
      other.analyticsEnabled == analyticsEnabled &&
      other.errorReportsEnabled == errorReportsEnabled &&
      other.mcpAccepted == mcpAccepted &&
      other.previousChoices == previousChoices;

  @override
  int get hashCode => Object.hash(
    policy,
    coreAccepted,
    analyticsEnabled,
    errorReportsEnabled,
    mcpAccepted,
    previousChoices,
  );

  @override
  String toString() =>
      'ConsentState($policy, core: $coreAccepted, '
      'analytics: $analyticsEnabled, errorReports: $errorReportsEnabled)';
}

/// The consent state of [records] (the user's own) under [policy].
///
/// For each purpose only the latest record counts, by `server_time` (then by
/// ID, which is time-ordered); records without a server time are ignored.
/// Core is accepted when its latest record is accepted for the current
/// version. Analytics and error reports are on only when core is accepted
/// and their own latest record is accepted for the current version.
ConsentState consentStateOf(
  Iterable<ConsentRecord> records,
  PolicyInfo policy,
) {
  final latest = <ConsentPurpose, ConsentRecord>{};
  for (final record in records) {
    final time = record.serverTime;
    if (time == null) continue;
    final current = latest[record.purpose];
    if (current == null || _isLater(record, current)) {
      latest[record.purpose] = record;
    }
  }
  bool acceptedNow(ConsentPurpose purpose) {
    final record = latest[purpose];
    return record != null &&
        record.accepted &&
        record.policyVersion == policy.version;
  }

  final core = acceptedNow(ConsentPurpose.core);
  return ConsentState(
    policy: policy,
    coreAccepted: core,
    analyticsEnabled: core && acceptedNow(ConsentPurpose.analytics),
    errorReportsEnabled: core && acceptedNow(ConsentPurpose.errorReports),
    mcpAccepted: core && acceptedNow(ConsentPurpose.mcp),
    previousChoices: ConsentChoices(
      analytics: latest[ConsentPurpose.analytics]?.accepted ?? false,
      errorReports: latest[ConsentPurpose.errorReports]?.accepted ?? false,
    ),
  );
}

bool _isLater(ConsentRecord a, ConsentRecord b) {
  final byTime = a.serverTime!.compareTo(b.serverTime!);
  if (byTime != 0) return byTime > 0;
  return a.id.compareTo(b.id) > 0;
}

/// [Ok] when [state] shows core consent for the current terms; otherwise
/// [Err] with [ConsentRequiredFailure], also while the state is unknown
/// (`null`).
///
/// The router and every later write use case check consent through this one
/// function.
Result<void, Failure> requireConsent(ConsentState? state) {
  if (state != null && state.coreAccepted) return const Ok(null);
  return const Err(ConsentRequiredFailure());
}
