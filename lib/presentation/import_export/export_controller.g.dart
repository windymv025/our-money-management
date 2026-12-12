// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'export_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Runs the exports of the export sheet (S19, Stories 5.1 and 5.2): makes
/// the files on the device from the household's single ledger
/// ([bookSnapshotProvider], never a query of its own, so it works offline),
/// then hands them to the [fileSharerProvider]. Its state is where the last
/// export stands.

@ProviderFor(ExportController)
final exportControllerProvider = ExportControllerProvider._();

/// Runs the exports of the export sheet (S19, Stories 5.1 and 5.2): makes
/// the files on the device from the household's single ledger
/// ([bookSnapshotProvider], never a query of its own, so it works offline),
/// then hands them to the [fileSharerProvider]. Its state is where the last
/// export stands.
final class ExportControllerProvider
    extends $NotifierProvider<ExportController, ExportStatus> {
  /// Runs the exports of the export sheet (S19, Stories 5.1 and 5.2): makes
  /// the files on the device from the household's single ledger
  /// ([bookSnapshotProvider], never a query of its own, so it works offline),
  /// then hands them to the [fileSharerProvider]. Its state is where the last
  /// export stands.
  ExportControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'exportControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$exportControllerHash();

  @$internal
  @override
  ExportController create() => ExportController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ExportStatus value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ExportStatus>(value),
    );
  }
}

String _$exportControllerHash() => r'a311fd6db9ee18c998e815284c0bd5233822f964';

/// Runs the exports of the export sheet (S19, Stories 5.1 and 5.2): makes
/// the files on the device from the household's single ledger
/// ([bookSnapshotProvider], never a query of its own, so it works offline),
/// then hands them to the [fileSharerProvider]. Its state is where the last
/// export stands.

abstract class _$ExportController extends $Notifier<ExportStatus> {
  ExportStatus build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ExportStatus, ExportStatus>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ExportStatus, ExportStatus>,
              ExportStatus,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
