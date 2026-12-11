import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/quick_record_location.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:yaml/yaml.dart';

import '../support/design_md.dart';

/// The installable web app of Story 1.9: the service worker and its page
/// script (their `node --test` suites), the web app manifest, the icons,
/// `index.html` and `flutter_bootstrap.js`.
void main() {
  group('service worker (node --test)', () {
    for (final suite in [
      'test/web/service_worker.test.mjs',
      'test/web/sw_client.test.mjs',
    ]) {
      test(suite, () async {
        final result = await Process.run('node', ['--test', suite]);
        expect(
          result.exitCode,
          0,
          reason:
              'node --test $suite failed:\n${result.stdout}\n${result.stderr}',
        );
      }, timeout: const Timeout(Duration(minutes: 2)));
    }
  });

  final colors = readDesignFrontmatter()['colors'] as YamlMap;
  String designColor(String token) => '${colors[token]}'.trim().toUpperCase();

  group('web/manifest.json', () {
    final manifest = jsonDecode(
      File('web/manifest.json').readAsStringSync(),
    ) as Map<String, Object?>;

    test('installs as a standalone app at the root', () {
      expect(manifest['id'], '/');
      expect(manifest['start_url'], '/');
      expect(manifest['scope'], '/');
      expect(manifest['display'], 'standalone');
      expect(manifest['name'], 'OurMoney');
      expect(manifest['short_name'], 'OurMoney');
      expect(manifest['lang'], 'vi');
    });

    test('colours are the DESIGN.md tokens', () {
      expect(
        '${manifest['theme_color']}'.toUpperCase(),
        designColor('primary'),
      );
      expect(
        '${manifest['background_color']}'.toUpperCase(),
        designColor('surface'),
      );
    });

    test('icons: 192 and 512, plain and maskable, each a PNG of its size', () {
      final icons = (manifest['icons']! as List<Object?>)
          .cast<Map<String, Object?>>();
      final kinds = {
        for (final icon in icons) '${icon['purpose']} ${icon['sizes']}',
      };
      expect(kinds, {
        'any 192x192',
        'any 512x512',
        'maskable 192x192',
        'maskable 512x512',
      });
      for (final icon in icons) {
        expect(icon['type'], 'image/png');
        final side = int.parse('${icon['sizes']}'.split('x').first);
        expect(_pngSize(File('web/${icon['src']}')), (side, side));
      }
    });
  });

  group('web/manifest.json shortcuts (Story 12.8)', () {
    final manifest = jsonDecode(
      File('web/manifest.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final shortcuts = (manifest['shortcuts']! as List<Object?>)
        .cast<Map<String, Object?>>();

    test('Ghi Chi and Ghi Thu open the record form with source=pwa', () {
      expect(
        {for (final s in shortcuts) s['name']: s['url']},
        {
          'Ghi Chi': '/transaction/new/expense?source=pwa',
          'Ghi Thu': '/transaction/new/income?source=pwa',
        },
      );
    });

    test('each url is a route of the router and passes the gate', () {
      for (final shortcut in shortcuts) {
        final url = '${shortcut['url']}';
        final uri = Uri.parse(url);
        final kind = TransactionKind.values.byName(uri.pathSegments.last);
        expect(AppRoutes.newTransaction(kind), uri.path);
        expect(allowedQuickRecordLocation(url), url);
        expect(uri.queryParameters, {'source': pwaRecordSource});
      }
    });

    test('each icon is a 96x96 PNG with a purpose', () {
      for (final shortcut in shortcuts) {
        final icon =
            (shortcut['icons']! as List<Object?>).single!
                as Map<String, Object?>;
        expect(icon['sizes'], '96x96');
        expect(icon['type'], 'image/png');
        expect(icon['purpose'], 'any');
        expect(_pngSize(File('web/${icon['src']}')), (96, 96));
      }
    });
  });

  group('web/index.html', () {
    final html = File('web/index.html').readAsStringSync();

    test('sets the build id that flutter build web fills in', () {
      expect(
        html,
        contains('window.ourMoneyBuild = {{flutter_service_worker_version}};'),
      );
    });

    test('runs the build id, then sw_client.js, then flutter_bootstrap.js', () {
      final buildId = html.indexOf('window.ourMoneyBuild');
      final client = html.indexOf('<script src="sw_client.js"></script>');
      final bootstrap = html.indexOf(
        '<script src="flutter_bootstrap.js" async></script>',
      );
      expect(buildId, isNonNegative);
      // A plain script (no async, no defer): it runs before the bootstrap.
      expect(client, greaterThan(buildId));
      expect(bootstrap, greaterThan(client));
    });

    test('links the manifest and the iOS settings', () {
      expect(html, contains('<link rel="manifest" href="manifest.json">'));
      expect(
        html,
        contains('<meta name="apple-mobile-web-app-capable" content="yes">'),
      );
      expect(
        html,
        contains('<meta name="mobile-web-app-capable" content="yes">'),
      );
      expect(
        RegExp('<meta name="theme-color" content="(#[0-9A-Fa-f]{6})">')
            .firstMatch(html)
            ?.group(1)
            ?.toUpperCase(),
        designColor('primary'),
      );
    });

    test('has a 180 × 180 apple-touch-icon', () {
      expect(
        html,
        contains(
          '<link rel="apple-touch-icon" sizes="180x180" '
          'href="icons/apple-touch-icon.png">',
        ),
      );
      expect(_pngSize(File('web/icons/apple-touch-icon.png')), (180, 180));
    });
  });

  group('web/flutter_bootstrap.js', () {
    final bootstrap = File('web/flutter_bootstrap.js').readAsStringSync();

    test("never registers Flutter's own service worker", () {
      expect(bootstrap, isNot(contains('serviceWorkerSettings')));
      expect(bootstrap, isNot(contains('flutter_service_worker')));
    });

    test('waits for sw_client.js, then loads Flutter with CanvasKit from '
        'this origin', () {
      expect(bootstrap, contains('{{flutter_js}}'));
      expect(bootstrap, contains('{{flutter_build_config}}'));
      expect(
        bootstrap,
        contains(
          '(window.ourMoneyShellReady || Promise.resolve()).then(function () {',
        ),
      );
      expect(bootstrap, contains('_flutter.loader.load({'));
      expect(bootstrap, contains("canvasKitBaseUrl: 'canvaskit/'"));
    });
  });
}

/// The width and height in the IHDR chunk of the PNG [file].
(int, int) _pngSize(File file) {
  expect(file.existsSync(), isTrue, reason: '${file.path} is missing');
  final bytes = file.readAsBytesSync();
  const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  expect(bytes.sublist(0, 8), signature, reason: '${file.path} is not a PNG');
  final data = ByteData.sublistView(bytes);
  return (data.getUint32(16), data.getUint32(20));
}
