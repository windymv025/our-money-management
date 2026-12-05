import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/private_transfer_pins.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

// Story 6.3: a member records a transfer into the private funds of another
// member (Minh → Lan); Lan's device pins it to her default receiving fund,
// and only Lan moves it to another fund. Both devices on one memory server.

const String _hid = 'h1';
const LedgerScope _minh = LedgerScope(
  householdId: _hid,
  uid: 'u-minh',
  membershipId: 'm-minh',
);
const LedgerScope _lan = LedgerScope(
  householdId: _hid,
  uid: 'u-lan',
  membershipId: 'm-lan',
);
const String _lanZone = 'households/h1/private/m-lan';

/// The device of a member on a memory server: its store, writer and use
/// cases.
final class _Device {
  new(MemoryLedgerServer server, this.scope, DateTime Function() clock) {
    final backend = MemoryLedgerBackend(server, clock: clock);
    store = LedgerStore(backend.source(scope));
    writer = OptimisticLedgerWriter(
      backend.writer(scope, (id) => store.current.snapshot.account(id)),
      store,
    );
    var count = 0;
    useCases = TransactionUseCases(
      writer,
      newId: () => '${scope.uid}-tx${++count}',
      membershipId: scope.membershipId,
    );
  }

  final LedgerScope scope;
  late final LedgerStore store;
  late final LedgerWriter writer;
  late final TransactionUseCases useCases;

  LedgerSnapshot get snapshot => store.current.snapshot;

  int balance(String id) =>
      accountBalance(snapshot.account(id)!, snapshot).minor;

  /// Waits until the store has every channel and [ready] holds.
  Future<void> until(bool Function(LedgerSnapshot snapshot) ready) => store
      .watch()
      .firstWhere((state) => state.loaded && ready(state.snapshot))
      .timeout(const Duration(seconds: 5));
}

/// Minh's shared account "Techcombank" (X, 1.000.000) and Lan's private
/// funds "Quỹ A" (A) and "Quỹ B" (B), A her default receiving fund unless
/// `defaultFund` says otherwise.
final class _Env {
  new({String? defaultFund = 'A'}) {
    seedAccount(
      server,
      account('X', name: 'Techcombank', initialBalance: vnd(1000000)),
      householdId: _hid,
    );
    for (final fund in [
      account(
        'A',
        name: 'Quỹ A',
        type: AccountType.fund,
        visibility: const AccountVisibility.private('m-lan'),
      ),
      account(
        'B',
        name: 'Quỹ B',
        type: AccountType.fund,
        sortOrder: 1,
        visibility: const AccountVisibility.private('m-lan'),
      ),
    ]) {
      seedPrivateAccount(
        server,
        fund,
        membershipId: 'm-lan',
        householdId: _hid,
      );
    }
    seedPrivateZone(
      server,
      defaultFund,
      membershipId: 'm-lan',
      householdId: _hid,
    );
    minh = _Device(server, _minh, tick);
    lan = _Device(server, _lan, tick);
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  DateTime _now = DateTime.now().toUtc();
  late final _Device minh;
  late final _Device lan;

  /// Every write a millisecond later than the one before.
  DateTime tick() => _now = _now.add(const Duration(milliseconds: 1));

  Future<void> loaded() async {
    await minh.until((snapshot) => snapshot.account('X') != null);
    await lan.until((snapshot) => snapshot.account('A') != null);
  }

  PinIncomingPrivateTransfers pinner({LedgerWriter? writer}) =>
      PinIncomingPrivateTransfers(
        writer ?? lan.writer,
        lan.store,
        membershipId: 'm-lan',
        mainCurrency: 'VND',
      );

  /// Minh's transfer of [amount] from X to Lan's private funds.
  Future<Transfer> send({int amount = 200000}) async {
    final result = await minh.useCases.recordTransfer(
      snapshot: minh.snapshot,
      draft: _draft(amount: amount),
    );
    expect(result.isOk, isTrue, reason: '$result');
    final id = (result as Ok<Transfer, Failure>).value.id;
    await lan.until((snapshot) => snapshot.transaction(id) != null);
    return lan.snapshot.transaction(id)! as Transfer;
  }

  Map<String, Object?>? side(String id) =>
      server.document('$_lanZone/transfer_sides/$id');

  Future<void> dispose() async {
    await minh.store.dispose();
    await lan.store.dispose();
  }
}

TransferDraft _draft({
  int amount = 200000,
  AccountRef to = const AccountRef.privateFundOf('m-lan'),
}) => TransferDraft(
  amount: vnd(amount),
  fromAccountId: 'X',
  to: to,
  occurredOn: CalendarDay(2026, 12, 5),
  occurredAt: DateTime(2026, 12, 5, 9, 15),
);

/// A writer that takes every write and stores nothing.
final class _SwallowingWriter implements LedgerWriter {
  final List<List<LedgerOperation>> calls = [];

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async {
    calls.add(operations);
    return const Ok([]);
  }
}

/// A writer that refuses its first write and takes every other one, storing
/// nothing.
final class _RefusingFirstWriter implements LedgerWriter {
  final List<List<LedgerOperation>> calls = [];

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async {
    calls.add(operations);
    return calls.length == 1 ? const Err(InvalidDataFailure()) : const Ok([]);
  }
}

/// A writer whose writes finish only when the test says so, storing
/// nothing.
final class _HeldWriter implements LedgerWriter {
  final List<List<LedgerOperation>> calls = [];
  final List<Completer<void>> _pending = [];

  /// Finishes every write waiting.
  void release() {
    for (final pending in _pending) {
      pending.complete();
    }
    _pending.clear();
  }

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async {
    calls.add(operations);
    final pending = Completer<void>();
    _pending.add(pending);
    await pending.future;
    return const Ok([]);
  }
}

void main() {
  group('pinFor', () {
    final fundVnd = account('F', type: AccountType.fund);
    final fundUsd = account(
      'U',
      type: AccountType.fund,
      initialBalance: usd(0),
    );
    final sameCurrency =
        transfer('t1', amount: vnd(200000), to: owned('F')) as Transfer;
    final dollars = (transfer(
      't2',
      amount: usd(1000),
      to: owned('F'),
    ) as Transfer).copyWith(fxToMain: '25000');

    test('the same currency: the fund only', () {
      final pin = pinFor(sameCurrency, fundVnd, FundSide.dest, 'VND');
      expect(pin.isOk, isTrue);
      final value = (pin as Ok<TransferSidePin, Failure>).value;
      expect(value.fundId, 'F');
      expect(value.side, FundSide.dest);
      expect(value.toAmount, isNull);
      expect(value.toFxToMain, isNull);
    });

    test('another currency into a fund in the main currency: converted at '
        'the transfer rate, to_fx_to_main "1"', () {
      final pin = pinFor(dollars, fundVnd, FundSide.dest, 'VND');
      final value = (pin as Ok<TransferSidePin, Failure>).value;
      // 10,00 USD × 25.000 = 250.000 ₫.
      expect(value.toAmount, vnd(250000));
      expect(value.toFxToMain, '1');
    });

    test('anything else is left alone', () {
      // The source side.
      expect(
        pinFor(dollars, fundVnd, FundSide.source, 'VND'),
        const Err<TransferSidePin, Failure>(InvalidDataFailure()),
      );
      // A fund not in the main currency.
      expect(
        pinFor(sameCurrency, fundUsd, FundSide.dest, 'VND'),
        const Err<TransferSidePin, Failure>(InvalidDataFailure()),
      );
      // No rate, or not a valid one.
      expect(
        pinFor(dollars.copyWith(fxToMain: null), fundVnd, FundSide.dest, 'VND'),
        const Err<TransferSidePin, Failure>(InvalidDataFailure()),
      );
      expect(
        pinFor(dollars.copyWith(fxToMain: '-1'), fundVnd, FundSide.dest, 'VND'),
        const Err<TransferSidePin, Failure>(InvalidDataFailure()),
      );
      // An amount that rounds to nothing in the fund's currency.
      final cent = (transfer('t3', amount: usd(1), to: owned('F')) as Transfer)
          .copyWith(fxToMain: '0.1');
      expect(
        pinFor(cent, fundVnd, FundSide.dest, 'VND'),
        const Err<TransferSidePin, Failure>(InvalidDataFailure()),
      );
    });
  });

  group('a transfer into the private funds of another member', () {
    late _Env env;

    setUp(() async {
      env = _Env();
      await env.loaded();
    });

    tearDown(() => env.dispose());

    test('is stored in the shared book with the pf: alias and no side; the '
        'source balance drops', () async {
      final sent = await env.send();

      final doc = env.server.document('households/h1/transactions/${sent.id}')!;
      expect(doc['to_account_id'], 'pf:m-lan');
      expect(doc['account_id'], 'X');
      expect(
        env.server.paths.where((path) => path.contains('transfer_sides')),
        isEmpty,
      );
      expect(env.minh.balance('X'), 800000);
      expect(
        (env.minh.snapshot.transaction(sent.id)! as Transfer).to,
        const AccountRef.privateFundOf('m-lan'),
      );
      expect(sent.to, const AccountRef.privateFundOf('m-lan'));
    });

    test('the own membership is not a destination', () async {
      final result = await env.minh.useCases.recordTransfer(
        snapshot: env.minh.snapshot,
        draft: _draft(to: const AccountRef.privateFundOf('m-minh')),
      );
      expect(result, const Err<Transfer, Failure>(InvalidDataFailure()));
    });

    test('the creator edits it keeping the destination; changing it is '
        'refused', () async {
      final sent = await env.send();
      final before = env.minh.snapshot.transaction(sent.id)! as Transfer;

      final moved = await env.minh.useCases.updateTransfer(
        snapshot: env.minh.snapshot,
        before: before,
        draft: _draft(amount: 300000, to: owned('X')),
      );
      expect(moved, const Err<Transfer, Failure>(InvalidDataFailure()));
      final other = await env.minh.useCases.updateTransfer(
        snapshot: env.minh.snapshot,
        before: before,
        draft: _draft(
          amount: 300000,
          to: const AccountRef.privateFundOf('m-other'),
        ),
      );
      expect(other, const Err<Transfer, Failure>(InvalidDataFailure()));

      final edited = await env.minh.useCases.updateTransfer(
        snapshot: env.minh.snapshot,
        before: before,
        draft: _draft(amount: 300000),
      );
      expect(edited.isOk, isTrue, reason: '$edited');
      final doc = env.server.document('households/h1/transactions/${sent.id}')!;
      expect(doc['to_account_id'], 'pf:m-lan');
      expect(doc['amount'], 300000);
      expect(env.minh.balance('X'), 700000);
    });
  });

  group("the fund owner and another member's transfer into it", () {
    late _Env env;

    setUp(() async {
      env = _Env();
      await env.loaded();
    });

    tearDown(() => env.dispose());

    test('once pinned, Lan edits and deletes it through her use cases; the '
        'shared book keeps the alias and Minh as its creator', () async {
      final sent = await env.send();
      await env.pinner()();
      await env.lan.until(
        (snapshot) =>
            (snapshot.transaction(sent.id)! as Transfer).to == owned('A'),
      );
      final mine = env.lan.snapshot.transaction(sent.id)! as Transfer;

      final edited = await env.lan.useCases.updateTransfer(
        snapshot: env.lan.snapshot,
        before: mine,
        draft: TransferDraft(
          amount: vnd(150000),
          fromAccountId: 'X',
          to: owned('A'),
          occurredOn: CalendarDay(2026, 12, 5),
          occurredAt: DateTime(2026, 12, 5, 9, 15),
          note: 'Tiêu riêng',
        ),
      );

      expect(edited.isOk, isTrue, reason: '$edited');
      final path = 'households/h1/transactions/${sent.id}';
      expect(env.server.document(path)!['to_account_id'], 'pf:m-lan');
      expect(env.server.document(path)!['created_by'], 'u-minh');
      expect(env.server.document(path)!['amount'], 150000);
      expect(env.lan.balance('A'), 150000);

      final deleted = await env.lan.useCases.deleteTransfer(
        snapshot: env.lan.snapshot,
        transfer: env.lan.snapshot.transaction(sent.id)! as Transfer,
      );
      expect(deleted.isOk, isTrue, reason: '$deleted');
      expect(env.server.document(path)![LedgerFields.deletedAt], isNotNull);
      expect(env.side(sent.id)!['fund_id'], 'A');
    });
  });

  group('PinIncomingPrivateTransfers', () {
    late _Env env;

    tearDown(() => env.dispose());

    test("pins it to the default receiving fund on Lan's device: Lan sees "
        'the fund and its balance grows', () async {
      env = _Env();
      await env.loaded();
      final sent = await env.send();
      expect(canChangeTransaction(sent, 'u-lan'), isFalse);

      final pinned = await env.pinner()();

      expect(pinned, const Ok<int, Failure>(1));
      final side = env.side(sent.id)!;
      expect(side['side'], 'dest');
      expect(side['fund_id'], 'A');
      expect(side['write_op'], 'create');
      expect(side['created_by'], 'u-lan');
      final mine = env.lan.snapshot.transaction(sent.id)! as Transfer;
      expect(mine.to, owned('A'));
      expect(env.lan.balance('A'), 200000);
      expect(canChangeTransaction(mine, 'u-lan'), isTrue);
      // Minh still sees only the alias.
      expect(
        (env.minh.snapshot.transaction(sent.id)! as Transfer).to,
        const AccountRef.privateFundOf('m-lan'),
      );
      // Nothing left to pin.
      expect(await env.pinner()(), const Ok<int, Failure>(0));
    });

    test('without a default receiving fund it pins nothing, and later does '
        'once there is one', () async {
      env = _Env(defaultFund: null);
      await env.loaded();
      final sent = await env.send();

      expect(await env.pinner()(), const Ok<int, Failure>(0));
      expect(env.side(sent.id), isNull);

      seedPrivateZone(
        env.server,
        'B',
        membershipId: 'm-lan',
        householdId: _hid,
      );
      await env.lan.until(
        (snapshot) => snapshot.privateZone?.defaultReceivingFundId == 'B',
      );
      expect(await env.pinner()(), const Ok<int, Failure>(1));
      expect(env.side(sent.id)!['fund_id'], 'B');
    });

    test('a default changed later moves nothing already pinned', () async {
      env = _Env();
      await env.loaded();
      final sent = await env.send();
      await env.pinner()();

      seedPrivateZone(
        env.server,
        'B',
        membershipId: 'm-lan',
        householdId: _hid,
      );
      await env.lan.until(
        (snapshot) => snapshot.privateZone?.defaultReceivingFundId == 'B',
      );
      expect(await env.pinner()(), const Ok<int, Failure>(0));
      expect(env.side(sent.id)!['fund_id'], 'A');
      expect(env.lan.balance('A'), 200000);
    });

    test('a transfer restored after its fund was deleted is repinned to '
        'the default receiving fund', () async {
      env = _Env();
      await env.loaded();
      final sent = await env.send();
      await env.pinner()();
      // Lan deletes fund A (B becomes the default) on another device.
      final deletedAt = env.tick();
      env.server.serverWrite('$_lanZone/accounts/A', {
        LedgerFields.deletedAt: deletedAt,
      });
      seedPrivateZone(
        env.server,
        'B',
        membershipId: 'm-lan',
        householdId: _hid,
      );
      await env.lan.until(
        (snapshot) =>
            snapshot.account('A')?.deletedAt != null &&
            snapshot.privateZone?.defaultReceivingFundId == 'B',
      );
      // An old transfer of the deleted fund stays with it.
      expect(await env.pinner()(), const Ok<int, Failure>(0));

      // Minh deletes and restores the transfer after that.
      final stored = env.minh.snapshot.transaction(sent.id)! as Transfer;
      await env.minh.useCases.deleteTransfer(
        snapshot: env.minh.snapshot,
        transfer: stored,
      );
      await env.minh.until(
        (snapshot) => snapshot.transaction(sent.id)?.deletedAt != null,
      );
      final restored = await env.minh.useCases.restoreTransfer(
        snapshot: env.minh.snapshot,
        transfer: env.minh.snapshot.transaction(sent.id)! as Transfer,
        now: DateTime.now(),
      );
      expect(restored.isOk, isTrue, reason: '$restored');
      await env.lan.until((snapshot) {
        final tx = snapshot.transaction(sent.id);
        return tx != null &&
            tx.deletedAt == null &&
            tx.editedAt.isAfter(deletedAt);
      });

      expect(await env.pinner()(), const Ok<int, Failure>(1));
      final side = env.side(sent.id)!;
      expect(side['write_op'], 'repin');
      expect(side['fund_id'], 'B');
      expect(side['created_by'], 'u-lan');
      await env.lan.until(
        (snapshot) =>
            (snapshot.transaction(sent.id)! as Transfer).to == owned('B'),
      );
      expect(env.lan.balance('B'), 200000);
    });

    test('a side left behind once the destination went elsewhere is not '
        'repinned', () async {
      env = _Env();
      await env.loaded();
      final sent = await env.send();
      await env.pinner()();
      final deletedAt = env.tick();
      env.server.serverWrite('$_lanZone/accounts/A', {
        LedgerFields.deletedAt: deletedAt,
      });
      seedPrivateZone(
        env.server,
        'B',
        membershipId: 'm-lan',
        householdId: _hid,
      );
      // After that, another client of Minh sends the transfer to his own
      // account X instead (the rules let its creator change it).
      env.server.serverWrite('households/h1/transactions/${sent.id}', {
        TransactionFields.toAccountId: 'X',
        LedgerFields.editedAt: env.tick(),
      });
      await env.lan.until(
        (snapshot) =>
            snapshot.privateZone?.defaultReceivingFundId == 'B' &&
            (snapshot.transaction(sent.id)! as Transfer).to == owned('X'),
      );

      expect(await env.pinner()(), const Ok<int, Failure>(0));
      expect(env.side(sent.id)!['fund_id'], 'A');
    });

    test('writes each pin on its own: one refused holds back no other, and '
        'is tried again in the next run', () async {
      env = _Env();
      await env.loaded();
      await env.send();
      await env.send(amount: 100000);
      final writer = _RefusingFirstWriter();
      final pin = env.pinner(writer: writer);

      expect(await pin(), const Ok<int, Failure>(1));
      expect(writer.calls, hasLength(2));
      expect(writer.calls.every((call) => call.length == 1), isTrue);
      // The refused one, and only it, comes again.
      expect(await pin(), const Ok<int, Failure>(1));
      expect(writer.calls, hasLength(3));
      expect(
        writer.calls.last.single.primary.id,
        writer.calls.first.single.primary.id,
      );
    });

    test('does not write again what it wrote in this session', () async {
      env = _Env();
      await env.loaded();
      await env.send();
      final writer = _SwallowingWriter();
      final pin = env.pinner(writer: writer);

      expect(await pin(), const Ok<int, Failure>(1));
      expect(await pin(), const Ok<int, Failure>(0));
      expect(writer.calls, hasLength(1));
    });
  });

  group('RepinTransfer', () {
    late _Env env;
    late Transfer sent;

    setUp(() async {
      env = _Env();
      await env.loaded();
      sent = await env.send();
      await env.pinner()();
      await env.lan.until(
        (snapshot) => snapshot.transferSides.containsKey(sent.id),
      );
    });

    tearDown(() => env.dispose());

    test('the fund owner moves the side to another fund; the side keeps '
        'who and when', () async {
      final mine = env.lan.snapshot.transaction(sent.id)!;
      expect(repinCandidates(env.lan.snapshot, mine, 'VND').map((a) => a.id), [
        'B',
      ]);
      final createdAt = env.side(sent.id)!['created_at'];

      final result = await env.lan.useCases.repinTransfer(
        snapshot: env.lan.snapshot,
        transactionId: sent.id,
        fundId: 'B',
        mainCurrency: 'VND',
      );

      expect(result.isOk, isTrue, reason: '$result');
      final side = env.side(sent.id)!;
      expect(side['write_op'], 'repin');
      expect(side['fund_id'], 'B');
      expect(side['side'], 'dest');
      expect(side['created_by'], 'u-lan');
      expect(side['created_at'], createdAt);
      expect(env.lan.balance('A'), 0);
      expect(env.lan.balance('B'), 200000);
      // No edit history for a repin.
      expect(
        env.server.paths.where((path) => path.contains('/history/')),
        isEmpty,
      );
    });

    test("a side of Lan's own transfer out of a fund moves too: the source "
        'follows the new fund at once', () async {
      final recorded = await env.lan.useCases.recordTransfer(
        snapshot: env.lan.snapshot,
        draft: TransferDraft(
          amount: vnd(50000),
          fromAccountId: 'A',
          to: owned('X'),
          occurredOn: CalendarDay(2026, 12, 5),
          occurredAt: DateTime(2026, 12, 5, 10),
        ),
      );
      expect(recorded.isOk, isTrue, reason: '$recorded');
      final outId = (recorded as Ok<Transfer, Failure>).value.id;
      await env.lan.until(
        (snapshot) => snapshot.transferSides[outId]?.side == FundSide.source,
      );
      expect(env.lan.balance('A'), 150000);

      final result = await env.lan.useCases.repinTransfer(
        snapshot: env.lan.snapshot,
        transactionId: outId,
        fundId: 'B',
        mainCurrency: 'VND',
      );

      expect(result.isOk, isTrue, reason: '$result');
      final moved = env.lan.snapshot.transaction(outId)! as Transfer;
      expect(moved.from, owned('B'));
      expect(moved.to, owned('X'));
      expect(env.side(outId)!['side'], 'source');
      expect(env.side(outId)!['fund_id'], 'B');
      expect(env.lan.balance('A'), 200000);
      expect(env.lan.balance('B'), -50000);
    });

    test('refuses the fund it is on, a fund that is gone or archived, and '
        'a transfer without an own pinned side', () async {
      Future<Result<void, Failure>> repin(String txId, String fundId) =>
          env.lan.useCases.repinTransfer(
            snapshot: env.lan.snapshot,
            transactionId: txId,
            fundId: fundId,
            mainCurrency: 'VND',
          );
      const invalid = Err<void, Failure>(InvalidDataFailure());
      expect(await repin(sent.id, 'A'), invalid);
      expect(await repin(sent.id, 'missing'), invalid);
      expect(await repin('missing', 'B'), invalid);
      // Minh's device: the side is not his.
      expect(
        await env.minh.useCases.repinTransfer(
          snapshot: env.minh.snapshot,
          transactionId: sent.id,
          fundId: 'B',
          mainCurrency: 'VND',
        ),
        invalid,
      );
      expect(
        repinCandidates(
          env.minh.snapshot,
          env.minh.snapshot.transaction(sent.id)!,
          'VND',
        ),
        isEmpty,
      );
      // B archived.
      env.server.serverWrite('$_lanZone/accounts/B', {'hidden': true});
      await env.lan.until((snapshot) => snapshot.account('B')!.hidden);
      expect(await repin(sent.id, 'B'), invalid);
      expect(
        repinCandidates(
          env.lan.snapshot,
          env.lan.snapshot.transaction(sent.id)!,
          'VND',
        ),
        isEmpty,
      );
    });
  });

  group('PrivateTransferPinner', () {
    const delay = Duration(seconds: 2);

    test('runs after the server snapshots it needs, under the device lock, '
        'and once more after a change while it ran', () {
      fakeAsync((async) {
        final source = _ManualSource();
        final store = LedgerStore(source);
        final lock = _HeldLock();
        final runner = BackgroundTaskRunner(
          store: store,
          lock: lock,
          householdId: _hid,
        );
        final writer = _SwallowingWriter();
        final pinner = PrivateTransferPinner(
          store: store,
          runner: runner,
          pin: PinIncomingPrivateTransfers(
            writer,
            store,
            membershipId: 'm-lan',
            mainCurrency: 'VND',
          ),
        );
        final incoming = transfer(
          't1',
          amount: vnd(200000),
          from: owned('X'),
          to: const AccountRef.privateFundOf('m-lan'),
        );
        // Not from the server yet: nothing runs.
        source.deliver(incoming, synced: const {});
        async.elapse(delay * 2);
        expect(writer.calls, isEmpty);
        // The lock held elsewhere: skipped, tried again later.
        lock.held = true;
        source.deliver(incoming, synced: privateTransferPinChannels);
        async.elapse(delay);
        expect(lock.tries, greaterThan(0));
        expect(writer.calls, isEmpty);
        lock.held = false;
        async.elapse(delay * 2);
        expect(writer.calls, hasLength(1));
        final change = writer.calls.single.single.primary as TransferSideChange;
        expect(change.op, WriteOp.create);
        expect(change.after.fundId, 'A');
        unawaited(pinner.dispose());
        unawaited(store.dispose());
        async.flushMicrotasks();
      });
    });

    test('a change while a run writes makes one more run once it ends', () {
      fakeAsync((async) {
        final source = _ManualSource();
        final store = LedgerStore(source);
        final runner = BackgroundTaskRunner(
          store: store,
          lock: _HeldLock(),
          householdId: _hid,
        );
        final writer = _HeldWriter();
        final pinner = PrivateTransferPinner(
          store: store,
          runner: runner,
          pin: PinIncomingPrivateTransfers(
            writer,
            store,
            membershipId: 'm-lan',
            mainCurrency: 'VND',
          ),
        );
        Transaction incoming(String id) => transfer(
          id,
          amount: vnd(200000),
          from: owned('X'),
          to: const AccountRef.privateFundOf('m-lan'),
        );
        source.deliver(incoming('t1'), synced: privateTransferPinChannels);
        async.elapse(delay);
        expect(writer.calls, hasLength(1));
        // t2 comes while the pin of t1 is still being written.
        source.deliver(incoming('t2'), synced: privateTransferPinChannels);
        async.elapse(delay * 2);
        expect(writer.calls, hasLength(1));
        writer.release();
        async.elapse(delay * 2);
        expect(writer.calls, hasLength(2));
        expect(writer.calls.last.single.primary.id, 't2');
        writer.release();
        unawaited(pinner.dispose());
        unawaited(store.dispose());
        async.flushMicrotasks();
      });
    });
  });
}

/// A [LedgerSource] the test feeds by hand: Lan's fund A as the default
/// receiving fund, and one transaction.
final class _ManualSource implements LedgerSource {
  final StreamController<LedgerSourceState> _states =
      StreamController<LedgerSourceState>.broadcast();

  void deliver(Transaction transaction, {required Set<LedgerChannel> synced}) {
    final fund = account(
      'A',
      type: AccountType.fund,
      visibility: const AccountVisibility.private('m-lan'),
    );
    _states.add(
      LedgerSourceState(
        accounts: {'A': fund},
        transactions: {transaction.id: transaction},
        privateZone: const PrivateZone(
          membershipId: 'm-lan',
          defaultReceivingFundId: 'A',
        ),
        loadedChannels: LedgerChannel.values.toSet(),
        serverSyncedChannels: synced,
      ),
    );
  }

  @override
  Stream<LedgerSourceState> watch() => _states.stream;

  @override
  Future<void> close() => _states.close();
}

/// A [DeviceLock] the test holds by hand.
final class _HeldLock implements DeviceLock {
  bool held = false;
  int tries = 0;

  @override
  Future<bool> tryRun(String name, Future<void> Function() action) async {
    tries++;
    if (held) return false;
    await action();
    return true;
  }
}
