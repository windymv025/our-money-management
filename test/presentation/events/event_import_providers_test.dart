import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/events/event_import_providers.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  test('the mapping options are the usable accounts and the expense '
      'categories by level, sorted by name', () {
    final container = ProviderContainer(
      overrides: [
        bookSnapshotProvider.overrideWithValue(
          LedgerSnapshot(
            accounts: [
              account('b', name: 'Bê'),
              account('h', hidden: true),
            ],
            categories: [
              category('z', name: 'Z'),
              category('a', name: 'A'),
              category('c', name: 'C', parentId: 'a'),
              category('i', name: 'I', kind: CategoryKind.income),
            ],
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final options = container.read(eventImportOptionsProvider);

    expect(options.accounts, [('b', 'Bê')]);
    expect(options.categories, [('a', 'A'), ('z', 'Z')]);
    expect(options.subcategories, [('c', 'C')]);
  });

  test('no import of the event: no batches and no batch', () {
    final container = ProviderContainer(
      overrides: [bookSnapshotProvider.overrideWithValue(LedgerSnapshot())],
    );
    addTearDown(container.dispose);

    expect(container.read(eventImportBatchesProvider('E')).batches, isEmpty);
    expect(container.read(eventImportBatchProvider('E', 'b')), isNull);
  });
}
