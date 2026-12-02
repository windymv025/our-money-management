import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/accounts/account.dart';

part 'account_group.freezed.dart';

/// A group of accounts on the money accounts screen (FR-7), for example
/// "Tiền mặt" or "Ngân hàng". Groups live in the shared book only.
@freezed
abstract class AccountGroup with _$AccountGroup {
  /// Creates a group.
  const factory({
    required String id,
    required String name,

    /// Where the group shows: groups sort by (`sortOrder`, name, id).
    @Default(0) int sortOrder,

    /// The account type this group is the default group of, or `null` for
    /// a group the owner made. New accounts of that type go to the first
    /// live group with it.
    AccountType? defaultForType,

    /// When the group was deleted (soft delete), or `null`.
    DateTime? deletedAt,
  }) = _AccountGroup;
}
