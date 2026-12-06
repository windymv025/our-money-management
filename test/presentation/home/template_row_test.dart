import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/home/quick_record.dart';
import 'package:our_money/presentation/home/template_row.dart';
import 'package:our_money/presentation/templates/template_labels.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

Finder _chip(String id) => find.byKey(ValueKey('template-chip-$id'));

/// The record ledger, a deleted account "Cũ", and the templates "Đi chợ"
/// (no amount), "Cà phê" (45.000 ₫ on Ví), the transfer "Rút tiền"
/// (Techcombank → Ví) and "Hỏng" on the deleted account; a deleted
/// template too.
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedRecordLedger(server);
  seedAccount(server, account('acc-old', name: 'Cũ', deletedAt: seededAt));
  for (final t in [
    template(
      'market',
      name: 'Đi chợ',
      accountId: walletId,
      categoryId: marketId,
    ),
    template(
      'coffee',
      name: 'Cà phê',
      amount: vnd(45000),
      accountId: walletId,
      categoryId: travelId,
      sortOrder: 1,
    ),
    template(
      'withdraw',
      name: 'Rút tiền',
      kind: TransactionKind.transfer,
      accountId: bankId,
      toAccountId: walletId,
      sortOrder: 2,
    ),
    template(
      'broken',
      name: 'Hỏng',
      amount: vnd(1000),
      accountId: 'acc-old',
      categoryId: travelId,
      sortOrder: 3,
    ),
    template('gone', name: 'Đã xoá', deletedAt: seededAt),
  ]) {
    seedTemplate(server, t);
  }
  return server;
}

void main() {
  for (final (name, role) in [
    ('the owner', HouseholdRole.owner),
    ('an editor', HouseholdRole.editor),
  ]) {
    testWidgets('$name: "Mẫu giao dịch" right after "Ghi nhanh", one chip '
        'per live template in order', (tester) async {
      await pumpRecord(tester, _seeded(), role: role);

      double top(Finder finder) => tester.getTopLeft(finder).dy;
      final heading = find.text(_vi.navTemplates);
      expect(heading, findsOneWidget);
      expect(top(heading), greaterThan(top(find.byType(QuickRecordPanel))));
      expect(
        top(find.text(_vi.homeBalancesHeading)),
        greaterThan(top(_chip('market'))),
      );
      final lefts = [
        for (final id in ['market', 'coffee', 'withdraw', 'broken'])
          tester.getTopLeft(_chip(id)).dx,
      ];
      for (var i = 1; i < lefts.length; i++) {
        expect(lefts[i - 1], lessThan(lefts[i]));
      }
      expect(_chip('gone'), findsNothing);
      expect(
        tester.getTopLeft(_chip('coffee')).dx -
            tester.getTopRight(_chip('market')).dx,
        AppSpacing.spaceSm,
      );
    });
  }

  testWidgets('a chip: name and detail line, one button read as one '
      'sentence, DESIGN template-chip', (tester) async {
    await pumpRecord(tester, _seeded());

    expect(
      find.descendant(of: _chip('market'), matching: find.text('Ví')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _chip('coffee'),
        matching: find.text('45.000 ₫ · Ví'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _chip('withdraw'),
        matching: find.text('Techcombank → Ví'),
      ),
      findsOneWidget,
    );
    // The deleted account is left out.
    expect(
      find.descendant(of: _chip('broken'), matching: find.text('1.000 ₫')),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(_chip('coffee')),
      matchesSemantics(
        label: 'Cà phê, 45.000 đồng · Ví',
        isButton: true,
        hasTapAction: true,
      ),
    );

    final colors = AppColors.defaultLight;
    expect(
      tester.getSize(_chip('coffee')).height,
      greaterThanOrEqualTo(templateChipMinHeight),
    );
    final icon = tester.widget<Container>(
      find.descendant(of: _chip('coffee'), matching: find.byType(Container)),
    );
    expect((icon.decoration! as BoxDecoration).color, colors.primaryFixed);
    expect(tester.getSize(find.byWidget(icon)).width, templateIconSize);
    expect(
      tester
          .widget<Icon>(
            find.descendant(of: _chip('coffee'), matching: find.byType(Icon)),
          )
          .color,
      colors.onPrimaryFixedVariant,
    );
    final title = tester.widget<Text>(
      find.descendant(of: _chip('coffee'), matching: find.text('Cà phê')),
    );
    expect(title.style?.fontSize, AppTypography.labelLg.fontSize);
    final material = tester.widget<Material>(
      find.descendant(of: _chip('coffee'), matching: find.byType(Material)),
    );
    expect(material.color, colors.surfaceContainerLowest);
  });

  testWidgets('"Sửa" opens S31', (tester) async {
    final router = await pumpRecord(tester, _seeded());
    await tester.tap(find.byKey(const ValueKey('home-templates-edit')));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/templates');
  });

  testWidgets('no template: one "Tạo Mẫu" that opens the template form', (
    tester,
  ) async {
    final server = MemoryLedgerServer();
    seedRecordLedger(server);
    final router = await pumpRecord(tester, server);
    expect(find.text(_vi.navTemplates), findsOneWidget);
    final create = find.byKey(const ValueKey('home-templates-create'));
    expect(create, findsOneWidget);
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(currentPath(router), '/template/new');
  });

  testWidgets('while the ledger loads: the heading only, no "Tạo Mẫu" and '
      'no row; once loaded, the chips', (tester) async {
    final server = _seeded()..reachable = false;
    await pumpRecord(tester, server, settle: false);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(_vi.navTemplates), findsOneWidget);
    expect(find.byKey(const ValueKey('home-templates-create')), findsNothing);
    expect(find.byKey(const ValueKey('home-templates-row')), findsNothing);

    server.reachable = true;
    await tester.pumpAndSettle();
    expect(_chip('market'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-templates-create')), findsNothing);
  });

  testWidgets('a long name takes at most two lines, the detail one; the '
      'spoken label stays whole', (tester) async {
    final server = MemoryLedgerServer();
    seedRecordLedger(server);
    const long = 'Đi chợ cuối tuần ở chợ đầu mối cho cả nhà ăn cả tuần';
    seedTemplate(
      server,
      template('long', name: long, accountId: walletId, categoryId: travelId),
    );
    seedTemplate(
      server,
      template(
        'short',
        name: 'Cà phê',
        accountId: walletId,
        categoryId: travelId,
        sortOrder: 1,
      ),
    );
    await pumpRecord(tester, server);
    final name = tester.widget<Text>(
      find.descendant(of: _chip('long'), matching: find.text(long)),
    );
    expect(name.maxLines, 2);
    expect(name.overflow, TextOverflow.ellipsis);
    final detail = tester.widget<Text>(
      find.descendant(of: _chip('long'), matching: find.text('Ví')),
    );
    expect(detail.maxLines, 1);
    expect(tester.getSemantics(_chip('long')).label, contains(long));
    expect(tester.takeException(), isNull);
  });

  for (final (name, household) in [
    (
      'a locked editor',
      testHousehold(role: HouseholdRole.editor, writeLocked: true),
    ),
    ('a viewer', testHousehold(role: HouseholdRole.viewer)),
  ]) {
    testWidgets('$name: no template row', (tester) async {
      await pumpRecord(
        tester,
        _seeded(),
        households: FakeHouseholdRepository.owner(household),
      );
      expect(find.byType(HomeTemplates), findsNothing);
      expect(find.text(_vi.navTemplates), findsNothing);
      expect(_chip('market'), findsNothing);
    });
  }

  testWidgets('compact: no ‹ ›, the row scrolls sideways', (tester) async {
    await pumpRecord(tester, _seeded());
    expect(find.byKey(const ValueKey('home-templates-prev')), findsNothing);
    final before = tester.getTopLeft(_chip('coffee')).dx;
    await tester.drag(
      find.byKey(const ValueKey('home-templates-row')),
      const Offset(-200, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_chip('coffee')).dx, lessThan(before));
  });

  testWidgets('expanded: ‹ › scroll one view, each off at its end', (
    tester,
  ) async {
    final server = _seeded();
    for (var i = 0; i < 12; i++) {
      seedTemplate(
        server,
        template(
          'extra-$i',
          name: 'Mẫu thêm số $i',
          accountId: walletId,
          categoryId: travelId,
          sortOrder: 10 + i,
        ),
      );
    }
    await pumpRecord(tester, server, size: expandedSize);
    final prev = find.byKey(const ValueKey('home-templates-prev'));
    final next = find.byKey(const ValueKey('home-templates-next'));
    bool on(Finder button) =>
        tester.widget<IconButton>(button).onPressed != null;
    expect(prev, findsOneWidget);
    expect(on(prev), isFalse);
    expect(on(next), isTrue);
    expect(tester.widget<IconButton>(prev).tooltip, _vi.templatesPrevious);

    final start = tester.getTopLeft(_chip('market')).dx;
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_chip('market')).dx, lessThan(start));
    expect(on(prev), isTrue);
    for (var i = 0; i < 10 && on(next); i++) {
      await tester.tap(next);
      await tester.pumpAndSettle();
    }
    expect(on(next), isFalse);
    while (on(prev)) {
      await tester.tap(prev);
      await tester.pumpAndSettle();
    }
    expect(tester.getTopLeft(_chip('market')).dx, start);
  });

  testWidgets('200% text at 360 px, vi and en: nothing overflows', (
    tester,
  ) async {
    for (final locale in const [Locale('vi'), Locale('en')]) {
      await pumpRecord(tester, _seeded(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
      final server = MemoryLedgerServer();
      seedRecordLedger(server);
      await pumpRecord(tester, server, textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Home with templates compact light golden', (tester) async {
    await pumpRecord(tester, _seeded());
    await tester.scrollUntilVisible(
      _chip('market'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/home_templates_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
