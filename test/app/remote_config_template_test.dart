import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/feature_flags.dart';

/// The Remote Config `valueType` of a bundled default.
String _valueTypeOf(Object value) => switch (value) {
  String() => 'STRING',
  bool() => 'BOOLEAN',
  int() => 'NUMBER',
  _ => throw ArgumentError.value(value, 'value', 'not a Remote Config type'),
};

void main() {
  final template = jsonDecode(
    File('remoteconfig.template.json').readAsStringSync(),
  ) as Map<String, Object?>;
  final parameters = (template['parameters']! as Map<String, Object?>)
      .cast<String, Map<String, Object?>>();

  test('remoteconfig.template.json has the keys of featureFlagDefaults', () {
    expect(parameters.keys.toSet(), featureFlagDefaults.keys.toSet());
  });

  test('each parameter has the type and default value of the bundled '
      'default, and a short English description', () {
    for (final MapEntry(:key, :value) in featureFlagDefaults.entries) {
      final parameter = parameters[key]!;
      expect(parameter['valueType'], _valueTypeOf(value), reason: key);
      expect(
        (parameter['defaultValue']! as Map<String, Object?>)['value'],
        '$value',
        reason: key,
      );
      final description = parameter['description']! as String;
      expect(description, isNotEmpty, reason: key);
      // The Remote Config limit.
      expect(description.length, lessThanOrEqualTo(256), reason: key);
    }
  });

  test('the template defaults read as the bundled defaults', () {
    final raw = {
      for (final MapEntry(:key, :value) in parameters.entries)
        key:
            (value['defaultValue']! as Map<String, Object?>)['value']!
                as String,
    };

    expect(FeatureFlagValues.fromRaw(raw), FeatureFlagValues.defaults);
    expect(FeatureFlagValues.fromRaw(raw).invalidKeys, isEmpty);
  });

  test('firebase.json deploys the template', () {
    final firebase = jsonDecode(
      File('firebase.json').readAsStringSync(),
    ) as Map<String, Object?>;

    expect(firebase['remoteconfig'], {
      'template': 'remoteconfig.template.json',
    });
  });
}
