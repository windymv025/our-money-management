import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Asset path of the SIL Open Font License of the bundled fonts.
const String fontLicenseAsset = 'assets/fonts/OFL.txt';

/// Package name under which the font license shows in the licenses page.
const String fontLicensePackage = 'Plus Jakarta Sans';

/// Adds the OFL 1.1 license of the bundled Plus Jakarta Sans font to the
/// [LicenseRegistry], read lazily from [bundle] (the root bundle by default).
void registerFontLicenses({AssetBundle? bundle}) {
  LicenseRegistry.addLicense(() async* {
    final text = await (bundle ?? rootBundle).loadString(fontLicenseAsset);
    yield LicenseEntryWithLineBreaks(const [fontLicensePackage], text);
  });
}
