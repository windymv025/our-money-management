// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'import_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Runs the import from an Excel template (Story 9.1, S35): downloads the
/// template, reads the chosen file on the device, plans the import from the
/// household's single ledger ([bookSnapshotProvider]), and writes it through
/// the [ledgerWriterProvider] with [ImportRunner]. Only the owner reaches it.

@ProviderFor(ImportController)
final importControllerProvider = ImportControllerProvider._();

/// Runs the import from an Excel template (Story 9.1, S35): downloads the
/// template, reads the chosen file on the device, plans the import from the
/// household's single ledger ([bookSnapshotProvider]), and writes it through
/// the [ledgerWriterProvider] with [ImportRunner]. Only the owner reaches it.
final class ImportControllerProvider
    extends $NotifierProvider<ImportController, ImportState> {
  /// Runs the import from an Excel template (Story 9.1, S35): downloads the
  /// template, reads the chosen file on the device, plans the import from the
  /// household's single ledger ([bookSnapshotProvider]), and writes it through
  /// the [ledgerWriterProvider] with [ImportRunner]. Only the owner reaches it.
  ImportControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'importControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$importControllerHash();

  @$internal
  @override
  ImportController create() => ImportController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ImportState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ImportState>(value),
    );
  }
}

String _$importControllerHash() => r'7a70dcb7a2e4846752f4e5b55f9eba012e5a3a15';

/// Runs the import from an Excel template (Story 9.1, S35): downloads the
/// template, reads the chosen file on the device, plans the import from the
/// household's single ledger ([bookSnapshotProvider]), and writes it through
/// the [ledgerWriterProvider] with [ImportRunner]. Only the owner reaches it.

abstract class _$ImportController extends $Notifier<ImportState> {
  ImportState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ImportState, ImportState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ImportState, ImportState>,
              ImportState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
