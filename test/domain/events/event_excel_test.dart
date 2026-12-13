// The event Excel file (Story 15.6): the template, the export, reading a
// filled file row by row, planning the import (fixed IDs, no duplicates,
// restore after an undo, mapping) and the round trip export -> import.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_excel.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/event_import.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/import_runner.dart';
import 'package:our_money/domain/import_export/import_undo.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/import_export/xlsx_reader.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/event_excel_labels.dart';
import '../../support/ledger_fixtures.dart';

const String _hid = 'h1';
const String _batch = 'batch-1';

final List<EventExcelLabels> _both = [viEventLabels, enEventLabels];

ExportCell _t(String text) => ExportText(text);

const ExportCell _e = ExportEmpty();

List<ExportCell> _guest(
  String name, {
  String relation = '',
  ExportCell gift = _e,
  ExportCell companions = _e,
  String attendance = '',
  String via = '',
  String inKind = '',
  String note = '',
}) => [
  _t(name),
  if (relation.isEmpty) _e else _t(relation),
  gift,
  companions,
  if (attendance.isEmpty) _e else _t(attendance),
  if (via.isEmpty) _e else _t(via),
  if (inKind.isEmpty) _e else _t(inKind),
  if (note.isEmpty) _e else _t(note),
];

List<ExportCell> _cost(
  ExportCell date,
  String content, {
  String category = 'Ăn uống',
  String sub = '',
  ExportCell amount = const ExportNumber(1000000, 0),
  String account = 'Ví',
  String note = '',
}) => [
  date,
  _t(content),
  if (category.isEmpty) _e else _t(category),
  if (sub.isEmpty) _e else _t(sub),
  amount,
  if (account.isEmpty) _e else _t(account),
  if (note.isEmpty) _e else _t(note),
];

ExportCell _day(int d) => ExportDate(CalendarDay(2026, 12, d));

/// A workbook as a person fills the template in: the guide, Khách mời and
/// Chi phí.
Uint8List _workbook({
  List<List<ExportCell>> guests = const [],
  List<List<ExportCell>> costs = const [],
  EventExcelLabels? labels,
  int? version = eventTemplateVersion,
}) {
  final l = labels ?? viEventLabels;
  return encodeXlsx([
    ExportTable(
      key: 'guide',
      title: l.guideSheet,
      headers: [l.guideSheet],
      rows: [
        if (version != null) [_t(l.versionLabel), ExportNumber(version, 0)],
      ],
    ),
    ExportTable(
      key: 'guests',
      title: l.guestsSheet,
      headers: [for (final c in EventGuestColumn.values) l.guestColumn(c)],
      rows: guests,
    ),
    ExportTable(
      key: 'costs',
      title: l.costsSheet,
      headers: [for (final c in EventCostColumn.values) l.costColumn(c)],
      rows: costs,
    ),
  ]);
}

ParsedEventWorkbook _parse(Uint8List bytes) {
  final result = parseEventWorkbook(bytes, labels: _both);
  return switch (result) {
    Ok(:final value) => value,
    Err(:final error) => fail('expected Ok, got $error'),
  };
}

Event _event() => event('E1');

LedgerSnapshot _book({
  List<Transaction> transactions = const [],
  List<EventGuest> guests = const [],
  List<Account> extraAccounts = const [],
  List<Category> extraCategories = const [],
}) => LedgerSnapshot(
  accounts: [
    account('wallet', name: 'Ví', type: AccountType.cash),
    account('bank', name: 'Ngân hàng'),
    account(
      'mine',
      name: 'Quỹ của tôi',
      type: AccountType.fund,
      visibility: const AccountVisibility.private('m1'),
    ),
    account('old', name: 'Cũ', hidden: true),
    ...extraAccounts,
  ],
  categories: [
    category('food', name: 'Ăn uống'),
    category('rice', name: 'Cơm', parentId: 'food'),
    category('hall', name: 'Thuê nhà hàng'),
    category('hidden', name: 'Ẩn', hidden: true),
    category('pay', name: 'Lương', kind: CategoryKind.income),
    ...extraCategories,
  ],
  events: [_event()],
  transactions: transactions,
  eventGuests: guests,
);

EventImportContext _context(
  LedgerSnapshot snapshot, {
  bool canCreate = false,
  ImportMapping mapping = ImportMapping.none,
  Map<String, String> rates = const {},
  DateTime? now,
  List<String> known = const ['Họ hàng', 'Bạn bè'],
  bool subcategories = true,
}) => EventImportContext(
  householdId: _hid,
  event: _event(),
  snapshot: snapshot,
  mainCurrency: 'VND',
  batchId: _batch,
  canCreate: canCreate,
  mapping: mapping,
  rates: rates,
  now: now,
  knownRelations: known,
  subcategoriesEnabled: subcategories,
);

/// The snapshot after the operations of [plan] are written.
LedgerSnapshot _applied(LedgerSnapshot base, ImportPlan plan) {
  final accounts = [...base.accounts];
  final categories = [...base.categories];
  final transactions = [...base.transactions];
  final guests = [...base.eventGuests];
  for (final operation in plan.operations) {
    switch (operation.primary) {
      case AccountChange(:final after):
        accounts.add(after);
      case CategoryChange(:final after):
        categories.add(after);
      case TransactionChange(op: WriteOp.create, :final after):
        transactions.add(after);
      case EventGuestChange(op: WriteOp.create, :final after):
        guests.add(after);
      case _:
        break;
    }
  }
  return LedgerSnapshot(
    accounts: accounts,
    categories: categories,
    events: base.events,
    transactions: transactions,
    eventGuests: guests,
  );
}

void main() {
  group('template', () {
    const lists = EventTemplateLists(
      relations: ['Họ hàng', 'Bạn bè'],
      categories: ['Ăn uống', 'Thuê nhà hàng'],
      accounts: ['Ví', 'Ngân hàng'],
      goldTypes: ['SJC miếng'],
    );

    test('has the guide with its version, Khách mời and Chi phí, and a '
        'hidden sheet of lists', () {
      final file = eventTemplateFile(viEventLabels, lists: lists);
      expect(file.name, eventTemplateFileName);
      expect(file.mimeType, xlsxMimeType);
      final sheets = readXlsx(file.bytes);
      expect(sheets.map((s) => s.name), [
        'Hướng dẫn',
        'Khách mời',
        'Chi phí',
        'Danh sách',
      ]);
      expect(sheets[0].rows[1][0].value, 'Phiên bản mẫu');
      expect(sheets[0].rows[1][1].value, '$eventTemplateVersion');
      expect(sheets[1].rows.single.map((c) => c.value), [
        'Họ tên',
        'Quan hệ',
        'Tiền mừng',
        'Số người đi cùng',
        'Có đến',
        'Hình thức nhận',
        'Quà hiện vật',
        'Ghi chú',
        'Vàng (số lượng)',
        'Loại vàng',
      ]);
      expect(sheets[2].rows.single.map((c) => c.value), [
        'Ngày',
        'Nội dung',
        'Danh mục',
        'Danh mục con',
        'Số tiền',
        'Tài khoản tiền',
        'Ghi chú',
      ]);
      // The lists: relation, attendance, way, category, account.
      final listRows = sheets[3].rows;
      expect(listRows[0].map((c) => c.value), [
        'Quan hệ',
        'Có đến',
        'Hình thức nhận',
        'Danh mục',
        'Tài khoản tiền',
        'Loại vàng',
      ]);
      expect(listRows[1].map((c) => c.value), [
        'Họ hàng',
        'Có',
        'Tiền mặt',
        'Ăn uống',
        'Ví',
        'SJC miếng',
      ]);
      expect(listRows[2].map((c) => c.value), [
        'Bạn bè',
        'Không',
        'Chuyển khoản',
        'Thuê nhà hàng',
        'Ngân hàng',
        '',
      ]);
      expect(listRows[3][1].value, 'Chưa rõ');
      expect(listRows[3][0].kind, XlsxCellKind.empty);
    });

    test('is in the language of the labels', () {
      final sheets = readXlsx(eventTemplateFile(enEventLabels).bytes);
      expect(sheets.map((s) => s.name), ['Guide', 'Guests', 'Costs', 'Lists']);
      expect(sheets[1].rows.single.first.value, 'Full name');
    });

    test('is made with no category and no account in the household', () {
      final file = eventTemplateFile(viEventLabels);
      expect(readXlsx(file.bytes), hasLength(4));
    });

    test('lists the household: visible expense categories and the accounts '
        'the member may use, never a hidden or another one', () {
      final built = eventTemplateListsOf(_book(), relations: const ['Họ hàng']);
      expect(built.categories, unorderedEquals(['Ăn uống', 'Thuê nhà hàng']));
      expect(built.accounts, containsAll(['Ví', 'Ngân hàng', 'Quỹ của tôi']));
      expect(built.accounts, isNot(contains('Cũ')));
      expect(built.relations, ['Họ hàng']);
    });
  });

  group('reading', () {
    test(
      'reads guests and costs, with the column names of either language',
      () {
        for (final labels in _both) {
          final parsed = _parse(
            _workbook(
              labels: labels,
              guests: [
                _guest(
                  '  Nguyễn Văn An ',
                  relation: 'Họ hàng',
                  gift: const ExportNumber(500000, 0),
                  companions: const ExportNumber(2, 0),
                  attendance: labels.attendanceYes,
                  via: labels.viaCash,
                  inKind: '1 bộ chén',
                  note: 'bàn 3',
                ),
              ],
              costs: [
                _cost(
                  _day(18),
                  'Đặt cọc nhà hàng',
                  category: 'Thuê nhà hàng',
                  amount: const ExportNumber(5000000, 0),
                  account: 'Ngân hàng',
                  note: 'cọc 50%',
                ),
              ],
            ),
          );
          expect(parsed.errors, isEmpty);
          final guest = parsed.guests.single;
          expect(guest.name, 'Nguyễn Văn An');
          expect(guest.relation, 'Họ hàng');
          expect(guest.gift, '500000');
          expect(guest.companions, 2);
          expect(guest.attendance, GuestAttendance.yes);
          expect(guest.giftVia, GiftVia.cash);
          expect(guest.giftInKind, '1 bộ chén');
          expect(guest.note, 'bàn 3');
          final cost = parsed.costs.single;
          expect(cost.day, CalendarDay(2026, 12, 18));
          expect(cost.content, 'Đặt cọc nhà hàng');
          expect(cost.category, 'Thuê nhà hàng');
          expect(cost.amount, '5000000');
          expect(cost.account, 'Ngân hàng');
          expect(cost.note, 'cọc 50%');
        }
      },
    );

    test('an empty gift is 0, the attendance matches without case or '
        'diacritics, and a blank row is skipped', () {
      final parsed = _parse(
        _workbook(
          guests: [
            _guest('An', attendance: 'CO'),
            [_e, _e, _e, _e, _e, _e, _e, _e],
            _guest('Bình', attendance: 'chua ro', via: 'CHUYEN KHOAN'),
          ],
        ),
      );
      expect(parsed.errors, isEmpty);
      expect(parsed.guests.map((g) => g.gift), ['', '']);
      expect(parsed.guests.map((g) => g.attendance), [
        GuestAttendance.yes,
        GuestAttendance.unknown,
      ]);
      expect(parsed.guests.last.giftVia, GiftVia.transfer);
    });

    test('reads typed amounts as decimal text, never a double', () {
      final parsed = _parse(
        _workbook(
          guests: [
            _guest('An', gift: _t('1.500.000')),
            _guest('Bình', gift: _t('2,5')),
          ],
          costs: [_cost(_day(1), 'X', amount: _t('14.000'))],
        ),
      );
      expect(parsed.guests.map((g) => g.gift), ['1500000', '2.5']);
      expect(parsed.costs.single.amount, '14000');
    });

    test('gives each bad row its reason and keeps the others', () {
      final parsed = _parse(
        _workbook(
          guests: [
            _guest('Tốt'),
            _guest('', relation: 'Họ hàng'),
            _guest('Tiền chữ', gift: _t('nhiều')),
            _guest('Âm', gift: const ExportNumber(-5, 0)),
            _guest('Đông', companions: const ExportNumber(100, 0)),
            _guest('Lẻ', companions: _t('1.5')),
            _guest('Lạ', attendance: 'có thể'),
            _guest('Cách', via: 'ví điện tử'),
            _guest('x' * 101),
          ],
          costs: [
            _cost(_day(1), 'Tốt'),
            _cost(_t('hôm qua'), 'Sai ngày'),
            _cost(_day(2), ''),
            _cost(_day(3), 'Tiền', amount: _t('abc')),
            _cost(_day(4), 'Không', amount: const ExportNumber(0, 0)),
            _cost(_day(5), 'Thiếu tài khoản', account: ''),
          ],
        ),
      );
      expect(parsed.guests.map((g) => g.name), ['Tốt']);
      expect(parsed.costs.map((c) => c.content), ['Tốt']);
      expect(
        [for (final e in parsed.errors) (e.sheet, e.row, e.problem)],
        [
          (EventSheet.guests, 3, EventImportProblem.missingName),
          (EventSheet.guests, 4, EventImportProblem.badAmount),
          (EventSheet.guests, 5, EventImportProblem.badAmount),
          (EventSheet.guests, 6, EventImportProblem.badCompanions),
          (EventSheet.guests, 7, EventImportProblem.badCompanions),
          (EventSheet.guests, 8, EventImportProblem.badAttendance),
          (EventSheet.guests, 9, EventImportProblem.badGiftVia),
          (EventSheet.guests, 10, EventImportProblem.badNote),
          (EventSheet.costs, 3, EventImportProblem.badDate),
          (EventSheet.costs, 4, EventImportProblem.missingName),
          (EventSheet.costs, 5, EventImportProblem.badAmount),
          (EventSheet.costs, 6, EventImportProblem.badAmount),
          (EventSheet.costs, 7, EventImportProblem.missingAccount),
        ],
      );
    });

    test('refuses what is not an event file', () {
      expect(
        parseEventWorkbook(Uint8List.fromList([1, 2, 3]), labels: _both),
        const Err<ParsedEventWorkbook, EventFileProblem>(
          EventFileProblem.unreadable,
        ),
      );
      // The ledger template has a sheet "Giao dịch" only.
      final ledger = encodeXlsx([
        ExportTable(
          key: 'transactions',
          title: 'Giao dịch',
          headers: const ['Ngày', 'Số tiền'],
          rows: const [],
        ),
      ]);
      expect(
        parseEventWorkbook(ledger, labels: _both),
        const Err<ParsedEventWorkbook, EventFileProblem>(
          EventFileProblem.wrongFormat,
        ),
      );
      // A guest sheet with no name column.
      final noName = encodeXlsx([
        ExportTable(
          key: 'guests',
          title: 'Khách mời',
          headers: const ['Tiền mừng'],
          rows: const [],
        ),
      ]);
      expect(
        parseEventWorkbook(noName, labels: _both),
        const Err<ParsedEventWorkbook, EventFileProblem>(
          EventFileProblem.wrongFormat,
        ),
      );
    });

    test('refuses a template of a newer version, takes an older or none', () {
      expect(
        parseEventWorkbook(
          _workbook(version: eventTemplateVersion + 1),
          labels: _both,
        ),
        const Err<ParsedEventWorkbook, EventFileProblem>(
          EventFileProblem.newerVersion,
        ),
      );
      expect(
        parseEventWorkbook(_workbook(version: null), labels: _both),
        isA<Ok<ParsedEventWorkbook, EventFileProblem>>(),
      );
    });

    test('toString never shows a name or an amount', () {
      final parsed = _parse(
        _workbook(
          guests: [_guest('Bí Mật', gift: const ExportNumber(777, 0))],
          costs: [_cost(_day(1), 'Kín', amount: const ExportNumber(888, 0))],
        ),
      );
      final text = [
        parsed.guests.single,
        parsed.costs.single,
        parsed,
        planEventImport(parsed, _context(_book())),
      ].join(' ');
      expect(
        text,
        isNot(
          anyOf(
            contains('Bí'),
            contains('777'),
            contains('Kín'),
            contains('888'),
          ),
        ),
      );
    });
  });

  group('planning', () {
    ParsedEventWorkbook filled() => _parse(
      _workbook(
        guests: [
          _guest(
            'Nguyễn Văn An',
            relation: 'Họ hàng',
            gift: const ExportNumber(500000, 0),
            companions: const ExportNumber(1, 0),
            attendance: 'Có',
            via: 'Tiền mặt',
            inKind: 'Bộ chén',
          ),
          _guest('Trần Bình', relation: 'Bạn thân'),
        ],
        costs: [
          _cost(
            _day(18),
            'Cọc nhà hàng',
            category: 'Thuê nhà hàng',
            amount: const ExportNumber(5000000, 0),
            account: 'Ngân hàng',
            note: 'đợt 1',
          ),
          _cost(_day(19), 'Cơm khách', sub: 'Cơm'),
        ],
      ),
    );

    test(
      'makes guests and costs with fixed v5 IDs, the batch and the event',
      () {
        final plan = planEventImport(filled(), _context(_book()));
        expect(plan.errors, isEmpty);
        expect((plan.guestCount, plan.costCount), (2, 2));
        expect(plan.plan.rowCount, 4);
        expect(plan.newRelations, ['Bạn thân']);
        final guests = [
          for (final op in plan.plan.operations)
            if (op.primary case EventGuestChange(:final after)) after,
        ];
        final costs = [
          for (final op in plan.plan.operations)
            if (op.primary case TransactionChange(:final after)) after,
        ];
        expect(guests.map((g) => g.name), ['Nguyễn Văn An', 'Trần Bình']);
        expect(guests.first.gift, vnd(500000));
        expect(guests.first.companions, 1);
        expect(guests.first.attendance, GuestAttendance.yes);
        expect(guests.first.giftVia, GiftVia.cash);
        expect(guests.first.giftInKind, 'Bộ chén');
        for (final guest in guests) {
          expect(guest.id[14], '5');
          expect(guest.eventId, 'E1');
          expect(guest.importBatchId, _batch);
        }
        expect(costs, hasLength(2));
        final first = costs.first as Expense;
        expect(first.id[14], '5');
        expect(first.eventId, 'E1');
        expect(first.importBatchId, _batch);
        expect(first.amount, vnd(5000000));
        expect(first.account, owned('bank'));
        expect(first.categoryId, 'hall');
        expect(first.occurredOn, CalendarDay(2026, 12, 18));
        expect(first.note, 'Cọc nhà hàng\nđợt 1');
        expect(first.origin, TransactionOrigin.import);
        expect((costs.last as Expense).categoryId, 'rice');
        // The same file gives the same IDs in a second plan.
        final again = planEventImport(filled(), _context(_book()));
        expect(
          [for (final op in again.plan.operations) op.primary.id],
          [for (final op in plan.plan.operations) op.primary.id],
        );
      },
    );

    test('importing the same file again creates nothing and counts the '
        'duplicates', () {
      final first = planEventImport(filled(), _context(_book()));
      final snapshot = _applied(_book(), first.plan);
      final second = planEventImport(filled(), _context(snapshot));
      expect(second.hasRows, isFalse);
      expect(second.plan.operations, isEmpty);
      expect((second.guestDuplicates, second.costDuplicates), (2, 2));
      expect(second.plan.duplicateCount, 4);
    });

    test('tells two identical rows of one file apart', () {
      final parsed = _parse(
        _workbook(
          guests: [_guest('An'), _guest('an')],
          costs: [_cost(_day(1), 'Hoa'), _cost(_day(1), 'Hoa')],
        ),
      );
      final plan = planEventImport(parsed, _context(_book()));
      final ids = [for (final op in plan.plan.operations) op.primary.id];
      expect(ids.toSet(), hasLength(4));
    });

    test('continues after a stop: rows already written are skipped', () {
      final plan = planEventImport(filled(), _context(_book()));
      // Only the first guest and the first cost got written.
      final ops = plan.plan.operations;
      final guest = ops
          .map((o) => o.primary)
          .whereType<EventGuestChange>()
          .first
          .after;
      final cost = ops
          .map((o) => o.primary)
          .whereType<TransactionChange>()
          .first
          .after;
      final resumed = planEventImport(
        filled(),
        _context(_book(guests: [guest], transactions: [cost])),
      );
      expect((resumed.guestCount, resumed.costCount), (1, 1));
      expect((resumed.guestDuplicates, resumed.costDuplicates), (1, 1));
    });

    test('brings back the rows of an undone import, with the new batch', () {
      final first = planEventImport(filled(), _context(_book()));
      final written = _applied(_book(), first.plan);
      final deleted = LedgerSnapshot(
        accounts: written.accounts,
        categories: written.categories,
        events: written.events,
        eventGuests: [
          for (final guest in written.eventGuests)
            guest.copyWith(deletedAt: fixedMoment),
        ],
        transactions: [
          for (final tx in written.transactions)
            tx.copyWith(deletedAt: fixedMoment),
        ],
      );
      final plan = planEventImport(
        filled(),
        EventImportContext(
          householdId: _hid,
          event: _event(),
          snapshot: deleted,
          mainCurrency: 'VND',
          batchId: 'batch-2',
          now: fixedMoment.add(const Duration(days: 1)),
        ),
      );
      expect((plan.guestCount, plan.costCount), (2, 2));
      expect(plan.guestDuplicates + plan.costDuplicates, 0);
      final ops = [for (final op in plan.plan.operations) op.primary];
      expect(ops.where((c) => c.op == WriteOp.restore), hasLength(4));
      expect(
        ops
            .whereType<EventGuestChange>()
            .where((c) => c.op == WriteOp.update)
            .map((c) => c.after.importBatchId),
        ['batch-2', 'batch-2'],
      );
      expect(
        ops
            .whereType<TransactionChange>()
            .where((c) => c.op == WriteOp.update)
            .map((c) => c.after.importBatchId),
        ['batch-2', 'batch-2'],
      );
    });

    test(
      'a deleted row of an import that was not undone stays a duplicate',
      () {
        final first = planEventImport(filled(), _context(_book()));
        final written = _applied(_book(), first.plan);
        // Only one guest was deleted by hand: the batch still has live rows.
        final snapshot = LedgerSnapshot(
          accounts: written.accounts,
          categories: written.categories,
          events: written.events,
          transactions: written.transactions,
          eventGuests: [
            written.eventGuests.first.copyWith(deletedAt: fixedMoment),
            ...written.eventGuests.skip(1),
          ],
        );
        final plan = planEventImport(
          filled(),
          _context(snapshot, now: fixedMoment),
        );
        expect(plan.guestCount, 0);
        expect(plan.guestDuplicates, 2);
      },
    );

    test('reports each bad row with its reason, nothing else is lost', () {
      final parsed = _parse(
        _workbook(
          guests: [
            _guest('An', gift: _t('1,5')),
            _guest('Bình'),
          ],
          costs: [
            _cost(_day(1), 'Tài khoản lạ', account: 'Két sắt'),
            _cost(_day(2), 'Ẩn', account: 'Cũ'),
            _cost(_day(3), 'Không danh mục', category: ''),
            _cost(_day(4), 'Danh mục lạ', category: 'Hoa tươi'),
            _cost(_day(5), 'Lẻ', amount: _t('12.5')),
            _cost(_day(6), 'Tốt'),
          ],
        ),
      );
      final plan = planEventImport(parsed, _context(_book()));
      expect(
        [for (final e in plan.errors) (e.sheet, e.row, e.problem)],
        [
          (EventSheet.guests, 2, EventImportProblem.badAmount),
          (EventSheet.costs, 2, EventImportProblem.unknownAccount),
          (EventSheet.costs, 3, EventImportProblem.unknownAccount),
          (EventSheet.costs, 4, EventImportProblem.missingCategory),
          (EventSheet.costs, 5, EventImportProblem.unknownCategory),
          (EventSheet.costs, 6, EventImportProblem.badAmount),
        ],
      );
      expect((plan.guestCount, plan.costCount), (1, 1));
      // The names the household lacks are offered for mapping.
      expect(plan.unmatchedAccounts.map((a) => a.name), ['Két sắt']);
      expect(plan.unmatchedCategories.map((c) => c.name), ['Hoa tươi']);
    });

    test('maps a name the household lacks to an existing one', () {
      final parsed = _parse(
        _workbook(
          costs: [_cost(_day(1), 'Hoa', category: 'Hoa tươi', account: 'Két')],
        ),
      );
      final unmapped = planEventImport(parsed, _context(_book()));
      expect(unmapped.costCount, 0);
      final mapping = ImportMapping.none
          .withAccount(importAccountKey('Két'), 'wallet')
          .withCategory(
            importCategoryKey(CategoryKind.expense, 'Hoa tươi'),
            'hall',
          );
      final plan = planEventImport(parsed, _context(_book(), mapping: mapping));
      expect(plan.errors, isEmpty);
      final cost = plan.plan.operations.single.primary as TransactionChange;
      expect((cost.after as Expense).account, owned('wallet'));
      expect((cost.after as Expense).categoryId, 'hall');
      // Still listed, so the choice stays on screen.
      expect(plan.unmatchedAccounts, hasLength(1));
      expect(plan.unmatchedCategories, hasLength(1));
      // The ID does not depend on the choice.
      expect(
        plan.plan.operations.single.primary.id,
        planEventImport(
          parsed,
          _context(_book(), canCreate: true),
        ).plan.operations.last.primary.id,
      );
    });

    test('a member who may not create only maps; the owner creates', () {
      final parsed = _parse(
        _workbook(
          costs: [
            _cost(
              _day(1),
              'Hoa',
              category: 'Hoa tươi',
              sub: 'Hoa cưới',
              account: 'Két',
            ),
          ],
        ),
      );
      final owner = planEventImport(parsed, _context(_book(), canCreate: true));
      expect(owner.errors, isEmpty);
      final ops = [for (final op in owner.plan.operations) op.primary];
      expect(ops[0], isA<AccountChange>());
      expect(ops[1], isA<CategoryChange>());
      expect(ops[2], isA<CategoryChange>());
      expect(ops[3], isA<TransactionChange>());
      expect(
        (ops[2] as CategoryChange).after.parentId,
        (ops[1] as CategoryChange).after.id,
      );
      expect((ops[0] as AccountChange).after.currency, 'VND');
      final member = planEventImport(parsed, _context(_book()));
      expect(member.hasRows, isFalse);
      expect(member.errors, hasLength(1));
    });

    test('a cost in another currency needs the household rate', () {
      final usdBook = _book(
        extraAccounts: [
          account(
            'usd',
            name: 'USD',
            initialBalance: usd(0),
            initialFxToMain: '25000',
          ),
        ],
      );
      final parsed = _parse(
        _workbook(
          costs: [_cost(_day(1), 'Hoa', account: 'USD', amount: _t('12.5'))],
        ),
      );
      expect(
        planEventImport(parsed, _context(usdBook)).errors.single.problem,
        EventImportProblem.missingRate,
      );
      final plan = planEventImport(
        parsed,
        _context(usdBook, rates: const {'USD': '25000'}),
      );
      final cost =
          (plan.plan.operations.single.primary as TransactionChange).after;
      expect(cost.amount, usd(1250));
      expect(cost.fxToMain, '25000');
    });

    test('ignores the subcategory when the household has none', () {
      final plan = planEventImport(
        filled(),
        _context(_book(), subcategories: false),
      );
      final last = plan.plan.operations.last.primary as TransactionChange;
      expect((last.after as Expense).categoryId, 'food');
    });

    test(
      'a run writes guests with the costs and counts them as rows',
      () async {
        final plan = planEventImport(filled(), _context(_book()));
        final calls = <List<LedgerOperation>>[];
        final writer = _Writer(calls);
        final result = await ImportRunner(
          writer,
          isOnline: () => true,
          chunkSize: 3,
        ).run(plan.plan);
        expect(result.status, ImportRunStatus.completed);
        expect((result.written, result.total), (4, 4));
        expect(calls.map((c) => c.length), [3, 1]);
      },
    );

    test('a run does not write offline', () async {
      final plan = planEventImport(filled(), _context(_book()));
      final calls = <List<LedgerOperation>>[];
      final result = await ImportRunner(
        _Writer(calls),
        isOnline: () => false,
      ).run(plan.plan);
      expect(result.status, ImportRunStatus.offline);
      expect(calls, isEmpty);
    });
  });

  group('export', () {
    LedgerSnapshot full() => LedgerSnapshot(
      accounts: _book().accounts,
      categories: _book().categories,
      events: [
        event('E1', name: 'Cưới/An: "đẹp"?', budget: vnd(20000000)),
        event('E2', name: 'Khác'),
      ],
      eventGuests: [
        eventGuest(
          'g2',
          eventId: 'E1',
          name: 'Trần Bình',
          relation: 'Bạn bè',
          gift: vnd(200000),
          giftVia: GiftVia.transfer,
          attendance: GuestAttendance.no,
        ),
        eventGuest(
          'g1',
          eventId: 'E1',
          name: 'An Nguyễn',
          gift: vnd(500000),
          companions: 2,
          attendance: GuestAttendance.yes,
          giftVia: GiftVia.cash,
          giftInKind: 'Bộ chén',
          note: 'bàn 3',
        ),
        eventGuest('gx', eventId: 'E1', name: 'Đã xoá', deletedAt: fixedMoment),
        eventGuest('go', eventId: 'E2', name: 'Khác Đám'),
      ],
      transactions: [
        expense(
          't1',
          amount: vnd(5000000),
          account: owned('bank'),
          categoryId: 'hall',
          occurredOn: CalendarDay(2026, 12, 18),
          eventId: 'E1',
          note: 'Cọc\nđợt 1',
        ),
        expense(
          't2',
          amount: vnd(300000),
          account: owned('wallet'),
          categoryId: 'rice',
          occurredOn: CalendarDay(2026, 12, 19),
          eventId: 'E1',
          note: 'Cơm',
        ),
        expense(
          't4',
          amount: vnd(1),
          account: owned('wallet'),
          eventId: 'E2',
          note: 'Khác',
        ),
        expense(
          't5',
          amount: vnd(2),
          account: owned('wallet'),
          eventId: 'E1',
          note: 'Đã xoá',
          deletedAt: fixedMoment,
        ),
        income(
          't6',
          amount: vnd(700000),
          account: owned('wallet'),
          eventId: 'E1',
        ),
      ],
    );

    test('is named after the event without forbidden characters', () {
      final file = eventExportFile(
        full().event('E1')!,
        full(),
        mainCurrency: 'VND',
        labels: viEventLabels,
      );
      expect(file.name, 'Cưới An đẹp.xlsx');
      expect(file.mimeType, xlsxMimeType);
      expect(eventFileBaseName('///'), 'event');
      expect(eventFileBaseName('a' * 200).length, 80);
    });

    test('has Tổng kết, Khách mời and Chi phí', () {
      final snapshot = full();
      final sheets = readXlsx(
        eventExportFile(
          snapshot.event('E1')!,
          snapshot,
          mainCurrency: 'VND',
          labels: viEventLabels,
        ).bytes,
      );
      expect(sheets.map((s) => s.name), ['Tổng kết', 'Khách mời', 'Chi phí']);
      final summary = {
        for (final row in sheets[0].rows.skip(1)) row[0].value: row[1].value,
      };
      expect(summary['Thu'], '700000');
      expect(summary['Chi'], '5300000');
      expect(summary['Tổng'], '-4600000');
      expect(summary['vi budget'], '20000000');
      expect(summary['vi guestCount'], '2');
      expect(summary['vi attendeeCount'], '3');
      expect(summary['vi guestGiftTotal'], '700000');
      // Only Thu, Chi and Tổng: no profit or loss.
      final text = sheets[0].rows
          .map((r) => r.map((c) => c.value).join(' '))
          .join(' ');
      expect(
        RegExp(
          r'(^|[^\p{L}])(lời|lỗ|lãi|profit|loss)($|[^\p{L}])',
          unicode: true,
          caseSensitive: false,
        ).hasMatch(text),
        isFalse,
      );
      // Guests: the live ones of this event, by name.
      expect(sheets[1].rows.skip(1).map((r) => r[0].value), [
        'An Nguyễn',
        'Trần Bình',
      ]);
      expect(sheets[1].rows[1].map((c) => c.value), [
        'An Nguyễn',
        'Họ hàng',
        '500000',
        '2',
        'Có',
        'Tiền mặt',
        'Bộ chén',
        'bàn 3',
        '',
        '',
      ]);
      // Costs: this event's visible expenses only.
      expect(sheets[2].rows.skip(1).map((r) => r[1].value), ['Cọc', 'Cơm']);
      expect(sheets[2].rows[1][6].value, 'đợt 1');
      expect(sheets[2].rows[1][2].value, 'Thuê nhà hàng');
      expect(sheets[2].rows[2][2].value, 'Ăn uống');
      expect(sheets[2].rows[2][3].value, 'Cơm');
      expect(sheets[2].rows[2][5].value, 'Ví');
    });

    test('round trip: the export imports into an empty event as the same '
        'guests and costs', () {
      final snapshot = full();
      final bytes = eventExportFile(
        snapshot.event('E1')!,
        snapshot,
        mainCurrency: 'VND',
        labels: viEventLabels,
      ).bytes;
      final parsed = _parse(bytes);
      expect(parsed.errors, isEmpty);
      final target = LedgerSnapshot(
        accounts: _book().accounts,
        categories: _book().categories,
        events: [event('E3', name: 'Trống')],
      );
      final plan = planEventImport(
        parsed,
        EventImportContext(
          householdId: _hid,
          event: event('E3'),
          snapshot: target,
          mainCurrency: 'VND',
          batchId: _batch,
        ),
      );
      expect(plan.errors, isEmpty);
      final guests = [
        for (final op in plan.plan.operations)
          if (op.primary case EventGuestChange(:final after)) after,
      ];
      expect(guests, hasLength(2));
      EventGuest byName(String name) =>
          guests.firstWhere((g) => g.name == name);
      final an = byName('An Nguyễn');
      expect(
        (
          an.relation,
          an.gift,
          an.companions,
          an.attendance,
          an.giftVia,
          an.giftInKind,
          an.note,
        ),
        (
          'Họ hàng',
          vnd(500000),
          2,
          GuestAttendance.yes,
          GiftVia.cash,
          'Bộ chén',
          'bàn 3',
        ),
      );
      final binh = byName('Trần Bình');
      expect(
        (binh.gift, binh.attendance, binh.giftVia, binh.giftInKind),
        (vnd(200000), GuestAttendance.no, GiftVia.transfer, null),
      );
      final costs = [
        for (final op in plan.plan.operations)
          if (op.primary case TransactionChange(:final after)) after as Expense,
      ];
      expect(costs, hasLength(2));
      final deposit = costs.firstWhere((c) => c.note.startsWith('Cọc'));
      expect(
        (
          deposit.note,
          deposit.amount,
          deposit.account,
          deposit.categoryId,
          deposit.occurredOn,
          deposit.eventId,
        ),
        (
          'Cọc\nđợt 1',
          vnd(5000000),
          owned('bank'),
          'hall',
          CalendarDay(2026, 12, 18),
          'E3',
        ),
      );
      expect(costs.firstWhere((c) => c.note == 'Cơm').categoryId, 'rice');
      // The round trip into the same event creates nothing twice.
      final again = planEventImport(
        parsed,
        EventImportContext(
          householdId: _hid,
          event: event('E3'),
          snapshot: _applied(target, plan.plan),
          mainCurrency: 'VND',
          batchId: 'batch-2',
        ),
      );
      expect(again.hasRows, isFalse);
    });

    test('another member does not see what is not theirs', () {
      // Lan exports: her private-fund expense is in her snapshot; Minh's
      // snapshot has no such record, so it is not in his file.
      final lan = LedgerSnapshot(
        accounts: [
          account(
            'lan-fund',
            name: 'Quỹ Lan',
            type: AccountType.fund,
            visibility: const AccountVisibility.private('m2'),
          ),
        ],
        categories: [category('food', name: 'Ăn uống')],
        events: [event('E1')],
        transactions: [
          expense(
            'p1',
            amount: vnd(10),
            account: owned('lan-fund'),
            eventId: 'E1',
            note: 'Riêng',
          ),
        ],
      );
      final minh = LedgerSnapshot(events: [event('E1')]);
      List<String> notes(LedgerSnapshot snapshot) {
        final sheets = readXlsx(
          eventExportFile(
            snapshot.event('E1')!,
            snapshot,
            mainCurrency: 'VND',
            labels: viEventLabels,
          ).bytes,
        );
        return [for (final row in sheets[2].rows.skip(1)) row[1].value];
      }

      expect(notes(lan), ['Riêng']);
      expect(notes(minh), isEmpty);
    });

    test('batches of an event hold guests and costs together', () {
      final first = planEventImport(
        _parse(
          _workbook(
            guests: [_guest('An'), _guest('Bình')],
            costs: [_cost(_day(1), 'Hoa')],
          ),
        ),
        _context(_book()),
      );
      final written = _applied(_book(), first.plan);
      final batches = importBatchesOf(written, eventId: 'E1');
      expect(batches, hasLength(1));
      expect(batches.single.batchId, _batch);
      expect(
        (batches.single.guestCount, batches.single.transactionCount),
        (2, 1),
      );
      expect(batches.single.liveCount, 3);
      // Not in the list of the ledger imports, nor in another event's.
      expect(importBatchesOf(written), isEmpty);
      expect(importBatchesOf(written, eventId: 'E2'), isEmpty);
      // Undoing it deletes the guests and the costs.
      final operations = undoImportOperations(written, _batch);
      expect(operations.map((o) => o.primary.runtimeType.toString()).toSet(), {
        'EventGuestChange',
        'TransactionChange',
      });
      expect(operations, hasLength(3));
      expect(operations.every((o) => o.primary.op == WriteOp.delete), isTrue);
    });
  });

  _goldTests();

  group('fixture and edge cases (Story 15.6)', () {
    test('reads the filled sample file: counts of rows and problems', () {
      final bytes = File('test/fixtures/events/event_filled_sample.xlsx')
          .readAsBytesSync();
      final parsed = _parse(bytes);
      expect(parsed.guests.map((g) => g.name), [
        'Nguyễn Văn An',
        'Trần Thị Bình',
        'Lê Cường',
      ]);
      expect(parsed.costs, hasLength(2));
      expect(
        [for (final e in parsed.errors) (e.sheet, e.row, e.problem)],
        [
          (EventSheet.guests, 5, EventImportProblem.missingName),
          (EventSheet.guests, 6, EventImportProblem.badCompanions),
          (EventSheet.costs, 4, EventImportProblem.badDate),
          (EventSheet.costs, 5, EventImportProblem.badAmount),
        ],
      );
    });

    test('a guest named like the version label does not make the file '
        'newer: only the guide sheet carries the version', () {
      final parsed = parseEventWorkbook(
        _workbook(
          guests: [
            [
              _t('Phiên bản'),
              const ExportNumber(99, 0),
              _e,
              _e,
              _e,
              _e,
              _e,
              _e,
            ],
          ],
        ),
        labels: _both,
      );
      expect(parsed, isA<Ok<ParsedEventWorkbook, EventFileProblem>>());
    });

    test('a cost with no note exports a description and imports back', () {
      final snapshot = LedgerSnapshot(
        accounts: _book().accounts,
        categories: _book().categories,
        events: [event('E1')],
        transactions: [
          expense(
            't1',
            amount: vnd(100000),
            account: owned('bank'),
            categoryId: 'hall',
            eventId: 'E1',
          ),
          expense(
            't2',
            amount: vnd(5),
            account: owned('missing-account'),
            categoryId: 'missing-category',
            eventId: 'E1',
          ),
        ],
      );
      final sheets = readXlsx(
        eventExportFile(
          snapshot.event('E1')!,
          snapshot,
          mainCurrency: 'VND',
          labels: viEventLabels,
        ).bytes,
      );
      final rows = sheets[2].rows;
      expect(rows[1][1].value, 'Thuê nhà hàng');
      // A name that cannot be found is an empty cell, never the raw ID.
      expect(rows[2][2].kind, XlsxCellKind.empty);
      expect(rows[2][5].kind, XlsxCellKind.empty);
      expect(
        sheets.expand((s) => s.rows).expand((r) => r).map((c) => c.value),
        isNot(anyOf(contains('missing-account'), contains('missing-category'))),
      );

      final parsed = _parse(
        eventExportFile(
          snapshot.event('E1')!,
          snapshot,
          mainCurrency: 'VND',
          labels: viEventLabels,
        ).bytes,
      );
      final plan = planEventImport(
        parsed,
        EventImportContext(
          householdId: _hid,
          event: event('E3'),
          snapshot: LedgerSnapshot(
            accounts: _book().accounts,
            categories: _book().categories,
            events: [event('E3')],
          ),
          mainCurrency: 'VND',
          batchId: _batch,
        ),
      );
      expect(plan.costCount, 1);
      final cost =
          (plan.plan.operations.single.primary as TransactionChange).after;
      expect(cost.note, 'Thuê nhà hàng');
    });
  });
}

const String _sjcCode = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
const String _luongCode = 'XAU-LUONG-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';
const String _privateCode = 'XAU-GRAM-018f1b6e-7c3a-7d2b-9a4e-0123456789ae';

final List<GoldType> _goldTypes = [
  const GoldType(
    code: _sjcCode,
    label: 'SJC miếng',
    unit: GoldUnit.chi,
    fxToMain: '7000000',
    visibility: GoldTypeVisibility.shared(),
  ),
  const GoldType(
    code: _luongCode,
    label: 'Nhẫn',
    unit: GoldUnit.luong,
    fxToMain: '70000000',
    visibility: GoldTypeVisibility.shared(),
  ),
  const GoldType(
    code: _privateCode,
    label: 'Riêng',
    unit: GoldUnit.gram,
    fxToMain: '2000000',
    visibility: GoldTypeVisibility.private('m1'),
  ),
];

List<ExportCell> _goldGuest(
  String name, {
  ExportCell quantity = _e,
  String type = '',
}) => [..._guest(name), quantity, if (type.isEmpty) _e else _t(type)];

EventImportPlan _planGold(
  ParsedEventWorkbook parsed, {
  List<GoldType>? types,
}) => planEventImport(
  parsed,
  EventImportContext(
    householdId: _hid,
    event: _event(),
    snapshot: _book(),
    mainCurrency: 'VND',
    batchId: _batch,
    goldTypes: types ?? _goldTypes,
  ),
);

void _goldTests() {
  group('gift gold (Story 16.5)', () {
    test('the template is version 2 with the two columns appended, and a '
        'drop-down of the Household gold types only', () {
      expect(eventTemplateVersion, 2);
      final lists = eventTemplateListsOf(_book(), goldTypes: _goldTypes);
      expect(lists.goldTypes, ['SJC miếng', 'Nhẫn']);
      final file = eventTemplateFile(viEventLabels, lists: lists);
      final sheets = readXlsx(file.bytes);
      expect(sheets[1].rows.single.map((c) => c.value).skip(8), [
        'Vàng (số lượng)',
        'Loại vàng',
      ]);
      final listRows = sheets[3].rows;
      expect(listRows[0][5].value, 'Loại vàng');
      expect(listRows[1][5].value, 'SJC miếng');
      expect(listRows[2][5].value, 'Nhẫn');
    });

    test('reads the quantity in the unit of the type and the type name, '
        'with the column names of either language', () {
      for (final labels in _both) {
        final parsed = _parse(
          _workbook(
            labels: labels,
            guests: [
              _goldGuest('Có vàng', quantity: _t('2'), type: 'SJC miếng'),
              _goldGuest('Chữ thường', quantity: _t('0.5'), type: 'sjc MIẾNG'),
              _guest('Không vàng'),
            ],
          ),
        );
        expect(parsed.errors, isEmpty);
        expect(parsed.guests.map((g) => (g.goldQuantity, g.goldType)), [
          ('2', 'SJC miếng'),
          ('0.5', 'sjc MIẾNG'),
          ('', ''),
        ]);
        final plan = _planGold(parsed);
        final guests = [
          for (final op in plan.plan.operations)
            if (op.primary case EventGuestChange(:final after)) after,
        ];
        expect(plan.errors, isEmpty);
        expect(guests[0].giftGold, const Money(200, _sjcCode));
        expect(guests[1].giftGold, const Money(50, _sjcCode));
        expect(guests[2].giftGold, isNull);
      }
    });

    test('digits come from the unit: luong has three', () {
      final parsed = _parse(
        _workbook(
          guests: [
            _goldGuest(
              'An',
              quantity: const ExportNumber(1234, 3),
              type: 'Nhẫn',
            ),
          ],
        ),
      );
      final plan = _planGold(parsed);
      final guest =
          (plan.plan.operations.single.primary as EventGuestChange).after;
      expect(guest.giftGold, const Money(1234, _luongCode));
    });

    test('a row error for a quantity with no type, a type with no quantity, '
        'a quantity that is not above zero and one with too many decimals, '
        'an unknown type and a private type', () {
      final parsed = _parse(
        _workbook(
          guests: [
            _goldGuest('Ok', quantity: _t('1'), type: 'SJC miếng'),
            _goldGuest('Thiếu loại', quantity: _t('1')),
            _goldGuest('Thiếu số', type: 'SJC miếng'),
            _goldGuest('Không', quantity: _t('0'), type: 'SJC miếng'),
            _goldGuest('Âm', quantity: _t('-1'), type: 'SJC miếng'),
            _goldGuest('Chữ', quantity: _t('hai'), type: 'SJC miếng'),
            _goldGuest(
              'Lẻ',
              quantity: const ExportNumber(1234, 3),
              type: 'SJC miếng',
            ),
            _goldGuest('Lạ', quantity: _t('1'), type: 'Vàng lạ'),
            _goldGuest('Riêng', quantity: _t('1'), type: 'Riêng'),
          ],
        ),
      );
      final plan = _planGold(parsed);
      expect(plan.guestCount, 1);
      expect(
        [for (final e in plan.errors) (e.row, e.problem)],
        [
          (3, EventImportProblem.missingGold),
          (4, EventImportProblem.missingGold),
          (5, EventImportProblem.badGoldQuantity),
          (6, EventImportProblem.badGoldQuantity),
          (7, EventImportProblem.badGoldQuantity),
          (8, EventImportProblem.badGoldQuantity),
          (9, EventImportProblem.unknownGoldType),
          (10, EventImportProblem.unknownGoldType),
        ],
      );
    });

    test('two types with one label need the unit in the cell', () {
      final twin = [
        ..._goldTypes,
        const GoldType(
          code: 'XAU-LUONG-0190b1c2-0000-7000-8000-000000000009',
          label: 'SJC miếng',
          unit: GoldUnit.luong,
          fxToMain: '70000000',
          visibility: GoldTypeVisibility.shared(),
        ),
      ];
      final parsed = _parse(
        _workbook(
          guests: [
            _goldGuest('Mơ hồ', quantity: _t('1'), type: 'SJC miếng'),
            _goldGuest('Rõ', quantity: _t('1'), type: 'SJC miếng (luong)'),
          ],
        ),
      );
      final plan = _planGold(parsed, types: twin);
      expect(plan.guestCount, 1);
      expect(plan.errors.single.problem, EventImportProblem.unknownGoldType);
    });

    test('a household with no gold type reads every gold row as unknown', () {
      final parsed = _parse(
        _workbook(
          guests: [_goldGuest('An', quantity: _t('1'), type: 'SJC miếng')],
        ),
      );
      final plan = _planGold(parsed, types: const []);
      expect(plan.errors.single.problem, EventImportProblem.unknownGoldType);
    });

    test('an old template without the two columns, version 1, imports as '
        'before', () {
      final bytes = encodeXlsx([
        ExportTable(
          key: 'guide',
          title: 'Hướng dẫn',
          headers: const ['Hướng dẫn'],
          rows: [
            [_t('Phiên bản mẫu'), const ExportNumber(1, 0)],
          ],
        ),
        ExportTable(
          key: 'guests',
          title: 'Khách mời',
          headers: const [
            'Họ tên',
            'Quan hệ',
            'Tiền mừng',
            'Số người đi cùng',
            'Có đến',
            'Hình thức nhận',
            'Quà hiện vật',
            'Ghi chú',
          ],
          rows: [_guest('An', gift: const ExportNumber(500000, 0))],
        ),
      ]);
      final parsed = _parse(bytes);
      expect(parsed.errors, isEmpty);
      final plan = _planGold(parsed);
      final guest =
          (plan.plan.operations.single.primary as EventGuestChange).after;
      expect(guest.gift, vnd(500000));
      expect(guest.giftGold, isNull);
    });

    test('a file without gold keeps the same row IDs as before', () {
      final withoutColumns = _parse(
        _workbook(guests: [_guest('An', gift: const ExportNumber(5, 0))]),
      );
      expect(withoutColumns.guests.single.fingerprint.split('\u001f'), [
        'an',
        '',
        '5',
        '0',
      ]);
    });

    test('export writes the quantity in the unit and the type name, and the '
        'file imports back to the same gold', () {
      final snapshot = LedgerSnapshot(
        accounts: _book().accounts,
        categories: _book().categories,
        events: [_event()],
        eventGuests: [
          eventGuest(
            'g1',
            eventId: 'E1',
            name: 'An',
            giftGold: const Money(250, _sjcCode),
          ),
          eventGuest('g2', eventId: 'E1', name: 'Bình'),
          eventGuest(
            'g3',
            eventId: 'E1',
            name: 'Cường',
            giftGold: const Money(1500, _luongCode),
          ),
        ],
      );
      final file = eventExportFile(
        _event(),
        snapshot,
        mainCurrency: 'VND',
        labels: viEventLabels,
        goldTypes: _goldTypes,
      );
      final rows = readXlsx(file.bytes)[1].rows;
      expect(rows[1].map((c) => c.value).skip(8), ['2.50', 'SJC miếng']);
      expect(rows[2].map((c) => c.value).skip(8), ['', '']);
      expect(rows[3].map((c) => c.value).skip(8), ['1.500', 'Nhẫn']);
      final parsed = _parse(file.bytes);
      expect(parsed.errors, isEmpty);
      final plan = _planGold(parsed);
      expect(plan.errors, isEmpty);
      final gold = [
        for (final op in plan.plan.operations)
          if (op.primary case EventGuestChange(:final after))
            (after.name, after.giftGold),
      ];
      expect(gold, [
        ('An', const Money(250, _sjcCode)),
        ('Bình', null),
        ('Cường', const Money(1500, _luongCode)),
      ]);
    });
  });
}

class _Writer implements LedgerWriter {
  new(this.calls);

  final List<List<LedgerOperation>> calls;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async {
    calls.add(operations);
    return Ok([
      LedgerBatch(
        writeId: 'w${calls.length}',
        editedAt: fixedMoment,
        changes: [for (final operation in operations) operation.primary],
        confirmed: Future.value(const Ok(null)),
      ),
    ]);
  }
}
