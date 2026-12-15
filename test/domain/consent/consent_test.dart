import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

var _ids = 0;

ConsentRecord _record(
  ConsentPurpose purpose, {
  bool accepted = true,
  int version = 1,
  int? minute = 0,
  String? id,
}) => ConsentRecord(
  id: id ?? 'c${_ids++}',
  purpose: purpose,
  accepted: accepted,
  policyVersion: version,
  serverTime: minute == null ? null : DateTime.utc(2026, 11, 29, 10, minute),
);

/// The three records one consent writes, at [minute].
List<ConsentRecord> _consent({
  bool analytics = false,
  bool errorReports = false,
  int version = 1,
  int minute = 0,
}) => [
  _record(ConsentPurpose.core, version: version, minute: minute),
  _record(
    ConsentPurpose.analytics,
    accepted: analytics,
    version: version,
    minute: minute,
  ),
  _record(
    ConsentPurpose.errorReports,
    accepted: errorReports,
    version: version,
    minute: minute,
  ),
];

void main() {
  group('ConsentPurpose', () {
    test('has the wire names of the Command', () {
      expect(ConsentPurpose.values.map((p) => p.wireName), [
        'core',
        'analytics',
        'error_reports',
        'mcp',
      ]);
    });

    test('fromWire reads them back and refuses anything else', () {
      for (final purpose in ConsentPurpose.values) {
        expect(ConsentPurpose.fromWire(purpose.wireName), purpose);
      }
      expect(ConsentPurpose.fromWire('errorReports'), isNull);
      expect(ConsentPurpose.fromWire(null), isNull);
      expect(ConsentPurpose.fromWire(1), isNull);
    });
  });

  group('policyVersionFrom', () {
    test('takes a positive whole number', () {
      expect(policyVersionFrom(1), 1);
      expect(policyVersionFrom(2), 2);
      expect(policyVersionFrom(2.0), 2);
    });

    test('falls back to 1 for anything else, as the Command does', () {
      for (final value in <Object?>[
        null,
        '2',
        0,
        -1,
        1.5,
        double.nan,
        double.infinity,
        9007199254740992,
        true,
      ]) {
        expect(
          policyVersionFrom(value),
          defaultPolicyVersion,
          reason: '$value',
        );
      }
    });
  });

  group('privacyPolicyUrlFrom', () {
    test('takes an https URL with a host', () {
      expect(
        privacyPolicyUrlFrom('https://ourmoney.example/privacy'),
        Uri.parse('https://ourmoney.example/privacy'),
      );
      expect(
        privacyPolicyUrlFrom(' https://ourmoney.example/p '),
        Uri.parse('https://ourmoney.example/p'),
      );
    });

    test('refuses anything else', () {
      for (final value in <Object?>[
        null,
        '',
        'http://ourmoney.example/privacy',
        'javascript:alert(1)',
        'ourmoney.example/privacy',
        'https://',
        '/privacy',
        3,
      ]) {
        expect(privacyPolicyUrlFrom(value), isNull, reason: '$value');
      }
    });
  });

  group('consentStateOf', () {
    const policy = PolicyInfo();

    test('no records: no consent, both optional purposes off', () {
      final state = consentStateOf(const [], policy);
      expect(state.coreAccepted, isFalse);
      expect(state.analyticsEnabled, isFalse);
      expect(state.errorReportsEnabled, isFalse);
      expect(state.previousChoices, const ConsentChoices());
      expect(state.policy, policy);
    });

    test('a consent to the current terms turns on what was accepted', () {
      final state = consentStateOf(_consent(errorReports: true), policy);
      expect(state.coreAccepted, isTrue);
      expect(state.analyticsEnabled, isFalse);
      expect(state.errorReportsEnabled, isTrue);
      expect(state.previousChoices, const ConsentChoices(errorReports: true));
    });

    test('only the latest record of each purpose counts', () {
      final state = consentStateOf([
        ..._consent(analytics: true, errorReports: true, minute: 5),
        ..._consent(minute: 1),
        _record(ConsentPurpose.analytics, accepted: false, minute: 9),
      ], policy);
      expect(state.coreAccepted, isTrue);
      expect(state.analyticsEnabled, isFalse);
      expect(state.errorReportsEnabled, isTrue);
    });

    test('a later withdrawal of core ends the consent', () {
      final state = consentStateOf([
        ..._consent(analytics: true, errorReports: true),
        _record(ConsentPurpose.core, accepted: false, minute: 3),
      ], policy);
      expect(state.coreAccepted, isFalse);
      expect(state.analyticsEnabled, isFalse);
      expect(state.errorReportsEnabled, isFalse);
      expect(
        state.previousChoices,
        const ConsentChoices(analytics: true, errorReports: true),
      );
    });

    test('records without a server time are ignored', () {
      final state = consentStateOf([
        ..._consent(minute: 1),
        _record(ConsentPurpose.core, accepted: false, minute: null),
        _record(ConsentPurpose.analytics, minute: null),
      ], policy);
      expect(state.coreAccepted, isTrue);
      expect(state.analyticsEnabled, isFalse);

      expect(
        consentStateOf([
          _record(ConsentPurpose.core, minute: null),
        ], policy).coreAccepted,
        isFalse,
      );
    });

    test('a consent to older terms is no consent, but keeps its choices', () {
      final state = consentStateOf(
        _consent(analytics: true, errorReports: true),
        const PolicyInfo(version: 2),
      );
      expect(state.coreAccepted, isFalse);
      expect(state.analyticsEnabled, isFalse);
      expect(state.errorReportsEnabled, isFalse);
      expect(
        state.previousChoices,
        const ConsentChoices(analytics: true, errorReports: true),
      );
    });

    test('an optional purpose accepted for older terms stays off', () {
      final state = consentStateOf([
        _record(ConsentPurpose.core, version: 2, minute: 5),
        _record(ConsentPurpose.errorReports, minute: 1),
      ], const PolicyInfo(version: 2));
      expect(state.coreAccepted, isTrue);
      expect(state.errorReportsEnabled, isFalse);
      expect(state.previousChoices.errorReports, isTrue);
    });

    test('an optional purpose without core consent stays off', () {
      final state = consentStateOf([
        _record(ConsentPurpose.analytics),
        _record(ConsentPurpose.errorReports),
      ], policy);
      expect(state.coreAccepted, isFalse);
      expect(state.analyticsEnabled, isFalse);
      expect(state.errorReportsEnabled, isFalse);
    });

    test(
      'the mcp purpose is on only with core consent, for the current terms',
      () {
        expect(
          consentStateOf([
            ..._consent(),
            _record(ConsentPurpose.mcp),
          ], policy).mcpAccepted,
          isTrue,
        );
        expect(consentStateOf(_consent(), policy).mcpAccepted, isFalse);
        expect(
          consentStateOf([_record(ConsentPurpose.mcp)], policy).mcpAccepted,
          isFalse,
        );
        expect(
          consentStateOf([
            ..._consent(version: 2),
            _record(ConsentPurpose.mcp),
          ], const PolicyInfo(version: 2)).mcpAccepted,
          isFalse,
        );
      },
    );

    test('a later mcp record that declines turns it off', () {
      final state = consentStateOf([
        ..._consent(),
        _record(ConsentPurpose.mcp, minute: 1),
        _record(ConsentPurpose.mcp, accepted: false, minute: 2),
      ], policy);
      expect(state.mcpAccepted, isFalse);
    });

    test('records of the same time are ordered by ID', () {
      final state = consentStateOf([
        _record(ConsentPurpose.core, accepted: false, id: 'b'),
        _record(ConsentPurpose.core, id: 'a'),
      ], policy);
      expect(state.coreAccepted, isFalse);
    });
  });

  group('requireConsent', () {
    test('passes with core consent to the current terms', () {
      final state = consentStateOf(_consent(), const PolicyInfo());
      expect(requireConsent(state), const Ok<void, Failure>(null));
    });

    test('fails with ConsentRequiredFailure otherwise', () {
      for (final state in [
        null,
        consentStateOf(const [], const PolicyInfo()),
        consentStateOf(_consent(), const PolicyInfo(version: 2)),
      ]) {
        expect(
          requireConsent(state),
          const Err<void, Failure>(ConsentRequiredFailure()),
          reason: '$state',
        );
      }
    });
  });
}
