// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'quick_record_entry.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Receives the quick-record locations that surfaces outside the app send
/// (Stories 12.2, 12.4 and 12.8): the taps on the reminder notification and
/// its "Ghi ngay" button, and on the Android widget and the shortcuts of the
/// app icon, while the app runs and when they started it. Each goes through
/// [allowedQuickRecordLocation] (AD-28) and then to the router, whose
/// `redirect` applies the sign-in, consent, household and role gates.
///
/// It also receives the taps on the notifications of the announcements from
/// OurMoney (Story 12.9): a notification shown while the app was open
/// (its payload comes with the reminder taps), and one the system showed
/// (background or closed). Each logs `announcement_push_opened` and goes
/// through [allowedAnnouncementLocation] (AD-29), never to an address outside
/// the app, and then through the same `redirect`.
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(quickRecordEntry)
final quickRecordEntryProvider = QuickRecordEntryProvider._();

/// Receives the quick-record locations that surfaces outside the app send
/// (Stories 12.2, 12.4 and 12.8): the taps on the reminder notification and
/// its "Ghi ngay" button, and on the Android widget and the shortcuts of the
/// app icon, while the app runs and when they started it. Each goes through
/// [allowedQuickRecordLocation] (AD-28) and then to the router, whose
/// `redirect` applies the sign-in, consent, household and role gates.
///
/// It also receives the taps on the notifications of the announcements from
/// OurMoney (Story 12.9): a notification shown while the app was open
/// (its payload comes with the reminder taps), and one the system showed
/// (background or closed). Each logs `announcement_push_opened` and goes
/// through [allowedAnnouncementLocation] (AD-29), never to an address outside
/// the app, and then through the same `redirect`.
///
/// Watched by the root widget, so it lives as long as the app.

final class QuickRecordEntryProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Receives the quick-record locations that surfaces outside the app send
  /// (Stories 12.2, 12.4 and 12.8): the taps on the reminder notification and
  /// its "Ghi ngay" button, and on the Android widget and the shortcuts of the
  /// app icon, while the app runs and when they started it. Each goes through
  /// [allowedQuickRecordLocation] (AD-28) and then to the router, whose
  /// `redirect` applies the sign-in, consent, household and role gates.
  ///
  /// It also receives the taps on the notifications of the announcements from
  /// OurMoney (Story 12.9): a notification shown while the app was open
  /// (its payload comes with the reminder taps), and one the system showed
  /// (background or closed). Each logs `announcement_push_opened` and goes
  /// through [allowedAnnouncementLocation] (AD-29), never to an address outside
  /// the app, and then through the same `redirect`.
  ///
  /// Watched by the root widget, so it lives as long as the app.
  QuickRecordEntryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quickRecordEntryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quickRecordEntryHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return quickRecordEntry(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$quickRecordEntryHash() => r'4d74110c4c00f88954a643cad2ef1c8913e3ab5d';
