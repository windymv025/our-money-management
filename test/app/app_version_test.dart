import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/app_version.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:yaml/yaml.dart';

void main() {
  test('appVersion is the pubspec.yaml version without its +build part', () {
    final pubspec =
        loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap;
    final version = '${pubspec['version']}'.split('+').first;

    expect(appVersion, version);
  });

  test('appVersion is a version S7 can compare', () {
    expect(AppVersion.tryParse(appVersion), isNotNull);
    expect('${AppVersion.tryParse(appVersion)}', appVersion);
  });
}
