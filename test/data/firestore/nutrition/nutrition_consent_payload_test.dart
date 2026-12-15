import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/nutrition/firestore_nutrition_backend.dart';

void main() {
  test('the consent request has the keys recordConsent checks', () {
    final payload = nutritionConsentPayload(
      householdId: '019a0000-0000-7000-8000-000000000001',
      policyVersion: 2,
      locale: 'vi',
      isWeb: false,
      appVersion: '1.0.0+1',
    );
    expect(payload, {
      'policy_version': 2,
      'locale': 'vi',
      'platform': 'android',
      'app_version': '1.0.0+1',
      'purpose': 'nutrition',
      'household_id': '019a0000-0000-7000-8000-000000000001',
    });
    expect(
      nutritionConsentPayload(
        householdId: 'h',
        policyVersion: 1,
        locale: 'en',
        isWeb: true,
        appVersion: 'x',
      )['platform'],
      'web',
    );
  });

  test('a profile consent has the purpose and the subject keys', () {
    final payload = nutritionConsentPayload(
      householdId: '019a0000-0000-7000-8000-000000000001',
      policyVersion: 2,
      locale: 'vi',
      isWeb: true,
      appVersion: '1.0.0+1',
      subjectProfileId: 'p1',
      subjectIsSelf: true,
    );
    expect(payload, {
      'policy_version': 2,
      'locale': 'vi',
      'platform': 'web',
      'app_version': '1.0.0+1',
      'purpose': 'nutrition_profile',
      'household_id': '019a0000-0000-7000-8000-000000000001',
      'subject_profile_id': 'p1',
      'subject_is_self': true,
    });
  });

  test('the consent ID is read from the answer, or missing', () {
    expect(
      nutritionConsentIdFrom({'consent_id': 'c1', 'consent_ids': <String>[]}),
      'c1',
    );
    expect(
      nutritionConsentIdFrom({
        'consent_ids': ['c1'],
      }),
      isNull,
    );
    expect(nutritionConsentIdFrom({'consent_id': ''}), isNull);
    expect(nutritionConsentIdFrom(null), isNull);
  });

  test('the settings write holds only the fields the Rules allow', () {
    final on = nutritionSettingsData(enabled: true, consentId: 'c1');
    expect(on.keys.toSet(), {'enabled', 'consent_id', 'server_updated_at'});
    expect(on['enabled'], isTrue);
    expect(on['server_updated_at'], isA<FieldValue>());

    final off = nutritionSettingsData(enabled: false);
    expect(off.keys.toSet(), {'enabled', 'server_updated_at'});
  });

  test('the AI switch write holds only ai_enabled and the server time', () {
    for (final value in [true, false]) {
      final data = nutritionAiSettingsData(value);
      expect(data.keys.toSet(), {'ai_enabled', 'server_updated_at'});
      expect(data['ai_enabled'], value);
      expect(data['server_updated_at'], isA<FieldValue>());
    }
  });
}
