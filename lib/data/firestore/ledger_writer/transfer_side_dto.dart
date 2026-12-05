import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';

/// Which side of a transfer a private fund is on.
enum TransferSide {
  /// The money leaves the fund.
  source('source'),

  /// The money enters the fund.
  dest('dest');

  new(this.wireName);

  /// The value stored in the `side` field.
  final String wireName;

  /// The side stored as [value], or `null` when [value] is not one.
  static TransferSide? fromWire(Object? value) {
    for (final side in values) {
      if (side.wireName == value) return side;
    }
    return null;
  }

  /// The side of [side] of the domain.
  static TransferSide of(FundSide side) => switch (side) {
    FundSide.source => TransferSide.source,
    FundSide.dest => TransferSide.dest,
  };

  /// This side in the domain.
  FundSide get fundSide => switch (this) {
    TransferSide.source => FundSide.source,
    TransferSide.dest => FundSide.dest,
  };
}

/// Field names of a `transfer_sides` document.
abstract final class TransferSideFields {
  /// `side`: see [TransferSideDto.side].
  static const String side = 'side';

  /// `fund_id`: see [TransferSideDto.fundId].
  static const String fundId = 'fund_id';

  /// `to_amount`: see [TransferSideDto.toAmount].
  static const String toAmount = 'to_amount';

  /// `to_currency`: see [TransferSideDto.toCurrency].
  static const String toCurrency = 'to_currency';

  /// `to_fx_to_main`: see [TransferSideDto.toFxToMain].
  static const String toFxToMain = 'to_fx_to_main';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    side,
    fundId,
    toAmount,
    toCurrency,
    toFxToMain,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `transfer_sides` collection (AD-3): in the private
/// zone of a fund's owner, with the ID of a shared-book transfer, it tells
/// which real fund stands behind that transfer's `pf:` side. Created once,
/// then changed only by a repin of the zone's owner (Story 6.3). Unknown
/// fields read from a document stay in [extra] and are written back as
/// they are.
@immutable
final class TransferSideDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.side,
    required this.fundId,
    required this.createdBy,
    required this.createdAt,
    required this.stamp,
    this.toAmount,
    this.toCurrency,
    this.toFxToMain,
    this.extra = const {},
  });

  /// The DTO of [pin] with the protocol [stamp].
  factory fromPin(TransferSidePin pin, {required WriteStamp stamp}) =>
      TransferSideDto(
        id: pin.transactionId,
        side: TransferSide.of(pin.side),
        fundId: pin.fundId,
        toAmount: pin.toAmount?.minor,
        toCurrency: pin.toAmount?.currency,
        toFxToMain: pin.toAmount == null ? null : pin.toFxToMain,
        createdBy: pin.createdBy,
        createdAt: pin.createdAt.toUtc(),
        stamp: stamp,
      );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type. Moments must already be
  /// `DateTime`.
  static Result<TransferSideDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final side = TransferSide.fromWire(map[TransferSideFields.side]);
    final reader = FieldReader(map);
    final dto = TransferSideDto(
      id: reader.string(LedgerFields.id),
      side: side ?? TransferSide.source,
      fundId: reader.string(TransferSideFields.fundId),
      toAmount: reader.optionalInteger(TransferSideFields.toAmount),
      toCurrency: reader.optionalString(TransferSideFields.toCurrency),
      toFxToMain: reader.optionalString(TransferSideFields.toFxToMain),
      createdBy: reader.string(LedgerFields.createdBy),
      createdAt: reader.time(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(TransferSideFields.all),
    );
    // `to_amount`, `to_currency` and `to_fx_to_main` go together.
    final toFields = [dto.toAmount, dto.toCurrency, dto.toFxToMain];
    final toValid =
        toFields.every((field) => field == null) ||
        toFields.every((field) => field != null);
    return reader.ok && stamp.isOk && side != null && toValid
        ? Ok(dto)
        : const Err(InvalidDataFailure());
  }

  static final WriteStamp _emptyStamp = WriteStamp(
    writeOp: WriteOp.create,
    writeId: '',
    editedAt: DateTime.utc(1970),
    updatedBy: '',
  );

  /// The ID of the transfer.
  final String id;

  /// The side of the transfer the fund is on.
  final TransferSide side;

  /// The real ID of the private fund.
  final String fundId;

  /// What the fund receives in minor units of [toCurrency], when its
  /// currency differs from the transfer's (destination only); `null`
  /// otherwise.
  final int? toAmount;

  /// The ISO 4217 code of [toAmount], or `null`.
  final String? toCurrency;

  /// The rate of [toCurrency] to the main currency, a decimal string, or
  /// `null`.
  final String? toFxToMain;

  /// The uid of the writer.
  final String createdBy;

  /// The device time of the write.
  final DateTime createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// What the fund receives, or `null` when it receives the transfer's
  /// amount.
  Money? get receivedAmount {
    final amount = toAmount;
    final currency = toCurrency;
    return amount == null || currency == null ? null : Money(amount, currency);
  }

  /// The pin this document holds.
  TransferSidePin toPin() {
    final received = receivedAmount;
    return TransferSidePin(
      transactionId: id,
      side: side.fundSide,
      fundId: fundId,
      toAmount: received,
      toFxToMain: received == null ? null : toFxToMain,
      createdBy: createdBy,
      createdAt: createdAt,
    );
  }

  /// The whole document; the `to_*` fields only when set.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: id,
    TransferSideFields.side: side.wireName,
    TransferSideFields.fundId: fundId,
    TransferSideFields.toAmount: ?toAmount,
    TransferSideFields.toCurrency: ?toCurrency,
    TransferSideFields.toFxToMain: ?toFxToMain,
    LedgerFields.createdBy: createdBy,
    LedgerFields.createdAt: createdAt.toUtc(),
    ...stamp.toMap(),
  };

  /// The fields a repin merges into the stored document: [toMap] with every
  /// `to_*` field, `null` when not set, so a repin to a fund in the
  /// transfer's currency clears the amount of the fund before.
  Map<String, Object?> repinMap() => {
    ...toMap(),
    TransferSideFields.toAmount: toAmount,
    TransferSideFields.toCurrency: toCurrency,
    TransferSideFields.toFxToMain: toFxToMain,
  };
}
