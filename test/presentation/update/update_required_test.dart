import 'dart:io';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/app_version.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/auth/sign_out_dialog.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/consent/consent_screen.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/update/update_required_gate.dart';
import 'package:our_money/presentation/update/update_required_screen.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:yaml/yaml.dart';

import '../../support/auth_harness.dart';
import '../../support/design_md.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_feature_flags.dart';
import '../../support/theme_harness.dart';

/// Operating systems with their own goldens: run `flutter test
/// --update-goldens` on both (Linux in WSL on Windows) after an intended UI
/// change.
const Set<String> goldenPlatforms = {'linux', 'windows'};

/// The version the tests run as.
const AppVersion _running = AppVersion(0, 1);

final Finder _s7 = find.byType(UpdateRequiredScreen);

/// Opens the app at [location] with [flags], signed in with consent unless
/// [auth] or [consent] say otherwise, running [_running].
Future<void> _pump(
  WidgetTester tester,
  FeatureFlags flags, {
  String location = '/home',
  FakeAuthService? auth,
  FakeConsentRepository? consent,
  LinkOpener? linkOpener,
  AppUpdateLauncher? appUpdateLauncher,
  Flavor flavor = Flavor.dev,
  bool isWeb = false,
  Locale locale = fallbackLocale,
}) => pumpAuthApp(
  tester,
  auth: auth ?? FakeAuthService.signedIn(),
  consent: consent,
  featureFlags: flags,
  runningVersion: _running,
  linkOpener: linkOpener,
  appUpdateLauncher: appUpdateLauncher,
  flavor: flavor,
  isWeb: isWeb,
  location: location,
  locale: locale,
);

/// The app's router, also while S7 hides the navigator.
GoRouter _router(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(UpdateRequiredGate)))
        .read(routerProvider);

/// Records every link opened, answering [opens] (or throwing [error]).
class _LinkOpener {
  new({this.opens = true, this.error});

  final bool opens;
  final Exception? error;
  final List<Uri> opened = [];

  Future<bool> call(Uri uri) async {
    opened.add(uri);
    final failure = error;
    if (failure != null) throw failure;
    return opens;
  }
}

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('the gate', () {
    for (final (label, minimum) in [
      ('equal (0.1 vs 0.1.0)', '0.1'),
      ('lower', '0.0.9'),
      ('the bundled default', '0.0.0'),
      ('unreadable', 'abc'),
    ]) {
      testWidgets('does not block when min_app_version is $label', (
        tester,
      ) async {
        await _pump(tester, FakeFeatureFlags.withMinVersion(minimum));

        expect(_s7, findsNothing);
        expect(find.byType(AppShell), findsOneWidget);
      });
    }

    testWidgets('does not block while the values load', (tester) async {
      final flags = FakeFeatureFlags(startLoading: true);
      await _pump(tester, flags);

      expect(_s7, findsNothing);
      expect(find.byType(AppShell), findsOneWidget);

      flags.setMinVersion('1.0.0');
      await tester.pumpAndSettle();
      expect(_s7, findsOneWidget);
    });

    testWidgets('blocks at once with the values activated before', (
      tester,
    ) async {
      await _pump(tester, FakeFeatureFlags.withMinVersion('9.0.0'));

      expect(_s7, findsOneWidget);
      expect(find.byType(AppShell), findsNothing);
      expect(find.byType(Navigator), findsNothing);
    });

    testWidgets('blocks S1', (tester) async {
      await _pump(
        tester,
        FakeFeatureFlags.withMinVersion('0.2.0'),
        location: '/sign-in',
        auth: FakeAuthService.signedOut(),
      );

      expect(_s7, findsOneWidget);
      expect(find.byType(SignInScreen), findsNothing);
    });

    testWidgets('blocks S2', (tester) async {
      final flags = FakeFeatureFlags();
      await _pump(tester, flags, consent: FakeConsentRepository.none());
      expect(find.byType(ConsentScreen), findsOneWidget);

      flags.setMinVersion('0.1.1');
      await tester.pumpAndSettle();

      expect(_s7, findsOneWidget);
      expect(find.byType(ConsentScreen), findsNothing);
    });

    testWidgets('raised while a dialog is open: only S7 shows; lowered '
        'again: back on the same screen', (tester) async {
      final flags = FakeFeatureFlags();
      await _pump(tester, flags, location: '/household/settings');
      await tapText(tester, vi.signOutAction);
      expect(find.byType(SignOutDialog), findsOneWidget);

      flags.setMinVersion('1.0.0');
      await tester.pumpAndSettle();

      expect(_s7, findsOneWidget);
      expect(find.byType(SignOutDialog), findsNothing);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.byType(ModalBarrier), findsNothing);

      flags.setMinVersion('0.1.0');
      await tester.pumpAndSettle();

      expect(_s7, findsNothing);
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(_router(tester).state.uri.path, '/household/settings');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the router keeps navigating while blocked', (tester) async {
      final flags = FakeFeatureFlags.withMinVersion('2.0.0');
      await _pump(tester, flags, location: '/book');
      expect(_s7, findsOneWidget);

      flags.setMinVersion('0.0.1');
      await tester.pumpAndSettle();

      expect(find.byType(AppShell), findsOneWidget);
      expect(_router(tester).state.uri.path, '/book');
    });
  });

  group('S7 on Android', () {
    testWidgets('says why, with both versions, in Vietnamese', (tester) async {
      await _pump(tester, FakeFeatureFlags.withMinVersion('0.2'));

      expect(find.text(vi.updateRequiredTitle), findsOneWidget);
      expect(find.text(vi.updateRequiredBody), findsOneWidget);
      expect(
        find.text(vi.updateRequiredVersions('0.1.0', '0.2.0')),
        findsOneWidget,
      );
      expect(find.text(vi.updateRequiredActionAndroid), findsOneWidget);
      expect(find.text(vi.updateRequiredWebTabsHint), findsNothing);
      expect(find.text(vi.updateRequiredOpenFailed), findsNothing);
    });

    testWidgets('in English', (tester) async {
      await _pump(
        tester,
        FakeFeatureFlags.withMinVersion('1.0.0'),
        locale: const Locale('en'),
      );

      expect(find.text(en.updateRequiredTitle), findsOneWidget);
      expect(find.text(en.updateRequiredBody), findsOneWidget);
      expect(
        find.text(en.updateRequiredVersions('0.1.0', '1.0.0')),
        findsOneWidget,
      );
      expect(find.text(en.updateRequiredActionAndroid), findsOneWidget);
    });

    for (final flavor in Flavor.values) {
      testWidgets('the button opens the Google Play page of ${flavor.name}', (
        tester,
      ) async {
        final opener = _LinkOpener();
        await _pump(
          tester,
          FakeFeatureFlags.withMinVersion('1.0.0'),
          linkOpener: opener.call,
          flavor: flavor,
        );

        await tapText(tester, vi.updateRequiredActionAndroid);

        expect(opener.opened, [
          Uri.parse(
            'https://play.google.com/store/apps/details?id='
            '${applicationIdOf(flavor)}',
          ),
        ]);
        expect(find.text(vi.updateRequiredOpenFailed), findsNothing);
      });
    }

    for (final (label, opener) in [
      ('cannot be opened', _LinkOpener(opens: false)),
      ('throws', _LinkOpener(error: Exception('no browser'))),
    ]) {
      testWidgets('when Google Play $label, a line under the button says so', (
        tester,
      ) async {
        await _pump(
          tester,
          FakeFeatureFlags.withMinVersion('1.0.0'),
          linkOpener: opener.call,
        );

        await tapText(tester, vi.updateRequiredActionAndroid);

        final error = find.widgetWithText(
          FieldError,
          vi.updateRequiredOpenFailed,
        );
        expect(error, findsOneWidget);
        expect(
          tester.getTopLeft(error).dy,
          greaterThan(tester.getBottomLeft(find.byType(FilledButton)).dy),
        );
        final text = tester.widget<Text>(
          find.text(vi.updateRequiredOpenFailed),
        );
        expect(text.style!.fontSize, AppTypography.bodySm.fontSize);
        expect(text.style!.color, AppColors.light.error);
      });
    }

    testWidgets('the button is full width, at least 48 high and takes the '
        'focus', (tester) async {
      await _pump(tester, FakeFeatureFlags.withMinVersion('1.0.0'));

      final button = find.byType(FilledButton);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      expect(
        tester.getSize(button).width,
        tester.getSize(find.text(vi.updateRequiredBody)).width,
      );
      final focused = FocusManager.instance.primaryFocus?.context;
      expect(focused, isNotNull);
      expect(
        find.ancestor(of: find.byWidget(focused!.widget), matching: button),
        findsOneWidget,
      );
    });

    testWidgets('Enter on the focused button opens Google Play', (
      tester,
    ) async {
      final opener = _LinkOpener();
      await _pump(
        tester,
        FakeFeatureFlags.withMinVersion('1.0.0'),
        linkOpener: opener.call,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(opener.opened, [playStoreListing(Flavor.dev)]);
    });

    testWidgets('the title is a header; styles follow DESIGN.md', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, FakeFeatureFlags.withMinVersion('1.0.0'));

      expect(
        tester.getSemantics(find.text(vi.updateRequiredTitle)),
        isSemantics(isHeader: true),
      );
      // Outside the Navigator, S7 scopes and names its own route, so screen
      // readers announce it when it replaces the app.
      expect(
        tester.getSemantics(
          find.descendant(of: _s7, matching: find.byType(Semantics)).first,
        ),
        isSemantics(
          scopesRoute: true,
          namesRoute: true,
          label: vi.updateRequiredTitle,
        ),
      );
      semantics.dispose();

      final colors = readDesignFrontmatter()['colors'] as YamlMap;
      final onSurfaceVariant = parseHexColor('${colors['on-surface-variant']}');
      final onSurface = parseHexColor('${colors['on-surface']}');
      final icon = tester.widget<Icon>(
        find.byIcon(Symbols.system_update_rounded),
      );
      expect(icon.size, 48);
      expect(icon.color, onSurfaceVariant);
      final title = tester.widget<Text>(find.text(vi.updateRequiredTitle));
      expect(title.style!.fontSize, AppTypography.headlineSm.fontSize);
      expect(title.style!.fontWeight, AppTypography.headlineSm.fontWeight);
      expect(title.style!.color, onSurface);
      final body = tester.widget<Text>(find.text(vi.updateRequiredBody));
      expect(body.style!.fontSize, AppTypography.bodyMd.fontSize);
      expect(body.style!.color, onSurfaceVariant);
      final versions = tester.widget<Text>(
        find.text(vi.updateRequiredVersions('0.1.0', '1.0.0')),
      );
      expect(versions.style!.fontSize, AppTypography.bodySm.fontSize);
      // Its own Scaffold, clear of the system bars, nothing around it.
      expect(
        find.descendant(of: _s7, matching: find.byType(Scaffold)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _s7, matching: find.byType(SafeArea)),
        findsOneWidget,
      );
      expect(find.byType(Scaffold), findsOneWidget);
    });

    testWidgets('on a wide window the content stays as narrow as the other '
        'single screens', (tester) async {
      setUpTestView(tester, size: const Size(1280, 800));
      await tester.pumpWidget(
        appWithAuth(
          FakeAuthService.signedIn(),
          featureFlags: FakeFeatureFlags.withMinVersion('1.0.0'),
          runningVersion: _running,
        ),
      );
      await tester.pumpAndSettle();

      expect(_s7, findsOneWidget);
      expect(
        tester.getSize(find.byType(FilledButton)).width,
        authContentMaxWidth,
      );
      expect(
        tester.getCenter(find.byType(FilledButton)).dx,
        moreOrLessEquals(640),
      );
      expect(AppSpacing.minTouchTarget, lessThanOrEqualTo(48));
    });
  });

  group('S7 on web', () {
    testWidgets('the button reloads into the new build, with a reminder about '
        'other tabs', (tester) async {
      var launches = 0;
      final opener = _LinkOpener();
      await _pump(
        tester,
        FakeFeatureFlags.withMinVersion('1.0.0'),
        isWeb: true,
        linkOpener: opener.call,
        appUpdateLauncher: () async {
          launches++;
          return true;
        },
      );

      expect(find.text(vi.updateRequiredActionWeb), findsOneWidget);
      expect(find.text(vi.updateRequiredActionAndroid), findsNothing);
      expect(find.text(vi.updateRequiredWebTabsHint), findsOneWidget);

      await tapText(tester, vi.updateRequiredActionWeb);

      expect(launches, 1);
      expect(opener.opened, isEmpty);
      expect(find.text(vi.updateRequiredOpenFailed), findsNothing);
    });

    testWidgets('in English', (tester) async {
      await _pump(
        tester,
        FakeFeatureFlags.withMinVersion('1.0.0'),
        isWeb: true,
        locale: const Locale('en'),
      );

      expect(find.text(en.updateRequiredActionWeb), findsOneWidget);
      expect(find.text(en.updateRequiredWebTabsHint), findsOneWidget);
    });
  });

  group('appUpdateLauncherProvider', () {
    test('on Android opens the Play page of the flavor', () async {
      final opener = _LinkOpener();
      final container = ProviderContainer(
        overrides: [
          isWebProvider.overrideWithValue(false),
          flavorProvider.overrideWithValue(Flavor.prod),
          linkOpenerProvider.overrideWithValue(opener.call),
        ],
      );
      addTearDown(container.dispose);

      expect(await container.read(appUpdateLauncherProvider)(), isTrue);
      expect(opener.opened, [playStoreListing(Flavor.prod)]);
    });

    test('on web updates the page and opens no link', () async {
      final opener = _LinkOpener();
      final container = ProviderContainer(
        overrides: [
          isWebProvider.overrideWithValue(true),
          flavorProvider.overrideWithValue(Flavor.dev),
          linkOpenerProvider.overrideWithValue(opener.call),
        ],
      );
      addTearDown(container.dispose);

      // `updateWebApp` does nothing outside a browser.
      expect(await container.read(appUpdateLauncherProvider)(), isTrue);
      expect(opener.opened, isEmpty);
    });

    test('updateRequired follows min_app_version against the running '
        'version', () async {
      final flags = FakeFeatureFlags();
      final container = ProviderContainer(
        overrides: [
          featureFlagsProvider.overrideWithValue(flags),
          runningAppVersionProvider.overrideWithValue(_running),
        ],
      );
      addTearDown(container.dispose);
      final seen = <bool>[];
      container.listen(
        updateRequiredProvider,
        (_, next) => seen.add(next),
        fireImmediately: true,
      );
      await pumpEventQueue();

      flags.setMinVersion('0.1.1');
      await pumpEventQueue();
      flags.setMinVersion('0.1.0');
      await pumpEventQueue();

      expect(seen, [false, true, false]);
    });

    test('runningAppVersion is appVersion', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        container.read(runningAppVersionProvider),
        AppVersion.tryParse(appVersion),
      );
    });
  });

  testWidgets('S7 compact light golden', (tester) async {
    await _pump(tester, FakeFeatureFlags.withMinVersion('0.2.0'));
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/update_required_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
