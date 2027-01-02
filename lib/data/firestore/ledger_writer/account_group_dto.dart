import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// Field names of an `account_groups` document.
abstract final class AccountGroupFields {
  /// `name`: see [AccountGroupDto.name].
  static const String name = 'name';

  /// `sort_order`: see [AccountGroupDto.sortOrder].
  static const String sortOrder = 'sort_order';

  /// `default_for_type`: see [AccountGroupDto.defaultForType].
  static const String defaultForType = 'default_for_type';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    name,
    sortOrder,
    defaultForType,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `account_groups` collection (AD-20), in the shared
/// book and in a private zone (Story 24.19). The path says which, so the
/// document does not store it.
///
/// [createdBy] and [createdAt] are set only when the writer creates the
/// document, and left out of the map otherwise. Unknown fields read from a
/// document stay in [extra] and are written back as they are.
@immutable
final class AccountGroupDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.name,
    required this.stamp,
    this.sortOrder = 0,
    this.defaultForType,
    this.deletedAt,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [group] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromGroup(
    AccountGroup group, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => AccountGroupDto(
    id: group.id,
    name: group.name,
    sortOrder: group.sortOrder,
    defaultForType: group.defaultForType?.wireName,
    deletedAt: group.deletedAt?.toUtc(),
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
    stamp: stamp,
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type. A missing `sort_order` reads
  /// as 0, a missing `default_for_type` as `null`.
  static Result<AccountGroupDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final dto = AccountGroupDto(
      id: reader.string(LedgerFields.id),
      name: reader.string(AccountGroupFields.name),
      sortOrder: reader.optionalInteger(AccountGroupFields.sortOrder) ?? 0,
      defaultForType: reader.optionalString(AccountGroupFields.defaultForType),
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
      createdBy: reader.optionalString(LedgerFields.createdBy),
      createdAt: reader.optionalTime(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(AccountGroupFields.all),
    );
    final valid = reader.ok && stamp.isOk;
    return valid ? Ok(dto) : const Err(InvalidDataFailure());
  }

  static final WriteStamp _emptyStamp = WriteStamp(
    writeOp: WriteOp.create,
    writeId: '',
    editedAt: DateTime.utc(1970),
    updatedBy: '',
  );

  /// The document ID.
  final String id;

  /// The name.
  final String name;

  /// The place of the group in the list.
  final int sortOrder;

  /// The wire name of the account type the group is the default of, or
  /// `null`. Kept as stored: a type this app does not know reads as no
  /// type but is written back unchanged.
  final String? defaultForType;

  /// When the group was soft-deleted, or `null`.
  final DateTime? deletedAt;

  /// The uid of the creator, when known.
  final String? createdBy;

  /// When the group was created, when known.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document. `created_by` and `created_at` are left out when
  /// unknown, so a merge keeps the stored ones.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: id,
    AccountGroupFields.name: name,
    AccountGroupFields.sortOrder: sortOrder,
    AccountGroupFields.defaultForType: defaultForType,
    LedgerFields.deletedAt: deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The group this document stores, in the zone of [visibility].
  AccountGroup toGroup({
    AccountVisibility visibility = const AccountVisibility.shared(),
  }) => AccountGroup(
    id: id,
    name: name,
    visibility: visibility,
    sortOrder: sortOrder,
    defaultForType: AccountType.fromWire(defaultForType),
    deletedAt: deletedAt,
  );
}
