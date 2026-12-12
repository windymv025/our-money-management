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

  test('the family has the five bundled files at 400 to 800', () {
    final family = (flutter['fonts'] as YamlList).single as YamlMap;
    final fonts = {
      for (final font in (family['fonts'] as YamlList).cast<YamlMap>())
        font['asset'] as String: font['weight'] as int,
    };
    expect(fonts, {
      appFontAssets[0]: 400,
      appFontAssets[1]: 500,
      appFontAssets[2]: 600,
      appFontAssets[3]: 700,
      appFontAssets[4]: 800,
    });
    expect(appFontAssets, hasLength(5));
    expect(appFontAssets[0], endsWith('Inter-Regular.ttf'));
    expect(appFontAssets[1], endsWith('Inter-Medium.ttf'));
    expect(appFontAssets[2], endsWith('Inter-SemiBold.ttf'));
    expect(appFontAssets[3], endsWith('Inter-Bold.ttf'));
    expect(appFontAssets[4], endsWith('Inter-ExtraBold.ttf'));
    for (final asset in fonts.keys) {
      expect(File(asset).existsSync(), isTrue, reason: asset);
    }
  });

  test('Plus Jakarta Sans is gone from the assets', () {
    final names = Directory('assets/fonts')
        .listSync()
        .map((entry) => entry.path.replaceAll(r'\', '/'))
        .toList();
    expect(names.where((name) => name.contains('PlusJakarta')), isEmpty);
    expect(flutter['fonts'].toString(), isNot(contains('PlusJakarta')));
  });

  test('the license is the OFL of Inter', () {
    final text = File(fontLicenseAsset).readAsStringSync();
    expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
    expect(text, contains('The Inter Project Authors'));
  });

  test('pubspec bundles the font license', () {
    expect(flutter['assets'] as YamlList, contains(fontLicenseAsset));
    expect(File(fontLicenseAsset).existsSync(), isTrue);
  });
}
