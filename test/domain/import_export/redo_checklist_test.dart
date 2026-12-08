import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/import_export/redo_checklist.dart';

void main() {
  const baseline = RedoCounts(recurring: 1, templates: 2);

  bool done(
    RedoItem item, {
    Set<RedoItem> ticked = const {},
    RedoCounts current = baseline,
  }) =>
      redoItemDone(item, ticked: ticked, baseline: baseline, current: current);

  test('nothing is done right after the import', () {
    for (final item in redoItems) {
      expect(done(item), isFalse, reason: item.name);
    }
  });

  test('a ticked item is done', () {
    expect(
      done(RedoItem.cardSettings, ticked: {RedoItem.cardSettings}),
      isTrue,
    );
    expect(done(RedoItem.dayNotes, ticked: {RedoItem.cardSettings}), isFalse);
  });

  test('a new rule, template or plan ticks its item only', () {
    const current = RedoCounts(recurring: 2, templates: 2, installments: 1);
    expect(done(RedoItem.recurring, current: current), isTrue);
    expect(done(RedoItem.installments, current: current), isTrue);
    expect(done(RedoItem.templates, current: current), isFalse);
  });

  test('a new budget ticks the budgets item only', () {
    const current = RedoCounts(budgets: 1);
    expect(done(RedoItem.budgets, current: current), isTrue);
    expect(done(RedoItem.recurring, current: current), isFalse);
    expect(done(RedoItem.budgets), isFalse);
    expect(RedoItem.budgets.linked, isTrue);
  });

  test('only items with a screen are linked; the rest are plain text', () {
    final plain = redoItems.where((item) => !item.linked).toSet();
    expect(plain, {RedoItem.dayNotes, RedoItem.photos});
  });
}
