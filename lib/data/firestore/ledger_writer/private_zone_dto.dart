import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// Field names of the private zone document `private/{membership_id}`.
abstract final class PrivateZoneFields {
  /// `default_receiving_fund_id`: see [PrivateZoneDto.defaultReceivingFundId].
  static const String defaultReceivingFundId = 'default_receiving_fund_id';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    defaultReceivingFundId,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    LedgerFields.deletedAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the private zone document (Story 6.1; AD-3, AD-20): its
/// ID is the membership, and it names the default receiving fund.
///
/// A create sets the whole document ([createMap]); an update merges only
/// the fund and the protocol fields ([updateMap]), the only fields the
/// rules let change. Unknown fields read from a document stay in [extra].
@immutable
final class PrivateZoneDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.stamp,
    this.defaultReceivingFundId,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type. Moments must already be
  /// `DateTime`.
  static Result<PrivateZoneDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final dto = PrivateZoneDto(
      id: reader.string(LedgerFields.id),
      defaultReceivingFundId: reader.optionalString(
        PrivateZoneFields.defaultReceivingFundId,
      ),
      createdBy: reader.optionalString(LedgerFields.createdBy),
      createdAt: reader.optionalTime(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(PrivateZoneFields.all),
    );
    return reader.ok && stamp.isOk ? Ok(dto) : const Err(InvalidDataFailure());
  }

  static final WriteStamp _emptyStamp = WriteStamp(
    writeOp: WriteOp.create,
    writeId: '',
    editedAt: DateTime.utc(1970),
    updatedBy: '',
  );

  /// The membership ID, which is also the document ID.
  final String id;

  /// The default receiving fund, or `null`.
  final String? defaultReceivingFundId;

  /// The uid of the creator, when known.
  final String? createdBy;

  /// When the document was created, when known.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document of a create.
  Map<String, Object?> createMap() => {
    ...extra,
    LedgerFields.id: id,
    PrivateZoneFields.defaultReceivingFundId: defaultReceivingFundId,
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    LedgerFields.deletedAt: null,
    ...stamp.toMap(),
  };

  /// The fields an update merges: the ID (unchanged), the fund and the
  /// protocol fields.
  Map<String, Object?> updateMap() => {
    LedgerFields.id: id,
    PrivateZoneFields.defaultReceivingFundId: defaultReceivingFundId,
    ...stamp.toMap(),
  };

  /// The zone document this stores.
  PrivateZone toZone() => PrivateZone(
    membershipId: id,
    defaultReceivingFundId: defaultReceivingFundId,
  );
}
