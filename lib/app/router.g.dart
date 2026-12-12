// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'router.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Counts the times the router sent a viewer, or a Recorder whose writes are
/// locked, from S11 to Home (Story 12.2): the app shows "Vai trò Người xem
/// không ghi được Giao dịch" each time it changes.

@ProviderFor(RecordBlockedNotice)
final recordBlockedNoticeProvider = RecordBlockedNoticeProvider._();

/// Counts the times the router sent a viewer, or a Recorder whose writes are
/// locked, from S11 to Home (Story 12.2): the app shows "Vai trò Người xem
/// không ghi được Giao dịch" each time it changes.
final class RecordBlockedNoticeProvider
    extends $NotifierProvider<RecordBlockedNotice, int> {
  /// Counts the times the router sent a viewer, or a Recorder whose writes are
  /// locked, from S11 to Home (Story 12.2): the app shows "Vai trò Người xem
  /// không ghi được Giao dịch" each time it changes.
  RecordBlockedNoticeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recordBlockedNoticeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recordBlockedNoticeHash();

  @$internal
  @override
  RecordBlockedNotice create() => RecordBlockedNotice();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$recordBlockedNoticeHash() =>
    r'6456795325c67e91611303d998ce60667c5e741c';

/// Counts the times the router sent a viewer, or a Recorder whose writes are
/// locked, from S11 to Home (Story 12.2): the app shows "Vai trò Người xem
/// không ghi được Giao dịch" each time it changes.

abstract class _$RecordBlockedNotice extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The app's single [GoRouter]. It opens on [AppRoutes.home] (a deep link,
/// such as `/reports` on the web, opens its own route instead), and
/// [authRedirect] sends it to the splash, sign-in, consent, S3 or S4 screen
/// as the sign-in, consent and household states and the invite code
/// require.
///
/// Every redirect that arrives at an invite link (`/join/<code>`,
/// [joinCodeOf]) keeps its code in [pendingInviteCodeProvider], so the link
/// survives sign-in and consent; a refresh of the same location does not,
/// so a code S4 cleared stays cleared. The router reads that code, never
/// watches it.
///
/// The three states and the sign-out phase are listened to, not watched, so
/// the router is built once and only re-runs its redirect when one of them
/// changes. While sign-out clears the device ([SignOutPhase.signingOut]),
/// the router stays where it is.

@ProviderFor(router)
final routerProvider = RouterProvider._();

/// The app's single [GoRouter]. It opens on [AppRoutes.home] (a deep link,
/// such as `/reports` on the web, opens its own route instead), and
/// [authRedirect] sends it to the splash, sign-in, consent, S3 or S4 screen
/// as the sign-in, consent and household states and the invite code
/// require.
///
/// Every redirect that arrives at an invite link (`/join/<code>`,
/// [joinCodeOf]) keeps its code in [pendingInviteCodeProvider], so the link
/// survives sign-in and consent; a refresh of the same location does not,
/// so a code S4 cleared stays cleared. The router reads that code, never
/// watches it.
///
/// The three states and the sign-out phase are listened to, not watched, so
/// the router is built once and only re-runs its redirect when one of them
/// changes. While sign-out clears the device ([SignOutPhase.signingOut]),
/// the router stays where it is.

final class RouterProvider
    extends $FunctionalProvider<GoRouter, GoRouter, GoRouter>
    with $Provider<GoRouter> {
  /// The app's single [GoRouter]. It opens on [AppRoutes.home] (a deep link,
  /// such as `/reports` on the web, opens its own route instead), and
  /// [authRedirect] sends it to the splash, sign-in, consent, S3 or S4 screen
  /// as the sign-in, consent and household states and the invite code
  /// require.
  ///
  /// Every redirect that arrives at an invite link (`/join/<code>`,
  /// [joinCodeOf]) keeps its code in [pendingInviteCodeProvider], so the link
  /// survives sign-in and consent; a refresh of the same location does not,
  /// so a code S4 cleared stays cleared. The router reads that code, never
  /// watches it.
  ///
  /// The three states and the sign-out phase are listened to, not watched, so
  /// the router is built once and only re-runs its redirect when one of them
  /// changes. While sign-out clears the device ([SignOutPhase.signingOut]),
  /// the router stays where it is.
  RouterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'routerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$routerHash();

  @$internal
  @override
  $ProviderElement<GoRouter> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  GoRouter create(Ref ref) {
    return router(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GoRouter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GoRouter>(value),
    );
  }
}

String _$routerHash() => r'bb972586d91aa17763484398a0c80afae2022564';
