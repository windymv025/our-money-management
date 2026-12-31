# Riverpod guide

How OurMoney uses Riverpod 3 (`flutter_riverpod`, `riverpod_annotation`, `riverpod_generator`). Every story that adds or changes a provider or a screen follows it. The code review checks it (see the checklist at the end). The goal: a screen rebuilds only what changed, and no work over the whole ledger runs inside `build`.

The spine and AGENTS.md still come first: Ports & Adapters layout, one `LedgerStore` per household, all writes through `LedgerWriter`, `domain/` in pure Dart.

## 1. Where providers live

- App-wide sources and services go in `lib/app/providers.dart`: auth, the household, `ledgerBackendProvider`, `ledgerScopeProvider`, `ledgerStoreProvider`, `ledgerStateProvider`, `ledgerWriterProvider`, settings, the clock (`appClockProvider`) and the language (`appLanguageProvider`).
- Providers of a feature go in `lib/presentation/<feature>/<feature>_providers.dart` (for example `book/book_providers.dart`). Mutable UI state goes in a `*_controller.dart` there.
- `domain/` never imports Riverpod. A provider calls a pure `domain/` function and returns its result.
- A screen never builds its own Firestore query or stream. It reads `ledgerStateProvider`, or a provider derived from it.

## 2. Declaring providers

- Use codegen only: `@riverpod` / `@Riverpod(...)` with a `part '<file>.g.dart';`. Do not hand-write `Provider(...)`, `StateProvider`, `StateNotifierProvider` or `ChangeNotifierProvider`. The two hand-written providers that are left (`canRecordProvider` in `shell/app_shell.dart` and `keyboardHubProvider` in `shell/keyboard_hub.dart`) are legacy; do not copy them.
- A plain function (`Foo foo(Ref ref)`) is for a value derived from other providers. A class (`class Foo extends _$Foo`) is for state the user changes; its methods change that state.
- Auto-dispose is the default. Use `@Riverpod(keepAlive: true)` only for app-wide sources that must outlive a screen: backends, the store, the scope, settings, sync, and caches that are expensive to rebuild and shared by several screens. A value derived for one screen stays auto-dispose.
- A family parameter (an argument after `Ref`) must have stable `==`: an id `String`, an `int`, an enum, a record, or a freezed class. Never pass a closure, a `List` or `Map` built in `build`, or a `DateTime.now()`.
- Name a provider by what it returns (`bookAccountExpenses`, `homeTotals`), not by the screen that uses it.

## 3. Derived data belongs in providers, not in `build`

Any work that goes over the ledger, such as balances, totals, grouping by day, account layout, trends or budgets, runs in a provider. It never runs in a widget's `build`.

```dart
// Bad: runs over every transaction on every rebuild of the screen.
Widget build(BuildContext context, WidgetRef ref) {
  final state = ref.watch(ledgerStateProvider).value;
  final layout = accountLayout(state!.snapshot, ...);
  final totals = incomeExpenseTotals(state.snapshot, ...);
  ...
}

// Good: computed once per ledger change, shared by every widget that needs it.
// (Illustrative names; homePeriodProvider stands for whatever gives the range.)
@riverpod
HomeTotals homeTotals(Ref ref) {
  final snapshot = ref.watch(bookSnapshotProvider);
  final period = ref.watch(homePeriodProvider);
  return incomeExpenseTotals(snapshot, from: period.first, to: period.last);
}
```

- One derived value per provider. A screen that needs three values watches three providers, so a change to one input does not recompute the other two.
- Inside a derived provider, use `.select` to watch only the inputs it needs. `bookAccountExpenses` in `book/book_providers.dart` is the model: it selects `range` and `currency` from `bookViewProvider`, not the whole view.
- Riverpod 3 tells listeners only when the new value is not `==` the old one. Return immutable values with value equality (freezed classes, records, or `const` empty lists) so a recompute that gives the same result rebuilds nothing.
- When a screen keeps a local setting (a tab, a mode, a range), put it in a small notifier or pass it as a family argument. Do not recompute in `build` after `setState`.

## 4. Watch narrowly

- `ref.watch(x)` rebuilds the widget whenever `x` changes. Watch the smallest thing the widget shows:

```dart
// Bad: every row rebuilds when any pending id changes.
final pending = isEntryPending(entry, ref.watch(pendingIdsProvider));

// Good: this row rebuilds only when its own pending state flips.
final pending = ref.watch(pendingIdsProvider.select((ids) => ids.contains(entry.id)));
```

- A row, a tile or a chip in a long list never watches `ledgerStateProvider`, `bookSnapshotProvider` or another provider that changes with the whole ledger. The list watches once, then passes each row what it shows (the entry, its labels, flags) through the constructor. If a row needs live data of its own, use a family keyed by its id, or `.select` on the id.
- Build labels and other lookups shared by every row, such as `BookLabels`, account and category names, and member names, once in a provider. Do not build them again in each row.
- Split a big screen into smaller `ConsumerWidget`s, each watching what it shows, so a change to the header does not rebuild the list.
- Do not watch a provider only to read it once in a callback. Use `ref.read` inside the callback.

## 5. `watch`, `read`, `listen`

| Use | Where | For |
|---|---|---|
| `ref.watch` | `build`, and the body of a provider | Values the widget or provider depends on |
| `ref.read` | Callbacks (`onPressed`, `onChanged`), notifier methods | One-off reads and calling notifier methods. Never in `build` to "avoid a rebuild": that shows stale data |
| `ref.listen` | `build` of a `ConsumerWidget`, or a provider | Side effects of a change: a snackbar, navigation, haptics. Never `setState` in response to a watched value |

- In a notifier, check `ref.mounted` after every `await` before you touch `state`. A provider that holds a resource (a stream, a timer, a store) registers `ref.onDispose` to close it (as `ledgerStoreProvider` does).
- Async providers return `AsyncValue`. Handle `loading` and `error` on purpose, using `isLedgerLoading`, `.value` with a default, or `when` / `switch`. Never `await ref.watch(x.future)` in `build`.

## 6. Writes and side effects

- A provider's body (`build` of a notifier, or a functional provider) never writes. It does not write to the ledger, start a Command, log analytics or navigate.
- A user action calls a notifier method or a use case. Ledger writes go through the use case → `LedgerWriter` (`ledgerWriterProvider`), never straight to a repository from a widget.
- Optimistic UI comes from `OptimisticLedgerWriter`; do not keep a second copy of ledger data in a notifier.

## 7. Lists and rows

These are not Riverpod rules, but they decide whether the rules above pay off:

- A list whose length depends on data uses a lazy builder: `ListView.builder`, `SliverList.builder`, `SliverGrid.builder` or `ReorderableListView.builder`. Do not use `SingleChildScrollView` + `Column` with a `for` over the data, a `shrinkWrap` list inside another scroll view, or `GridView.count` over many items.
- Give rows stable keys from their id (`ValueKey(id)`), use `const` constructors where you can, and pass data in, not providers.
- Keep rows cheap. Avoid `IntrinsicHeight`/`IntrinsicWidth`, a `LayoutBuilder` per row, measuring text with `TextPainter` in `build`, and `Opacity` around content (bake the alpha into the colour instead). Wrap a chart's `CustomPaint` in a `RepaintBoundary`.
- Create `NumberFormat` and `DateFormat` once per language and reuse them (a `static final` map or a provider). Never build a formatter per call or per row.

## 8. Tests

- Unit-test derived providers with a `ProviderContainer` and overrides (`overrideWithValue` for repositories, the memory `LedgerBackend` for the ledger), as `test/app/account_providers_test.dart` does. Check the value, and for providers that matter to performance, check that an unrelated change does not notify listeners (`container.listen` and count the calls).
- Widget tests use `ProviderScope(overrides: [...])`. Never Firebase or a live service.
- Run `dart run build_runner build` after changing a provider. `*.g.dart` is never committed.

## 9. Review checklist

The code review flags each of these as a finding:

1. A hand-written `Provider`, `StateProvider`, `StateNotifierProvider` or `ChangeNotifierProvider`, or a `ChangeNotifier` used for state.
2. Aggregation over the ledger (balances, totals, layout, trends, grouping) inside a widget's `build`.
3. A row or tile of a list watching `ledgerStateProvider`, `bookSnapshotProvider` or another whole-ledger provider, or building shared labels itself.
4. `ref.watch` of a whole object where the widget uses one field (missing `.select`).
5. `ref.read` in `build`, or `ref.watch` in a callback.
6. Writes, navigation or analytics in a provider body; ledger writes that skip the use case and `LedgerWriter`.
7. `keepAlive: true` on a screen-only derived value, or a missing `ref.onDispose` for a resource.
8. A family argument without stable `==`.
9. Missing `ref.mounted` check after `await` in a notifier.
10. A data-driven list that is not lazy, or a formatter created per call or per row.
11. A derived provider without a unit test.
