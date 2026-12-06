import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/consent/consent_screen.dart';
import 'package:our_money/presentation/home_screen_hint/home_screen_hint_sheet.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/auth_harness.dart';
import '../../support/design_md.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_home_screen_hint_service.dart';

/// Operating systems with their own goldens: run `flutter test
/// --update-goldens` on both (Linux in WSL on Windows) after an intended UI
/// change.
const Set<String> goldenPlatforms = {'linux', 'windows'};

final Finder _sheet = find.byType(HomeScreenHintSheet);

Finder _inSheet(Finder matching) =>
    find.descendant(of: _sheet, matching: matching);

/// Opens the app signed in with consent, on Home, with [hint].
Future<void> _pumpHome(
  WidgetTester tester,
  FakeHomeScreenHintService hint, {
  Locale locale = fallbackLocale,
  Size size = const Size(360, 800),
  double textScale = 1,
}) => pumpAuthApp(
  tester,
  auth: FakeAuthService.signedIn(),
  consent: FakeConsentRepository.accepted(),
  homeScreenHint: hint,
  location: '/home',
  locale: locale,
  size: size,
  textScale: textScale,
);

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('S5 shows once after sign-in and consent, never over S1 or S2, '
      'and is marked as shown before it opens', (tester) async {
    final auth = FakeAuthService.signedOut();
    final consent = FakeConsentRepository.none();
    final sheetOpenWhenMarked = <bool>[];
    final hint = FakeHomeScreenHintService(
      onMarkShown: () => sheetOpenWhenMarked.add(_sheet.evaluate().isNotEmpty),
    );
    await pumpAuthApp(
      tester,
      auth: auth,
      consent: consent,
      homeScreenHint: hint,
      location: '/home',
    );

    // S1.
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(_sheet, findsNothing);

    // Signed in, no consent yet: S2.
    auth.emit(testUser);
    await tester.pumpAndSettle();
    expect(find.byType(ConsentScreen), findsOneWidget);
    expect(_sheet, findsNothing);
    expect(hint.marks, 0);

    // Consent: the app opens, then S5 over it.
    consent.emit(acceptedConsent());
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
    expect(_sheet, findsOneWidget);
    expect(hint.marks, 1);
    expect(sheetOpenWhenMarked, [false]);
    expect(_inSheet(find.text(vi.homeScreenHintTitle)), findsOneWidget);

    // "Đóng" closes it; another tab does not bring it back.
    await tester.tap(_inSheet(find.widgetWithText(TextButton, vi.commonClose)));
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text(AppDestination.book.label(vi)),
      ),
    );
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);

    // Signed out and in again in the same run: not again.
    auth.emit(null);
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
    auth.emit(testUser);
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
    expect(_sheet, findsNothing);
    expect(hint.marks, 1);
  });

  testWidgets('closing S5 with the scrim also keeps it closed', (tester) async {
    final hint = FakeHomeScreenHintService();
    await _pumpHome(tester, hint);
    expect(_sheet, findsOneWidget);

    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();

    expect(_sheet, findsNothing);
    expect(hint.marks, 1);
  });

  for (final (name, hint) in [
    (
      'not a Safari tab on an iPhone',
      FakeHomeScreenHintService(inIphoneSafariTab: false),
    ),
    ('shown before on this device', FakeHomeScreenHintService(wasShown: true)),
  ]) {
    testWidgets('S5 does not show when $name', (tester) async {
      await _pumpHome(tester, hint);

      expect(find.byType(AppShell), findsOneWidget);
      expect(_sheet, findsNothing);
      expect(hint.marks, 0);
    });
  }

  testWidgets('by default (Android, desktop, tests) S5 never shows', (
    tester,
  ) async {
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      location: '/home',
    );

    expect(find.byType(AppShell), findsOneWidget);
    expect(_sheet, findsNothing);
  });

  testWidgets('S5 in Vietnamese: title, "Đóng", intro, three steps and two '
      'reasons', (tester) async {
    await _pumpHome(tester, FakeHomeScreenHintService());

    for (final text in [
      vi.homeScreenHintTitle,
      vi.commonClose,
      vi.homeScreenHintIntro,
      vi.homeScreenHintStepShare,
      vi.homeScreenHintStepAdd,
      vi.homeScreenHintStepConfirm,
      vi.homeScreenHintWhyHeading,
      vi.homeScreenHintWhyData,
      vi.homeScreenHintWhyReminders,
    ]) {
      expect(_inSheet(find.text(text)), findsOneWidget, reason: text);
    }
    for (final icon in [
      Symbols.ios_share_rounded,
      Symbols.add_box_rounded,
      Symbols.check_circle_rounded,
    ]) {
      expect(_inSheet(find.byIcon(icon)), findsOneWidget);
    }
    expect(vi.commonClose, 'Đóng');
    expect(vi.homeScreenHintTitle, 'Thêm OurMoney vào màn hình chính');
  });

  testWidgets('S5 in English', (tester) async {
    await _pumpHome(
      tester,
      FakeHomeScreenHintService(),
      locale: const Locale('en'),
    );

    expect(_inSheet(find.text(en.homeScreenHintTitle)), findsOneWidget);
    expect(_inSheet(find.text(en.commonClose)), findsOneWidget);
    expect(_inSheet(find.text(en.homeScreenHintWhyReminders)), findsOneWidget);
    expect(en.homeScreenHintTitle, 'Add OurMoney to your Home Screen');
  });

  testWidgets('the title is a heading, "Đóng" has focus and is at least '
      '48 × 48, every text has WCAG contrast on the sheet, and the sheet '
      'meets the tap target guideline', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpHome(tester, FakeHomeScreenHintService());

    expect(
      tester.getSemantics(_inSheet(find.text(vi.homeScreenHintTitle))),
      isSemantics(label: vi.homeScreenHintTitle, isHeader: true),
    );
    final close = _inSheet(find.widgetWithText(TextButton, vi.commonClose));
    final size = tester.getSize(close);
    expect(size.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
    expect(size.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
    final focused = FocusManager.instance.primaryFocus?.context;
    expect(
      focused?.findAncestorWidgetOfExactType<TextButton>(),
      tester.widget<TextButton>(close),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    // The colours as drawn, with the guideline's own WCAG thresholds.
    final background = tester
        .widget<Material>(
          find
              .descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(Material),
              )
              .first,
        )
        .color!;
    const guideline = MinimumTextContrastGuideline();
    final texts = _inSheet(find.byType(Text)).evaluate();
    expect(texts, isNotEmpty);
    for (final element in texts) {
      final style = tester
          .widget<RichText>(
            find.descendant(
              of: find.byElementPredicate((e) => e == element),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!;
      final ratio =
          (background.computeLuminance() + 0.05) /
          (style.color!.computeLuminance() + 0.05);
      expect(
        ratio,
        greaterThanOrEqualTo(
          guideline.targetContrastRatio(
            style.fontSize,
            bold: style.fontWeight == FontWeight.bold,
          ),
        ),
        reason: (element.widget as Text).data,
      );
    }
    semantics.dispose();
  });

  // textContrastGuideline takes the most frequent dark pixel colour in each
  // text's box. At 100 % the strokes of 14 px body text are about one pixel
  // wide, so on Linux an anti-aliasing grey can win that vote over the real
  // text colour. At 200 % (the largest text size, NFR-11) the strokes are
  // solid, and the guideline still asks 4.5:1 for 14 px text. The view is
  // tall enough that no text is scrolled away and skipped.
  testWidgets('at 200 % text the sheet meets the text contrast guideline', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pumpHome(
      tester,
      FakeHomeScreenHintService(),
      size: const Size(360, 1600),
      textScale: 2,
    );

    final texts = _inSheet(find.byType(Text));
    expect(texts.hitTestable().evaluate(), hasLength(texts.evaluate().length));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });

  group('DESIGN bottom-sheet', () {
    final frontmatter = readDesignFrontmatter();
    final tokens =
        (frontmatter['components'] as YamlMap)['bottom-sheet'] as YamlMap;

    String ref(String key, String group) {
      final match = RegExp('^\\{$group\\.([\\w-]+)\\}\$')
          .firstMatch('${tokens[key]}');
      expect(match, isNotNull, reason: '$key: ${tokens[key]}');
      return match!.group(1)!;
    }

    testWidgets('S5 uses the bottom-sheet tokens', (tester) async {
      await _pumpHome(tester, FakeHomeScreenHintService());
      final colors = AppColors.defaultLight;

      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.color, colors[ref('background', 'colors')]);
      expect(
        material.shape,
        RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(radiusTokens[ref('radius', 'rounded')]!),
          ),
        ),
      );

      final sheetTheme = Theme.of(tester.element(_sheet)).bottomSheetTheme;
      expect(sheetTheme.showDragHandle, isTrue);
      expect(sheetTheme.dragHandleColor, colors[ref('handleColor', 'colors')]);
      final handle = RegExp(r'^(\d+)px x (\d+)px$')
          .firstMatch('${tokens['handleSize']}')!;
      expect(
        sheetTheme.dragHandleSize,
        Size(double.parse(handle.group(1)!), double.parse(handle.group(2)!)),
      );

      final barrier = tester
          .widgetList<ModalBarrier>(find.byType(ModalBarrier))
          .last;
      expect(
        barrier.color,
        colors[ref('scrim', 'colors')].withValues(
          alpha: (tokens['scrimOpacity'] as num).toDouble(),
        ),
      );

      final title = tester.widget<Text>(
        _inSheet(find.text(vi.homeScreenHintTitle)),
      );
      expect(title.style!.fontSize, AppTypography.headlineSm.fontSize);
      expect(title.style!.fontWeight, AppTypography.headlineSm.fontWeight);
      expect(title.style!.color, colors.onSurface);
      final reason = tester.widget<Text>(
        _inSheet(find.text(vi.homeScreenHintWhyData)),
      );
      expect(reason.style!.fontSize, AppTypography.bodyMd.fontSize);
      expect(reason.style!.color, colors.onSurfaceVariant);
    });
  });

  testWidgets('S5 compact light golden', (tester) async {
    await _pumpHome(tester, FakeHomeScreenHintService());
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/home_screen_hint_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
