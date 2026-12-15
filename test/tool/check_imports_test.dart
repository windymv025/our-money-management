import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_imports.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('check_imports_test');
  });

  tearDown(() {
    root.deleteSync(recursive: true);
  });

  void writeFile(String path, String content) {
    File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  test('passes when SDK imports are only in data/ and services/impl/', () {
    writeFile(
      'lib/data/firestore/repo.dart',
      "import 'package:cloud_firestore/cloud_firestore.dart';\n",
    );
    writeFile(
      'lib/services/impl/crash.dart',
      "import 'package:firebase_crashlytics/firebase_crashlytics.dart';\n",
    );
    writeFile(
      'lib/presentation/home.dart',
      "import 'package:material_ui/material_ui.dart';\n",
    );
    final out = StringBuffer();

    expect(findViolations(root), isEmpty);
    expect(runCheck(root, out), 0);
  });

  test('fails on a Firebase import in presentation/', () {
    writeFile(
      'lib/presentation/home/home_screen.dart',
      "import 'package:material_ui/material_ui.dart';\n"
          "import 'package:cloud_firestore/cloud_firestore.dart';\n",
    );
    final out = StringBuffer();

    expect(runCheck(root, out), isNot(0));
    expect(
      out.toString(),
      contains('lib/presentation/home/home_screen.dart:2'),
    );
    expect(out.toString(), contains('cloud_firestore'));
  });

  test('flags every forbidden SDK outside the allowed folders', () {
    writeFile('lib/domain/a.dart', '''
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_functions/cloud_functions.dart';
export 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:purchases_flutter/purchases_flutter.dart' as rc;
''');
    writeFile(
      'lib/services/auth.dart',
      "import 'package:firebase_auth/firebase_auth.dart';\n",
    );

    final violations = findViolations(root);

    expect(violations.map((v) => v.package), [
      'firebase_core',
      'cloud_functions',
      'google_mobile_ads',
      'purchases_flutter',
      'firebase_auth',
    ]);
    expect(violations.first.path, 'lib/domain/a.dart');
    expect(violations.first.line, 1);
  });

  test('catches conditional imports', () {
    writeFile('lib/app/x.dart', '''
import 'stub.dart'
    if (dart.library.js_interop) 'package:firebase_core/firebase_core.dart';
''');

    expect(findViolations(root).single.package, 'firebase_core');
  });

  test('ignores packages that only share a prefix', () {
    writeFile(
      'lib/app/x.dart',
      "import 'package:firebaseish/a.dart';\n"
          "import 'package:my_cloud_firestore_helpers/a.dart';\n",
    );

    expect(findViolations(root), isEmpty);
  });

  test('allows Sentry only in services/impl/', () {
    writeFile(
      'lib/services/impl/sentry_error_sink.dart',
      "import 'package:sentry_flutter/sentry_flutter.dart';\n",
    );
    writeFile('lib/app/bootstrap.dart', '''
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:sentry/sentry.dart';
import 'package:sentryish/a.dart';
''');

    expect(findViolations(root).map((v) => '${v.path}:${v.package}'), [
      'lib/app/bootstrap.dart:sentry_flutter',
      'lib/app/bootstrap.dart:sentry',
    ]);
  });

  test(
    'flags every Firebase SDK of this story outside the allowed folders',
    () {
      writeFile('lib/presentation/x.dart', '''
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
''');

      expect(findViolations(root).map((v) => v.package), [
        'firebase_storage',
        'firebase_app_check',
        'firebase_crashlytics',
        'cloud_firestore',
      ]);
    },
  );

  test('catches every RevenueCat Flutter package', () {
    writeFile(
      'lib/presentation/paywall.dart',
      "import 'package:purchases_ui_flutter/purchases_ui_flutter.dart';\n",
    );

    expect(findViolations(root).single.package, 'purchases_ui_flutter');
  });

  test('flags Flutter, material_ui and dart:ui imports in domain/', () {
    writeFile('lib/domain/money/money.dart', '''
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import "dart:ui" show Color;
import 'package:uuid/uuid.dart';
''');
    final out = StringBuffer();

    expect(findViolations(root).map((v) => v.package), [
      'flutter',
      'material_ui',
      'dart:ui',
    ]);
    expect(runCheck(root, out), isNot(0));
    expect(
      out.toString(),
      contains(
        'lib/domain/money/money.dart:4: '
        'imports dart:ui',
      ),
    );
  });

  test('allows Flutter imports outside domain/', () {
    writeFile('lib/presentation/a.dart', '''
import 'dart:ui';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';
''');

    expect(findViolations(root), isEmpty);
  });

  test('fails on Flutter Icons.* in lib/ but not on Symbols or comments', () {
    writeFile('lib/presentation/a.dart', '''
// Icons.home in a comment is fine.
const ok = Icon(Symbols.home_rounded);
const alsoOk = MyIcons.home;
const bad = Icon(Icons.home);
''');
    final out = StringBuffer();

    expect(findViolations(root).map((v) => v.toString()), [
      'lib/presentation/a.dart:4: uses Flutter Icons.*',
    ]);
    expect(runCheck(root, out), isNot(0));
    expect(out.toString(), contains('never Flutter Icons.*'));
  });

  test('fails on OutlinedButton in lib/presentation/ but not on tonal '
      'buttons, theme data or comments', () {
    writeFile('lib/presentation/a.dart', '''
// OutlinedButton in a comment is fine.
const ok = TonalButton(onPressed: null, child: Text('a'));
const alsoOk = OutlinedButtonThemeData();
const bad = OutlinedButton(onPressed: null, child: Text('a'));
const alsoBad = OutlinedButton.icon(onPressed: null, label: Text('a'));
''');
    writeFile('lib/data/b.dart', 'const fine = OutlinedButton();');
    final out = StringBuffer();

    expect(findViolations(root).map((v) => v.toString()), [
      'lib/presentation/a.dart:4: uses OutlinedButton (use TonalButton)',
      'lib/presentation/a.dart:5: uses OutlinedButton (use TonalButton)',
    ]);
    expect(runCheck(root, out), isNot(0));
    expect(out.toString(), contains('never an OutlinedButton'));
  });

  test('allows google_mobile_ads only in services/impl/ads/', () {
    const adsImport = 'package:google_mobile_ads/google_mobile_ads.dart';
    const import = "import '$adsImport';";
    writeFile('lib/services/impl/ads/admob_ads_service.dart', import);
    writeFile('lib/services/impl/other/a.dart', import);
    writeFile('lib/data/b.dart', import);
    writeFile('lib/presentation/ads/c.dart', import);
    final out = StringBuffer();

    expect(findViolations(root).map((v) => '${v.path}:${v.package}'), [
      'lib/data/b.dart:google_mobile_ads',
      'lib/presentation/ads/c.dart:google_mobile_ads',
      'lib/services/impl/other/a.dart:google_mobile_ads',
    ]);
    expect(runCheck(root, out), isNot(0));
    expect(out.toString(), contains('lib/services/impl/ads/'));
  });

  test('the real project passes', () {
    expect(findViolations(Directory.current), isEmpty);
  });
}
