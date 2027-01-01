import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_note_suggestion_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/transactions/note_suggestion_repository.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

const ValueKey<String> _list = ValueKey('record-note-suggestions');

Finder _row(int index) => find.byKey(ValueKey('note-suggestion-$index'));

/// A suggestion of the test household used at minute [minute].
NoteSuggestion _suggestion(
  String id,
  String text, {
  int minute = 0,
  String householdId = testHouseholdId,
}) => NoteSuggestion(
  id: id,
  householdId: householdId,
  text: text,
  lastUsedAt: DateTime.utc(2026, 12, 1, 8, minute),
);

/// The texts of the rows shown, in order.
List<String> _rowTexts(WidgetTester tester) => [
  for (var i = 0; tester.any(_row(i)); i++)
    tester
        .widget<Text>(find.descendant(of: _row(i), matching: find.byType(Text)))
        .textSpan!
        .toPlainText(),
];

/// The bold parts of row [index].
List<String> _boldOf(WidgetTester tester, int index) {
  final span = tester
      .widget<Text>(
        find.descendant(of: _row(index), matching: find.byType(Text)),
      )
      .textSpan!;
  final bold = <String>[];
  span.visitChildren((child) {
    if (child is TextSpan &&
        child.style?.fontWeight == FontWeight.w700 &&
        child.text != null) {
      bold.add(child.text!);
    }
    return true;
  });
  return bold;
}

/// The note field's text.
TextEditingValue _noteValue(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(recordNote)).controller!.value;

/// Whether the focus is in the note field.
bool _noteFocused(WidgetTester tester) {
  final focused = FocusManager.instance.primaryFocus;
  return focused != null &&
      focused == tester.widget<TextField>(find.byKey(recordNote)).focusNode;
}

/// Types [text] in the note field and lets the list settle.
Future<void> _typeNote(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.byKey(recordNote));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(recordNote), text);
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;
  late MemoryLedgerServer server;
  late MemoryNoteSuggestionRepository suggestions;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  setUp(() {
    server = MemoryLedgerServer();
    seedRecordLedger(server);
    seedLastUsed(server, walletId);
    suggestions = MemoryNoteSuggestionRepository()
      ..seed(testUser.uid, [
        _suggestion('s1', 'Big C Thăng Long', minute: 3),
        _suggestion('s2', 'Big C – sữa cho Bin', minute: 2),
        _suggestion('s3', 'Đi chợ', minute: 1),
        // Another household's note never shows here.
        _suggestion('s4', 'Big Mart', minute: 9, householdId: 'other-hh'),
      ]);
  });

  Future<void> pumpForm(WidgetTester tester, {Size size = compactSize}) async {
    await pumpRecord(
      tester,
      server,
      size: size,
      overrides: [
        noteSuggestionRepositoryProvider.overrideWithValue(suggestions),
      ],
    );
    if (size == expandedSize) {
      await openNewRecord(tester, TransactionKind.expense);
    } else {
      await openWithFab(tester);
    }
  }

  testWidgets('typing shows the matching notes under the field, the match '
      'in bold, read as "N gợi ý"', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpForm(tester);
    expect(find.byKey(_list), findsNothing);

    await _typeNote(tester, 'big');
    expect(find.byKey(_list), findsOneWidget);
    expect(_rowTexts(tester), ['Big C Thăng Long', 'Big C – sữa cho Bin']);
    expect(_boldOf(tester, 0), ['Big']);
    expect(_boldOf(tester, 1), ['Big']);
    expect(
      tester.getSemantics(find.byKey(_list)),
      isSemantics(label: vi.recordNoteSuggestionCount(2)),
    );
    expect(vi.recordNoteSuggestionCount(2), '2 gợi ý');
    expect(
      tester.getSemantics(find.byKey(_list)),
      isSemantics(isLiveRegion: true),
    );
    expect(
      tester.getSemantics(_row(0)),
      isSemantics(
        label: 'Big C Thăng Long',
        isButton: true,
        hasTapAction: true,
        isSelected: false,
      ),
    );
    // Right under the field, in the form.
    final field = tester.getRect(find.byKey(recordNote));
    final list = tester.getRect(find.byKey(_list));
    expect(list.top, greaterThanOrEqualTo(field.bottom));
    expect(list.top - field.bottom, lessThan(16));
    expect(tester.getSize(_row(0)).height, greaterThanOrEqualTo(48));

    // Without diacritics.
    await _typeNote(tester, 'di cho');
    expect(_rowTexts(tester), ['Đi chợ']);
    expect(_boldOf(tester, 0), ['Đi chợ']);
    semantics.dispose();
  });

  testWidgets('a blank field or no match shows no list', (tester) async {
    await pumpForm(tester);
    await _typeNote(tester, '   ');
    expect(find.byKey(_list), findsNothing);
    await _typeNote(tester, 'xyz');
    expect(find.byKey(_list), findsNothing);
    // Only the note equal to the text would match: it is left out.
    await _typeNote(tester, 'Đi chợ');
    expect(find.byKey(_list), findsNothing);
  });

  testWidgets('tapping a row fills the note, cursor at the end, focus kept; '
      'the list opens again when the text changes', (tester) async {
    await pumpForm(tester);
    await _typeNote(tester, 'big');
    await tester.tap(_row(1));
    await tester.pumpAndSettle();

    expect(_noteValue(tester).text, 'Big C – sữa cho Bin');
    expect(
      _noteValue(tester).selection,
      const TextSelection.collapsed(offset: 'Big C – sữa cho Bin'.length),
    );
    expect(_noteFocused(tester), isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(find.byKey(_list), findsNothing);

    await _typeNote(tester, 'Big C');
    expect(find.byKey(_list), findsOneWidget);
  });

  testWidgets('↓ ↓ Enter fills the second row; ↑ goes back; no wrapping', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpForm(tester);
    await _typeNote(tester, 'big');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(_row(0)), isSemantics(isSelected: true));
    final colors = tester.element(_row(0)).appColors;
    expect(
      tester
          .widget<Material>(
            find.descendant(of: _row(0), matching: find.byType(Material)),
          )
          .color,
      colors.surfaceContainerHigh,
    );
    // ↓ past the last row and ↑ past the first stay where they are.
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    }
    await tester.pumpAndSettle();
    expect(tester.getSemantics(_row(1)), isSemantics(isSelected: true));
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    }
    await tester.pumpAndSettle();
    expect(tester.getSemantics(_row(0)), isSemantics(isSelected: true));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isTrue);
    await tester.pumpAndSettle();
    expect(_noteValue(tester).text, 'Big C – sữa cho Bin');
    expect(find.byKey(_list), findsNothing);
    expect(_noteFocused(tester), isTrue);
    semantics.dispose();
  });

  testWidgets('Numpad Enter fills too', (tester) async {
    await pumpForm(tester);
    await _typeNote(tester, 'big');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
    await tester.pumpAndSettle();
    expect(_noteValue(tester).text, 'Big C Thăng Long');
  });

  testWidgets('Enter with no row chosen is left to the field (a new line)', (
    tester,
  ) async {
    await pumpForm(tester);
    await _typeNote(tester, 'big');
    final semantics = tester.ensureSemantics();
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
    // ↑ with no row chosen is the field's too: it moves the cursor up.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(_noteValue(tester).text, 'big');
    expect(
      _noteValue(tester).selection,
      const TextSelection.collapsed(offset: 0),
    );
    expect(find.byKey(_list), findsOneWidget);
    expect(tester.getSemantics(_row(0)), isSemantics(isSelected: false));
    semantics.dispose();
  });

  testWidgets('Esc closes the list and S11 stays; Esc again closes S11 as '
      'before', (tester) async {
    await pumpForm(tester);
    await _typeNote(tester, 'big');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isTrue);
    await tester.pumpAndSettle();
    expect(find.byKey(_list), findsNothing);
    expect(find.byType(RecordFormScreen), findsOneWidget);
    expect(find.text(vi.recordDiscardTitle), findsNothing);
    expect(_noteValue(tester).text, 'big');
    expect(_noteFocused(tester), isTrue);

    // No list now: Esc reaches the form, which asks to discard the note.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text(vi.recordDiscardTitle), findsOneWidget);
  });

  testWidgets('after Esc the list shows again once the text changed, even '
      'back to the same text', (tester) async {
    await pumpForm(tester);
    await _typeNote(tester, 'big');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(_list), findsNothing);

    await _typeNote(tester, 'bigx');
    expect(find.byKey(_list), findsNothing);
    await _typeNote(tester, 'big');
    expect(find.byKey(_list), findsOneWidget);
    expect(_rowTexts(tester), ['Big C Thăng Long', 'Big C – sữa cho Bin']);
  });

  testWidgets('a failed read of the suggestions: S11 opens, takes a note and '
      'shows no list', (tester) async {
    await pumpRecord(
      tester,
      server,
      overrides: [
        noteSuggestionRepositoryProvider.overrideWithValue(
          _FailingRepository(),
        ),
      ],
    );
    await openWithFab(tester);
    expect(find.byType(RecordFormScreen), findsOneWidget);

    await _typeNote(tester, 'big');
    expect(_noteValue(tester).text, 'big');
    expect(find.byKey(_list), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the list hides when the field loses the focus', (tester) async {
    await pumpForm(tester);
    await _typeNote(tester, 'big');
    expect(find.byKey(_list), findsOneWidget);
    await tapShown(tester, find.byKey(recordAmount));
    expect(_noteFocused(tester), isFalse);
    expect(find.byKey(_list), findsNothing);
  });

  testWidgets('the list stays above the Save bar while the system keyboard '
      'slides in', (tester) async {
    addTearDown(tester.view.resetViewInsets);
    await pumpForm(tester);
    await _typeNote(tester, 'big');
    expect(find.byKey(_list), findsOneWidget);

    // The keyboard comes in over a few frames, after the list opened.
    for (final inset in [120.0, 240.0, 320.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    final saveTop = tester.getRect(find.byKey(recordSave)).top;
    expect(
      tester.getRect(find.byKey(_list)).bottom,
      lessThanOrEqualTo(saveTop),
    );
    expect(_row(1).hitTestable(), findsOneWidget);
  });

  testWidgets('expanded: the panel shows the list under its note field', (
    tester,
  ) async {
    await pumpForm(tester, size: expandedSize);
    expect(find.byType(RecordFormPanel), findsOneWidget);
    await _typeNote(tester, 'cho');
    expect(
      find.descendant(
        of: find.byType(RecordFormPanel),
        matching: find.byKey(_list),
      ),
      findsOneWidget,
    );
    expect(_rowTexts(tester), ['Big C – sữa cho Bin', 'Đi chợ']);
    await tester.tap(_row(1));
    await tester.pumpAndSettle();
    expect(_noteValue(tester).text, 'Đi chợ');
  });

  testWidgets('S11 compact light golden: the note suggestions', (tester) async {
    await pumpForm(tester);
    await _typeNote(tester, 'big');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/record_note_suggestions_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}

/// Suggestions that cannot be read, as when the index is not deployed.
final class _FailingRepository implements NoteSuggestionRepository {
  @override
  Stream<StoredNoteSuggestions> watch(String uid, String householdId) =>
      Stream.error(StateError('failed-precondition'));

  @override
  Future<Result<void, Failure>> save(
    String uid,
    List<NoteSuggestion> suggestions,
  ) async => const Ok(null);

  @override
  Stream<DateTime?> watchClearedAt(String uid) => Stream.value(null);

  @override
  Future<Result<void, Failure>> clear(String uid, DateTime at) async =>
      const Ok(null);
}
