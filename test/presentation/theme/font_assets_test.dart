import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/licenses.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../flutter_test_config.dart';

void main() {
  final flutter =
      (loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap)['flutter']
          as YamlMap;

  test('pubspec declares exactly the appFontFamily family', () {
    final families = flutter['fonts'] as YamlList;
    expect(families, hasLength(1));
    expect((families.single as YamlMap)['family'], appFontFamily);
  });

  test('the family has the three bundled files at 400, 600 and 700', () {
    final family = (flutter['fonts'] as YamlList).single as YamlMap;
    final fonts = {
      for (final font in (family['fonts'] as YamlList).cast<YamlMap>())
        font['asset'] as String: font['weight'] as int,
    };
    expect(fonts, {
      appFontAssets[0]: 400,
      appFontAssets[1]: 600,
      appFontAssets[2]: 700,
    });
    expect(appFontAssets[0], endsWith('-Regular.ttf'));
    expect(appFontAssets[1], endsWith('-SemiBold.ttf'));
    expect(appFontAssets[2], endsWith('-Bold.ttf'));
    for (final asset in fonts.keys) {
      expect(File(asset).existsSync(), isTrue, reason: asset);
    }
  });

  test('pubspec bundles the font license', () {
    expect(flutter['assets'] as YamlList, contains(fontLicenseAsset));
    expect(File(fontLicenseAsset).existsSync(), isTrue);
  });
}
