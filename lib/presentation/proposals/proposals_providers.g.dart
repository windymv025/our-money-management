// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'proposals_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The signed-in member's `pending` proposals in the open household, newest
/// first, expired ones included (see [visibleProposals]); empty without a
/// household.

@ProviderFor(pendingProposals)
final pendingProposalsProvider = PendingProposalsProvider._();

/// The signed-in member's `pending` proposals in the open household, newest
/// first, expired ones included (see [visibleProposals]); empty without a
/// household.

final class PendingProposalsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<AiProposal>>,
          List<AiProposal>,
          Stream<List<AiProposal>>
        >
    with $FutureModifier<List<AiProposal>>, $StreamProvider<List<AiProposal>> {
  /// The signed-in member's `pending` proposals in the open household, newest
  /// first, expired ones included (see [visibleProposals]); empty without a
  /// household.
  PendingProposalsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingProposalsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingProposalsHash();

  @$internal
  @override
  $StreamProviderElement<List<AiProposal>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<AiProposal>> create(Ref ref) {
    return pendingProposals(ref);
  }
}

String _$pendingProposalsHash() => r'eeef00562deaef028f0d284cac3a5bec13c415e8';

/// The IDs of the proposals dismissed in the last seconds, whose write waits
/// for [proposalUndoWindow]: the cards are hidden, and Hoàn tác brings one
/// back. Leaving the app inside the window leaves the proposal `pending`.

@ProviderFor(DismissedProposals)
final dismissedProposalsProvider = DismissedProposalsProvider._();

/// The IDs of the proposals dismissed in the last seconds, whose write waits
/// for [proposalUndoWindow]: the cards are hidden, and Hoàn tác brings one
/// back. Leaving the app inside the window leaves the proposal `pending`.
final class DismissedProposalsProvider
    extends $NotifierProvider<DismissedProposals, Set<String>> {
  /// The IDs of the proposals dismissed in the last seconds, whose write waits
  /// for [proposalUndoWindow]: the cards are hidden, and Hoàn tác brings one
  /// back. Leaving the app inside the window leaves the proposal `pending`.
  DismissedProposalsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dismissedProposalsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dismissedProposalsHash();

  @$internal
  @override
  DismissedProposals create() => DismissedProposals();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<String> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<String>>(value),
    );
  }
}

String _$dismissedProposalsHash() =>
    r'b53af88282a7384e2ac7d6218d8128bf6e285bd6';

/// The IDs of the proposals dismissed in the last seconds, whose write waits
/// for [proposalUndoWindow]: the cards are hidden, and Hoàn tác brings one
/// back. Leaving the app inside the window leaves the proposal `pending`.

abstract class _$DismissedProposals extends $Notifier<Set<String>> {
  Set<String> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Set<String>, Set<String>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Set<String>, Set<String>>,
              Set<String>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The IDs of the proposals confirmed in this session: the cards stay hidden
/// even while the `confirmed` write still waits in the offline queue.

@ProviderFor(ConfirmedProposals)
final confirmedProposalsProvider = ConfirmedProposalsProvider._();

/// The IDs of the proposals confirmed in this session: the cards stay hidden
/// even while the `confirmed` write still waits in the offline queue.
final class ConfirmedProposalsProvider
    extends $NotifierProvider<ConfirmedProposals, Set<String>> {
  /// The IDs of the proposals confirmed in this session: the cards stay hidden
  /// even while the `confirmed` write still waits in the offline queue.
  ConfirmedProposalsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'confirmedProposalsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$confirmedProposalsHash();

  @$internal
  @override
  ConfirmedProposals create() => ConfirmedProposals();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<String> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<String>>(value),
    );
  }
}

String _$confirmedProposalsHash() =>
    r'0ea25c148c0bb7b04427f7491011673890b13e7a';

/// The IDs of the proposals confirmed in this session: the cards stay hidden
/// even while the `confirmed` write still waits in the offline queue.

abstract class _$ConfirmedProposals extends $Notifier<Set<String>> {
  Set<String> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Set<String>, Set<String>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Set<String>, Set<String>>,
              Set<String>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The proposals that show: pending, not expired, not just dismissed and not
/// confirmed.

@ProviderFor(visibleProposals)
final visibleProposalsProvider = VisibleProposalsProvider._();

/// The proposals that show: pending, not expired, not just dismissed and not
/// confirmed.

final class VisibleProposalsProvider
    extends
        $FunctionalProvider<
          List<AiProposal>,
          List<AiProposal>,
          List<AiProposal>
        >
    with $Provider<List<AiProposal>> {
  /// The proposals that show: pending, not expired, not just dismissed and not
  /// confirmed.
  VisibleProposalsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'visibleProposalsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$visibleProposalsHash();

  @$internal
  @override
  $ProviderElement<List<AiProposal>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<AiProposal> create(Ref ref) {
    return visibleProposals(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<AiProposal> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<AiProposal>>(value),
    );
  }
}

String _$visibleProposalsHash() => r'eaec8b01a53318009e259f18223a114bd6bcdd04';

/// How many proposals wait (the number on the Home banner).

@ProviderFor(pendingProposalCount)
final pendingProposalCountProvider = PendingProposalCountProvider._();

/// How many proposals wait (the number on the Home banner).

final class PendingProposalCountProvider
    extends $FunctionalProvider<int, int, int>
    with $Provider<int> {
  /// How many proposals wait (the number on the Home banner).
  PendingProposalCountProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingProposalCountProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingProposalCountHash();

  @$internal
  @override
  $ProviderElement<int> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  int create(Ref ref) {
    return pendingProposalCount(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$pendingProposalCountHash() =>
    r'bcd2e5d76d205d035ee7dc00a95c570d809cbf9a';
