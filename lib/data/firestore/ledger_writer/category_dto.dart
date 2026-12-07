import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// Field names of a `categories` document.
abstract final class CategoryFields {
  /// `name`: see [CategoryDto.name].
  static const String name = 'name';

  /// `kind`: see [CategoryDto.kind].
  static const String kind = 'kind';

  /// `parent_id`: see [CategoryDto.parentId].
  static const String parentId = 'parent_id';

  /// `sort_order`: see [CategoryDto.sortOrder].
  static const String sortOrder = 'sort_order';

  /// `hidden`: see [CategoryDto.hidden].
  static const String hidden = 'hidden';

  /// `icon`: see [CategoryDto.icon].
  static const String icon = 'icon';

  /// `replaced_by`: see [CategoryDto.replacedBy].
  static const String replacedBy = 'replaced_by';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    name,
    kind,
    parentId,
    sortOrder,
    hidden,
    icon,
    replacedBy,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `categories` collection (AD-20), in the shared book
/// only.
///
/// [createdBy] and [createdAt] are set only when the writer creates the
/// document, and left out of the map otherwise. Unknown fields read from a
/// document stay in [extra] and are written back as they are.
@immutable
final class CategoryDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.name,
    required this.kind,
    required this.stamp,
    this.parentId,
    this.sortOrder = 0,
    this.hidden = false,
    this.icon,
    this.replacedBy,
    this.deletedAt,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [category] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromCategory(
    Category category, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => CategoryDto(
    id: category.id,
    name: category.name,
    kind: category.kind,
    parentId: category.parentId,
    sortOrder: category.sortOrder,
    hidden: category.hidden,
    icon: category.icon,
    replacedBy: category.replacedBy,
    deletedAt: category.deletedAt?.toUtc(),
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
    stamp: stamp,
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type, or the kind is not one this
  /// app knows. A missing `sort_order` reads as 0, a missing `hidden` as
  /// `false`, a missing `parent_id` or `icon` as `null`.
  static Result<CategoryDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final kind = CategoryKind.fromWire(map[CategoryFields.kind]);
    final dto = CategoryDto(
      id: reader.string(LedgerFields.id),
      name: reader.string(CategoryFields.name),
      kind: kind ?? CategoryKind.expense,
      parentId: reader.optionalString(CategoryFields.parentId),
      sortOrder: reader.optionalInteger(CategoryFields.sortOrder) ?? 0,
      hidden: reader.optionalBoolean(CategoryFields.hidden) ?? false,
      icon: reader.optionalString(CategoryFields.icon),
      replacedBy: reader.optionalString(CategoryFields.replacedBy),
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
      createdBy: reader.optionalString(LedgerFields.createdBy),
      createdAt: reader.optionalTime(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(CategoryFields.all),
    );
    final valid = reader.ok && stamp.isOk && kind != null;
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

  /// Income or expense; never changes.
  final CategoryKind kind;

  /// The parent category, or `null` for a top-level category.
  final String? parentId;

  /// The place of the category among its siblings.
  final int sortOrder;

  /// Whether the category is hidden from the pickers.
  final bool hidden;

  /// The key of the icon in the category icon catalog, or `null`.
  final String? icon;

  /// The category that took over the transactions of this deleted
  /// category, or `null`.
  final String? replacedBy;

  /// When the category was soft-deleted, or `null`.
  final DateTime? deletedAt;

  /// The uid of the creator, when known.
  final String? createdBy;

  /// When the category was created, when known.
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
    CategoryFields.name: name,
    CategoryFields.kind: kind.wireName,
    CategoryFields.parentId: parentId,
    CategoryFields.sortOrder: sortOrder,
    CategoryFields.hidden: hidden,
    CategoryFields.icon: icon,
    CategoryFields.replacedBy: replacedBy,
    LedgerFields.deletedAt: deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The category this document stores.
  Category toCategory() => Category(
    id: id,
    name: name,
    kind: kind,
    parentId: parentId,
    sortOrder: sortOrder,
    hidden: hidden,
    icon: icon,
    deletedAt: deletedAt,
    replacedBy: replacedBy,
  );
}
