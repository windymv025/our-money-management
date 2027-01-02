// The full JSON export of a household (Story 5.2, FR-31, FR-49, AD-15):
// every entity of a ledger snapshot with its original ID, under fixed
// technical field names and a `schema_version`, and the reader that turns
// such a file back into a snapshot (the base of the restore of P2).

import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/nutrition/nutrition_export.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The version of the layout of the JSON export, in its `schema_version`.
/// Raised when the layout grows or a field changes meaning;
/// [decodeLedgerJson] reads this one and the older ones it can still read
/// ([ledgerJsonOldestReadableVersion] on).
///
/// Version 2 (Story 15.3) adds `events`, `event_guests` and the `event_id` of
/// an income or expense.
///
/// Version 3 (Story 16.1) adds `gold_types` (the Household ones and the
/// exporter's own private ones) and lets a `currency` be a gold code.
///
/// Version 4 (Story 23.4) adds the five nutrition collections and
/// `nutrition_settings`, written only when the household has nutrition data;
/// [decodeLedgerJson] skips them (restoring them belongs to Story 9.5).
const int ledgerJsonSchemaVersion = 4;

/// The oldest `schema_version` [decodeLedgerJson] still reads: a file of
/// version 1 has no events, guests or `event_id`, one of version 2 no gold
/// types.
const int ledgerJsonOldestReadableVersion = 1;

/// The value of the `format` field of every JSON export.
const String ledgerJsonFormat = 'ourmoney-export';

/// The MIME type of a JSON export file.
const String jsonMimeType = 'application/json';

/// The start of the alias of another member's private fund: `pf:1`,
/// `pf:2`, … in the order the file first names each fund.
const String privateFundAliasPrefix = 'pf:';

/// The household of a JSON export: its ID, name and settings, never the
/// role of the member who exported it.
@immutable
final class LedgerJsonHousehold {
  /// Creates the household.
  const new({
    required this.id,
    required this.name,
    required this.mainCurrency,
    required this.periodStartDay,
    required this.weekStartDay,
    required this.subcategoriesEnabled,
  });

  /// The household [household] shows, without the role.
  factory of(CurrentHousehold household) => LedgerJsonHousehold(
    id: household.id,
    name: household.name,
    mainCurrency: household.mainCurrency,
    periodStartDay: household.periodStartDay,
    weekStartDay: household.weekStartDay,
    subcategoriesEnabled: household.subcategoriesEnabled,
  );

  /// The household (`hid`).
  final String id;

  /// The name, user data (never logged).
  final String name;

  /// The ISO 4217 code of the main currency.
  final String mainCurrency;

  /// The day of the month each period starts on.
  final int periodStartDay;

  /// The first day of the week, `DateTime.monday` (1) to `DateTime.sunday`
  /// (7).
  final int weekStartDay;

  /// Whether the pickers offer subcategories.
  final bool subcategoriesEnabled;

  @override
  bool operator ==(Object other) =>
      other is LedgerJsonHousehold &&
      other.id == id &&
      other.name == name &&
      other.mainCurrency == mainCurrency &&
      other.periodStartDay == periodStartDay &&
      other.weekStartDay == weekStartDay &&
      other.subcategoriesEnabled == subcategoriesEnabled;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    mainCurrency,
    periodStartDay,
    weekStartDay,
    subcategoriesEnabled,
  );

  // The name is user data: kept out of logs.
  @override
  String toString() => 'LedgerJsonHousehold($id)';
}

/// A JSON export read back by [decodeLedgerJson].
@immutable
final class LedgerJson {
  /// Creates the export.
  new({
    required this.schemaVersion,
    required this.exportedAt,
    required this.household,
    required Map<String, String?> members,
    required this.snapshot,
    List<GoldType> goldTypes = const [],
  }) : members = Map.unmodifiable(members),
       goldTypes = List.unmodifiable(goldTypes);

  /// The `schema_version` of the file.
  final int schemaVersion;

  /// When the file was made, UTC.
  final DateTime exportedAt;

  /// The household.
  final LedgerJsonHousehold household;

  /// The name of every member by uid (`null` for a member without one).
  final Map<String, String?> members;

  /// Every entity of the file, deleted ones included. The exporter's own
  /// private funds are [AccountVisibility.private] of the reader's
  /// membership; another member's private fund is [PrivateFundOf] its
  /// alias number (`'1'`, `'2'`, …). When the file names a default
  /// receiving fund, [LedgerSnapshot.privateZone] is a zone of the reader's
  /// membership naming that fund.
  final LedgerSnapshot snapshot;

  /// The gold types of the file (Story 16.1): the Household ones, and the
  /// exporter's own private ones as [PrivateGoldType] of the reader's
  /// membership. Empty for a file made before version 3.
  final List<GoldType> goldTypes;

  // Names, notes and amounts stay out of logs.
  @override
  String toString() =>
      'LedgerJson(v$schemaVersion, ${snapshot.transactions.length} '
      'transactions)';
}

/// The JSON export of [snapshot] (Story 5.2): UTF-8 text, two-space
/// indents, fixed snake_case keys in a fixed order, every key always there
/// (`null` when it does not apply), each array sorted by `id` (members by
/// `uid`).
///
/// Every entity of [snapshot] is in it, deleted ones included; no balance,
/// total or other derived value is. Money is a whole number of minor units
/// and an ISO 4217 code; a moment is UTC ISO 8601. Another member's
/// private fund is written `pf:<n>`, numbered by first appearance through
/// `transactions` then `history`, so the ledger part never holds a membership
/// ID. The nutrition profiles (Story 23.4) keep their `membership_id`, the link
/// to the member they belong to.
/// `default_receiving_fund_id`, right after `accounts`, is the exporter's
/// own default receiving fund (`null` when they have none), so the file
/// holds all of their private fund data (Story 6.4). With [nutrition] the
/// file ends with the nutrition keys (Story 23.4); without it they are left
/// out.
String encodeLedgerJson(
  LedgerSnapshot snapshot, {
  required LedgerJsonHousehold household,
  required Map<String, String?> memberNames,
  required DateTime exportedAt,
  List<GoldType> goldTypes = const [],
  NutritionExport? nutrition,
}) {
  final aliases = <String, int>{};
  String side(AccountRef ref) => switch (ref) {
    Owned(:final accountId) => accountId,
    PrivateFundOf(:final membershipId) =>
      '$privateFundAliasPrefix'
          '${aliases.putIfAbsent(membershipId, () => aliases.length + 1)}',
  };

  Map<String, Object?> transaction(Transaction value) {
    final (accountId, toAccountId) = switch (value) {
      Income(:final account) ||
      Expense(:final account) => (side(account), null),
      Transfer(:final from, :final to) => (side(from), side(to)),
    };
    final toAmount = switch (value) {
      Transfer(:final toAmount) => toAmount,
      _ => null,
    };
    return {
      'id': value.id,
      'kind': value.kind.wireName,
      'amount': value.amount.minor,
      'currency': value.amount.currency,
      'occurred_on': value.occurredOn.iso,
      'occurred_at': _moment(value.occurredAt),
      'account_id': accountId,
      'to_account_id': toAccountId,
      'category_id': switch (value) {
        Income(:final categoryId) || Expense(:final categoryId) => categoryId,
        Transfer() => null,
      },
      'fee_of': switch (value) {
        Expense(:final feeOf) => feeOf,
        _ => null,
      },
      'to_amount': toAmount?.minor,
      'to_currency': toAmount?.currency,
      'fx_to_main': value.fxToMain,
      'to_fx_to_main': switch (value) {
        Transfer(:final toFxToMain) => toFxToMain,
        _ => null,
      },
      'note': value.note,
      'tags': [...value.tags],
      'origin': value.origin.wireName,
      'event_id': switch (value) {
        Income(:final eventId) || Expense(:final eventId) => eventId,
        Transfer() => null,
      },
      'created_by': value.createdBy,
      'created_at': _moment(value.createdAt),
      'updated_by': value.updatedBy,
      'edited_at': _moment(value.editedAt),
      'deleted_at': _momentOrNull(value.deletedAt),
    };
  }

  final members = memberNames.keys.toList()..sort();
  final document = <String, Object?>{
    'format': ledgerJsonFormat,
    'schema_version': ledgerJsonSchemaVersion,
    'exported_at': _moment(exportedAt),
    'household': {
      'id': household.id,
      'name': household.name,
      'main_currency': household.mainCurrency,
      'period_start_day': household.periodStartDay,
      'week_start_day': household.weekStartDay,
      'subcategories_enabled': household.subcategoriesEnabled,
    },
    'members': [
      for (final uid in members) {'uid': uid, 'display_name': memberNames[uid]},
    ],
    'account_groups': [
      for (final group in _byId(snapshot.accountGroups, (g) => g.id))
        {
          'id': group.id,
          'name': group.name,
          'zone': switch (group.visibility) {
            SharedVisibility() => _zoneShared,
            PrivateVisibility() => _zonePrivate,
          },
          'sort_order': group.sortOrder,
          'default_for_type': group.defaultForType?.wireName,
          'deleted_at': _momentOrNull(group.deletedAt),
        },
    ],
    'accounts': [
      for (final account in _byId(snapshot.accounts, (a) => a.id))
        {
          'id': account.id,
          'name': account.name,
          'type': account.type.wireName,
          'zone': switch (account.visibility) {
            SharedVisibility() => _zoneShared,
            PrivateVisibility() => _zonePrivate,
          },
          'group_id': account.groupId,
          'linked_account_id': account.linkedAccountId,
          'paying_account_id': account.payingAccountId,
          'statement_day': account.statementDay,
          'due_day': account.dueDay,
          'initial_balance': account.initialBalance.minor,
          'currency': account.currency,
          'include_in_total': account.includeInTotal,
          'transfer_as_expense': account.transferAsExpense,
          'initial_fx_to_main': account.initialFxToMain,
          'hidden': account.hidden,
          'sort_order': account.sortOrder,
          'deleted_at': _momentOrNull(account.deletedAt),
        },
    ],
    // The exporter's own default receiving fund (Story 6.4), `null` when
    // they have none.
    'default_receiving_fund_id': snapshot.privateZone?.defaultReceivingFundId,
    'categories': [
      for (final category in _byId(snapshot.categories, (c) => c.id))
        {
          'id': category.id,
          'name': category.name,
          'kind': category.kind.wireName,
          'parent_id': category.parentId,
          'sort_order': category.sortOrder,
          'hidden': category.hidden,
          'deleted_at': _momentOrNull(category.deletedAt),
          'replaced_by': category.replacedBy,
        },
    ],
    // Built in file order, so the private fund aliases number by first
    // appearance: transactions, then history.
    'transactions': [
      for (final value in _byId(snapshot.transactions, (t) => t.id))
        transaction(value),
    ],
    'templates': [
      for (final template in _byId(snapshot.templates, (t) => t.id))
        {
          'id': template.id,
          'name': template.name,
          'kind': template.kind.wireName,
          'amount': template.amount?.minor,
          'currency': template.amount?.currency,
          'account_id': template.accountId,
          'to_account_id': template.toAccountId,
          'category_id': template.categoryId,
          'note': template.note,
          'tags': [...template.tags],
          'sort_order': template.sortOrder,
          'deleted_at': _momentOrNull(template.deletedAt),
        },
    ],
    'installment_plans': [
      for (final plan in _byId(snapshot.installmentPlans, (p) => p.id))
        {
          'id': plan.id,
          'transaction_id': plan.transactionId,
          'card_account_id': plan.cardAccountId,
          'n': plan.n,
          'start_cycle': plan.startCycle.iso,
          'part_amount': plan.partAmount.minor,
          'currency': plan.partAmount.currency,
          'settle_cycle': plan.settleCycle?.iso,
          'deleted_at': _momentOrNull(plan.deletedAt),
        },
    ],
    'day_notes': [
      for (final note in _byId(snapshot.dayNotes, (n) => n.id))
        {
          'id': note.id,
          'occurred_on': note.occurredOn,
          'text': note.text,
          'color': note.color,
          'created_by': note.createdBy,
          'edited_at': _moment(note.editedAt),
          'deleted_at': _momentOrNull(note.deletedAt),
        },
    ],
    'events': [
      for (final event in _byId(snapshot.events, (e) => e.id))
        _eventJson(event),
    ],
    'event_guests': [
      for (final guest in _byId(snapshot.eventGuests, (g) => g.id))
        _guestJson(guest),
    ],
    'gold_types': [
      for (final type in _byId(goldTypes, (t) => t.code))
        {
          'code': type.code,
          'label': type.label,
          'unit': type.unit.name,
          'zone': switch (type.visibility) {
            SharedGoldType() => _zoneShared,
            PrivateGoldType() => _zonePrivate,
          },
          'price_key': type.priceKey,
          'fx_to_main': type.fxToMain,
          'rate_source': type.rateSource.wireName,
          'rate_source_at': _momentOrNull(type.rateSourceAt),
        },
    ],
    'history': [
      for (final entry in _byId(snapshot.history, (h) => h.id))
        {
          'id': entry.id,
          'transaction_id': entry.transactionId,
          'op': entry.op.wireName,
          'before': switch (entry.before) {
            final before? => transaction(before),
            null => null,
          },
          'after': transaction(entry.after),
          'edited_by': entry.editedBy,
          'edited_at': _moment(entry.editedAt),
          'rejected_version': entry.rejectedVersion,
        },
    ],
    // After `history`, only for a household with nutrition data (Story 23.4).
    if (nutrition != null) ...nutritionExportJson(nutrition),
  };
  return const JsonEncoder.withIndent('  ').convert(document);
}

Map<String, Object?> _eventJson(Event event) {
  final currency =
      event.budget?.currency ??
      (event.budgetItems.isEmpty
          ? null
          : event.budgetItems.first.amount.currency);
  return {
    'id': event.id,
    'event_type': event.eventType.wireName,
    'event_type_label': event.eventTypeLabel,
    'name': event.name,
    'starts_on': event.startsOn.iso,
    'ends_on': event.endsOn?.iso,
    'venue': event.venue,
    'vendor_notes': event.vendorNotes,
    'notes': event.notes,
    'budget_amount': event.budget?.minor,
    'currency': currency,
    'budget_items': [
      for (final item in event.budgetItems)
        {
          'id': item.id,
          'label': item.label,
          'category_id': item.categoryId,
          'amount': item.amount.minor,
        },
    ],
    'status': event.status.wireName,
    'created_by': event.createdBy,
    'edited_at': _moment(event.editedAt),
    'deleted_at': _momentOrNull(event.deletedAt),
  };
}

Map<String, Object?> _guestJson(EventGuest guest) => {
  'id': guest.id,
  'event_id': guest.eventId,
  'name': guest.name,
  'relation': guest.relation,
  'gift_amount': guest.gift.minor,
  'gift_currency': guest.gift.currency,
  'gift_via': guest.giftVia?.wireName,
  'gift_gold_amount': guest.giftGold?.minor,
  'gift_gold_currency': guest.giftGold?.currency,
  'gift_in_kind': guest.giftInKind,
  'companions': guest.companions,
  'attendance': guest.attendance.wireName,
  'note': guest.note,
  'import_batch_id': guest.importBatchId,
  'created_by': guest.createdBy,
  'edited_at': _moment(guest.editedAt),
  'deleted_at': _momentOrNull(guest.deletedAt),
};

/// Reads [text], a JSON export, back (Story 5.2): the file's entities with
/// their original IDs as a [LedgerSnapshot], its household and members.
///
/// An account in the `private` zone is the private fund of [membershipId],
/// the reader's own; a side `pf:<n>` is [PrivateFundOf] `'<n>'`. A string
/// `default_receiving_fund_id` gives the snapshot a [PrivateZone] of
/// [membershipId] naming it; when the key is missing (a file made before
/// Story 6.4) or `null`, the snapshot has no private zone. Every moment
/// reads back as UTC.
///
/// Returns [InvalidDataFailure], never throws, when [text] is not JSON, is
/// not an export of this app, has a `schema_version` outside
/// [ledgerJsonOldestReadableVersion] to [ledgerJsonSchemaVersion], misses a
/// field that has no `null`, has a field of the wrong type, an unknown enum
/// value or day, or a transaction that [validateTransaction] refuses.
Result<LedgerJson, Failure> decodeLedgerJson(
  String text, {
  required String membershipId,
}) {
  try {
    return Ok(_Reader(membershipId).read(jsonDecode(text)));
  } on Object {
    // Bad JSON (FormatException), a missing field or a wrong type
    // (_InvalidJson), or anything else: never thrown to the caller.
    return const Err(InvalidDataFailure());
  }
}

const String _zoneShared = 'shared';
const String _zonePrivate = 'private';

List<T> _byId<T>(Iterable<T> values, String Function(T value) id) =>
    values.toList()..sort((a, b) => id(a).compareTo(id(b)));

String _moment(DateTime moment) => moment.toUtc().toIso8601String();

String? _momentOrNull(DateTime? moment) =>
    moment == null ? null : _moment(moment);

/// Thrown inside [decodeLedgerJson] on invalid data; never escapes it.
final class _InvalidJson implements Exception {
  const new();

  @override
  String toString() => '_InvalidJson';
}

Never _invalid() => throw const _InvalidJson();

/// Reads one decoded JSON document; throws [_InvalidJson] on bad data.
final class _Reader {
  const new(this.membershipId);

  final String membershipId;

  LedgerJson read(Object? root) {
    final document = _object(root);
    if (document['format'] != ledgerJsonFormat) _invalid();
    final version = _int(document, 'schema_version');
    if (version < ledgerJsonOldestReadableVersion ||
        version > ledgerJsonSchemaVersion) {
      _invalid();
    }
    final household = _object(document['household']);
    final defaultReceivingFundId = _stringOrNull(
      document,
      'default_receiving_fund_id',
    );
    return LedgerJson(
      schemaVersion: version,
      exportedAt: _momentOf(document, 'exported_at'),
      household: LedgerJsonHousehold(
        id: _string(household, 'id'),
        name: _string(household, 'name'),
        mainCurrency: _mainCurrency(household),
        periodStartDay: _int(household, 'period_start_day'),
        weekStartDay: _int(household, 'week_start_day'),
        subcategoriesEnabled: _bool(household, 'subcategories_enabled'),
      ),
      members: {
        for (final member in _list(document, 'members').map(_object))
          _string(member, 'uid'): _stringOrNull(member, 'display_name'),
      },
      goldTypes: _optionalList(document, 'gold_types').map(_goldType).toList(),
      snapshot: LedgerSnapshot(
        accountGroups: _list(document, 'account_groups').map(_accountGroup),
        accounts: _list(document, 'accounts').map(_account),
        categories: _list(document, 'categories').map(_category),
        transactions: _list(document, 'transactions').map(_transaction),
        templates: _list(document, 'templates').map(_template),
        installmentPlans: _optionalList(
          document,
          'installment_plans',
        ).map(_installmentPlan),
        dayNotes: _optionalList(document, 'day_notes').map(_dayNote),
        events: _optionalList(document, 'events').map(_event),
        eventGuests: _optionalList(document, 'event_guests').map(_guest),
        history: _list(document, 'history').map(_historyEntry),
        privateZone: defaultReceivingFundId == null
            ? null
            : PrivateZone(
                membershipId: membershipId,
                defaultReceivingFundId: defaultReceivingFundId,
              ),
      ),
    );
  }

  GoldType _goldType(Object? value) {
    final map = _object(value);
    final code = _string(map, 'code');
    final private = switch (_string(map, 'zone')) {
      _zoneShared => false,
      _zonePrivate => true,
      _ => _invalid(),
    };
    final unit = GoldUnit.fromCodeName(_string(map, 'unit').toUpperCase());
    final source = RateSource.fromWire(map['rate_source']);
    if (unit == null || source == null) _invalid();
    final type = GoldType(
      code: code,
      label: _string(map, 'label'),
      unit: unit,
      fxToMain: _string(map, 'fx_to_main'),
      visibility: private
          ? GoldTypeVisibility.private(membershipId)
          : const GoldTypeVisibility.shared(),
      priceKey: _stringOrNull(map, 'price_key'),
      rateSource: source,
      rateSourceAt: _momentOrNullOf(map, 'rate_source_at'),
    );
    return isWellFormedGoldType(type) ? type : _invalid();
  }

  AccountGroup _accountGroup(Object? value) {
    final map = _object(value);
    final type = map['default_for_type'];
    return AccountGroup(
      id: _string(map, 'id'),
      name: _string(map, 'name'),
      visibility: switch (map['zone']) {
        // Files made before Story 24.19 have shared groups only.
        null || _zoneShared => const AccountVisibility.shared(),
        _zonePrivate => AccountVisibility.private(membershipId),
        _ => _invalid(),
      },
      sortOrder: _int(map, 'sort_order'),
      defaultForType: type == null ? null : _accountType(type),
      deletedAt: _momentOrNullOf(map, 'deleted_at'),
    );
  }

  Account _account(Object? value) {
    final map = _object(value);
    return Account(
      id: _string(map, 'id'),
      name: _string(map, 'name'),
      type: _accountType(map['type']),
      initialBalance: Money(
        _int(map, 'initial_balance'),
        _currency(map, 'currency'),
      ),
      visibility: switch (map['zone']) {
        _zoneShared => const AccountVisibility.shared(),
        _zonePrivate => AccountVisibility.private(membershipId),
        _ => _invalid(),
      },
      groupId: _stringOrNull(map, 'group_id'),
      linkedAccountId: _stringOrNull(map, 'linked_account_id'),
      payingAccountId: _stringOrNull(map, 'paying_account_id'),
      statementDay: _intOrNull(map, 'statement_day'),
      dueDay: _intOrNull(map, 'due_day'),
      includeInTotal: _bool(map, 'include_in_total'),
      // Missing in an export made before Story 7.7.
      transferAsExpense: map['transfer_as_expense'] == true,
      // Missing in an export made before Story 7.8.
      initialFxToMain: _stringOrNull(map, 'initial_fx_to_main'),
      hidden: _bool(map, 'hidden'),
      sortOrder: _int(map, 'sort_order'),
      deletedAt: _momentOrNullOf(map, 'deleted_at'),
    );
  }

  Category _category(Object? value) {
    final map = _object(value);
    return Category(
      id: _string(map, 'id'),
      name: _string(map, 'name'),
      kind: CategoryKind.fromWire(map['kind']) ?? _invalid(),
      parentId: _stringOrNull(map, 'parent_id'),
      sortOrder: _int(map, 'sort_order'),
      hidden: _bool(map, 'hidden'),
      deletedAt: _momentOrNullOf(map, 'deleted_at'),
      // Missing in an export made before Story 3.18.
      replacedBy: _stringOrNull(map, 'replaced_by'),
    );
  }

  Transaction _transaction(Object? value) {
    final map = _object(value);
    final id = _string(map, 'id');
    final amount = Money(_int(map, 'amount'), _currency(map, 'currency'));
    final occurredOn =
        CalendarDay.tryParse(_string(map, 'occurred_on')) ?? _invalid();
    final occurredAt = _momentOf(map, 'occurred_at');
    final account = _side(_string(map, 'account_id'));
    final createdBy = _string(map, 'created_by');
    final createdAt = _momentOf(map, 'created_at');
    final updatedBy = _string(map, 'updated_by');
    final editedAt = _momentOf(map, 'edited_at');
    final note = _string(map, 'note');
    final tags = _tags(map);
    final origin = TransactionOrigin.fromWire(map['origin']) ?? _invalid();
    final fxToMain = _stringOrNull(map, 'fx_to_main');
    final deletedAt = _momentOrNullOf(map, 'deleted_at');
    final toAccountId = _stringOrNull(map, 'to_account_id');
    final categoryId = _stringOrNull(map, 'category_id');
    final feeOf = _stringOrNull(map, 'fee_of');
    final eventId = _stringOrNull(map, 'event_id');
    final toAmountMinor = _intOrNull(map, 'to_amount');
    final toCurrency = map['to_currency'] == null
        ? null
        : _currency(map, 'to_currency');
    final toFxToMain = _stringOrNull(map, 'to_fx_to_main');
    if ((toAmountMinor == null) != (toCurrency == null)) _invalid();
    final kind = TransactionKind.fromWire(map['kind']) ?? _invalid();
    if (kind != TransactionKind.transfer &&
        (toAccountId != null || toAmountMinor != null || toFxToMain != null)) {
      _invalid();
    }
    if (kind != TransactionKind.expense && feeOf != null) _invalid();
    if (kind == TransactionKind.transfer && eventId != null) _invalid();
    final transaction = switch (kind) {
      TransactionKind.income => Transaction.income(
        id: id,
        amount: amount,
        occurredOn: occurredOn,
        occurredAt: occurredAt,
        account: account,
        categoryId: categoryId ?? _invalid(),
        createdBy: createdBy,
        createdAt: createdAt,
        updatedBy: updatedBy,
        editedAt: editedAt,
        note: note,
        tags: tags,
        origin: origin,
        fxToMain: fxToMain,
        eventId: eventId,
        deletedAt: deletedAt,
      ),
      TransactionKind.expense => Transaction.expense(
        id: id,
        amount: amount,
        occurredOn: occurredOn,
        occurredAt: occurredAt,
        account: account,
        categoryId: categoryId ?? _invalid(),
        createdBy: createdBy,
        createdAt: createdAt,
        updatedBy: updatedBy,
        editedAt: editedAt,
        note: note,
        tags: tags,
        origin: origin,
        fxToMain: fxToMain,
        feeOf: feeOf,
        eventId: eventId,
        deletedAt: deletedAt,
      ),
      TransactionKind.transfer =>
        categoryId != null
            ? _invalid()
            : Transaction.transfer(
                id: id,
                amount: amount,
                occurredOn: occurredOn,
                occurredAt: occurredAt,
                from: account,
                to: _side(toAccountId ?? _invalid()),
                createdBy: createdBy,
                createdAt: createdAt,
                updatedBy: updatedBy,
                editedAt: editedAt,
                note: note,
                tags: tags,
                origin: origin,
                fxToMain: fxToMain,
                toAmount: toAmountMinor == null
                    ? null
                    : Money(toAmountMinor, toCurrency!),
                toFxToMain: toFxToMain,
                deletedAt: deletedAt,
              ),
    };
    return switch (validateTransaction(transaction)) {
      Ok(:final value) => value,
      Err() => _invalid(),
    };
  }

  TransactionTemplate _template(Object? value) {
    final map = _object(value);
    final amountMinor = _intOrNull(map, 'amount');
    final currency = map['currency'] == null
        ? null
        : _currency(map, 'currency');
    if ((amountMinor == null) != (currency == null)) _invalid();
    return TransactionTemplate(
      id: _string(map, 'id'),
      name: _string(map, 'name'),
      kind: TransactionKind.fromWire(map['kind']) ?? _invalid(),
      amount: amountMinor == null ? null : Money(amountMinor, currency!),
      accountId: _string(map, 'account_id'),
      toAccountId: _stringOrNull(map, 'to_account_id'),
      categoryId: _stringOrNull(map, 'category_id'),
      note: _string(map, 'note'),
      tags: _tags(map),
      sortOrder: _int(map, 'sort_order'),
      deletedAt: _momentOrNullOf(map, 'deleted_at'),
    );
  }

  InstallmentPlan _installmentPlan(Object? value) {
    final map = _object(value);
    final startCycle = CalendarDay.tryParse(_string(map, 'start_cycle'));
    final settle = _stringOrNull(map, 'settle_cycle');
    final settleCycle = settle == null ? null : CalendarDay.tryParse(settle);
    if (startCycle == null || (settle != null && settleCycle == null)) {
      _invalid();
    }
    final plan = InstallmentPlan(
      id: _string(map, 'id'),
      transactionId: _string(map, 'transaction_id'),
      cardAccountId: _string(map, 'card_account_id'),
      n: _int(map, 'n'),
      startCycle: startCycle,
      partAmount: Money(_int(map, 'part_amount'), _currency(map, 'currency')),
      settleCycle: settleCycle,
      deletedAt: _momentOrNullOf(map, 'deleted_at'),
    );
    return switch (validateInstallmentPlan(plan)) {
      Ok(:final value) => value,
      Err() => _invalid(),
    };
  }

  DayNote _dayNote(Object? value) {
    final map = _object(value);
    final note = DayNote(
      id: _string(map, 'id'),
      occurredOn: _string(map, 'occurred_on'),
      text: _string(map, 'text'),
      color: _stringOrNull(map, 'color'),
      createdBy: _string(map, 'created_by'),
      editedAt: _momentOf(map, 'edited_at'),
      deletedAt: _momentOrNullOf(map, 'deleted_at'),
    );
    return switch (validateDayNote(note)) {
      Ok(:final value) => value,
      Err() => _invalid(),
    };
  }

  Event _event(Object? value) {
    final map = _object(value);
    final budgetAmount = _intOrNull(map, 'budget_amount');
    final currency = map['currency'] == null
        ? null
        : _currency(map, 'currency');
    if (budgetAmount != null && currency == null) _invalid();
    final endsOn = _stringOrNull(map, 'ends_on');
    final event = Event(
      id: _string(map, 'id'),
      eventType: EventType.fromWire(map['event_type']) ?? _invalid(),
      eventTypeLabel: _stringOrNull(map, 'event_type_label'),
      name: _string(map, 'name'),
      startsOn: CalendarDay.tryParse(_string(map, 'starts_on')) ?? _invalid(),
      endsOn: endsOn == null
          ? null
          : CalendarDay.tryParse(endsOn) ?? _invalid(),
      venue: _string(map, 'venue'),
      vendorNotes: _string(map, 'vendor_notes'),
      notes: _string(map, 'notes'),
      budget: budgetAmount == null ? null : Money(budgetAmount, currency!),
      budgetItems: [
        for (final raw in _list(map, 'budget_items').map(_object))
          EventBudgetItem(
            id: _string(raw, 'id'),
            label: _string(raw, 'label'),
            categoryId: _stringOrNull(raw, 'category_id'),
            amount: Money(_int(raw, 'amount'), currency ?? _invalid()),
          ),
      ],
      status: EventStatus.fromWire(map['status']) ?? _invalid(),
      createdBy: _string(map, 'created_by'),
      editedAt: _momentOf(map, 'edited_at'),
      deletedAt: _momentOrNullOf(map, 'deleted_at'),
    );
    return switch (validateEvent(event)) {
      Ok(:final value) => value,
      Err() => _invalid(),
    };
  }

  EventGuest _guest(Object? value) {
    final map = _object(value);
    final via = map['gift_via'];
    // The gold of a guest (Story 16.5); a file without the two keys has none.
    final goldAmount = _intOrNull(map, 'gift_gold_amount');
    final goldCurrency = _stringOrNull(map, 'gift_gold_currency');
    if ((goldAmount == null) != (goldCurrency == null)) _invalid();
    if (goldAmount != null &&
        goldCurrency != null &&
        (goldAmount <= 0 || !isGoldCode(goldCurrency))) {
      _invalid();
    }
    final guest = EventGuest(
      id: _string(map, 'id'),
      eventId: _string(map, 'event_id'),
      name: _string(map, 'name'),
      relation: _string(map, 'relation'),
      gift: Money(_int(map, 'gift_amount'), _currency(map, 'gift_currency')),
      giftVia: via == null ? null : GiftVia.fromWire(via) ?? _invalid(),
      giftGold: goldAmount == null || goldCurrency == null
          ? null
          : Money(goldAmount, goldCurrency),
      giftInKind: _stringOrNull(map, 'gift_in_kind'),
      companions: _int(map, 'companions'),
      attendance: GuestAttendance.fromWire(map['attendance']) ?? _invalid(),
      note: _string(map, 'note'),
      importBatchId: _stringOrNull(map, 'import_batch_id'),
      createdBy: _string(map, 'created_by'),
      editedAt: _momentOf(map, 'edited_at'),
      deletedAt: _momentOrNullOf(map, 'deleted_at'),
    );
    return switch (validateEventGuest(guest)) {
      Ok(:final value) => value,
      Err() => _invalid(),
    };
  }

  HistoryEntry _historyEntry(Object? value) {
    final map = _object(value);
    final before = map['before'];
    return HistoryEntry(
      id: _string(map, 'id'),
      transactionId: _string(map, 'transaction_id'),
      op: WriteOp.fromWire(map['op']) ?? _invalid(),
      before: before == null ? null : _transaction(before),
      after: _transaction(map['after']),
      editedBy: _string(map, 'edited_by'),
      editedAt: _momentOf(map, 'edited_at'),
      rejectedVersion: _bool(map, 'rejected_version'),
    );
  }

  AccountRef _side(String value) {
    if (value.isEmpty) _invalid();
    if (!value.startsWith(privateFundAliasPrefix)) {
      return AccountRef.owned(value);
    }
    final alias = value.substring(privateFundAliasPrefix.length);
    if (alias.isEmpty) _invalid();
    return AccountRef.privateFundOf(alias);
  }

  static AccountType _accountType(Object? value) =>
      AccountType.fromWire(value) ?? _invalid();

  static Map<String, Object?> _object(Object? value) => switch (value) {
    final Map<String, Object?> map => map,
    _ => _invalid(),
  };

  static List<Object?> _list(Map<String, Object?> map, String key) =>
      switch (map[key]) {
        final List<Object?> list => list,
        _ => _invalid(),
      };

  /// The list at [key], empty when the file has none (a file written before
  /// the key existed).
  static List<Object?> _optionalList(Map<String, Object?> map, String key) =>
      map.containsKey(key) ? _list(map, key) : const [];

  static String _string(Map<String, Object?> map, String key) =>
      switch (map[key]) {
        final String value => value,
        _ => _invalid(),
      };

  static String? _stringOrNull(Map<String, Object?> map, String key) =>
      switch (map[key]) {
        null => null,
        final String value => value,
        _ => _invalid(),
      };

  static List<String> _tags(Map<String, Object?> map) => [
    for (final tag in _list(map, 'tags'))
      if (tag is String) tag else _invalid(),
  ];

  static int _int(Map<String, Object?> map, String key) => switch (map[key]) {
    final int value => value,
    _ => _invalid(),
  };

  static int? _intOrNull(Map<String, Object?> map, String key) =>
      switch (map[key]) {
        null => null,
        final int value => value,
        _ => _invalid(),
      };

  static bool _bool(Map<String, Object?> map, String key) => switch (map[key]) {
    final bool value => value,
    _ => _invalid(),
  };

  static String _currency(Map<String, Object?> map, String key) {
    final value = _string(map, key);
    return parseCurrencyCode(value).isOk ? value : _invalid();
  }

  /// The main currency is an ISO code, never gold.
  static String _mainCurrency(Map<String, Object?> map) {
    final value = _currency(map, 'main_currency');
    return isGoldCode(value) ? _invalid() : value;
  }

  static DateTime _momentOf(Map<String, Object?> map, String key) =>
      (DateTime.tryParse(_string(map, key)) ?? _invalid()).toUtc();

  static DateTime? _momentOrNullOf(Map<String, Object?> map, String key) =>
      map[key] == null ? null : _momentOf(map, key);
}
