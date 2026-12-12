import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/device/shared_preferences_record_draft_repository.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final RecordDraft _draft = RecordDraft(
  kind: TransactionKind.income,
  expression: '350000+42000',
  categoryId: 'c1',
  accountId: 'a1',
  occurredOn: CalendarDay(2026, 11, 30),
  minuteOfDay: 14 * 60 + 32,
  note: 'Chợ',
  tags: const ['Tết', 'du lịch'],
);

final RecordDraft _transfer = RecordDraft(
  kind: TransactionKind.transfer,
  expression: '2000000',
  accountId: 'a1',
  toAccountId: 'a2',
  feeText: '3.300',
  feeCategoryId: 'fee',
  occurredOn: CalendarDay(2026, 11, 27),
  minuteOfDay: 9 * 60,
  note: 'MoMo',
);

RecordDraft _draftWithoutEvent(RecordDraft draft) => RecordDraft(
  kind: draft.kind,
  expression: draft.expression,
  occurredOn: draft.occurredOn,
  minuteOfDay: draft.minuteOfDay,
);

void main() {
  test('the key names the user and the household', () {
    expect(recordDraftKey('u1', 'h1'), 'ourmoney.record_draft.u1.h1');
  });

  test('JSON round trip; anything else reads as no draft', () {
    expect(recordDraftFromJson(recordDraftToJson(_draft)), _draft);
    expect(recordDraftFromJson(recordDraftToJson(_transfer)), _transfer);
    final noIds = RecordDraft(
      kind: TransactionKind.expense,
      expression: '',
      occurredOn: CalendarDay(2026, 1, 1),
      minuteOfDay: 0,
    );
    expect(recordDraftFromJson(recordDraftToJson(noIds)), noIds);
    Map<String, Object?> changed(String key, Object? value) => {
      ...recordDraftToJson(_draft),
      key: value,
    };
    for (final broken in <Object?>[
      null,
      'text',
      changed('kind', 'gift'),
      changed('expression', 5),
      changed('category_id', 5),
      changed('occurred_on', '2026-02-30'),
      changed('occurred_on', null),
      changed('minute_of_day', 1440),
      changed('minute_of_day', -1),
      changed('minute_of_day', '600'),
      changed('note', null),
      changed('tags', ['a', 5]),
      changed('tags', 'a'),
      changed('to_account_id', 5),
      changed('fee_text', 3300),
      changed('fee_category_id', false),
    ]) {
      expect(recordDraftFromJson(broken), isNull, reason: '$broken');
    }
  });

  test('a draft keeps its event (Story 15.3); one kept before it has none', () {
    final linked = RecordDraft(
      kind: TransactionKind.expense,
      expression: '500000',
      occurredOn: CalendarDay(2026, 12, 20),
      minuteOfDay: 600,
      eventId: 'ev-1',
    );
    final json = recordDraftToJson(linked);
    expect(json['event_id'], 'ev-1');
    expect(recordDraftFromJson(json), linked);
    expect(recordDraftFromJson(json), isNot(_draft));
    expect(linked, isNot(equals(_draftWithoutEvent(linked))));
    final old = Map<String, Object?>.of(json)..remove('event_id');
    expect(recordDraftFromJson(old)!.eventId, isNull);
    expect(recordDraftFromJson({...json, 'event_id': 5}), isNull);
  });

  test('a transfer draft keeps its destination, fee and fee category', () {
    final json = recordDraftToJson(_transfer);
    expect(json['kind'], 'transfer');
    expect(json['to_account_id'], 'a2');
    expect(json['fee_text'], '3.300');
    expect(json['fee_category_id'], 'fee');
  });

  test('a draft kept before Story 3.9, without the transfer fields, reads '
      'with their defaults', () {
    final old = recordDraftToJson(_draft)
      ..remove('to_account_id')
      ..remove('fee_text')
      ..remove('fee_category_id');
    final read = recordDraftFromJson(old)!;
    expect(read, _draft);
    expect(read.toAccountId, isNull);
    expect(read.feeText, '');
    expect(read.feeCategoryId, isNull);
  });

  group('SharedPreferencesRecordDraftRepository', () {
    late SharedPreferencesAsync preferences;

    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      preferences = SharedPreferencesAsync();
    });

    test('reads what it saved, per user and household, across '
        'restarts', () async {
      final repository = SharedPreferencesRecordDraftRepository(
        preferences: () => preferences,
      );
      expect(await repository.read('u1', 'h1'), isNull);
      await repository.save('u1', 'h1', _draft);
      expect(await repository.read('u1', 'h1'), _draft);
      expect(await repository.read('u2', 'h1'), isNull);
      expect(await repository.read('u1', 'h2'), isNull);
      final again = SharedPreferencesRecordDraftRepository(
        preferences: () => preferences,
      );
      expect(await again.read('u1', 'h1'), _draft);
    });

    test('clear drops one draft; clearAll every draft and nothing '
        'else', () async {
      final repository = SharedPreferencesRecordDraftRepository(
        preferences: () => preferences,
      );
      await repository.save('u1', 'h1', _draft);
      await repository.save('u1', 'h2', _draft);
      await repository.save('u2', 'h1', _draft);
      await preferences.setString('ourmoney.collapsed_groups.u1.h1', 'x');

      await repository.clear('u1', 'h1');
      expect(await repository.read('u1', 'h1'), isNull);
      expect(await repository.read('u1', 'h2'), _draft);

      await repository.clearAll();
      expect(await repository.read('u1', 'h2'), isNull);
      expect(await repository.read('u2', 'h1'), isNull);
      expect(
        await preferences.getString('ourmoney.collapsed_groups.u1.h1'),
        'x',
      );
    });

    test('a broken draft reads as none and is dropped', () async {
      final repository = SharedPreferencesRecordDraftRepository(
        preferences: () => preferences,
      );
      for (final text in ['{not json', '{"kind":"expense"}', '[]']) {
        await preferences.setString(recordDraftKey('u1', 'h1'), text);
        expect(await repository.read('u1', 'h1'), isNull, reason: text);
        expect(await preferences.getString(recordDraftKey('u1', 'h1')), isNull);
      }
    });

    test('never throws when shared_preferences fails', () async {
      final repository = SharedPreferencesRecordDraftRepository(
        preferences: () => throw StateError('no plugin'),
      );
      await repository.save('u1', 'h1', _draft);
      expect(await repository.read('u1', 'h1'), isNull);
      await repository.clear('u1', 'h1');
      await repository.clearAll();
    });
  });

  group('SessionAwareRecordDraftRepository', () {
    test('a shared computer keeps drafts in memory only', () async {
      final device = MemoryRecordDraftRepository();
      var keep = false;
      final repository = SessionAwareRecordDraftRepository(
        device,
        keepOnDevice: () => keep,
      );
      await repository.save('u1', 'h1', _draft);
      expect(await repository.read('u1', 'h1'), _draft);
      expect(device.stored, isEmpty);

      keep = true;
      expect(await repository.read('u1', 'h1'), isNull);
      await repository.save('u1', 'h1', _draft);
      expect(device.stored, {'u1/h1': _draft});
      await repository.clear('u1', 'h1');
      expect(device.stored, isEmpty);
    });

    test('clearAll drops the drafts in memory and on the device', () async {
      final device = MemoryRecordDraftRepository();
      var keep = false;
      final repository = SessionAwareRecordDraftRepository(
        device,
        keepOnDevice: () => keep,
      );
      await repository.save('u1', 'h1', _draft);
      keep = true;
      await repository.save('u2', 'h1', _draft);
      await repository.clearAll();
      expect(device.stored, isEmpty);
      keep = false;
      expect(await repository.read('u1', 'h1'), isNull);
    });

    test('a failing check keeps drafts on the device', () async {
      final device = MemoryRecordDraftRepository();
      final repository = SessionAwareRecordDraftRepository(
        device,
        keepOnDevice: () => throw StateError('no Firestore'),
      );
      await repository.save('u1', 'h1', _draft);
      expect(device.stored, {'u1/h1': _draft});
    });
  });
}
