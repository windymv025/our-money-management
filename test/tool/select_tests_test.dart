import 'package:flutter_test/flutter_test.dart';

import '../../tool/select_tests.dart';

void main() {
  const sources = {
    'test/domain/ledger/ledger_rules_test.dart':
        "import 'package:our_money/domain/ledger/ledger_rules.dart';",
    'test/domain/ledger/balances/balance_test.dart': '',
    'test/presentation/book/book_screen_test.dart':
        "import 'package:our_money/domain/ledger/ledger_store.dart';\n"
        "import '../../support/book_harness.dart';\n"
        "const golden = 'goldens/book_compact.png';",
    'test/presentation/book/book_table_test.dart':
        "const golden = 'goldens/book_table.png';",
    'test/presentation/book/rows/row_test.dart': '',
    'test/tool/make_e2e_gif_test.dart':
        "import '../../tool/make_e2e_gif.dart';",
    'test/support/book_harness.dart':
        "import 'package:our_money/presentation/book/book_screen.dart';",
    'test/support/design_md.dart': "const path = 'docs/DESIGN.md';",
    'test/presentation/theme/design_md_test.dart':
        "import '../../support/design_md.dart';",
  };

  Selection select(List<String> changed) =>
      selectTests(changed, sources, packageName: 'our_money');

  test('a changed test runs itself', () {
    expect(select(['test/presentation/book/book_table_test.dart']).files, [
      'test/presentation/book/book_table_test.dart',
    ]);
  });

  test('a lib file selects its mirror, its folder and its importers', () {
    expect(select(['lib/domain/ledger/ledger_rules.dart']).files, [
      'test/domain/ledger/balances/balance_test.dart',
      'test/domain/ledger/ledger_rules_test.dart',
    ]);
    expect(select(['lib/domain/ledger/ledger_store.dart']).files, [
      'test/domain/ledger/balances/balance_test.dart',
      'test/domain/ledger/ledger_rules_test.dart',
      'test/presentation/book/book_screen_test.dart',
    ]);
  });

  test('a tool file selects its test by mirror and by relative import', () {
    expect(select(['tool/make_e2e_gif.dart']).files, [
      'test/tool/make_e2e_gif_test.dart',
    ]);
  });

  test('a golden selects the test that names it, else its folder', () {
    expect(
      select(['test/presentation/book/goldens/linux/book_table.png']).files,
      ['test/presentation/book/book_table_test.dart'],
    );
    expect(select(['test/presentation/book/goldens/linux/unknown.png']).files, [
      'test/presentation/book/book_screen_test.dart',
      'test/presentation/book/book_table_test.dart',
    ]);
  });

  test('another file selects the importers of a helper that names it', () {
    expect(select(['docs/DESIGN.md']).files, [
      'test/presentation/theme/design_md_test.dart',
    ]);
  });

  test('files no test relates to select nothing', () {
    expect(
      select([
        'functions/src/index.ts',
        'test/rules/firestore.test.ts',
        'integration_test/app_test.dart',
        '_bmad-output/implementation-artifacts/sprint-status.yaml',
      ]).files,
      isEmpty,
    );
  });

  test('shared files need the whole suite', () {
    for (final path in [
      'pubspec.yaml',
      'pubspec.lock',
      'analysis_options.yaml',
      'test/flutter_test_config.dart',
      'test/services/impl/flutter_test_config.dart',
      'lib/l10n/app_vi.arb',
      'lib/app/router.dart',
      'lib/main.dart',
      'lib/presentation/theme/app_colors.dart',
      'lib/presentation/common/money_text.dart',
      'lib/domain/money/money.dart',
      'test/support/book_harness.dart',
    ]) {
      expect(
        select(['lib/domain/ledger/ledger_rules.dart', path]).fullReason,
        contains(path),
        reason: path,
      );
    }
  });

  test('ARB files that only gained keys select the l10n tests', () {
    const withL10n = {...sources, 'test/l10n/arb_keys_test.dart': ''};
    final scoped = selectTests(
      ['lib/l10n/app_vi.arb', 'lib/l10n/app_en.arb', 'tool/make_e2e_gif.dart'],
      withL10n,
      packageName: 'our_money',
      arbAdditionsOnly: true,
    );
    expect(scoped.fullReason, isNull);
    expect(scoped.files, [
      'test/l10n/arb_keys_test.dart',
      'test/tool/make_e2e_gif_test.dart',
    ]);
    // Other files under lib/l10n/ stay shared.
    expect(
      selectTests(
        ['lib/l10n/app_vi.arb', 'lib/l10n/l10n_helpers.dart'],
        withL10n,
        packageName: 'our_money',
        arbAdditionsOnly: true,
      ).fullReason,
      contains('lib/l10n/l10n_helpers.dart'),
    );
  });

  test('importsOf resolves package and relative imports', () {
    expect(
      importsOf(
        'test/a/b_test.dart',
        "import 'dart:io';\n"
            "import 'package:flutter_test/flutter_test.dart';\n"
            "import 'package:our_money/x/y.dart';\n"
            "export '../support/h.dart';\n"
            "import 'c.dart' show C;",
        'our_money',
      ),
      {'lib/x/y.dart', 'test/support/h.dart', 'test/a/c.dart'},
    );
  });

  test('packageNameOf reads the pubspec name', () {
    expect(packageNameOf('name: our_money\nversion: 1.0.0\n'), 'our_money');
  });
}
