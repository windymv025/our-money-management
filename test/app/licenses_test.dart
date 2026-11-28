import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/licenses.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(LicenseRegistry.reset);

  test('registerFontLicenses adds the OFL of Plus Jakarta Sans', () async {
    registerFontLicenses();

    final entries = await LicenseRegistry.licenses.toList();
    final font = entries.where(
      (entry) => entry.packages.contains(fontLicensePackage),
    );
    expect(font, hasLength(1));
    final text = font.single.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
    expect(text, contains('Plus Jakarta Sans Project Authors'));
  });

  test('the license text is the bundled asset', () async {
    final asset = await rootBundle.loadString(fontLicenseAsset);
    expect(asset, contains('SIL OPEN FONT LICENSE'));

    final bundle = _RecordingBundle();
    registerFontLicenses(bundle: bundle);
    await LicenseRegistry.licenses.toList();
    expect(bundle.loaded, [fontLicenseAsset]);
  });
}

class _RecordingBundle extends CachingAssetBundle {
  final List<String> loaded = [];

  @override
  Future<ByteData> load(String key) {
    loaded.add(key);
    return rootBundle.load(key);
  }
}
