import 'package:freezed_annotation/freezed_annotation.dart';

part 'account_ref.freezed.dart';

/// One side of a transaction: where its money comes from or goes to (AD-4).
///
/// A side is either an account the reader can see ([Owned]), or the private
/// fund of another member, known only by that member's membership
/// ([PrivateFundOf]). Only the data adapter turns the reader's own
/// `PrivateFundOf` into [Owned], and only `LedgerWriter` sets the `pf:` alias.
@freezed
sealed class AccountRef with _$AccountRef {
  /// An account (or fund) by its ID.
  const factory owned(String accountId) = Owned;

  /// The private fund of the member with membership [membershipId], whose
  /// account ID the reader cannot see.
  const factory privateFundOf(String membershipId) = PrivateFundOf;
}
