import 'package:our_money/domain/household/members_repository.dart';

/// One call of [FakePrivateReceivingPublisher.publish].
typedef PublishedReceiving = ({bool accepts, String? currency});

/// A [PrivateReceivingPublisher] that records every call (Story 6.1).
final class FakePrivateReceivingPublisher implements PrivateReceivingPublisher {
  /// Every call, in order.
  final List<PublishedReceiving> calls = [];

  @override
  Future<void> publish({required bool accepts, String? currency}) async {
    calls.add((accepts: accepts, currency: currency));
  }
}
