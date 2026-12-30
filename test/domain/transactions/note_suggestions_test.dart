import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

const String _hid = '019a0000-0000-7000-8000-000000000001';

/// A stored suggestion used at minute [minute] of a fixed day.
NoteSuggestion _stored(
  String id,
  String text, {
  int minute = 0,
  String householdId = _hid,
}) => NoteSuggestion(
  id: id,
  householdId: householdId,
  text: text,
  lastUsedAt: _at(minute),
);

DateTime _at(int minute) => DateTime.utc(2026, 12, 1, 8, minute);

/// An expense on account `A` with [note], edited at minute [minute].
Transaction _noted(
  String id,
  String note, {
  int minute = 0,
  DateTime? deletedAt,
  String account = 'A',
}) => expense(
  id,
  amount: vnd(10000),
  note: note,
  account: owned(account),
  deletedAt: deletedAt,
).copyWith(editedAt: _at(minute));

List<String> _texts(List<NoteSuggestionMatch> matches) => [
  for (final match in matches) match.text,
];

String _bold(NoteSuggestionMatch match) =>
    match.text.substring(match.matchStart, match.matchEnd);

/// One member of household [_hid] on a shared memory server: their own
/// store (the ledger as they see it) and use cases writing as them.
final class _Member {
  new(MemoryLedgerServer server, this.scope) {
    final backend = MemoryLedgerBackend(server);
    store = LedgerStore(backend.source(scope));
    var count = 0;
    useCases = TransactionUseCases(
      OptimisticLedgerWriter(
        backend.writer(scope, (id) => store.current.snapshot.account(id)),
        store,
      ),
      newId: () => '${scope.membershipId}-tx${++count}',
    );
  }

  final LedgerScope scope;
  late final LedgerStore store;
  late final TransactionUseCases useCases;

  Future<LedgerSnapshot> loaded() async =>
      (await store.watch().firstWhere((state) => state.loaded)).snapshot;

  /// Records an expense of 50.000 in "food" from [accountId] with [note],
  /// and returns its ID.
  Future<String> recordExpense(String accountId, String note) async {
    final result = await useCases.record(
      snapshot: await loaded(),
      draft: TransactionDraft(
        kind: TransactionKind.expense,
        amount: vnd(50000),
        categoryId: 'food',
        accountId: accountId,
        occurredOn: fixedDay,
        occurredAt: fixedMoment,
        note: note,
      ),
    );
    expect(result.isOk, isTrue, reason: '$result');
    return (result as Ok<Transaction, Failure>).value.id;
  }

  /// The snapshot once the store has transaction [id].
  Future<LedgerSnapshot> having(String id) async =>
      (await store.watch().firstWhere(
        (state) => state.snapshot.transaction(id) != null,
      )).snapshot;
}

void main() {
  group('noteSuggestionKey', () {
    test('trims, lowers and joins white space, keeping diacritics', () {
      expect(noteSuggestionKey('  Đi   chợ\tBig C \n'), 'đi chợ big c');
      expect(noteSuggestionKey('Đi chợ'), noteSuggestionKey('đi chợ'));
      expect(noteSuggestionKey('Mua cá'), isNot(noteSuggestionKey('Mua cà')));
    });
  });

  group('foldForSearch', () {
    test('drops Vietnamese diacritics and lowers the case', () {
      expect(foldForSearch('Đi chợ').text, 'di cho');
      expect(foldForSearch('ĐƯỜNG Ầu Ơ ỳ').text, 'duong au o y');
      expect(foldForSearch('àáảãạăằắẳẵặâầấẩẫậ').text, 'a' * 17);
      expect(foldForSearch('ÈÉẺẼẸÊỀẾỂỄỆ').text, 'e' * 11);
      expect(foldForSearch('ìíỉĩị').text, 'i' * 5);
      expect(foldForSearch('òóỏõọôồốổỗộơờớởỡợ').text, 'o' * 17);
      expect(foldForSearch('ùúủũụưừứửữự').text, 'u' * 11);
      expect(foldForSearch('ỳýỷỹỵđĐ').text, '${'y' * 5}dd');
    });

    test('drops combining marks and maps each unit to its source', () {
      // "chợ" written with a combining horn and dot below.
      const decomposed = 'chợ Bin';
      final folded = foldForSearch(decomposed);
      expect(folded.text, 'cho bin');
      expect(folded.sourceIndex, [0, 1, 2, 5, 6, 7, 8]);
    });
  });

  group('suggestNotes', () {
    final stored = [
      _stored('s1', 'Big C Thăng Long', minute: 3),
      _stored('s2', 'Big C – sữa cho Bin', minute: 2),
      _stored('s3', 'Đi chợ', minute: 1),
    ];

    test('typing "big" shows two rows with "Big" matched', () {
      final matches = suggestNotes(stored, 'big');
      expect(_texts(matches), ['Big C Thăng Long', 'Big C – sữa cho Bin']);
      expect(matches.map(_bold), ['Big', 'Big']);
    });

    test('matches without diacritics: "di cho" finds "Đi chợ"', () {
      final matches = suggestNotes(stored, 'di cho');
      expect(matches, [
        const NoteSuggestionMatch(text: 'Đi chợ', matchStart: 0, matchEnd: 6),
      ]);
    });

    test('matches with diacritics typed, and in any case', () {
      // "cho" in "sữa cho Bin" matches "chợ" too: diacritics never count.
      expect(_texts(suggestNotes(stored, 'CHỢ')), [
        'Big C – sữa cho Bin',
        'Đi chợ',
      ]);
      expect(_texts(suggestNotes(stored, 'thang')), ['Big C Thăng Long']);
    });

    test('the bold part keeps the combining marks of a decomposed note', () {
      final matches = suggestNotes([_stored('d', 'Đi chợ sớm')], 'cho');
      expect(_bold(matches.single), 'chợ');
    });

    test('ranks start, then word start, then inside a word; at most 5', () {
      final seven = [
        _stored('a', 'Tiền chợ tết', minute: 1),
        _stored('b', 'Chợ Bến Thành', minute: 2),
        _stored('c', 'Đi chợ', minute: 3),
        _stored('d', 'Chợ đêm', minute: 4),
        _stored('e', 'Siêuchợ online', minute: 5),
        _stored('f', 'Mua ở chợ', minute: 6),
        _stored('g', 'Bánh chợ quê', minute: 7),
      ];
      final matches = suggestNotes(seven, 'chợ');
      expect(_texts(matches), [
        'Chợ đêm',
        'Chợ Bến Thành',
        'Bánh chợ quê',
        'Mua ở chợ',
        'Đi chợ',
      ]);
      // Inside a word ranks last; with only 5 rows it is left out.
      expect(_texts(suggestNotes(seven, 'cho')), hasLength(5));
      expect(_texts(suggestNotes([seven[4], seven[0]], 'cho')), [
        'Tiền chợ tết',
        'Siêuchợ online',
      ]);
    });

    test('a blank query shows nothing', () {
      expect(suggestNotes(stored, ''), isEmpty);
      expect(suggestNotes(stored, '   '), isEmpty);
    });

    test('leaves out the note equal to the trimmed query', () {
      expect(_texts(suggestNotes(stored, 'Đi chợ ')), isEmpty);
      // Another case is not the same text: it may fix the case.
      expect(_texts(suggestNotes(stored, 'đi chợ')), ['Đi chợ']);
    });

    test('notes with the same key count once, the one used last', () {
      final matches = suggestNotes([
        _stored('old', 'đi chợ', minute: 1),
        _stored('new', 'Đi chợ', minute: 5),
        _stored('other', 'Đi chợ  ', minute: 2),
      ], 'chợ');
      expect(_texts(matches), ['Đi chợ']);
    });

    test('keeps notes that differ only by a diacritic', () {
      final matches = suggestNotes([
        _stored('ca', 'Mua cá', minute: 2),
        _stored('ca2', 'Mua cà', minute: 1),
      ], 'mua');
      expect(_texts(matches), ['Mua cá', 'Mua cà']);
    });
  });

  group('harvestNoteSuggestions', () {
    var ids = 0;
    String newId() => 'new-${++ids}';

    setUp(() => ids = 0);

    List<NoteSuggestion> harvest(
      Iterable<Transaction> transactions, {
      Iterable<NoteSuggestion> stored = const [],
      Iterable<Account> accounts = const [],
      DateTime? clearedAt,
    }) => harvestNoteSuggestions(
      clearedAt: clearedAt,
      snapshot: LedgerSnapshot(transactions: transactions, accounts: accounts),
      stored: stored,
      householdId: _hid,
      newId: newId,
    );

    test('leaves out notes edited at or before the clearing cut-off', () {
      final writes = harvest([
        _noted('t1', 'Cũ', minute: 1),
        _noted('t2', 'Đúng lúc', minute: 2),
        _noted('t3', 'Mới', minute: 3),
      ], clearedAt: _noted('x', 'x', minute: 2).editedAt);
      expect(writes.map((s) => s.text), ['Mới']);
    });

    test('writes a new suggestion per note the user sees', () {
      final writes = harvest([
        _noted('t1', '  Học phí Bin ', minute: 2),
        _noted('t2', ''),
        _noted('t3', '   '),
        transfer('t4', amount: vnd(5), note: 'Rút tiền'),
      ]);
      expect(writes, hasLength(2));
      expect(writes.first.householdId, _hid);
      final byText = {for (final s in writes) s.text: s};
      expect(byText.keys, unorderedEquals(['Học phí Bin', 'Rút tiền']));
      expect(byText['Học phí Bin']!.lastUsedAt, _at(2));
      expect(byText['Học phí Bin']!.lastUsedAt.isUtc, isTrue);
      expect(writes.map((s) => s.id), unorderedEquals(['new-1', 'new-2']));
    });

    test('one suggestion per key: the text and time used last', () {
      final writes = harvest([
        _noted('t1', 'Đi chợ', minute: 1),
        _noted('t2', 'đi  chợ', minute: 4),
        _noted('t3', 'ĐI CHỢ', minute: 3),
      ]);
      expect(writes.single.text, 'đi  chợ');
      expect(writes.single.lastUsedAt, _at(4));
    });

    test('skips deleted transactions and those of a deleted account', () {
      final writes = harvest(
        [
          _noted('t1', 'Đã xoá', deletedAt: _at(9)),
          _noted('t2', 'Tài khoản đã xoá', account: 'gone'),
          _noted('t3', 'Còn'),
        ],
        accounts: [
          account('gone', deletedAt: _at(1)),
          account('A'),
        ],
      );
      expect(writes.map((s) => s.text), ['Còn']);
    });

    test('skips a note longer than 500 code units', () {
      final writes = harvest([
        _noted('t1', 'x' * (noteSuggestionMaxLength + 1)),
        _noted('t2', 'y' * noteSuggestionMaxLength),
      ]);
      expect(writes.single.text, 'y' * noteSuggestionMaxLength);
    });

    test('takes the notes another member recorded in the shared book', () {
      final writes = harvest([
        expense(
          't1',
          amount: vnd(10000),
          createdBy: 'u-other',
          note: 'Học phí Bin',
        ),
      ]);
      expect(writes.single.text, 'Học phí Bin');
      expect(writes.single.householdId, _hid);
    });

    test("takes the user's own private fund transactions", () {
      final writes = harvest(
        [_noted('t1', 'Tài khoản riêng của tôi', account: 'my-fund')],
        accounts: [
          account(
            'my-fund',
            type: AccountType.fund,
            visibility: const AccountVisibility.private('m-me'),
          ),
        ],
      );
      expect(writes.single.text, 'Tài khoản riêng của tôi');
    });

    test('updates a stored suggestion used since, keeping its ID', () {
      final writes = harvest(
        [
          _noted('t1', 'Đi chợ', minute: 5),
          _noted('t2', 'Cà phê', minute: 1),
          _noted('t3', 'Xăng', minute: 2),
        ],
        stored: [
          _stored('s-cho', 'đi chợ', minute: 1),
          _stored('s-cafe', 'Cà phê', minute: 1),
          _stored('s-xang', 'Xăng', minute: 7),
        ],
      );
      expect(writes, [_stored('s-cho', 'Đi chợ', minute: 5)]);
    });

    test('writes nothing when the stored suggestions are up to date', () {
      expect(
        harvest(
          [_noted('t1', 'Đi chợ', minute: 1)],
          stored: [_stored('s1', 'Đi chợ', minute: 1)],
        ),
        isEmpty,
      );
    });

    test('ignores stored suggestions of another household', () {
      final writes = harvest(
        [_noted('t1', 'Đi chợ', minute: 1)],
        stored: [_stored('s1', 'Đi chợ', minute: 1, householdId: 'other')],
      );
      expect(writes.single.id, 'new-1');
    });

    test('counts only the 500 keys used last', () {
      final transactions = [
        for (var i = 0; i < noteSuggestionLoadLimit + 3; i++)
          _noted(
            't$i',
            'Note $i',
          ).copyWith(editedAt: _at(0).add(Duration(seconds: i))),
      ];
      final writes = harvest(transactions);
      expect(writes, hasLength(noteSuggestionLoadLimit));
      expect(writes.map((s) => s.text), isNot(contains('Note 0')));
      expect(writes.map((s) => s.text), contains('Note 502'));
    });

    test('with a full store, leaves out new keys no newer than its oldest', () {
      final full = [
        for (var i = 0; i < noteSuggestionLoadLimit; i++)
          _stored('s$i', 'Stored $i', minute: 10),
      ];
      final writes = harvest([
        _noted('t1', 'Older', minute: 9),
        _noted('t2', 'Same time', minute: 10),
        _noted('t3', 'Newer', minute: 11),
      ], stored: full);
      expect(writes.map((s) => s.text), ['Newer']);
    });
  });

  test("two members on one server (Story 6.2): the note of an editor's "
      'private fund expense is harvested for that editor only', () async {
    final server = MemoryLedgerServer();
    seedAccount(server, account('shared', name: 'Ví'));
    seedCategory(server, category('food', name: 'Ăn uống'));
    seedPrivateAccount(
      server,
      account(
        'fund',
        name: 'Quỹ của B',
        type: AccountType.fund,
        visibility: const AccountVisibility.private('mB'),
      ),
      membershipId: 'mB',
    );
    final owner = _Member(
      server,
      const LedgerScope(householdId: _hid, uid: 'uA', membershipId: 'mA'),
    );
    final editor = _Member(
      server,
      const LedgerScope(householdId: _hid, uid: 'uB', membershipId: 'mB'),
    );

    final privateId = await editor.recordExpense('fund', 'Quà sinh nhật');
    final sharedId = await owner.recordExpense('shared', 'Đi chợ');
    expect(
      server.document('households/$_hid/private/mB/transactions/$privateId'),
      isNotNull,
    );

    List<String> harvested(LedgerSnapshot snapshot) => [
      for (final suggestion in harvestNoteSuggestions(
        snapshot: snapshot,
        stored: const [],
        householdId: _hid,
        newId: () => 'id',
      ))
        suggestion.text,
    ];

    final ownerView = await owner.having(sharedId);
    expect(ownerView.transaction(privateId), isNull);
    expect(harvested(ownerView), ['Đi chợ']);

    final editorView = await editor.having(sharedId);
    expect(editorView.transaction(privateId), isNotNull);
    expect(harvested(editorView), unorderedEquals(['Quà sinh nhật', 'Đi chợ']));

    await owner.store.dispose();
    await editor.store.dispose();
  });
}
