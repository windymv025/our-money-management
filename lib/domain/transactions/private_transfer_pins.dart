// Pinning transfers into a private fund (Story 6.3, AD-3, AD-21): which real
// fund of its owner stands behind the `pf:` side of a shared-book transfer.
// A transfer the fund's owner makes gets its side in the same batch
// (Story 6.2); one another member makes into `pf:{m}` is pinned here, on the
// owner's device, by the background task [PrivateTransferPinner], and only
// the owner moves a pinned side to another fund ([RepinTransfer]).

import 'dart:async';

import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/private_funds.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_zone.dart';

/// The pin of side [side] of [transfer] on [fund] (Story 6.3):
///
/// - the fund has the currency of the transfer: the fund only;
/// - otherwise, for the destination only, when the fund is in
///   [mainCurrency] and the transfer has a valid rate to it (`fxToMain`):
///   the transfer's amount converted at that rate ([convertMoney]) as
///   `toAmount`, at `toFxToMain` "1";
/// - anything else: [InvalidDataFailure] (rates of other currencies come
///   with Story 7.8).
///
/// `createdBy` is left empty and `createdAt` is the transfer's: the writer
/// stamps both on a create, and a repin keeps those of the stored pin.
Result<TransferSidePin, Failure> pinFor(
  Transfer transfer,
  Account fund,
  FundSide side,
  String mainCurrency,
) {
  TransferSidePin pin({Money? toAmount, String? toFxToMain}) => TransferSidePin(
    transactionId: transfer.id,
    side: side,
    fundId: fund.id,
    toAmount: toAmount,
    toFxToMain: toFxToMain,
    createdBy: '',
    createdAt: transfer.createdAt,
  );
  final amount = transfer.amount;
  if (fund.currency == amount.currency) return Ok(pin());
  final rate = transfer.fxToMain;
  if (side != FundSide.dest ||
      fund.currency != mainCurrency ||
      rate == null ||
      !isValidRate(rate)) {
    return const Err(InvalidDataFailure());
  }
  return switch (convertMoney(amount, rate: rate, toCurrency: mainCurrency)) {
    // An amount too small to show in the fund's currency is not a pin.
    Ok(:final value) when value.minor > 0 => Ok(
      pin(toAmount: value, toFxToMain: '1'),
    ),
    Ok() => const Err(InvalidDataFailure()),
    Err(:final error) => Err(error),
  };
}

/// Pins the transfers other members made into the signed-in member's
/// private funds (Story 6.3, AD-3), on [_store] as it is now, for the
/// member of membership [_membershipId] in a household whose main currency
/// is [_mainCurrency]:
///
/// - a live transfer whose destination is still `PrivateFundOf(me)` and has
///   no transfer side is pinned ([TransferSideChange.create]) to the
///   default receiving fund ([receivingFundOf]) as it is now;
/// - a live transfer of the shared book whose destination is still the
///   fund its side is pinned to, a fund deleted before the transfer's last
///   edit (it was restored or edited after the fund went), is repinned to
///   the default receiving fund, when that is another fund.
///
/// Without a default receiving fund, or when [pinFor] cannot pin a
/// transfer, that transfer is left for a later run. A change of the
/// default later moves nothing already pinned. Each pin is its own write,
/// so one the writer refuses holds back no other; the IDs written are
/// remembered for the session, so a run before the store shows them does
/// not write them again. It returns the first failure only when no pin was
/// written. Nothing is logged.
final class PinIncomingPrivateTransfers {
  /// Creates the use case writing through [_writer].
  new(
    this._writer,
    this._store, {
    required this._membershipId,
    required this._mainCurrency,
  });

  final LedgerWriter _writer;
  final LedgerStore _store;
  final String _membershipId;
  final String _mainCurrency;
  final Set<String> _written = {};

  /// Pins what needs it and returns how many pins it wrote.
  Future<Result<int, Failure>> call() async {
    final snapshot = _store.current.snapshot;
    final fund = receivingFundOf(snapshot);
    if (fund == null) return const Ok(0);
    final changes = <(String, TransferSideChange)>[];
    for (final transaction in snapshot.transactions) {
      if (transaction is! Transfer || transaction.deletedAt != null) continue;
      final id = transaction.id;
      final stored = snapshot.transferSides[id];
      if (stored == null) {
        if (transaction.to != AccountRef.privateFundOf(_membershipId)) {
          continue;
        }
        final key = 'create:$id';
        if (_written.contains(key)) continue;
        if (pinFor(transaction, fund, FundSide.dest, _mainCurrency) case Ok(
          value: final pin,
        )) {
          changes.add((key, TransferSideChange.create(pin)));
        }
        continue;
      }
      if (stored.side != FundSide.dest || stored.fundId == fund.id) continue;
      // A side left from when the destination was `pf:me` of the shared
      // book: the transfer went to another account, or into the private
      // zone (Story 6.5), since.
      if (transaction.to != AccountRef.owned(stored.fundId) ||
          inOwnPrivateZone(snapshot, transaction)) {
        continue;
      }
      final deletedAt = snapshot.account(stored.fundId)?.deletedAt;
      if (deletedAt == null || !transaction.editedAt.isAfter(deletedAt)) {
        continue;
      }
      final key = 'repin:$id:${fund.id}';
      if (_written.contains(key)) continue;
      if (pinFor(transaction, fund, FundSide.dest, _mainCurrency) case Ok(
        value: final pin,
      )) {
        changes.add((
          key,
          TransferSideChange.repin(
            before: stored,
            after: stored.repinned(
              fundId: pin.fundId,
              toAmount: pin.toAmount,
              toFxToMain: pin.toFxToMain,
            ),
          ),
        ));
      }
    }
    // One write per pin: a pin the writer refuses, or one another device
    // of the member wrote already, never holds back the others.
    Failure? failure;
    var written = 0;
    for (final (key, change) in changes) {
      switch (await _writer.write([LedgerOperation(change)])) {
        case Err(:final error):
          failure ??= error;
        case Ok():
          _written.add(key);
          written++;
      }
    }
    if (failure != null && written == 0) return Err(failure);
    return Ok(written);
  }
}

/// The side of [transaction] that is a private fund of the signed-in member
/// with a transfer side in [snapshot], and that pin: `null` unless
/// [transaction] is a live transfer with exactly one side on an own private
/// fund ([isOwnPrivate]) and the pin of that side.
(FundSide, TransferSidePin)? _pinnedOwnSide(
  LedgerSnapshot snapshot,
  Transaction transaction,
) {
  if (transaction is! Transfer || transaction.deletedAt != null) return null;
  bool own(AccountRef side) =>
      side is Owned && isOwnPrivate(snapshot, side.accountId);
  final fromOwn = own(transaction.from);
  final toOwn = own(transaction.to);
  if (fromOwn == toOwn) return null;
  final side = fromOwn ? FundSide.source : FundSide.dest;
  final pin = snapshot.transferSides[transaction.id];
  if (pin == null || pin.side != side) return null;
  final fundId = switch (fromOwn ? transaction.from : transaction.to) {
    Owned(:final accountId) => accountId,
    PrivateFundOf() => null,
  };
  if (pin.fundId != fundId) return null;
  return (side, pin);
}

/// The private funds [RepinTransfer] may move the private fund side of
/// [transaction] to (Story 6.3), in display order: the signed-in member's
/// live private funds that are not archived, other than the one it is on,
/// that [pinFor] takes with [mainCurrency]. Empty when [transaction] has no
/// pinned side on an own private fund.
List<Account> repinCandidates(
  LedgerSnapshot snapshot,
  Transaction transaction,
  String mainCurrency,
) {
  final pinned = _pinnedOwnSide(snapshot, transaction);
  if (pinned == null) return const [];
  final (side, pin) = pinned;
  return [
    for (final fund in ownPrivateFunds(snapshot))
      if (!fund.hidden &&
          fund.id != pin.fundId &&
          pinFor(transaction as Transfer, fund, side, mainCurrency).isOk)
        fund,
  ];
}

/// Moves the private fund side of a transfer to another private fund of
/// the signed-in member (Story 6.3, `repin`, AD-3): a live transfer with
/// exactly one side on an own private fund, pinned by a transfer side, to a
/// fund of [repinCandidates]. The side keeps who pinned it and when.
///
/// [InvalidDataFailure], with nothing written, when the transfer or the
/// fund is not one of those.
final class RepinTransfer {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Moves the private fund side of transfer [transactionId] to [fundId].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String transactionId,
    required String fundId,
    required String mainCurrency,
  }) async {
    final transaction = snapshot.transaction(transactionId);
    if (transaction == null) return const Err(InvalidDataFailure());
    final pinned = _pinnedOwnSide(snapshot, transaction);
    if (pinned == null) return const Err(InvalidDataFailure());
    final (side, before) = pinned;
    final fund = snapshot.account(fundId);
    if (fund == null ||
        fund.deletedAt != null ||
        fund.hidden ||
        !isPrivateFund(fund) ||
        fund.id == before.fundId) {
      return const Err(InvalidDataFailure());
    }
    final pin = pinFor(transaction as Transfer, fund, side, mainCurrency);
    if (pin case Err(:final error)) return Err(error);
    final after = (pin as Ok<TransferSidePin, Failure>).value;
    final result = await _writer.write([
      LedgerOperation(
        TransferSideChange.repin(
          before: before,
          after: before.repinned(
            fundId: after.fundId,
            toAmount: after.toAmount,
            toFxToMain: after.toFxToMain,
          ),
        ),
      ),
    ]);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok() => const Ok(null),
    };
  }
}

/// The name of the background task, in its device lock
/// (`ourmoney.{hid}.pin-private-transfers`).
const String privateTransferPinTaskName = 'pin-private-transfers';

/// The channels the pinning reads: the shared transfers, the member's
/// private funds, their transfer sides and their zone document (the
/// default receiving fund).
const Set<LedgerChannel> privateTransferPinChannels = {
  LedgerChannel.sharedTransactions,
  LedgerChannel.privateAccounts,
  LedgerChannel.privateTransferSides,
  LedgerChannel.privateZone,
};

/// The background task that pins the transfers into the signed-in member's
/// private funds ([PinIncomingPrivateTransfers], Story 6.3, AD-21).
///
/// Every change of the ledger starts one run `delay` later (changes in
/// quick succession make one run), through the [BackgroundTaskRunner], so
/// it waits for the server snapshots of [privateTransferPinChannels] and
/// never runs twice at once on the device. A change while a run waits, or
/// the lock held elsewhere, makes one more run.
final class PrivateTransferPinner {
  /// Creates the pinner of [_store] and starts listening; each run calls
  /// [_pin].
  new({
    required this._store,
    required this._runner,
    required this._pin,
    this._delay = const Duration(seconds: 2),
  }) {
    _subscription = _store.watch().listen(
      (_) => _schedule(),
      onError: (Object _, StackTrace _) {},
    );
  }

  final LedgerStore _store;
  final BackgroundTaskRunner _runner;
  final PinIncomingPrivateTransfers _pin;
  final Duration _delay;

  late final StreamSubscription<LedgerState> _subscription;
  Timer? _timer;
  bool _running = false;
  bool _again = false;
  bool _disposed = false;

  void _schedule() {
    if (_disposed) return;
    if (_running) {
      _again = true;
      return;
    }
    _timer?.cancel();
    _timer = Timer(_delay, _start);
  }

  void _start() {
    _timer = null;
    if (_disposed) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    unawaited(
      _runner
          .run(
            privateTransferPinTaskName,
            needs: privateTransferPinChannels,
            task: _run,
          )
          .then((outcome) {
            _running = false;
            if (_disposed) return;
            // A change while this run waited, or the lock held elsewhere:
            // run once more.
            if (_again || outcome == BackgroundTaskOutcome.skipped) {
              _again = false;
              _schedule();
            }
          }),
    );
  }

  Future<void> _run() async {
    if (_disposed) return;
    await _pin();
  }

  /// Stops the timer and the subscription; a run going on finishes its
  /// write. Never throws.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    try {
      await _subscription.cancel();
    } on Object {
      // Nothing more to stop.
    }
  }
}
