// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'import_undo_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Undoes one import (Story 9.4): soft-deletes every transaction of its batch
/// through the [ledgerWriterProvider] with [ImportRunner], then lets the
/// owner delete the accounts and categories it left empty. Needs the
/// network; a stop leaves the rest to "Thử lại", which plans the undo again
/// from the ledger.

@ProviderFor(ImportUndoController)
final importUndoControllerProvider = ImportUndoControllerProvider._();

/// Undoes one import (Story 9.4): soft-deletes every transaction of its batch
/// through the [ledgerWriterProvider] with [ImportRunner], then lets the
/// owner delete the accounts and categories it left empty. Needs the
/// network; a stop leaves the rest to "Thử lại", which plans the undo again
/// from the ledger.
final class ImportUndoControllerProvider
    extends $NotifierProvider<ImportUndoController, ImportUndoState> {
  /// Undoes one import (Story 9.4): soft-deletes every transaction of its batch
  /// through the [ledgerWriterProvider] with [ImportRunner], then lets the
  /// owner delete the accounts and categories it left empty. Needs the
  /// network; a stop leaves the rest to "Thử lại", which plans the undo again
  /// from the ledger.
  ImportUndoControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'importUndoControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$importUndoControllerHash();

  @$internal
  @override
  ImportUndoController create() => ImportUndoController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ImportUndoState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ImportUndoState>(value),
    );
  }
}

String _$importUndoControllerHash() =>
    r'1091c786bf880d4de2ce0002407c76e7df4b7506';

/// Undoes one import (Story 9.4): soft-deletes every transaction of its batch
/// through the [ledgerWriterProvider] with [ImportRunner], then lets the
/// owner delete the accounts and categories it left empty. Needs the
/// network; a stop leaves the rest to "Thử lại", which plans the undo again
/// from the ledger.

abstract class _$ImportUndoController extends $Notifier<ImportUndoState> {
  ImportUndoState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ImportUndoState, ImportUndoState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ImportUndoState, ImportUndoState>,
              ImportUndoState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
