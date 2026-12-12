// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_selection.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The selection of the book: [RowSelectionState]. Back to nothing when
/// another household opens; never stored.

@ProviderFor(RowSelection)
final rowSelectionProvider = RowSelectionProvider._();

/// The selection of the book: [RowSelectionState]. Back to nothing when
/// another household opens; never stored.
final class RowSelectionProvider
    extends $NotifierProvider<RowSelection, RowSelectionState> {
  /// The selection of the book: [RowSelectionState]. Back to nothing when
  /// another household opens; never stored.
  RowSelectionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rowSelectionProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rowSelectionHash();

  @$internal
  @override
  RowSelection create() => RowSelection();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RowSelectionState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RowSelectionState>(value),
    );
  }
}

String _$rowSelectionHash() => r'b7d9478726590a5448edfb52a39c45442af3226d';

/// The selection of the book: [RowSelectionState]. Back to nothing when
/// another household opens; never stored.

abstract class _$RowSelection extends $Notifier<RowSelectionState> {
  RowSelectionState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RowSelectionState, RowSelectionState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RowSelectionState, RowSelectionState>,
              RowSelectionState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Whether the member may select rows and edit them in bulk: a member who
/// may record transactions (not a viewer, not a locked editor).

@ProviderFor(canSelectRows)
final canSelectRowsProvider = CanSelectRowsProvider._();

/// Whether the member may select rows and edit them in bulk: a member who
/// may record transactions (not a viewer, not a locked editor).

final class CanSelectRowsProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the member may select rows and edit them in bulk: a member who
  /// may record transactions (not a viewer, not a locked editor).
  CanSelectRowsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'canSelectRowsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$canSelectRowsHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return canSelectRows(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$canSelectRowsHash() => r'b3691e4497b0ddc6c45db7c5978431e27bde9a1f';
