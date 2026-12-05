import 'package:freezed_annotation/freezed_annotation.dart';

part 'private_zone.freezed.dart';

/// The document of the signed-in member's private zone
/// (`private/{membership_id}`, AD-3): which of their private funds takes
/// the transfers other members make to them (Story 6.1).
@freezed
abstract class PrivateZone with _$PrivateZone {
  /// Creates a zone document.
  const factory({
    /// The membership the zone belongs to; also the document ID.
    required String membershipId,

    /// The private fund that receives incoming transfers (Quỹ nhận mặc
    /// định), or `null` when there is none. It may name a fund that is no
    /// longer valid (deleted or archived on another device): read it
    /// through `receivingFundOf`.
    String? defaultReceivingFundId,
  }) = _PrivateZone;
}
