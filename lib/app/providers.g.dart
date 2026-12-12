// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The flavor resolved at startup. Overridden in `bootstrap`.

@ProviderFor(flavor)
final flavorProvider = FlavorProvider._();

/// The flavor resolved at startup. Overridden in `bootstrap`.

final class FlavorProvider extends $FunctionalProvider<Flavor, Flavor, Flavor>
    with $Provider<Flavor> {
  /// The flavor resolved at startup. Overridden in `bootstrap`.
  FlavorProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'flavorProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$flavorHash();

  @$internal
  @override
  $ProviderElement<Flavor> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Flavor create(Ref ref) {
    return flavor(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Flavor value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Flavor>(value),
    );
  }
}

String _$flavorHash() => r'77ca7a367d2fb559bc018fed4937439654d6c701';

/// The backend the app was started against: a Firebase project or the
/// Emulator. Overridden in `bootstrap`.

@ProviderFor(backendTarget)
final backendTargetProvider = BackendTargetProvider._();

/// The backend the app was started against: a Firebase project or the
/// Emulator. Overridden in `bootstrap`.

final class BackendTargetProvider
    extends $FunctionalProvider<BackendTarget, BackendTarget, BackendTarget>
    with $Provider<BackendTarget> {
  /// The backend the app was started against: a Firebase project or the
  /// Emulator. Overridden in `bootstrap`.
  BackendTargetProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backendTargetProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backendTargetHash();

  @$internal
  @override
  $ProviderElement<BackendTarget> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BackendTarget create(Ref ref) {
    return backendTarget(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BackendTarget value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BackendTarget>(value),
    );
  }
}

String _$backendTargetHash() => r'812d7719baeb9a286102cbc5def97e7f6128a291';

/// The app's single [ErrorReporter]. Overridden in `bootstrap`.

@ProviderFor(errorReporter)
final errorReporterProvider = ErrorReporterProvider._();

/// The app's single [ErrorReporter]. Overridden in `bootstrap`.

final class ErrorReporterProvider
    extends $FunctionalProvider<ErrorReporter, ErrorReporter, ErrorReporter>
    with $Provider<ErrorReporter> {
  /// The app's single [ErrorReporter]. Overridden in `bootstrap`.
  ErrorReporterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'errorReporterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$errorReporterHash();

  @$internal
  @override
  $ProviderElement<ErrorReporter> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ErrorReporter create(Ref ref) {
    return errorReporter(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ErrorReporter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ErrorReporter>(value),
    );
  }
}

String _$errorReporterHash() => r'7b90a5ed51fe7fe2b10c1de1b861e42374e8e8c4';

/// The app's single [AuthService]. Overridden in `bootstrap` with the
/// Firebase adapter.

@ProviderFor(authService)
final authServiceProvider = AuthServiceProvider._();

/// The app's single [AuthService]. Overridden in `bootstrap` with the
/// Firebase adapter.

final class AuthServiceProvider
    extends $FunctionalProvider<AuthService, AuthService, AuthService>
    with $Provider<AuthService> {
  /// The app's single [AuthService]. Overridden in `bootstrap` with the
  /// Firebase adapter.
  AuthServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authServiceHash();

  @$internal
  @override
  $ProviderElement<AuthService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AuthService create(Ref ref) {
    return authService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AuthService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AuthService>(value),
    );
  }
}

String _$authServiceHash() => r'28f0f62289f2da9b0fccf92e25b8aa0b5e359e08';

/// Who is signed in: loading until the [AuthService] answers, then the
/// [AuthUser] or `null` after every change.

@ProviderFor(authState)
final authStateProvider = AuthStateProvider._();

/// Who is signed in: loading until the [AuthService] answers, then the
/// [AuthUser] or `null` after every change.

final class AuthStateProvider
    extends
        $FunctionalProvider<AsyncValue<AuthUser?>, AuthUser?, Stream<AuthUser?>>
    with $FutureModifier<AuthUser?>, $StreamProvider<AuthUser?> {
  /// Who is signed in: loading until the [AuthService] answers, then the
  /// [AuthUser] or `null` after every change.
  AuthStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authStateHash();

  @$internal
  @override
  $StreamProviderElement<AuthUser?> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<AuthUser?> create(Ref ref) {
    return authState(ref);
  }
}

String _$authStateHash() => r'b2fbb3428a0a8c9916c4a8a9c4e2266000570581';

/// Whether the app runs on web. Tests override it to show the web-only
/// parts, such as the shared-computer choice on the sign-in screen.

@ProviderFor(isWeb)
final isWebProvider = IsWebProvider._();

/// Whether the app runs on web. Tests override it to show the web-only
/// parts, such as the shared-computer choice on the sign-in screen.

final class IsWebProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the app runs on web. Tests override it to show the web-only
  /// parts, such as the shared-computer choice on the sign-in screen.
  IsWebProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'isWebProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$isWebHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return isWeb(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$isWebHash() => r'096c0b10b8c13d276152c8cd850ef60542622497';

/// The app's single [ConsentRepository]. Overridden in `bootstrap` with the
/// Firestore adapter.

@ProviderFor(consentRepository)
final consentRepositoryProvider = ConsentRepositoryProvider._();

/// The app's single [ConsentRepository]. Overridden in `bootstrap` with the
/// Firestore adapter.

final class ConsentRepositoryProvider
    extends
        $FunctionalProvider<
          ConsentRepository,
          ConsentRepository,
          ConsentRepository
        >
    with $Provider<ConsentRepository> {
  /// The app's single [ConsentRepository]. Overridden in `bootstrap` with the
  /// Firestore adapter.
  ConsentRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'consentRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$consentRepositoryHash();

  @$internal
  @override
  $ProviderElement<ConsentRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ConsentRepository create(Ref ref) {
    return consentRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConsentRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ConsentRepository>(value),
    );
  }
}

String _$consentRepositoryHash() => r'5dd9264efd9985c9b1f52a6a8ac2ddbb39e7ad2c';

/// The app's single [AnalyticsService]. Overridden in `bootstrap`: Firebase
/// Analytics on Android, nothing on web.

@ProviderFor(analyticsService)
final analyticsServiceProvider = AnalyticsServiceProvider._();

/// The app's single [AnalyticsService]. Overridden in `bootstrap`: Firebase
/// Analytics on Android, nothing on web.

final class AnalyticsServiceProvider
    extends
        $FunctionalProvider<
          AnalyticsService,
          AnalyticsService,
          AnalyticsService
        >
    with $Provider<AnalyticsService> {
  /// The app's single [AnalyticsService]. Overridden in `bootstrap`: Firebase
  /// Analytics on Android, nothing on web.
  AnalyticsServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'analyticsServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$analyticsServiceHash();

  @$internal
  @override
  $ProviderElement<AnalyticsService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AnalyticsService create(Ref ref) {
    return analyticsService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AnalyticsService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AnalyticsService>(value),
    );
  }
}

String _$analyticsServiceHash() => r'8fe27ab185e0ee54fb72e774f360a6880a640122';

/// The signed-in user's [ConsentState]: `null` while nobody is signed in,
/// loading until the repository answers, then every change.
///
/// Firestore is read only after sign-in (the shared-computer settings must
/// reach Firestore before its first use), and only the signed-in user's own
/// records.

@ProviderFor(consentState)
final consentStateProvider = ConsentStateProvider._();

/// The signed-in user's [ConsentState]: `null` while nobody is signed in,
/// loading until the repository answers, then every change.
///
/// Firestore is read only after sign-in (the shared-computer settings must
/// reach Firestore before its first use), and only the signed-in user's own
/// records.

final class ConsentStateProvider
    extends
        $FunctionalProvider<
          AsyncValue<ConsentState?>,
          ConsentState?,
          Stream<ConsentState?>
        >
    with $FutureModifier<ConsentState?>, $StreamProvider<ConsentState?> {
  /// The signed-in user's [ConsentState]: `null` while nobody is signed in,
  /// loading until the repository answers, then every change.
  ///
  /// Firestore is read only after sign-in (the shared-computer settings must
  /// reach Firestore before its first use), and only the signed-in user's own
  /// records.
  ConsentStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'consentStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$consentStateHash();

  @$internal
  @override
  $StreamProviderElement<ConsentState?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<ConsentState?> create(Ref ref) {
    return consentState(ref);
  }
}

String _$consentStateHash() => r'82b3c5e97228e41385c03b7e98f044274fb2deea';

/// The app's single [HouseholdRepository]. Overridden in `bootstrap` with
/// the Firestore adapter.

@ProviderFor(householdRepository)
final householdRepositoryProvider = HouseholdRepositoryProvider._();

/// The app's single [HouseholdRepository]. Overridden in `bootstrap` with
/// the Firestore adapter.

final class HouseholdRepositoryProvider
    extends
        $FunctionalProvider<
          HouseholdRepository,
          HouseholdRepository,
          HouseholdRepository
        >
    with $Provider<HouseholdRepository> {
  /// The app's single [HouseholdRepository]. Overridden in `bootstrap` with
  /// the Firestore adapter.
  HouseholdRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'householdRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$householdRepositoryHash();

  @$internal
  @override
  $ProviderElement<HouseholdRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HouseholdRepository create(Ref ref) {
    return householdRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HouseholdRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HouseholdRepository>(value),
    );
  }
}

String _$householdRepositoryHash() =>
    r'67ab88ad81356142413bd4ef70f08333e41c6376';

/// The app's single [HouseholdSettingsRepository] (S23, Story 3.6).
/// Overridden in `bootstrap` with the Firestore adapter.

@ProviderFor(householdSettingsRepository)
final householdSettingsRepositoryProvider =
    HouseholdSettingsRepositoryProvider._();

/// The app's single [HouseholdSettingsRepository] (S23, Story 3.6).
/// Overridden in `bootstrap` with the Firestore adapter.

final class HouseholdSettingsRepositoryProvider
    extends
        $FunctionalProvider<
          HouseholdSettingsRepository,
          HouseholdSettingsRepository,
          HouseholdSettingsRepository
        >
    with $Provider<HouseholdSettingsRepository> {
  /// The app's single [HouseholdSettingsRepository] (S23, Story 3.6).
  /// Overridden in `bootstrap` with the Firestore adapter.
  HouseholdSettingsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'householdSettingsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$householdSettingsRepositoryHash();

  @$internal
  @override
  $ProviderElement<HouseholdSettingsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HouseholdSettingsRepository create(Ref ref) {
    return householdSettingsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HouseholdSettingsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HouseholdSettingsRepository>(value),
    );
  }
}

String _$householdSettingsRepositoryHash() =>
    r'a9633aeec9e9650417adc0b8152ae67df5be5d22';

/// The app's single [AiConnectionsRepository] (S41, Story 14.1).
/// Overridden in `bootstrap` with the Firebase adapter.

@ProviderFor(aiConnectionsRepository)
final aiConnectionsRepositoryProvider = AiConnectionsRepositoryProvider._();

/// The app's single [AiConnectionsRepository] (S41, Story 14.1).
/// Overridden in `bootstrap` with the Firebase adapter.

final class AiConnectionsRepositoryProvider
    extends
        $FunctionalProvider<
          AiConnectionsRepository,
          AiConnectionsRepository,
          AiConnectionsRepository
        >
    with $Provider<AiConnectionsRepository> {
  /// The app's single [AiConnectionsRepository] (S41, Story 14.1).
  /// Overridden in `bootstrap` with the Firebase adapter.
  AiConnectionsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'aiConnectionsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$aiConnectionsRepositoryHash();

  @$internal
  @override
  $ProviderElement<AiConnectionsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AiConnectionsRepository create(Ref ref) {
    return aiConnectionsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AiConnectionsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AiConnectionsRepository>(value),
    );
  }
}

String _$aiConnectionsRepositoryHash() =>
    r'58fbfa2ea34e18a730812c00abcfac6c207ef09a';

/// The app's single [ProposalRepository] (S42, Story 14.4). Overridden in
/// `bootstrap` with the Firestore adapter; without an override it has no
/// proposals.

@ProviderFor(proposalRepository)
final proposalRepositoryProvider = ProposalRepositoryProvider._();

/// The app's single [ProposalRepository] (S42, Story 14.4). Overridden in
/// `bootstrap` with the Firestore adapter; without an override it has no
/// proposals.

final class ProposalRepositoryProvider
    extends
        $FunctionalProvider<
          ProposalRepository,
          ProposalRepository,
          ProposalRepository
        >
    with $Provider<ProposalRepository> {
  /// The app's single [ProposalRepository] (S42, Story 14.4). Overridden in
  /// `bootstrap` with the Firestore adapter; without an override it has no
  /// proposals.
  ProposalRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'proposalRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$proposalRepositoryHash();

  @$internal
  @override
  $ProviderElement<ProposalRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ProposalRepository create(Ref ref) {
    return proposalRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ProposalRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ProposalRepository>(value),
    );
  }
}

String _$proposalRepositoryHash() =>
    r'deb8d2ab7fe2136b7692ea6d93493f4629dbf20b';

/// The app's single [CurrencyRatesRepository] (S23, Story 7.8). Overridden
/// in `bootstrap` with the Firestore adapter; without an override it has no
/// rates and saves nothing.

@ProviderFor(currencyRatesRepository)
final currencyRatesRepositoryProvider = CurrencyRatesRepositoryProvider._();

/// The app's single [CurrencyRatesRepository] (S23, Story 7.8). Overridden
/// in `bootstrap` with the Firestore adapter; without an override it has no
/// rates and saves nothing.

final class CurrencyRatesRepositoryProvider
    extends
        $FunctionalProvider<
          CurrencyRatesRepository,
          CurrencyRatesRepository,
          CurrencyRatesRepository
        >
    with $Provider<CurrencyRatesRepository> {
  /// The app's single [CurrencyRatesRepository] (S23, Story 7.8). Overridden
  /// in `bootstrap` with the Firestore adapter; without an override it has no
  /// rates and saves nothing.
  CurrencyRatesRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currencyRatesRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currencyRatesRepositoryHash();

  @$internal
  @override
  $ProviderElement<CurrencyRatesRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  CurrencyRatesRepository create(Ref ref) {
    return currencyRatesRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CurrencyRatesRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CurrencyRatesRepository>(value),
    );
  }
}

String _$currencyRatesRepositoryHash() =>
    r'432911365c15abbf81036de1976d7cbf85a7bf67';

/// The current rates of the secondary currencies of the open household, by
/// currency code (empty when it has none or none is open), on every change.

@ProviderFor(currencyRates)
final currencyRatesProvider = CurrencyRatesProvider._();

/// The current rates of the secondary currencies of the open household, by
/// currency code (empty when it has none or none is open), on every change.

final class CurrencyRatesProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, String>>,
          Map<String, String>,
          Stream<Map<String, String>>
        >
    with
        $FutureModifier<Map<String, String>>,
        $StreamProvider<Map<String, String>> {
  /// The current rates of the secondary currencies of the open household, by
  /// currency code (empty when it has none or none is open), on every change.
  CurrencyRatesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currencyRatesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currencyRatesHash();

  @$internal
  @override
  $StreamProviderElement<Map<String, String>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Map<String, String>> create(Ref ref) {
    return currencyRates(ref);
  }
}

String _$currencyRatesHash() => r'fb20083569aeb5453f8f4dfecbd4c7747b44c9ff';

/// Every household membership of the signed-in user, whatever its status:
/// `null` while nobody is signed in, loading until the server answered,
/// then every change.
///
/// Like the consent state, Firestore is read only after sign-in, and only
/// the user's own member documents.

@ProviderFor(householdMemberships)
final householdMembershipsProvider = HouseholdMembershipsProvider._();

/// Every household membership of the signed-in user, whatever its status:
/// `null` while nobody is signed in, loading until the server answered,
/// then every change.
///
/// Like the consent state, Firestore is read only after sign-in, and only
/// the user's own member documents.

final class HouseholdMembershipsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<HouseholdMembership>?>,
          List<HouseholdMembership>?,
          Stream<List<HouseholdMembership>?>
        >
    with
        $FutureModifier<List<HouseholdMembership>?>,
        $StreamProvider<List<HouseholdMembership>?> {
  /// Every household membership of the signed-in user, whatever its status:
  /// `null` while nobody is signed in, loading until the server answered,
  /// then every change.
  ///
  /// Like the consent state, Firestore is read only after sign-in, and only
  /// the user's own member documents.
  HouseholdMembershipsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'householdMembershipsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$householdMembershipsHash();

  @$internal
  @override
  $StreamProviderElement<List<HouseholdMembership>?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<HouseholdMembership>?> create(Ref ref) {
    return householdMemberships(ref);
  }
}

String _$householdMembershipsHash() =>
    r'893b01d382f63c26162f90ebae580902015e7fc4';

/// The invite code of an invite link (`/join/<code>`) the user opened,
/// kept in memory only (never on disk or in `localStorage`) through sign-in
/// and consent, so S4 opens with it afterwards.
///
/// The router keeps the code of every `/join/<code>` location it sees. Only
/// S4 clears it: after joining, on "Mở Hộ" and on its ways out.

@ProviderFor(PendingInviteCode)
final pendingInviteCodeProvider = PendingInviteCodeProvider._();

/// The invite code of an invite link (`/join/<code>`) the user opened,
/// kept in memory only (never on disk or in `localStorage`) through sign-in
/// and consent, so S4 opens with it afterwards.
///
/// The router keeps the code of every `/join/<code>` location it sees. Only
/// S4 clears it: after joining, on "Mở Hộ" and on its ways out.
final class PendingInviteCodeProvider
    extends $NotifierProvider<PendingInviteCode, String?> {
  /// The invite code of an invite link (`/join/<code>`) the user opened,
  /// kept in memory only (never on disk or in `localStorage`) through sign-in
  /// and consent, so S4 opens with it afterwards.
  ///
  /// The router keeps the code of every `/join/<code>` location it sees. Only
  /// S4 clears it: after joining, on "Mở Hộ" and on its ways out.
  PendingInviteCodeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingInviteCodeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingInviteCodeHash();

  @$internal
  @override
  PendingInviteCode create() => PendingInviteCode();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$pendingInviteCodeHash() => r'bfc452526c53405894ad7c9f36ca2e6a8bf2eda5';

/// The invite code of an invite link (`/join/<code>`) the user opened,
/// kept in memory only (never on disk or in `localStorage`) through sign-in
/// and consent, so S4 opens with it afterwards.
///
/// The router keeps the code of every `/join/<code>` location it sees. Only
/// S4 clears it: after joining, on "Mở Hộ" and on its ways out.

abstract class _$PendingInviteCode extends $Notifier<String?> {
  String? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<String?, String?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String?, String?>,
              String?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The ID of the OAuth request of a `/connect-ai?request=<id>` link (S43)
/// the user opened before signing in, kept in memory only so S43 opens once
/// sign-in and consent are done. The router keeps it; S43 clears it when it
/// opens.

@ProviderFor(PendingMcpRequest)
final pendingMcpRequestProvider = PendingMcpRequestProvider._();

/// The ID of the OAuth request of a `/connect-ai?request=<id>` link (S43)
/// the user opened before signing in, kept in memory only so S43 opens once
/// sign-in and consent are done. The router keeps it; S43 clears it when it
/// opens.
final class PendingMcpRequestProvider
    extends $NotifierProvider<PendingMcpRequest, String?> {
  /// The ID of the OAuth request of a `/connect-ai?request=<id>` link (S43)
  /// the user opened before signing in, kept in memory only so S43 opens once
  /// sign-in and consent are done. The router keeps it; S43 clears it when it
  /// opens.
  PendingMcpRequestProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingMcpRequestProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingMcpRequestHash();

  @$internal
  @override
  PendingMcpRequest create() => PendingMcpRequest();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$pendingMcpRequestHash() => r'0d39177f4dc37266bfd2906b986ca0719b413f6a';

/// The ID of the OAuth request of a `/connect-ai?request=<id>` link (S43)
/// the user opened before signing in, kept in memory only so S43 opens once
/// sign-in and consent are done. The router keeps it; S43 clears it when it
/// opens.

abstract class _$PendingMcpRequest extends $Notifier<String?> {
  String? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<String?, String?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String?, String?>,
              String?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The household of this session ([currentHouseholdIdOf]): the one the user
/// chose in S9, created in S3, or joined or opened in S4; `null` until then.
/// Kept in memory only, and starts again from `null` whenever the signed-in
/// user changes.

@ProviderFor(PreferredHouseholdId)
final preferredHouseholdIdProvider = PreferredHouseholdIdProvider._();

/// The household of this session ([currentHouseholdIdOf]): the one the user
/// chose in S9, created in S3, or joined or opened in S4; `null` until then.
/// Kept in memory only, and starts again from `null` whenever the signed-in
/// user changes.
final class PreferredHouseholdIdProvider
    extends $NotifierProvider<PreferredHouseholdId, String?> {
  /// The household of this session ([currentHouseholdIdOf]): the one the user
  /// chose in S9, created in S3, or joined or opened in S4; `null` until then.
  /// Kept in memory only, and starts again from `null` whenever the signed-in
  /// user changes.
  PreferredHouseholdIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'preferredHouseholdIdProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$preferredHouseholdIdHash();

  @$internal
  @override
  PreferredHouseholdId create() => PreferredHouseholdId();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$preferredHouseholdIdHash() =>
    r'1e1839e191a73b53db4c48d573e2c2f49c1e9773';

/// The household of this session ([currentHouseholdIdOf]): the one the user
/// chose in S9, created in S3, or joined or opened in S4; `null` until then.
/// Kept in memory only, and starts again from `null` whenever the signed-in
/// user changes.

abstract class _$PreferredHouseholdId extends $Notifier<String?> {
  String? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<String?, String?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String?, String?>,
              String?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The household the signed-in user used last
/// (`users/{uid}.last_household_id`), read **once** per signed-in user: the
/// first settings the repository gives, so a household chosen on another
/// device during the session never moves this one. Read again when the
/// signed-in user changes.
///
/// `null` while nobody is signed in, when none was saved and when the
/// settings cannot be read; loading while they are read.

@ProviderFor(lastUsedHouseholdId)
final lastUsedHouseholdIdProvider = LastUsedHouseholdIdProvider._();

/// The household the signed-in user used last
/// (`users/{uid}.last_household_id`), read **once** per signed-in user: the
/// first settings the repository gives, so a household chosen on another
/// device during the session never moves this one. Read again when the
/// signed-in user changes.
///
/// `null` while nobody is signed in, when none was saved and when the
/// settings cannot be read; loading while they are read.

final class LastUsedHouseholdIdProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, FutureOr<String?>>
    with $FutureModifier<String?>, $FutureProvider<String?> {
  /// The household the signed-in user used last
  /// (`users/{uid}.last_household_id`), read **once** per signed-in user: the
  /// first settings the repository gives, so a household chosen on another
  /// device during the session never moves this one. Read again when the
  /// signed-in user changes.
  ///
  /// `null` while nobody is signed in, when none was saved and when the
  /// settings cannot be read; loading while they are read.
  LastUsedHouseholdIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lastUsedHouseholdIdProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lastUsedHouseholdIdHash();

  @$internal
  @override
  $FutureProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<String?> create(Ref ref) {
    return lastUsedHouseholdId(ref);
  }
}

String _$lastUsedHouseholdIdHash() =>
    r'33a391926bad748962bf02f382050fa96723266e';

/// The ID of the household the app shows ([currentHouseholdIdOf], with the
/// [preferredHouseholdIdProvider] and the [lastUsedHouseholdIdProvider]):
/// loading while the memberships or the household used last load (and
/// while nobody is signed in), `null` when the user has no active
/// membership, an error when the memberships cannot be read.

@ProviderFor(currentHouseholdId)
final currentHouseholdIdProvider = CurrentHouseholdIdProvider._();

/// The ID of the household the app shows ([currentHouseholdIdOf], with the
/// [preferredHouseholdIdProvider] and the [lastUsedHouseholdIdProvider]):
/// loading while the memberships or the household used last load (and
/// while nobody is signed in), `null` when the user has no active
/// membership, an error when the memberships cannot be read.

final class CurrentHouseholdIdProvider
    extends
        $FunctionalProvider<
          AsyncValue<String?>,
          AsyncValue<String?>,
          AsyncValue<String?>
        >
    with $Provider<AsyncValue<String?>> {
  /// The ID of the household the app shows ([currentHouseholdIdOf], with the
  /// [preferredHouseholdIdProvider] and the [lastUsedHouseholdIdProvider]):
  /// loading while the memberships or the household used last load (and
  /// while nobody is signed in), `null` when the user has no active
  /// membership, an error when the memberships cannot be read.
  CurrentHouseholdIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentHouseholdIdProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentHouseholdIdHash();

  @$internal
  @override
  $ProviderElement<AsyncValue<String?>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<String?> create(Ref ref) {
    return currentHouseholdId(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<String?> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<String?>>(value),
    );
  }
}

String _$currentHouseholdIdHash() =>
    r'c31bea48a768482a7857b31bb32b13da8de87905';

/// The household the app shows, as the signed-in user sees it: `null`
/// while there is none, its ID is not known yet or nobody is signed in,
/// loading until it is read, then every change. Screens read it through
/// `shownHouseholdOf`, which treats loading and errors as no household.

@ProviderFor(currentHousehold)
final currentHouseholdProvider = CurrentHouseholdProvider._();

/// The household the app shows, as the signed-in user sees it: `null`
/// while there is none, its ID is not known yet or nobody is signed in,
/// loading until it is read, then every change. Screens read it through
/// `shownHouseholdOf`, which treats loading and errors as no household.

final class CurrentHouseholdProvider
    extends
        $FunctionalProvider<
          AsyncValue<CurrentHousehold?>,
          CurrentHousehold?,
          Stream<CurrentHousehold?>
        >
    with
        $FutureModifier<CurrentHousehold?>,
        $StreamProvider<CurrentHousehold?> {
  /// The household the app shows, as the signed-in user sees it: `null`
  /// while there is none, its ID is not known yet or nobody is signed in,
  /// loading until it is read, then every change. Screens read it through
  /// `shownHouseholdOf`, which treats loading and errors as no household.
  CurrentHouseholdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentHouseholdProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentHouseholdHash();

  @$internal
  @override
  $StreamProviderElement<CurrentHousehold?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<CurrentHousehold?> create(Ref ref) {
    return currentHousehold(ref);
  }
}

String _$currentHouseholdHash() => r'beb0174d6f5e3acc3976c9559c60bb9d779d2034';

/// The household [householdId] as the signed-in user sees it, for the
/// household list (S9): `null` while nobody is signed in or when it cannot
/// be shown, loading until it is read, then every change.

@ProviderFor(householdById)
final householdByIdProvider = HouseholdByIdFamily._();

/// The household [householdId] as the signed-in user sees it, for the
/// household list (S9): `null` while nobody is signed in or when it cannot
/// be shown, loading until it is read, then every change.

final class HouseholdByIdProvider
    extends
        $FunctionalProvider<
          AsyncValue<CurrentHousehold?>,
          CurrentHousehold?,
          Stream<CurrentHousehold?>
        >
    with
        $FutureModifier<CurrentHousehold?>,
        $StreamProvider<CurrentHousehold?> {
  /// The household [householdId] as the signed-in user sees it, for the
  /// household list (S9): `null` while nobody is signed in or when it cannot
  /// be shown, loading until it is read, then every change.
  HouseholdByIdProvider._({
    required HouseholdByIdFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'householdByIdProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$householdByIdHash();

  @override
  String toString() {
    return r'householdByIdProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<CurrentHousehold?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<CurrentHousehold?> create(Ref ref) {
    final argument = this.argument as String;
    return householdById(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is HouseholdByIdProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$householdByIdHash() => r'966bf8cb040bf97d173a5ced3c6f1b50383766fa';

/// The household [householdId] as the signed-in user sees it, for the
/// household list (S9): `null` while nobody is signed in or when it cannot
/// be shown, loading until it is read, then every change.

final class HouseholdByIdFamily extends $Family
    with $FunctionalFamilyOverride<Stream<CurrentHousehold?>, String> {
  HouseholdByIdFamily._()
    : super(
        retry: null,
        name: r'householdByIdProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The household [householdId] as the signed-in user sees it, for the
  /// household list (S9): `null` while nobody is signed in or when it cannot
  /// be shown, loading until it is read, then every change.

  HouseholdByIdProvider call(String householdId) =>
      HouseholdByIdProvider._(argument: householdId, from: this);

  @override
  String toString() => r'householdByIdProvider';
}

/// The households S9 lists ([householdChoicesOf]), the current one marked:
/// loading while the memberships load or while any household of an
/// `active` membership has not been read yet; an error when the
/// memberships cannot be read. A household that cannot be read or shown is
/// left out.

@ProviderFor(householdChoices)
final householdChoicesProvider = HouseholdChoicesProvider._();

/// The households S9 lists ([householdChoicesOf]), the current one marked:
/// loading while the memberships load or while any household of an
/// `active` membership has not been read yet; an error when the
/// memberships cannot be read. A household that cannot be read or shown is
/// left out.

final class HouseholdChoicesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<HouseholdChoice>>,
          AsyncValue<List<HouseholdChoice>>,
          AsyncValue<List<HouseholdChoice>>
        >
    with $Provider<AsyncValue<List<HouseholdChoice>>> {
  /// The households S9 lists ([householdChoicesOf]), the current one marked:
  /// loading while the memberships load or while any household of an
  /// `active` membership has not been read yet; an error when the
  /// memberships cannot be read. A household that cannot be read or shown is
  /// left out.
  HouseholdChoicesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'householdChoicesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$householdChoicesHash();

  @$internal
  @override
  $ProviderElement<AsyncValue<List<HouseholdChoice>>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<List<HouseholdChoice>> create(Ref ref) {
    return householdChoices(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<List<HouseholdChoice>> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<List<HouseholdChoice>>>(
        value,
      ),
    );
  }
}

String _$householdChoicesHash() => r'75672f7b28314f66632c93284b905e6c1dac1da6';

/// The app's single [HouseholdMembersRepository] (members and invites of
/// a household). Overridden in `bootstrap` with the Firestore adapter.

@ProviderFor(membersRepository)
final membersRepositoryProvider = MembersRepositoryProvider._();

/// The app's single [HouseholdMembersRepository] (members and invites of
/// a household). Overridden in `bootstrap` with the Firestore adapter.

final class MembersRepositoryProvider
    extends
        $FunctionalProvider<
          HouseholdMembersRepository,
          HouseholdMembersRepository,
          HouseholdMembersRepository
        >
    with $Provider<HouseholdMembersRepository> {
  /// The app's single [HouseholdMembersRepository] (members and invites of
  /// a household). Overridden in `bootstrap` with the Firestore adapter.
  MembersRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'membersRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$membersRepositoryHash();

  @$internal
  @override
  $ProviderElement<HouseholdMembersRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HouseholdMembersRepository create(Ref ref) {
    return membersRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HouseholdMembersRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HouseholdMembersRepository>(value),
    );
  }
}

String _$membersRepositoryHash() => r'7fb0b2ba11aa06aa755dfc5a0d271fef1ca8bcc8';

/// The app's single [AccountRepository] (the user's own account, Story
/// 5.4). Overridden in `bootstrap` with the Firestore adapter.

@ProviderFor(accountRepository)
final accountRepositoryProvider = AccountRepositoryProvider._();

/// The app's single [AccountRepository] (the user's own account, Story
/// 5.4). Overridden in `bootstrap` with the Firestore adapter.

final class AccountRepositoryProvider
    extends
        $FunctionalProvider<
          AccountRepository,
          AccountRepository,
          AccountRepository
        >
    with $Provider<AccountRepository> {
  /// The app's single [AccountRepository] (the user's own account, Story
  /// 5.4). Overridden in `bootstrap` with the Firestore adapter.
  AccountRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountRepositoryHash();

  @$internal
  @override
  $ProviderElement<AccountRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AccountRepository create(Ref ref) {
    return accountRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountRepository>(value),
    );
  }
}

String _$accountRepositoryHash() => r'08e0bf448a3d663d31abc5278ad5b9ed8cb302ad';

/// Whether the signed-in user's account carries the tombstone of
/// `deleteAccount` (Story 5.4): `false` while nobody is signed in, loading
/// until the repository answers, then every change.

@ProviderFor(accountDeleted)
final accountDeletedProvider = AccountDeletedProvider._();

/// Whether the signed-in user's account carries the tombstone of
/// `deleteAccount` (Story 5.4): `false` while nobody is signed in, loading
/// until the repository answers, then every change.

final class AccountDeletedProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Whether the signed-in user's account carries the tombstone of
  /// `deleteAccount` (Story 5.4): `false` while nobody is signed in, loading
  /// until the repository answers, then every change.
  AccountDeletedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountDeletedProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountDeletedHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return accountDeleted(ref);
  }
}

String _$accountDeletedHash() => r'33c30ed48e3307ce9c7fe4aaa095de47cb2a2bdd';

/// Shares through the system share sheet (Android) or the Web Share API
/// (web). `false` when it cannot open, such as a browser without Web
/// Share (no e-mail fallback); every answer of a sheet that opened
/// (shared, dismissed, or `unavailable`, which the plugin gives when the
/// platform cannot tell, as the web always does after a share) is `true`.
/// Tests override it.

@ProviderFor(textSharer)
final textSharerProvider = TextSharerProvider._();

/// Shares through the system share sheet (Android) or the Web Share API
/// (web). `false` when it cannot open, such as a browser without Web
/// Share (no e-mail fallback); every answer of a sheet that opened
/// (shared, dismissed, or `unavailable`, which the plugin gives when the
/// platform cannot tell, as the web always does after a share) is `true`.
/// Tests override it.

final class TextSharerProvider
    extends $FunctionalProvider<TextSharer, TextSharer, TextSharer>
    with $Provider<TextSharer> {
  /// Shares through the system share sheet (Android) or the Web Share API
  /// (web). `false` when it cannot open, such as a browser without Web
  /// Share (no e-mail fallback); every answer of a sheet that opened
  /// (shared, dismissed, or `unavailable`, which the plugin gives when the
  /// platform cannot tell, as the web always does after a share) is `true`.
  /// Tests override it.
  TextSharerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'textSharerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$textSharerHash();

  @$internal
  @override
  $ProviderElement<TextSharer> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TextSharer create(Ref ref) {
    return textSharer(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TextSharer value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TextSharer>(value),
    );
  }
}

String _$textSharerHash() => r'b1d641027c33f629132a180b2e131fcb31ff1892';

/// Hands the files of an export to the user (Story 5.1): the system share
/// sheet on Android, a download of each file on the web
/// ([createFileSharer]). Tests override it.

@ProviderFor(fileSharer)
final fileSharerProvider = FileSharerProvider._();

/// Hands the files of an export to the user (Story 5.1): the system share
/// sheet on Android, a download of each file on the web
/// ([createFileSharer]). Tests override it.

final class FileSharerProvider
    extends $FunctionalProvider<FileSharer, FileSharer, FileSharer>
    with $Provider<FileSharer> {
  /// Hands the files of an export to the user (Story 5.1): the system share
  /// sheet on Android, a download of each file on the web
  /// ([createFileSharer]). Tests override it.
  FileSharerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'fileSharerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$fileSharerHash();

  @$internal
  @override
  $ProviderElement<FileSharer> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FileSharer create(Ref ref) {
    return fileSharer(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FileSharer value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FileSharer>(value),
    );
  }
}

String _$fileSharerHash() => r'55f3fb9df8ee54b4980d74ade53edbd4801a216e';

/// Lets the owner pick the spreadsheet to import (Story 9.1): the system
/// file picker. Tests override it.

@ProviderFor(importFilePicker)
final importFilePickerProvider = ImportFilePickerProvider._();

/// Lets the owner pick the spreadsheet to import (Story 9.1): the system
/// file picker. Tests override it.

final class ImportFilePickerProvider
    extends
        $FunctionalProvider<
          ImportFilePicker,
          ImportFilePicker,
          ImportFilePicker
        >
    with $Provider<ImportFilePicker> {
  /// Lets the owner pick the spreadsheet to import (Story 9.1): the system
  /// file picker. Tests override it.
  ImportFilePickerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'importFilePickerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$importFilePickerHash();

  @$internal
  @override
  $ProviderElement<ImportFilePicker> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ImportFilePicker create(Ref ref) {
    return importFilePicker(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ImportFilePicker value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ImportFilePicker>(value),
    );
  }
}

String _$importFilePickerHash() => r'190ea3e804824192fe509592f8caca607b63ee52';

/// Where invite links lead: on web, the origin of the page itself (right
/// for a preview build as for production); elsewhere the web app of the
/// flavor ([webOriginOf]); `null` when there is none, so invites carry only
/// their code. Tests override it.

@ProviderFor(inviteLinkOrigin)
final inviteLinkOriginProvider = InviteLinkOriginProvider._();

/// Where invite links lead: on web, the origin of the page itself (right
/// for a preview build as for production); elsewhere the web app of the
/// flavor ([webOriginOf]); `null` when there is none, so invites carry only
/// their code. Tests override it.

final class InviteLinkOriginProvider
    extends $FunctionalProvider<Uri?, Uri?, Uri?>
    with $Provider<Uri?> {
  /// Where invite links lead: on web, the origin of the page itself (right
  /// for a preview build as for production); elsewhere the web app of the
  /// flavor ([webOriginOf]); `null` when there is none, so invites carry only
  /// their code. Tests override it.
  InviteLinkOriginProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'inviteLinkOriginProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$inviteLinkOriginHash();

  @$internal
  @override
  $ProviderElement<Uri?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Uri? create(Ref ref) {
    return inviteLinkOrigin(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Uri? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Uri?>(value),
    );
  }
}

String _$inviteLinkOriginHash() => r'aee81bf0cc690302e63e0c27da2131e64c1f7e83';

/// The privacy policy that S2, S34 and S8 open (Story 5.5):
/// `config/app.privacy_policy_url` when it is set, otherwise the page of the
/// web app ([defaultPrivacyPolicyUrl] of [inviteLinkOriginProvider]: the
/// page origin on web, the web app of the flavor elsewhere); `null` when
/// there is neither.

@ProviderFor(privacyPolicyUrl)
final privacyPolicyUrlProvider = PrivacyPolicyUrlProvider._();

/// The privacy policy that S2, S34 and S8 open (Story 5.5):
/// `config/app.privacy_policy_url` when it is set, otherwise the page of the
/// web app ([defaultPrivacyPolicyUrl] of [inviteLinkOriginProvider]: the
/// page origin on web, the web app of the flavor elsewhere); `null` when
/// there is neither.

final class PrivacyPolicyUrlProvider
    extends $FunctionalProvider<Uri?, Uri?, Uri?>
    with $Provider<Uri?> {
  /// The privacy policy that S2, S34 and S8 open (Story 5.5):
  /// `config/app.privacy_policy_url` when it is set, otherwise the page of the
  /// web app ([defaultPrivacyPolicyUrl] of [inviteLinkOriginProvider]: the
  /// page origin on web, the web app of the flavor elsewhere); `null` when
  /// there is neither.
  PrivacyPolicyUrlProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'privacyPolicyUrlProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$privacyPolicyUrlHash();

  @$internal
  @override
  $ProviderElement<Uri?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Uri? create(Ref ref) {
    return privacyPolicyUrl(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Uri? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Uri?>(value),
    );
  }
}

String _$privacyPolicyUrlHash() => r'b5687eae31b783f86732122827af3dcc53fa4aca';

/// Keeps error reports and usage statistics in line with the consent state
/// (AD-17): each is on only while its consent is on; loading, a read error,
/// no consent and signed out all turn both off.
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(consentCollection)
final consentCollectionProvider = ConsentCollectionProvider._();

/// Keeps error reports and usage statistics in line with the consent state
/// (AD-17): each is on only while its consent is on; loading, a read error,
/// no consent and signed out all turn both off.
///
/// Watched by the root widget, so it lives as long as the app.

final class ConsentCollectionProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Keeps error reports and usage statistics in line with the consent state
  /// (AD-17): each is on only while its consent is on; loading, a read error,
  /// no consent and signed out all turn both off.
  ///
  /// Watched by the root widget, so it lives as long as the app.
  ConsentCollectionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'consentCollectionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$consentCollectionHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return consentCollection(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$consentCollectionHash() => r'1fd028e18a9eb75b5dc4f0ab3b4e0222dc8a95da';

/// The clock the screens read "today" from, such as the current period on
/// Home. Tests override it.

@ProviderFor(appClock)
final appClockProvider = AppClockProvider._();

/// The clock the screens read "today" from, such as the current period on
/// Home. Tests override it.

final class AppClockProvider
    extends $FunctionalProvider<AppClock, AppClock, AppClock>
    with $Provider<AppClock> {
  /// The clock the screens read "today" from, such as the current period on
  /// Home. Tests override it.
  AppClockProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appClockProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appClockHash();

  @$internal
  @override
  $ProviderElement<AppClock> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppClock create(Ref ref) {
    return appClock(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppClock value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppClock>(value),
    );
  }
}

String _$appClockHash() => r'ced582bc972e12805fc501960538ebd07b14a4b6';

/// Today on the device's local calendar by the [appClockProvider], worked
/// out again right after each midnight, so the ranges of the book and the
/// reports that hold today follow the day while the app stays open.

@ProviderFor(appToday)
final appTodayProvider = AppTodayProvider._();

/// Today on the device's local calendar by the [appClockProvider], worked
/// out again right after each midnight, so the ranges of the book and the
/// reports that hold today follow the day while the app stays open.

final class AppTodayProvider
    extends $FunctionalProvider<CalendarDay, CalendarDay, CalendarDay>
    with $Provider<CalendarDay> {
  /// Today on the device's local calendar by the [appClockProvider], worked
  /// out again right after each midnight, so the ranges of the book and the
  /// reports that hold today follow the day while the app stays open.
  AppTodayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appTodayProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appTodayHash();

  @$internal
  @override
  $ProviderElement<CalendarDay> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CalendarDay create(Ref ref) {
    return appToday(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CalendarDay value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CalendarDay>(value),
    );
  }
}

String _$appTodayHash() => r'a402f20aa6468b11797be8459419e647c5f513a2';

/// Opens links in the external browser. Tests override it.

@ProviderFor(linkOpener)
final linkOpenerProvider = LinkOpenerProvider._();

/// Opens links in the external browser. Tests override it.

final class LinkOpenerProvider
    extends $FunctionalProvider<LinkOpener, LinkOpener, LinkOpener>
    with $Provider<LinkOpener> {
  /// Opens links in the external browser. Tests override it.
  LinkOpenerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'linkOpenerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$linkOpenerHash();

  @$internal
  @override
  $ProviderElement<LinkOpener> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LinkOpener create(Ref ref) {
    return linkOpener(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LinkOpener value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LinkOpener>(value),
    );
  }
}

String _$linkOpenerHash() => r'e8358ff92805f908122229c4df504db177853489';

/// The app's single [UserSettingsRepository]. Overridden in `bootstrap`
/// with the Firestore adapter.

@ProviderFor(userSettingsRepository)
final userSettingsRepositoryProvider = UserSettingsRepositoryProvider._();

/// The app's single [UserSettingsRepository]. Overridden in `bootstrap`
/// with the Firestore adapter.

final class UserSettingsRepositoryProvider
    extends
        $FunctionalProvider<
          UserSettingsRepository,
          UserSettingsRepository,
          UserSettingsRepository
        >
    with $Provider<UserSettingsRepository> {
  /// The app's single [UserSettingsRepository]. Overridden in `bootstrap`
  /// with the Firestore adapter.
  UserSettingsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'userSettingsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$userSettingsRepositoryHash();

  @$internal
  @override
  $ProviderElement<UserSettingsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  UserSettingsRepository create(Ref ref) {
    return userSettingsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(UserSettingsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<UserSettingsRepository>(value),
    );
  }
}

String _$userSettingsRepositoryHash() =>
    r'ddcdd0a9f4375c7b00828fea56ce0daf2cbc608c';

/// The signed-in user's [UserSettings]: `null` while nobody is signed in,
/// loading until the repository answers, then every change, including
/// changes made on another device.
///
/// Like the consent state, Firestore is read only after sign-in.

@ProviderFor(userSettings)
final userSettingsProvider = UserSettingsProvider._();

/// The signed-in user's [UserSettings]: `null` while nobody is signed in,
/// loading until the repository answers, then every change, including
/// changes made on another device.
///
/// Like the consent state, Firestore is read only after sign-in.

final class UserSettingsProvider
    extends
        $FunctionalProvider<
          AsyncValue<UserSettings?>,
          UserSettings?,
          Stream<UserSettings?>
        >
    with $FutureModifier<UserSettings?>, $StreamProvider<UserSettings?> {
  /// The signed-in user's [UserSettings]: `null` while nobody is signed in,
  /// loading until the repository answers, then every change, including
  /// changes made on another device.
  ///
  /// Like the consent state, Firestore is read only after sign-in.
  UserSettingsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'userSettingsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$userSettingsHash();

  @$internal
  @override
  $StreamProviderElement<UserSettings?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<UserSettings?> create(Ref ref) {
    return userSettings(ref);
  }
}

String _$userSettingsHash() => r'80653159b4d26b946d7b55ff6ec190ec0aca87b8';

/// The settings the app applies now: the signed-in user's, or
/// [UserSettings.defaults] (follow the device) while nobody is signed in,
/// while they load and when they cannot be read.

@ProviderFor(currentUserSettings)
final currentUserSettingsProvider = CurrentUserSettingsProvider._();

/// The settings the app applies now: the signed-in user's, or
/// [UserSettings.defaults] (follow the device) while nobody is signed in,
/// while they load and when they cannot be read.

final class CurrentUserSettingsProvider
    extends $FunctionalProvider<UserSettings, UserSettings, UserSettings>
    with $Provider<UserSettings> {
  /// The settings the app applies now: the signed-in user's, or
  /// [UserSettings.defaults] (follow the device) while nobody is signed in,
  /// while they load and when they cannot be read.
  CurrentUserSettingsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentUserSettingsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentUserSettingsHash();

  @$internal
  @override
  $ProviderElement<UserSettings> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  UserSettings create(Ref ref) {
    return currentUserSettings(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(UserSettings value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<UserSettings>(value),
    );
  }
}

String _$currentUserSettingsHash() =>
    r'64a9f854a25b11038dd98f6056021c3a2b0e229e';

/// Whether the user may use the paid colour themes.

@ProviderFor(themeEntitlement)
final themeEntitlementProvider = ThemeEntitlementProvider._();

/// Whether the user may use the paid colour themes.

final class ThemeEntitlementProvider
    extends
        $FunctionalProvider<
          ThemeEntitlement,
          ThemeEntitlement,
          ThemeEntitlement
        >
    with $Provider<ThemeEntitlement> {
  /// Whether the user may use the paid colour themes.
  ThemeEntitlementProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'themeEntitlementProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$themeEntitlementHash();

  @$internal
  @override
  $ProviderElement<ThemeEntitlement> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ThemeEntitlement create(Ref ref) {
    return themeEntitlement(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ThemeEntitlement value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ThemeEntitlement>(value),
    );
  }
}

String _$themeEntitlementHash() => r'9a7f741432489ad46071584fb80202ea943ee2ef';

/// Whether the paid colour themes are unlocked now: `false` until the
/// entitlement answers and when it fails.

@ProviderFor(paidThemesUnlocked)
final paidThemesUnlockedProvider = PaidThemesUnlockedProvider._();

/// Whether the paid colour themes are unlocked now: `false` until the
/// entitlement answers and when it fails.

final class PaidThemesUnlockedProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Whether the paid colour themes are unlocked now: `false` until the
  /// entitlement answers and when it fails.
  PaidThemesUnlockedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'paidThemesUnlockedProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$paidThemesUnlockedHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return paidThemesUnlocked(ref);
  }
}

String _$paidThemesUnlockedHash() =>
    r'ef40777842e17cd0845ec6321c00599447c87c48';

/// The device's language codes, in the user's order (`['vi']`, `['fr',
/// 'en']`), updated as soon as they change while the app is open.

@ProviderFor(DeviceLanguages)
final deviceLanguagesProvider = DeviceLanguagesProvider._();

/// The device's language codes, in the user's order (`['vi']`, `['fr',
/// 'en']`), updated as soon as they change while the app is open.
final class DeviceLanguagesProvider
    extends $NotifierProvider<DeviceLanguages, List<String>> {
  /// The device's language codes, in the user's order (`['vi']`, `['fr',
  /// 'en']`), updated as soon as they change while the app is open.
  DeviceLanguagesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deviceLanguagesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deviceLanguagesHash();

  @$internal
  @override
  DeviceLanguages create() => DeviceLanguages();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<String> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<String>>(value),
    );
  }
}

String _$deviceLanguagesHash() => r'2ec1f0ded0d9f5a6e12c449db6f0470bf87e559e';

/// The device's language codes, in the user's order (`['vi']`, `['fr',
/// 'en']`), updated as soon as they change while the app is open.

abstract class _$DeviceLanguages extends $Notifier<List<String>> {
  List<String> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<List<String>, List<String>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<List<String>, List<String>>,
              List<String>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The language the app is shown in: the user's choice when signed in and
/// read, otherwise the first device language the app has, otherwise
/// Vietnamese (FR-43).

@ProviderFor(appLanguage)
final appLanguageProvider = AppLanguageProvider._();

/// The language the app is shown in: the user's choice when signed in and
/// read, otherwise the first device language the app has, otherwise
/// Vietnamese (FR-43).

final class AppLanguageProvider
    extends $FunctionalProvider<AppLanguage, AppLanguage, AppLanguage>
    with $Provider<AppLanguage> {
  /// The language the app is shown in: the user's choice when signed in and
  /// read, otherwise the first device language the app has, otherwise
  /// Vietnamese (FR-43).
  AppLanguageProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appLanguageProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appLanguageHash();

  @$internal
  @override
  $ProviderElement<AppLanguage> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppLanguage create(Ref ref) {
    return appLanguage(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppLanguage value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppLanguage>(value),
    );
  }
}

String _$appLanguageHash() => r'5d4391e60f455b1a4ef15641ce4d1f27bd8ba9a9';

/// How category icons are coloured (`category_icon_style`, Story 4.21): the
/// signed-in user's choice, [CategoryIconStyle.byCategory] until they choose
/// or for a value this app does not know. Every `CategoryIcon` watches it, so
/// a change shows at once on every screen.

@ProviderFor(categoryIconStyle)
final categoryIconStyleProvider = CategoryIconStyleProvider._();

/// How category icons are coloured (`category_icon_style`, Story 4.21): the
/// signed-in user's choice, [CategoryIconStyle.byCategory] until they choose
/// or for a value this app does not know. Every `CategoryIcon` watches it, so
/// a change shows at once on every screen.

final class CategoryIconStyleProvider
    extends
        $FunctionalProvider<
          CategoryIconStyle,
          CategoryIconStyle,
          CategoryIconStyle
        >
    with $Provider<CategoryIconStyle> {
  /// How category icons are coloured (`category_icon_style`, Story 4.21): the
  /// signed-in user's choice, [CategoryIconStyle.byCategory] until they choose
  /// or for a value this app does not know. Every `CategoryIcon` watches it, so
  /// a change shows at once on every screen.
  CategoryIconStyleProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'categoryIconStyleProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$categoryIconStyleHash();

  @$internal
  @override
  $ProviderElement<CategoryIconStyle> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  CategoryIconStyle create(Ref ref) {
    return categoryIconStyle(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CategoryIconStyle value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CategoryIconStyle>(value),
    );
  }
}

String _$categoryIconStyleHash() => r'a0dfa914c44ee444f3a9d4f12602169b5c560589';

/// Keeps the language of the Firebase Auth emails (verification, password
/// reset) in line with the language the app is shown in.
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(authEmailLanguage)
final authEmailLanguageProvider = AuthEmailLanguageProvider._();

/// Keeps the language of the Firebase Auth emails (verification, password
/// reset) in line with the language the app is shown in.
///
/// Watched by the root widget, so it lives as long as the app.

final class AuthEmailLanguageProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Keeps the language of the Firebase Auth emails (verification, password
  /// reset) in line with the language the app is shown in.
  ///
  /// Watched by the root widget, so it lives as long as the app.
  AuthEmailLanguageProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authEmailLanguageProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authEmailLanguageHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return authEmailLanguage(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$authEmailLanguageHash() => r'6880bd0f8a39700187509beb004acf19523a3aac';

/// The app's single [PendingChangesRepository]: the outbox of the ledger
/// (AD-20), which `bootstrap` overrides it with; by default a
/// [MemoryPendingChangesRepository], where nothing waits. Tests override
/// it.

@ProviderFor(pendingChangesRepository)
final pendingChangesRepositoryProvider = PendingChangesRepositoryProvider._();

/// The app's single [PendingChangesRepository]: the outbox of the ledger
/// (AD-20), which `bootstrap` overrides it with; by default a
/// [MemoryPendingChangesRepository], where nothing waits. Tests override
/// it.

final class PendingChangesRepositoryProvider
    extends
        $FunctionalProvider<
          PendingChangesRepository,
          PendingChangesRepository,
          PendingChangesRepository
        >
    with $Provider<PendingChangesRepository> {
  /// The app's single [PendingChangesRepository]: the outbox of the ledger
  /// (AD-20), which `bootstrap` overrides it with; by default a
  /// [MemoryPendingChangesRepository], where nothing waits. Tests override
  /// it.
  PendingChangesRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingChangesRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingChangesRepositoryHash();

  @$internal
  @override
  $ProviderElement<PendingChangesRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PendingChangesRepository create(Ref ref) {
    return pendingChangesRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PendingChangesRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PendingChangesRepository>(value),
    );
  }
}

String _$pendingChangesRepositoryHash() =>
    r'82c73190e50806698493a655efc0c2ca6b1c1e2f';

/// The changes on this device that are not on the server yet, by household:
/// loading until the repository answers, then every change. Home shows the
/// count of the household open; the long-unsynced warning reads the age of
/// the oldest.

@ProviderFor(pendingChanges)
final pendingChangesProvider = PendingChangesProvider._();

/// The changes on this device that are not on the server yet, by household:
/// loading until the repository answers, then every change. Home shows the
/// count of the household open; the long-unsynced warning reads the age of
/// the oldest.

final class PendingChangesProvider
    extends
        $FunctionalProvider<
          AsyncValue<PendingChanges>,
          PendingChanges,
          Stream<PendingChanges>
        >
    with $FutureModifier<PendingChanges>, $StreamProvider<PendingChanges> {
  /// The changes on this device that are not on the server yet, by household:
  /// loading until the repository answers, then every change. Home shows the
  /// count of the household open; the long-unsynced warning reads the age of
  /// the oldest.
  PendingChangesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingChangesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingChangesHash();

  @$internal
  @override
  $StreamProviderElement<PendingChanges> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<PendingChanges> create(Ref ref) {
    return pendingChanges(ref);
  }
}

String _$pendingChangesHash() => r'fb3d6aad43b361df7dfd29461e2fc11d5be64849';

/// How many changes on this device, in every household, are not on the
/// server yet: loading until the repository answers, then every change.
/// Sign-out waits for 0; the sidebar footer shows it.

@ProviderFor(pendingChangeCount)
final pendingChangeCountProvider = PendingChangeCountProvider._();

/// How many changes on this device, in every household, are not on the
/// server yet: loading until the repository answers, then every change.
/// Sign-out waits for 0; the sidebar footer shows it.

final class PendingChangeCountProvider
    extends $FunctionalProvider<AsyncValue<int>, int, Stream<int>>
    with $FutureModifier<int>, $StreamProvider<int> {
  /// How many changes on this device, in every household, are not on the
  /// server yet: loading until the repository answers, then every change.
  /// Sign-out waits for 0; the sidebar footer shows it.
  PendingChangeCountProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingChangeCountProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingChangeCountHash();

  @$internal
  @override
  $StreamProviderElement<int> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<int> create(Ref ref) {
    return pendingChangeCount(ref);
  }
}

String _$pendingChangeCountHash() =>
    r'71efd18f66a799920ce0f611cdae70a0518db1ab';

/// The long-unsynced warning of Safari on an iPhone (AD-18): non-`null`
/// while the app runs in Safari on an iPhone (a tab or the Home Screen)
/// and the oldest change waiting is at least [staleSyncAfter] old by the
/// [appClockProvider]. It is worked out again right when the oldest change
/// crosses that age.

@ProviderFor(staleSyncWarning)
final staleSyncWarningProvider = StaleSyncWarningProvider._();

/// The long-unsynced warning of Safari on an iPhone (AD-18): non-`null`
/// while the app runs in Safari on an iPhone (a tab or the Home Screen)
/// and the oldest change waiting is at least [staleSyncAfter] old by the
/// [appClockProvider]. It is worked out again right when the oldest change
/// crosses that age.

final class StaleSyncWarningProvider
    extends
        $FunctionalProvider<
          StaleSyncWarning?,
          StaleSyncWarning?,
          StaleSyncWarning?
        >
    with $Provider<StaleSyncWarning?> {
  /// The long-unsynced warning of Safari on an iPhone (AD-18): non-`null`
  /// while the app runs in Safari on an iPhone (a tab or the Home Screen)
  /// and the oldest change waiting is at least [staleSyncAfter] old by the
  /// [appClockProvider]. It is worked out again right when the oldest change
  /// crosses that age.
  StaleSyncWarningProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'staleSyncWarningProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$staleSyncWarningHash();

  @$internal
  @override
  $ProviderElement<StaleSyncWarning?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  StaleSyncWarning? create(Ref ref) {
    return staleSyncWarning(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(StaleSyncWarning? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<StaleSyncWarning?>(value),
    );
  }
}

String _$staleSyncWarningHash() => r'c519d9c7db7b0b648bad899d8a70d4e6035d9dae';

/// The app's single [SyncIssuesRepository]: the outbox of the ledger
/// (AD-20, Story 3.12), the same instance as the
/// [pendingChangesRepositoryProvider], which `bootstrap` overrides it with;
/// by default a [MemorySyncIssuesRepository], where nothing was refused.
/// Tests override it.

@ProviderFor(syncIssuesRepository)
final syncIssuesRepositoryProvider = SyncIssuesRepositoryProvider._();

/// The app's single [SyncIssuesRepository]: the outbox of the ledger
/// (AD-20, Story 3.12), the same instance as the
/// [pendingChangesRepositoryProvider], which `bootstrap` overrides it with;
/// by default a [MemorySyncIssuesRepository], where nothing was refused.
/// Tests override it.

final class SyncIssuesRepositoryProvider
    extends
        $FunctionalProvider<
          SyncIssuesRepository,
          SyncIssuesRepository,
          SyncIssuesRepository
        >
    with $Provider<SyncIssuesRepository> {
  /// The app's single [SyncIssuesRepository]: the outbox of the ledger
  /// (AD-20, Story 3.12), the same instance as the
  /// [pendingChangesRepositoryProvider], which `bootstrap` overrides it with;
  /// by default a [MemorySyncIssuesRepository], where nothing was refused.
  /// Tests override it.
  SyncIssuesRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncIssuesRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncIssuesRepositoryHash();

  @$internal
  @override
  $ProviderElement<SyncIssuesRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SyncIssuesRepository create(Ref ref) {
    return syncIssuesRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncIssuesRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncIssuesRepository>(value),
    );
  }
}

String _$syncIssuesRepositoryHash() =>
    r'907a7064514a15b5c5b2455a57307154a195f631';

/// The refused batches and the receipts of this device, every household
/// together: loading until the repository answers, then every change.
/// S36 counts the refused batches of every household.

@ProviderFor(syncIssues)
final syncIssuesProvider = SyncIssuesProvider._();

/// The refused batches and the receipts of this device, every household
/// together: loading until the repository answers, then every change.
/// S36 counts the refused batches of every household.

final class SyncIssuesProvider
    extends
        $FunctionalProvider<
          AsyncValue<SyncIssues>,
          SyncIssues,
          Stream<SyncIssues>
        >
    with $FutureModifier<SyncIssues>, $StreamProvider<SyncIssues> {
  /// The refused batches and the receipts of this device, every household
  /// together: loading until the repository answers, then every change.
  /// S36 counts the refused batches of every household.
  SyncIssuesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncIssuesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncIssuesHash();

  @$internal
  @override
  $StreamProviderElement<SyncIssues> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<SyncIssues> create(Ref ref) {
    return syncIssues(ref);
  }
}

String _$syncIssuesHash() => r'b650b040ded89ca3a6517650c54dbea4c3cae4cc';

/// What the open household shows of its sync issues
/// ([sync_issues.syncReview]): the rows whose edit was not kept or was
/// refused, the batches to review, and "N thay đổi cần xem lại".
/// [SyncReview.none] while no household is open or the issues or the
/// ledger load.

@ProviderFor(syncReview)
final syncReviewProvider = SyncReviewProvider._();

/// What the open household shows of its sync issues
/// ([sync_issues.syncReview]): the rows whose edit was not kept or was
/// refused, the batches to review, and "N thay đổi cần xem lại".
/// [SyncReview.none] while no household is open or the issues or the
/// ledger load.

final class SyncReviewProvider
    extends $FunctionalProvider<SyncReview, SyncReview, SyncReview>
    with $Provider<SyncReview> {
  /// What the open household shows of its sync issues
  /// ([sync_issues.syncReview]): the rows whose edit was not kept or was
  /// refused, the batches to review, and "N thay đổi cần xem lại".
  /// [SyncReview.none] while no household is open or the issues or the
  /// ledger load.
  SyncReviewProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncReviewProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncReviewHash();

  @$internal
  @override
  $ProviderElement<SyncReview> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SyncReview create(Ref ref) {
    return syncReview(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncReview value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncReview>(value),
    );
  }
}

String _$syncReviewHash() => r'74ce190e4f4f93e6357efb1d593cd340cafd1bcd';

/// Runs [PendingChangesRepository.settle] while someone is signed in
/// (AD-20): once at start, when the household shown is known (when one is
/// open, after every channel of its [ledgerStoreProvider] had a snapshot
/// from the server, so a lost cache was noticed first), each time the
/// device is online again, and each time the app comes back to the
/// foreground (Story 3.12: a refused batch is told why, a batch refused for
/// a fast clock goes out once the clock is right).
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(outboxSettler)
final outboxSettlerProvider = OutboxSettlerProvider._();

/// Runs [PendingChangesRepository.settle] while someone is signed in
/// (AD-20): once at start, when the household shown is known (when one is
/// open, after every channel of its [ledgerStoreProvider] had a snapshot
/// from the server, so a lost cache was noticed first), each time the
/// device is online again, and each time the app comes back to the
/// foreground (Story 3.12: a refused batch is told why, a batch refused for
/// a fast clock goes out once the clock is right).
///
/// Watched by the root widget, so it lives as long as the app.

final class OutboxSettlerProvider extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Runs [PendingChangesRepository.settle] while someone is signed in
  /// (AD-20): once at start, when the household shown is known (when one is
  /// open, after every channel of its [ledgerStoreProvider] had a snapshot
  /// from the server, so a lost cache was noticed first), each time the
  /// device is online again, and each time the app comes back to the
  /// foreground (Story 3.12: a refused batch is told why, a batch refused for
  /// a fast clock goes out once the clock is right).
  ///
  /// Watched by the root widget, so it lives as long as the app.
  OutboxSettlerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'outboxSettlerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$outboxSettlerHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return outboxSettler(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$outboxSettlerHash() => r'af573d46cb1f9906374d7732f2645b6b1a4e6944';

/// The app's single [ConnectivityService]: [AlwaysOnlineConnectivityService]
/// unless `bootstrap` overrides it with the platform's (`connectivity_plus`).
/// Tests override it.

@ProviderFor(connectivityService)
final connectivityServiceProvider = ConnectivityServiceProvider._();

/// The app's single [ConnectivityService]: [AlwaysOnlineConnectivityService]
/// unless `bootstrap` overrides it with the platform's (`connectivity_plus`).
/// Tests override it.

final class ConnectivityServiceProvider
    extends
        $FunctionalProvider<
          ConnectivityService,
          ConnectivityService,
          ConnectivityService
        >
    with $Provider<ConnectivityService> {
  /// The app's single [ConnectivityService]: [AlwaysOnlineConnectivityService]
  /// unless `bootstrap` overrides it with the platform's (`connectivity_plus`).
  /// Tests override it.
  ConnectivityServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'connectivityServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$connectivityServiceHash();

  @$internal
  @override
  $ProviderElement<ConnectivityService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ConnectivityService create(Ref ref) {
    return connectivityService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConnectivityService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ConnectivityService>(value),
    );
  }
}

String _$connectivityServiceHash() =>
    r'3eff6dc1d83bc8c004c177da91ae4ba5a5462a6f';

/// Whether the device is online: loading until the [ConnectivityService]
/// answers (at once), then every change. The `offline-banner` and its
/// screen-reader announcement read it.

@ProviderFor(isOnline)
final isOnlineProvider = IsOnlineProvider._();

/// Whether the device is online: loading until the [ConnectivityService]
/// answers (at once), then every change. The `offline-banner` and its
/// screen-reader announcement read it.

final class IsOnlineProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Whether the device is online: loading until the [ConnectivityService]
  /// answers (at once), then every change. The `offline-banner` and its
  /// screen-reader announcement read it.
  IsOnlineProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'isOnlineProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$isOnlineHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return isOnline(ref);
  }
}

String _$isOnlineHash() => r'fb151ec6cde5743d7aec1adbc4dfe07635798e1e';

/// The app's single [LocalDataRepository], which removes the data kept on
/// the device at sign-out. Overridden in `bootstrap` with the Firestore
/// adapter.

@ProviderFor(localDataRepository)
final localDataRepositoryProvider = LocalDataRepositoryProvider._();

/// The app's single [LocalDataRepository], which removes the data kept on
/// the device at sign-out. Overridden in `bootstrap` with the Firestore
/// adapter.

final class LocalDataRepositoryProvider
    extends
        $FunctionalProvider<
          LocalDataRepository,
          LocalDataRepository,
          LocalDataRepository
        >
    with $Provider<LocalDataRepository> {
  /// The app's single [LocalDataRepository], which removes the data kept on
  /// the device at sign-out. Overridden in `bootstrap` with the Firestore
  /// adapter.
  LocalDataRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localDataRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localDataRepositoryHash();

  @$internal
  @override
  $ProviderElement<LocalDataRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  LocalDataRepository create(Ref ref) {
    return localDataRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LocalDataRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LocalDataRepository>(value),
    );
  }
}

String _$localDataRepositoryHash() =>
    r'dd66db3270bd80c7f11da7cebf28f3587f66c99c';

/// The app's single [PushService] (Story 12.3): removes this browser's Web
/// Push token, from the reminder settings of this device and from the
/// browser. Nothing to remove where the reminder is not Web Push.

@ProviderFor(pushService)
final pushServiceProvider = PushServiceProvider._();

/// The app's single [PushService] (Story 12.3): removes this browser's Web
/// Push token, from the reminder settings of this device and from the
/// browser. Nothing to remove where the reminder is not Web Push.

final class PushServiceProvider
    extends $FunctionalProvider<PushService, PushService, PushService>
    with $Provider<PushService> {
  /// The app's single [PushService] (Story 12.3): removes this browser's Web
  /// Push token, from the reminder settings of this device and from the
  /// browser. Nothing to remove where the reminder is not Web Push.
  PushServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pushServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pushServiceHash();

  @$internal
  @override
  $ProviderElement<PushService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PushService create(Ref ref) {
    return pushService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PushService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PushService>(value),
    );
  }
}

String _$pushServiceHash() => r'e46307a8ce7b1c8c7fab7c9a64edb00166355077';

/// Reloads the web page after sign-out, so a terminated Firestore web
/// instance is never used again. Tests override it.

@ProviderFor(pageReloader)
final pageReloaderProvider = PageReloaderProvider._();

/// Reloads the web page after sign-out, so a terminated Firestore web
/// instance is never used again. Tests override it.

final class PageReloaderProvider
    extends $FunctionalProvider<PageReloader, PageReloader, PageReloader>
    with $Provider<PageReloader> {
  /// Reloads the web page after sign-out, so a terminated Firestore web
  /// instance is never used again. Tests override it.
  PageReloaderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pageReloaderProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pageReloaderHash();

  @$internal
  @override
  $ProviderElement<PageReloader> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PageReloader create(Ref ref) {
    return pageReloader(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PageReloader value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PageReloader>(value),
    );
  }
}

String _$pageReloaderHash() => r'39dab054adc997acfe7241d60e9d1148356a8ea2';

/// Restarts the app, for clearing the Firestore cache once a membership
/// ended (AD-15). `AppRestartScope` overrides it around the app's
/// `ProviderScope`; without that scope (tests) it only runs `whileStopped`.

@ProviderFor(appRestarter)
final appRestarterProvider = AppRestarterProvider._();

/// Restarts the app, for clearing the Firestore cache once a membership
/// ended (AD-15). `AppRestartScope` overrides it around the app's
/// `ProviderScope`; without that scope (tests) it only runs `whileStopped`.

final class AppRestarterProvider
    extends $FunctionalProvider<AppRestarter, AppRestarter, AppRestarter>
    with $Provider<AppRestarter> {
  /// Restarts the app, for clearing the Firestore cache once a membership
  /// ended (AD-15). `AppRestartScope` overrides it around the app's
  /// `ProviderScope`; without that scope (tests) it only runs `whileStopped`.
  AppRestarterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appRestarterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appRestarterHash();

  @$internal
  @override
  $ProviderElement<AppRestarter> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppRestarter create(Ref ref) {
    return appRestarter(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppRestarter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppRestarter>(value),
    );
  }
}

String _$appRestarterHash() => r'77e61a958ac791552c8064b03cbe88d2d9ba0ca4';

/// The app's single [HomeScreenHintService], which tells whether S5 ("Thêm
/// vào màn hình chính") should show. [NoHomeScreenHintService] (never) by
/// default; overridden in `bootstrap` with the browser's on web. Tests
/// override it.

@ProviderFor(homeScreenHintService)
final homeScreenHintServiceProvider = HomeScreenHintServiceProvider._();

/// The app's single [HomeScreenHintService], which tells whether S5 ("Thêm
/// vào màn hình chính") should show. [NoHomeScreenHintService] (never) by
/// default; overridden in `bootstrap` with the browser's on web. Tests
/// override it.

final class HomeScreenHintServiceProvider
    extends
        $FunctionalProvider<
          HomeScreenHintService,
          HomeScreenHintService,
          HomeScreenHintService
        >
    with $Provider<HomeScreenHintService> {
  /// The app's single [HomeScreenHintService], which tells whether S5 ("Thêm
  /// vào màn hình chính") should show. [NoHomeScreenHintService] (never) by
  /// default; overridden in `bootstrap` with the browser's on web. Tests
  /// override it.
  HomeScreenHintServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'homeScreenHintServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$homeScreenHintServiceHash();

  @$internal
  @override
  $ProviderElement<HomeScreenHintService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HomeScreenHintService create(Ref ref) {
    return homeScreenHintService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HomeScreenHintService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HomeScreenHintService>(value),
    );
  }
}

String _$homeScreenHintServiceHash() =>
    r'7f92b6d18bb1c003dd2d29b05982f9dafb16f631';

/// Where the device keeps the app lock (FR-2, Story 12.1): in memory by
/// default; `bootstrap` overrides it with `shared_preferences`. Tests
/// override it.

@ProviderFor(appLockRepository)
final appLockRepositoryProvider = AppLockRepositoryProvider._();

/// Where the device keeps the app lock (FR-2, Story 12.1): in memory by
/// default; `bootstrap` overrides it with `shared_preferences`. Tests
/// override it.

final class AppLockRepositoryProvider
    extends
        $FunctionalProvider<
          AppLockRepository,
          AppLockRepository,
          AppLockRepository
        >
    with $Provider<AppLockRepository> {
  /// Where the device keeps the app lock (FR-2, Story 12.1): in memory by
  /// default; `bootstrap` overrides it with `shared_preferences`. Tests
  /// override it.
  AppLockRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appLockRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appLockRepositoryHash();

  @$internal
  @override
  $ProviderElement<AppLockRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AppLockRepository create(Ref ref) {
    return appLockRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppLockRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppLockRepository>(value),
    );
  }
}

String _$appLockRepositoryHash() => r'5be96c98cf8f227bfb36b884d92df4d773367284';

/// The app lock read from the device before the app runs, so the first frame
/// is already covered: `null` (no lock) by default; `bootstrap` overrides it.

@ProviderFor(initialAppLock)
final initialAppLockProvider = InitialAppLockProvider._();

/// The app lock read from the device before the app runs, so the first frame
/// is already covered: `null` (no lock) by default; `bootstrap` overrides it.

final class InitialAppLockProvider
    extends $FunctionalProvider<AppLockConfig?, AppLockConfig?, AppLockConfig?>
    with $Provider<AppLockConfig?> {
  /// The app lock read from the device before the app runs, so the first frame
  /// is already covered: `null` (no lock) by default; `bootstrap` overrides it.
  InitialAppLockProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'initialAppLockProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$initialAppLockHash();

  @$internal
  @override
  $ProviderElement<AppLockConfig?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppLockConfig? create(Ref ref) {
    return initialAppLock(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppLockConfig? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppLockConfig?>(value),
    );
  }
}

String _$initialAppLockHash() => r'f53d35e1f699314acc9420c3b9ba6b856c6ece69';

/// The device's biometrics, for the app lock: none by default; `bootstrap`
/// overrides it. Tests override it.

@ProviderFor(biometricAuthenticator)
final biometricAuthenticatorProvider = BiometricAuthenticatorProvider._();

/// The device's biometrics, for the app lock: none by default; `bootstrap`
/// overrides it. Tests override it.

final class BiometricAuthenticatorProvider
    extends
        $FunctionalProvider<
          BiometricAuthenticator,
          BiometricAuthenticator,
          BiometricAuthenticator
        >
    with $Provider<BiometricAuthenticator> {
  /// The device's biometrics, for the app lock: none by default; `bootstrap`
  /// overrides it. Tests override it.
  BiometricAuthenticatorProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'biometricAuthenticatorProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$biometricAuthenticatorHash();

  @$internal
  @override
  $ProviderElement<BiometricAuthenticator> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  BiometricAuthenticator create(Ref ref) {
    return biometricAuthenticator(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BiometricAuthenticator value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BiometricAuthenticator>(value),
    );
  }
}

String _$biometricAuthenticatorHash() =>
    r'51086b5845ccb4afb0f495e45026ee4f5703f4b7';

/// The Android window protection of the app lock (`FLAG_SECURE`): none by
/// default; `bootstrap` overrides it on Android. Tests override it.

@ProviderFor(secureWindow)
final secureWindowProvider = SecureWindowProvider._();

/// The Android window protection of the app lock (`FLAG_SECURE`): none by
/// default; `bootstrap` overrides it on Android. Tests override it.

final class SecureWindowProvider
    extends $FunctionalProvider<SecureWindow, SecureWindow, SecureWindow>
    with $Provider<SecureWindow> {
  /// The Android window protection of the app lock (`FLAG_SECURE`): none by
  /// default; `bootstrap` overrides it on Android. Tests override it.
  SecureWindowProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'secureWindowProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$secureWindowHash();

  @$internal
  @override
  $ProviderElement<SecureWindow> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SecureWindow create(Ref ref) {
    return secureWindow(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SecureWindow value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SecureWindow>(value),
    );
  }
}

String _$secureWindowHash() => r'afe9619138db460282fff647d726ac0100ffc249';

/// The daily reminder of this device (Story 12.2): no local reminders by
/// default (web, tests); `bootstrap` overrides it on Android. Tests override
/// it.

@ProviderFor(reminderScheduler)
final reminderSchedulerProvider = ReminderSchedulerProvider._();

/// The daily reminder of this device (Story 12.2): no local reminders by
/// default (web, tests); `bootstrap` overrides it on Android. Tests override
/// it.

final class ReminderSchedulerProvider
    extends
        $FunctionalProvider<
          ReminderScheduler,
          ReminderScheduler,
          ReminderScheduler
        >
    with $Provider<ReminderScheduler> {
  /// The daily reminder of this device (Story 12.2): no local reminders by
  /// default (web, tests); `bootstrap` overrides it on Android. Tests override
  /// it.
  ReminderSchedulerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reminderSchedulerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reminderSchedulerHash();

  @$internal
  @override
  $ProviderElement<ReminderScheduler> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ReminderScheduler create(Ref ref) {
    return reminderScheduler(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReminderScheduler value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReminderScheduler>(value),
    );
  }
}

String _$reminderSchedulerHash() => r'e3bd465499422fc6052ac7452396bae30201642e';

/// The surface outside the app that starts a quick record, the Android widget
/// (Story 12.4): none by default; `bootstrap` overrides it on Android. Tests
/// override it.

@ProviderFor(quickRecordSurface)
final quickRecordSurfaceProvider = QuickRecordSurfaceProvider._();

/// The surface outside the app that starts a quick record, the Android widget
/// (Story 12.4): none by default; `bootstrap` overrides it on Android. Tests
/// override it.

final class QuickRecordSurfaceProvider
    extends
        $FunctionalProvider<
          QuickRecordSurface,
          QuickRecordSurface,
          QuickRecordSurface
        >
    with $Provider<QuickRecordSurface> {
  /// The surface outside the app that starts a quick record, the Android widget
  /// (Story 12.4): none by default; `bootstrap` overrides it on Android. Tests
  /// override it.
  QuickRecordSurfaceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quickRecordSurfaceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quickRecordSurfaceHash();

  @$internal
  @override
  $ProviderElement<QuickRecordSurface> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  QuickRecordSurface create(Ref ref) {
    return quickRecordSurface(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(QuickRecordSurface value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<QuickRecordSurface>(value),
    );
  }
}

String _$quickRecordSurfaceHash() =>
    r'247aa0d1b77b92799af89897b9666d0975bd1489';

/// The shortcuts of the app icon (Story 12.8): none by default; `bootstrap`
/// overrides it on Android. Tests override it.

@ProviderFor(appShortcuts)
final appShortcutsProvider = AppShortcutsProvider._();

/// The shortcuts of the app icon (Story 12.8): none by default; `bootstrap`
/// overrides it on Android. Tests override it.

final class AppShortcutsProvider
    extends $FunctionalProvider<AppShortcuts, AppShortcuts, AppShortcuts>
    with $Provider<AppShortcuts> {
  /// The shortcuts of the app icon (Story 12.8): none by default; `bootstrap`
  /// overrides it on Android. Tests override it.
  AppShortcutsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appShortcutsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appShortcutsHash();

  @$internal
  @override
  $ProviderElement<AppShortcuts> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppShortcuts create(Ref ref) {
    return appShortcuts(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppShortcuts value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppShortcuts>(value),
    );
  }
}

String _$appShortcutsHash() => r'8959a5d3a876dc1eea3fbe37503e508b43840f98';

/// The ongoing quick-record notification (Story 12.6): none by default;
/// `bootstrap` overrides it on Android. Tests override it.

@ProviderFor(quickNotification)
final quickNotificationProvider = QuickNotificationProvider._();

/// The ongoing quick-record notification (Story 12.6): none by default;
/// `bootstrap` overrides it on Android. Tests override it.

final class QuickNotificationProvider
    extends
        $FunctionalProvider<
          QuickNotification,
          QuickNotification,
          QuickNotification
        >
    with $Provider<QuickNotification> {
  /// The ongoing quick-record notification (Story 12.6): none by default;
  /// `bootstrap` overrides it on Android. Tests override it.
  QuickNotificationProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quickNotificationProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quickNotificationHash();

  @$internal
  @override
  $ProviderElement<QuickNotification> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  QuickNotification create(Ref ref) {
    return quickNotification(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(QuickNotification value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<QuickNotification>(value),
    );
  }
}

String _$quickNotificationHash() => r'f304bdac5efa865f64aac1ba38154d44658ae18c';

/// Where the reminder of this user on this device is kept
/// (`users/{uid}/devices/{deviceId}`): in memory by default; `bootstrap`
/// overrides it with the Firestore adapter. Tests override it.

@ProviderFor(reminderSettingsRepository)
final reminderSettingsRepositoryProvider =
    ReminderSettingsRepositoryProvider._();

/// Where the reminder of this user on this device is kept
/// (`users/{uid}/devices/{deviceId}`): in memory by default; `bootstrap`
/// overrides it with the Firestore adapter. Tests override it.

final class ReminderSettingsRepositoryProvider
    extends
        $FunctionalProvider<
          ReminderSettingsRepository,
          ReminderSettingsRepository,
          ReminderSettingsRepository
        >
    with $Provider<ReminderSettingsRepository> {
  /// Where the reminder of this user on this device is kept
  /// (`users/{uid}/devices/{deviceId}`): in memory by default; `bootstrap`
  /// overrides it with the Firestore adapter. Tests override it.
  ReminderSettingsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reminderSettingsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reminderSettingsRepositoryHash();

  @$internal
  @override
  $ProviderElement<ReminderSettingsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ReminderSettingsRepository create(Ref ref) {
    return reminderSettingsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReminderSettingsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReminderSettingsRepository>(value),
    );
  }
}

String _$reminderSettingsRepositoryHash() =>
    r'f76cb02d3c2787953e77b186ee2f7a552d8867f7';

/// Where this device keeps its ID (a UUID v7): a fixed one by default;
/// `bootstrap` overrides it with `shared_preferences`. Tests override it.

@ProviderFor(deviceIdStore)
final deviceIdStoreProvider = DeviceIdStoreProvider._();

/// Where this device keeps its ID (a UUID v7): a fixed one by default;
/// `bootstrap` overrides it with `shared_preferences`. Tests override it.

final class DeviceIdStoreProvider
    extends $FunctionalProvider<DeviceIdStore, DeviceIdStore, DeviceIdStore>
    with $Provider<DeviceIdStore> {
  /// Where this device keeps its ID (a UUID v7): a fixed one by default;
  /// `bootstrap` overrides it with `shared_preferences`. Tests override it.
  DeviceIdStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deviceIdStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deviceIdStoreHash();

  @$internal
  @override
  $ProviderElement<DeviceIdStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DeviceIdStore create(Ref ref) {
    return deviceIdStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DeviceIdStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DeviceIdStore>(value),
    );
  }
}

String _$deviceIdStoreHash() => r'dbbe89353f18c81fc6bbb19ad0204d486f30c4a9';

/// The app's single [FeatureFlags]: [BundledFeatureFlags] (the bundled
/// defaults) unless `bootstrap` overrides it with Remote Config. Tests
/// override it.

@ProviderFor(featureFlags)
final featureFlagsProvider = FeatureFlagsProvider._();

/// The app's single [FeatureFlags]: [BundledFeatureFlags] (the bundled
/// defaults) unless `bootstrap` overrides it with Remote Config. Tests
/// override it.

final class FeatureFlagsProvider
    extends $FunctionalProvider<FeatureFlags, FeatureFlags, FeatureFlags>
    with $Provider<FeatureFlags> {
  /// The app's single [FeatureFlags]: [BundledFeatureFlags] (the bundled
  /// defaults) unless `bootstrap` overrides it with Remote Config. Tests
  /// override it.
  FeatureFlagsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'featureFlagsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$featureFlagsHash();

  @$internal
  @override
  $ProviderElement<FeatureFlags> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FeatureFlags create(Ref ref) {
    return featureFlags(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FeatureFlags value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FeatureFlags>(value),
    );
  }
}

String _$featureFlagsHash() => r'4526a58f1972f66ea63a4c80c8721501b8a35d44';

/// The Remote Config values: loading until [FeatureFlags] answers (at once),
/// then every change.

@ProviderFor(featureFlagValues)
final featureFlagValuesProvider = FeatureFlagValuesProvider._();

/// The Remote Config values: loading until [FeatureFlags] answers (at once),
/// then every change.

final class FeatureFlagValuesProvider
    extends
        $FunctionalProvider<
          AsyncValue<FeatureFlagValues>,
          FeatureFlagValues,
          Stream<FeatureFlagValues>
        >
    with
        $FutureModifier<FeatureFlagValues>,
        $StreamProvider<FeatureFlagValues> {
  /// The Remote Config values: loading until [FeatureFlags] answers (at once),
  /// then every change.
  FeatureFlagValuesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'featureFlagValuesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$featureFlagValuesHash();

  @$internal
  @override
  $StreamProviderElement<FeatureFlagValues> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<FeatureFlagValues> create(Ref ref) {
    return featureFlagValues(ref);
  }
}

String _$featureFlagValuesHash() => r'b15c44ea2c7cd75daadb9fa86ad52309142d43e2';

/// The Remote Config values the app applies now: the latest, or
/// [FeatureFlagValues.defaults] while they load and if they fail.

@ProviderFor(currentFeatureFlags)
final currentFeatureFlagsProvider = CurrentFeatureFlagsProvider._();

/// The Remote Config values the app applies now: the latest, or
/// [FeatureFlagValues.defaults] while they load and if they fail.

final class CurrentFeatureFlagsProvider
    extends
        $FunctionalProvider<
          FeatureFlagValues,
          FeatureFlagValues,
          FeatureFlagValues
        >
    with $Provider<FeatureFlagValues> {
  /// The Remote Config values the app applies now: the latest, or
  /// [FeatureFlagValues.defaults] while they load and if they fail.
  CurrentFeatureFlagsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentFeatureFlagsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentFeatureFlagsHash();

  @$internal
  @override
  $ProviderElement<FeatureFlagValues> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  FeatureFlagValues create(Ref ref) {
    return currentFeatureFlags(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FeatureFlagValues value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FeatureFlagValues>(value),
    );
  }
}

String _$currentFeatureFlagsHash() =>
    r'86518d92d31f08192dcb33d66e272a6ad31f76f3';

/// The version of the running build ([appVersion]). Tests override it.

@ProviderFor(runningAppVersion)
final runningAppVersionProvider = RunningAppVersionProvider._();

/// The version of the running build ([appVersion]). Tests override it.

final class RunningAppVersionProvider
    extends $FunctionalProvider<AppVersion, AppVersion, AppVersion>
    with $Provider<AppVersion> {
  /// The version of the running build ([appVersion]). Tests override it.
  RunningAppVersionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'runningAppVersionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$runningAppVersionHash();

  @$internal
  @override
  $ProviderElement<AppVersion> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppVersion create(Ref ref) {
    return runningAppVersion(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppVersion value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppVersion>(value),
    );
  }
}

String _$runningAppVersionHash() => r'f9fc64126f23f39c633cbc1c558e60e0f981c56a';

/// Whether this build is below `min_app_version`, so S7 replaces the whole
/// app. Never while the values load or fail (fail open).

@ProviderFor(updateRequired)
final updateRequiredProvider = UpdateRequiredProvider._();

/// Whether this build is below `min_app_version`, so S7 replaces the whole
/// app. Never while the values load or fail (fail open).

final class UpdateRequiredProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether this build is below `min_app_version`, so S7 replaces the whole
  /// app. Never while the values load or fail (fail open).
  UpdateRequiredProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'updateRequiredProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$updateRequiredHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return updateRequired(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$updateRequiredHash() => r'c6d625c5759abf7639fecfad2596cbb06260d223';

/// What the S7 button does: on Android, opens the app's Google Play page
/// ([playStoreListing] of the flavor) through [linkOpenerProvider]; on web,
/// reloads the page into the newest build ([updateWebApp]). Tests override
/// it.

@ProviderFor(appUpdateLauncher)
final appUpdateLauncherProvider = AppUpdateLauncherProvider._();

/// What the S7 button does: on Android, opens the app's Google Play page
/// ([playStoreListing] of the flavor) through [linkOpenerProvider]; on web,
/// reloads the page into the newest build ([updateWebApp]). Tests override
/// it.

final class AppUpdateLauncherProvider
    extends
        $FunctionalProvider<
          AppUpdateLauncher,
          AppUpdateLauncher,
          AppUpdateLauncher
        >
    with $Provider<AppUpdateLauncher> {
  /// What the S7 button does: on Android, opens the app's Google Play page
  /// ([playStoreListing] of the flavor) through [linkOpenerProvider]; on web,
  /// reloads the page into the newest build ([updateWebApp]). Tests override
  /// it.
  AppUpdateLauncherProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appUpdateLauncherProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appUpdateLauncherHash();

  @$internal
  @override
  $ProviderElement<AppUpdateLauncher> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AppUpdateLauncher create(Ref ref) {
    return appUpdateLauncher(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppUpdateLauncher value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppUpdateLauncher>(value),
    );
  }
}

String _$appUpdateLauncherHash() => r'4501cb59216b7c7d2580881c332baa9bd8fce3dd';

/// The ledger's data adapter (AD-14). `null` by default, so no ledger is
/// read; `bootstrap` overrides it with the Firestore adapter (its sync marks
/// shared with the [localDataRepositoryProvider]), tests with the memory
/// one.

@ProviderFor(ledgerBackend)
final ledgerBackendProvider = LedgerBackendProvider._();

/// The ledger's data adapter (AD-14). `null` by default, so no ledger is
/// read; `bootstrap` overrides it with the Firestore adapter (its sync marks
/// shared with the [localDataRepositoryProvider]), tests with the memory
/// one.

final class LedgerBackendProvider
    extends $FunctionalProvider<LedgerBackend?, LedgerBackend?, LedgerBackend?>
    with $Provider<LedgerBackend?> {
  /// The ledger's data adapter (AD-14). `null` by default, so no ledger is
  /// read; `bootstrap` overrides it with the Firestore adapter (its sync marks
  /// shared with the [localDataRepositoryProvider]), tests with the memory
  /// one.
  LedgerBackendProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ledgerBackendProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ledgerBackendHash();

  @$internal
  @override
  $ProviderElement<LedgerBackend?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LedgerBackend? create(Ref ref) {
    return ledgerBackend(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LedgerBackend? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LedgerBackend?>(value),
    );
  }
}

String _$ledgerBackendHash() => r'921f659a1fa3bb036b98ef38cd7055ee50b57698';

/// The lock that keeps a background task from running twice at once on this
/// device (AD-21). [InProcessDeviceLock] by default; `bootstrap` overrides
/// it with the platform's (Web Locks on web).

@ProviderFor(deviceLock)
final deviceLockProvider = DeviceLockProvider._();

/// The lock that keeps a background task from running twice at once on this
/// device (AD-21). [InProcessDeviceLock] by default; `bootstrap` overrides
/// it with the platform's (Web Locks on web).

final class DeviceLockProvider
    extends $FunctionalProvider<DeviceLock, DeviceLock, DeviceLock>
    with $Provider<DeviceLock> {
  /// The lock that keeps a background task from running twice at once on this
  /// device (AD-21). [InProcessDeviceLock] by default; `bootstrap` overrides
  /// it with the platform's (Web Locks on web).
  DeviceLockProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deviceLockProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deviceLockHash();

  @$internal
  @override
  $ProviderElement<DeviceLock> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DeviceLock create(Ref ref) {
    return deviceLock(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DeviceLock value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DeviceLock>(value),
    );
  }
}

String _$deviceLockHash() => r'fefe00cf42c0f3393956f3a22369aaeabe2d0287';

/// Whose ledger is open: the signed-in user, the household the app shows
/// ([currentHouseholdIdProvider]) and their `active` membership in it;
/// `null` while any of them is missing or loading.

@ProviderFor(ledgerScope)
final ledgerScopeProvider = LedgerScopeProvider._();

/// Whose ledger is open: the signed-in user, the household the app shows
/// ([currentHouseholdIdProvider]) and their `active` membership in it;
/// `null` while any of them is missing or loading.

final class LedgerScopeProvider
    extends $FunctionalProvider<LedgerScope?, LedgerScope?, LedgerScope?>
    with $Provider<LedgerScope?> {
  /// Whose ledger is open: the signed-in user, the household the app shows
  /// ([currentHouseholdIdProvider]) and their `active` membership in it;
  /// `null` while any of them is missing or loading.
  LedgerScopeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ledgerScopeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ledgerScopeHash();

  @$internal
  @override
  $ProviderElement<LedgerScope?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LedgerScope? create(Ref ref) {
    return ledgerScope(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LedgerScope? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LedgerScope?>(value),
    );
  }
}

String _$ledgerScopeHash() => r'8ca35b5061dd78314171e38980e3d3b85e98462c';

/// The single [LedgerStore] of the open household (AD-2): `null` without a
/// [ledgerBackendProvider] or a [ledgerScopeProvider]. A new scope (another
/// household, user or membership, or sign-out) disposes the old store, which
/// closes every listener and timer of its sync.
///
/// Watched by the root widget, so the sync runs while a household is open.

@ProviderFor(ledgerStore)
final ledgerStoreProvider = LedgerStoreProvider._();

/// The single [LedgerStore] of the open household (AD-2): `null` without a
/// [ledgerBackendProvider] or a [ledgerScopeProvider]. A new scope (another
/// household, user or membership, or sign-out) disposes the old store, which
/// closes every listener and timer of its sync.
///
/// Watched by the root widget, so the sync runs while a household is open.

final class LedgerStoreProvider
    extends $FunctionalProvider<LedgerStore?, LedgerStore?, LedgerStore?>
    with $Provider<LedgerStore?> {
  /// The single [LedgerStore] of the open household (AD-2): `null` without a
  /// [ledgerBackendProvider] or a [ledgerScopeProvider]. A new scope (another
  /// household, user or membership, or sign-out) disposes the old store, which
  /// closes every listener and timer of its sync.
  ///
  /// Watched by the root widget, so the sync runs while a household is open.
  LedgerStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ledgerStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ledgerStoreHash();

  @$internal
  @override
  $ProviderElement<LedgerStore?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LedgerStore? create(Ref ref) {
    return ledgerStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LedgerStore? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LedgerStore?>(value),
    );
  }
}

String _$ledgerStoreHash() => r'b4ff9c37bc0f8902d37aed31359e122cd935e72e';

/// The ledger of the open household: `null` while there is no
/// [ledgerStoreProvider], then the store's state and every change.

@ProviderFor(ledgerState)
final ledgerStateProvider = LedgerStateProvider._();

/// The ledger of the open household: `null` while there is no
/// [ledgerStoreProvider], then the store's state and every change.

final class LedgerStateProvider
    extends
        $FunctionalProvider<
          AsyncValue<LedgerState?>,
          LedgerState?,
          Stream<LedgerState?>
        >
    with $FutureModifier<LedgerState?>, $StreamProvider<LedgerState?> {
  /// The ledger of the open household: `null` while there is no
  /// [ledgerStoreProvider], then the store's state and every change.
  LedgerStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ledgerStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ledgerStateHash();

  @$internal
  @override
  $StreamProviderElement<LedgerState?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<LedgerState?> create(Ref ref) {
    return ledgerState(ref);
  }
}

String _$ledgerStateHash() => r'6f83d4319272f812be8e471769598b96dc86f899';

/// The [LedgerWriter] use cases write the open household's ledger through:
/// the backend's writer behind an [OptimisticLedgerWriter], so each batch
/// shows in the [ledgerStoreProvider] at once, and finding accounts
/// (deleted ones too) in that store. `null` while there is no store.

@ProviderFor(ledgerWriter)
final ledgerWriterProvider = LedgerWriterProvider._();

/// The [LedgerWriter] use cases write the open household's ledger through:
/// the backend's writer behind an [OptimisticLedgerWriter], so each batch
/// shows in the [ledgerStoreProvider] at once, and finding accounts
/// (deleted ones too) in that store. `null` while there is no store.

final class LedgerWriterProvider
    extends $FunctionalProvider<LedgerWriter?, LedgerWriter?, LedgerWriter?>
    with $Provider<LedgerWriter?> {
  /// The [LedgerWriter] use cases write the open household's ledger through:
  /// the backend's writer behind an [OptimisticLedgerWriter], so each batch
  /// shows in the [ledgerStoreProvider] at once, and finding accounts
  /// (deleted ones too) in that store. `null` while there is no store.
  LedgerWriterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ledgerWriterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ledgerWriterHash();

  @$internal
  @override
  $ProviderElement<LedgerWriter?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LedgerWriter? create(Ref ref) {
    return ledgerWriter(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LedgerWriter? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LedgerWriter?>(value),
    );
  }
}

String _$ledgerWriterHash() => r'6432151b6fd9dd53b2918d121be59ad1bc9bc20f';

/// Publishes whether the member of the open [ledgerScopeProvider] takes
/// transfers into their private funds (Story 6.1). `null` by default, so
/// nothing is published; `bootstrap` overrides it with the Firestore
/// adapter bound to the scope, tests with a fake.

@ProviderFor(privateReceivingPublisher)
final privateReceivingPublisherProvider = PrivateReceivingPublisherProvider._();

/// Publishes whether the member of the open [ledgerScopeProvider] takes
/// transfers into their private funds (Story 6.1). `null` by default, so
/// nothing is published; `bootstrap` overrides it with the Firestore
/// adapter bound to the scope, tests with a fake.

final class PrivateReceivingPublisherProvider
    extends
        $FunctionalProvider<
          PrivateReceivingPublisher?,
          PrivateReceivingPublisher?,
          PrivateReceivingPublisher?
        >
    with $Provider<PrivateReceivingPublisher?> {
  /// Publishes whether the member of the open [ledgerScopeProvider] takes
  /// transfers into their private funds (Story 6.1). `null` by default, so
  /// nothing is published; `bootstrap` overrides it with the Firestore
  /// adapter bound to the scope, tests with a fake.
  PrivateReceivingPublisherProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'privateReceivingPublisherProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$privateReceivingPublisherHash();

  @$internal
  @override
  $ProviderElement<PrivateReceivingPublisher?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PrivateReceivingPublisher? create(Ref ref) {
    return privateReceivingPublisher(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PrivateReceivingPublisher? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PrivateReceivingPublisher?>(value),
    );
  }
}

String _$privateReceivingPublisherHash() =>
    r'6d4d2e9c6993cccdeb15f10640f3d8e903075dd5';

/// The account use cases (Story 3.4) on the [ledgerWriterProvider], with the
/// membership of the [ledgerScopeProvider] and the
/// [privateReceivingPublisherProvider] for private funds (Story 6.1): `null`
/// while there is no writer.

@ProviderFor(accountUseCases)
final accountUseCasesProvider = AccountUseCasesProvider._();

/// The account use cases (Story 3.4) on the [ledgerWriterProvider], with the
/// membership of the [ledgerScopeProvider] and the
/// [privateReceivingPublisherProvider] for private funds (Story 6.1): `null`
/// while there is no writer.

final class AccountUseCasesProvider
    extends
        $FunctionalProvider<
          AccountUseCases?,
          AccountUseCases?,
          AccountUseCases?
        >
    with $Provider<AccountUseCases?> {
  /// The account use cases (Story 3.4) on the [ledgerWriterProvider], with the
  /// membership of the [ledgerScopeProvider] and the
  /// [privateReceivingPublisherProvider] for private funds (Story 6.1): `null`
  /// while there is no writer.
  AccountUseCasesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountUseCasesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountUseCasesHash();

  @$internal
  @override
  $ProviderElement<AccountUseCases?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AccountUseCases? create(Ref ref) {
    return accountUseCases(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountUseCases? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountUseCases?>(value),
    );
  }
}

String _$accountUseCasesHash() => r'e26521af0e807c808568ac691cb782b42a599410';

/// The category use cases (Story 3.6) on the [ledgerWriterProvider]:
/// `null` while there is no writer.

@ProviderFor(categoryUseCases)
final categoryUseCasesProvider = CategoryUseCasesProvider._();

/// The category use cases (Story 3.6) on the [ledgerWriterProvider]:
/// `null` while there is no writer.

final class CategoryUseCasesProvider
    extends
        $FunctionalProvider<
          CategoryUseCases?,
          CategoryUseCases?,
          CategoryUseCases?
        >
    with $Provider<CategoryUseCases?> {
  /// The category use cases (Story 3.6) on the [ledgerWriterProvider]:
  /// `null` while there is no writer.
  CategoryUseCasesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'categoryUseCasesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$categoryUseCasesHash();

  @$internal
  @override
  $ProviderElement<CategoryUseCases?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  CategoryUseCases? create(Ref ref) {
    return categoryUseCases(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CategoryUseCases? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CategoryUseCases?>(value),
    );
  }
}

String _$categoryUseCasesHash() => r'8ab99307e91322e063222d31d87b8ac8ce931789';

/// The transaction use cases (Story 3.8) on the [ledgerWriterProvider],
/// with the membership (Story 6.3) and the user (Story 6.5) of the
/// [ledgerScopeProvider]: `null` while there is no writer.

@ProviderFor(transactionUseCases)
final transactionUseCasesProvider = TransactionUseCasesProvider._();

/// The transaction use cases (Story 3.8) on the [ledgerWriterProvider],
/// with the membership (Story 6.3) and the user (Story 6.5) of the
/// [ledgerScopeProvider]: `null` while there is no writer.

final class TransactionUseCasesProvider
    extends
        $FunctionalProvider<
          TransactionUseCases?,
          TransactionUseCases?,
          TransactionUseCases?
        >
    with $Provider<TransactionUseCases?> {
  /// The transaction use cases (Story 3.8) on the [ledgerWriterProvider],
  /// with the membership (Story 6.3) and the user (Story 6.5) of the
  /// [ledgerScopeProvider]: `null` while there is no writer.
  TransactionUseCasesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'transactionUseCasesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$transactionUseCasesHash();

  @$internal
  @override
  $ProviderElement<TransactionUseCases?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  TransactionUseCases? create(Ref ref) {
    return transactionUseCases(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TransactionUseCases? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TransactionUseCases?>(value),
    );
  }
}

String _$transactionUseCasesHash() =>
    r'c7a949504a0108b634bdaf738ebdf71b4c21a0aa';

/// The use case that confirms a proposal from an AI (Story 14.4) on the
/// transaction use cases and the [proposalRepositoryProvider]: `null` while
/// there is no writer.

@ProviderFor(confirmProposal)
final confirmProposalProvider = ConfirmProposalProvider._();

/// The use case that confirms a proposal from an AI (Story 14.4) on the
/// transaction use cases and the [proposalRepositoryProvider]: `null` while
/// there is no writer.

final class ConfirmProposalProvider
    extends
        $FunctionalProvider<
          ConfirmProposal?,
          ConfirmProposal?,
          ConfirmProposal?
        >
    with $Provider<ConfirmProposal?> {
  /// The use case that confirms a proposal from an AI (Story 14.4) on the
  /// transaction use cases and the [proposalRepositoryProvider]: `null` while
  /// there is no writer.
  ConfirmProposalProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'confirmProposalProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$confirmProposalHash();

  @$internal
  @override
  $ProviderElement<ConfirmProposal?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ConfirmProposal? create(Ref ref) {
    return confirmProposal(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConfirmProposal? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ConfirmProposal?>(value),
    );
  }
}

String _$confirmProposalHash() => r'54ac2cf6709f34cb2bf8416be123ded32c4bf3f4';

/// The bulk edit use case (Story 11.2) on the [ledgerWriterProvider] for the
/// user of the [ledgerScopeProvider]: `null` while there is no writer.

@ProviderFor(bulkEditTransactions)
final bulkEditTransactionsProvider = BulkEditTransactionsProvider._();

/// The bulk edit use case (Story 11.2) on the [ledgerWriterProvider] for the
/// user of the [ledgerScopeProvider]: `null` while there is no writer.

final class BulkEditTransactionsProvider
    extends
        $FunctionalProvider<
          BulkEditTransactions?,
          BulkEditTransactions?,
          BulkEditTransactions?
        >
    with $Provider<BulkEditTransactions?> {
  /// The bulk edit use case (Story 11.2) on the [ledgerWriterProvider] for the
  /// user of the [ledgerScopeProvider]: `null` while there is no writer.
  BulkEditTransactionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bulkEditTransactionsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bulkEditTransactionsHash();

  @$internal
  @override
  $ProviderElement<BulkEditTransactions?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  BulkEditTransactions? create(Ref ref) {
    return bulkEditTransactions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BulkEditTransactions? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BulkEditTransactions?>(value),
    );
  }
}

String _$bulkEditTransactionsHash() =>
    r'8c550be4812a0d05ef5b97fa8222db64f5ddcb58';

/// The transaction template use cases (Story 3.14) on the
/// [ledgerWriterProvider]: `null` while there is no writer.

@ProviderFor(templateUseCases)
final templateUseCasesProvider = TemplateUseCasesProvider._();

/// The transaction template use cases (Story 3.14) on the
/// [ledgerWriterProvider]: `null` while there is no writer.

final class TemplateUseCasesProvider
    extends
        $FunctionalProvider<
          TemplateUseCases?,
          TemplateUseCases?,
          TemplateUseCases?
        >
    with $Provider<TemplateUseCases?> {
  /// The transaction template use cases (Story 3.14) on the
  /// [ledgerWriterProvider]: `null` while there is no writer.
  TemplateUseCasesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'templateUseCasesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$templateUseCasesHash();

  @$internal
  @override
  $ProviderElement<TemplateUseCases?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  TemplateUseCases? create(Ref ref) {
    return templateUseCases(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TemplateUseCases? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TemplateUseCases?>(value),
    );
  }
}

String _$templateUseCasesHash() => r'44b1f9c8250db6ba40b4d4846ef5e89c82ab5be1';

/// The budget use cases (Story 10.1) on the [ledgerWriterProvider]: `null`
/// while there is no writer.

@ProviderFor(budgetUseCases)
final budgetUseCasesProvider = BudgetUseCasesProvider._();

/// The budget use cases (Story 10.1) on the [ledgerWriterProvider]: `null`
/// while there is no writer.

final class BudgetUseCasesProvider
    extends
        $FunctionalProvider<BudgetUseCases?, BudgetUseCases?, BudgetUseCases?>
    with $Provider<BudgetUseCases?> {
  /// The budget use cases (Story 10.1) on the [ledgerWriterProvider]: `null`
  /// while there is no writer.
  BudgetUseCasesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'budgetUseCasesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$budgetUseCasesHash();

  @$internal
  @override
  $ProviderElement<BudgetUseCases?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BudgetUseCases? create(Ref ref) {
    return budgetUseCases(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BudgetUseCases? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BudgetUseCases?>(value),
    );
  }
}

String _$budgetUseCasesHash() => r'17f32742024389dac66123f93d10fe1a0ffce101';

/// The day note use cases (Story 11.3) on the [ledgerWriterProvider]: `null`
/// while there is no writer.

@ProviderFor(dayNoteUseCases)
final dayNoteUseCasesProvider = DayNoteUseCasesProvider._();

/// The day note use cases (Story 11.3) on the [ledgerWriterProvider]: `null`
/// while there is no writer.

final class DayNoteUseCasesProvider
    extends
        $FunctionalProvider<
          DayNoteUseCases?,
          DayNoteUseCases?,
          DayNoteUseCases?
        >
    with $Provider<DayNoteUseCases?> {
  /// The day note use cases (Story 11.3) on the [ledgerWriterProvider]: `null`
  /// while there is no writer.
  DayNoteUseCasesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dayNoteUseCasesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dayNoteUseCasesHash();

  @$internal
  @override
  $ProviderElement<DayNoteUseCases?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DayNoteUseCases? create(Ref ref) {
    return dayNoteUseCases(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DayNoteUseCases? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DayNoteUseCases?>(value),
    );
  }
}

String _$dayNoteUseCasesHash() => r'b237495ee309aa21bd80e08c316661be01ea903f';

/// The recurring rule use cases (Story 8.1) on the [ledgerWriterProvider]:
/// `null` while there is no writer. Today comes from [appClockProvider].

@ProviderFor(recurringRuleUseCases)
final recurringRuleUseCasesProvider = RecurringRuleUseCasesProvider._();

/// The recurring rule use cases (Story 8.1) on the [ledgerWriterProvider]:
/// `null` while there is no writer. Today comes from [appClockProvider].

final class RecurringRuleUseCasesProvider
    extends
        $FunctionalProvider<
          RecurringRuleUseCases?,
          RecurringRuleUseCases?,
          RecurringRuleUseCases?
        >
    with $Provider<RecurringRuleUseCases?> {
  /// The recurring rule use cases (Story 8.1) on the [ledgerWriterProvider]:
  /// `null` while there is no writer. Today comes from [appClockProvider].
  RecurringRuleUseCasesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recurringRuleUseCasesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recurringRuleUseCasesHash();

  @$internal
  @override
  $ProviderElement<RecurringRuleUseCases?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  RecurringRuleUseCases? create(Ref ref) {
    return recurringRuleUseCases(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RecurringRuleUseCases? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RecurringRuleUseCases?>(value),
    );
  }
}

String _$recurringRuleUseCasesHash() =>
    r'7eee9595c6cab0aa1a8e71598581338b8eca6b4a';

/// The use cases that skip or edit one recurring occurrence (Story 8.3) on
/// the [ledgerWriterProvider]: `null` while there is no writer, ledger scope
/// or household (its main currency).

@ProviderFor(recurringOccurrenceUseCases)
final recurringOccurrenceUseCasesProvider =
    RecurringOccurrenceUseCasesProvider._();

/// The use cases that skip or edit one recurring occurrence (Story 8.3) on
/// the [ledgerWriterProvider]: `null` while there is no writer, ledger scope
/// or household (its main currency).

final class RecurringOccurrenceUseCasesProvider
    extends
        $FunctionalProvider<
          RecurringOccurrenceUseCases?,
          RecurringOccurrenceUseCases?,
          RecurringOccurrenceUseCases?
        >
    with $Provider<RecurringOccurrenceUseCases?> {
  /// The use cases that skip or edit one recurring occurrence (Story 8.3) on
  /// the [ledgerWriterProvider]: `null` while there is no writer, ledger scope
  /// or household (its main currency).
  RecurringOccurrenceUseCasesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recurringOccurrenceUseCasesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recurringOccurrenceUseCasesHash();

  @$internal
  @override
  $ProviderElement<RecurringOccurrenceUseCases?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  RecurringOccurrenceUseCases? create(Ref ref) {
    return recurringOccurrenceUseCases(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RecurringOccurrenceUseCases? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RecurringOccurrenceUseCases?>(value),
    );
  }
}

String _$recurringOccurrenceUseCasesHash() =>
    r'2d03f2c4d4fa342d651440ec1f2be88449d5caf7';

/// The installment use cases (Story 7.4) on the [ledgerWriterProvider]:
/// `null` while there is no writer.

@ProviderFor(installmentUseCases)
final installmentUseCasesProvider = InstallmentUseCasesProvider._();

/// The installment use cases (Story 7.4) on the [ledgerWriterProvider]:
/// `null` while there is no writer.

final class InstallmentUseCasesProvider
    extends
        $FunctionalProvider<
          InstallmentUseCases?,
          InstallmentUseCases?,
          InstallmentUseCases?
        >
    with $Provider<InstallmentUseCases?> {
  /// The installment use cases (Story 7.4) on the [ledgerWriterProvider]:
  /// `null` while there is no writer.
  InstallmentUseCasesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'installmentUseCasesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$installmentUseCasesHash();

  @$internal
  @override
  $ProviderElement<InstallmentUseCases?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  InstallmentUseCases? create(Ref ref) {
    return installmentUseCases(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(InstallmentUseCases? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<InstallmentUseCases?>(value),
    );
  }
}

String _$installmentUseCasesHash() =>
    r'a6a28b63f1bb1964beb11b8d690a43c1bed69376';

/// Where the unsaved record form is kept on this device: in memory by
/// default; `bootstrap` overrides it with `shared_preferences` (memory only
/// on a shared computer). Tests override it.

@ProviderFor(recordDraftRepository)
final recordDraftRepositoryProvider = RecordDraftRepositoryProvider._();

/// Where the unsaved record form is kept on this device: in memory by
/// default; `bootstrap` overrides it with `shared_preferences` (memory only
/// on a shared computer). Tests override it.

final class RecordDraftRepositoryProvider
    extends
        $FunctionalProvider<
          RecordDraftRepository,
          RecordDraftRepository,
          RecordDraftRepository
        >
    with $Provider<RecordDraftRepository> {
  /// Where the unsaved record form is kept on this device: in memory by
  /// default; `bootstrap` overrides it with `shared_preferences` (memory only
  /// on a shared computer). Tests override it.
  RecordDraftRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recordDraftRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recordDraftRepositoryHash();

  @$internal
  @override
  $ProviderElement<RecordDraftRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  RecordDraftRepository create(Ref ref) {
    return recordDraftRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RecordDraftRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RecordDraftRepository>(value),
    );
  }
}

String _$recordDraftRepositoryHash() =>
    r'e323b449e1a3d95b032e55bc050cb1d2059fb22e';

/// Whether this run of the app has already looked for a record draft to
/// open again (or opened the record form): it looks once per process, so a
/// draft left by an app that was stopped opens S11 by itself once.

@ProviderFor(RecordDraftChecked)
final recordDraftCheckedProvider = RecordDraftCheckedProvider._();

/// Whether this run of the app has already looked for a record draft to
/// open again (or opened the record form): it looks once per process, so a
/// draft left by an app that was stopped opens S11 by itself once.
final class RecordDraftCheckedProvider
    extends $NotifierProvider<RecordDraftChecked, bool> {
  /// Whether this run of the app has already looked for a record draft to
  /// open again (or opened the record form): it looks once per process, so a
  /// draft left by an app that was stopped opens S11 by itself once.
  RecordDraftCheckedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recordDraftCheckedProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recordDraftCheckedHash();

  @$internal
  @override
  RecordDraftChecked create() => RecordDraftChecked();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$recordDraftCheckedHash() =>
    r'5a48e4f02828075c702d718e4203b453aead24c4';

/// Whether this run of the app has already looked for a record draft to
/// open again (or opened the record form): it looks once per process, so a
/// draft left by an app that was stopped opens S11 by itself once.

abstract class _$RecordDraftChecked extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Where the collapsed account sections are kept on this device: in memory
/// by default; `bootstrap` overrides it with `shared_preferences` (memory
/// only on a shared computer). Tests override it.

@ProviderFor(collapsedGroupsRepository)
final collapsedGroupsRepositoryProvider = CollapsedGroupsRepositoryProvider._();

/// Where the collapsed account sections are kept on this device: in memory
/// by default; `bootstrap` overrides it with `shared_preferences` (memory
/// only on a shared computer). Tests override it.

final class CollapsedGroupsRepositoryProvider
    extends
        $FunctionalProvider<
          CollapsedGroupsRepository,
          CollapsedGroupsRepository,
          CollapsedGroupsRepository
        >
    with $Provider<CollapsedGroupsRepository> {
  /// Where the collapsed account sections are kept on this device: in memory
  /// by default; `bootstrap` overrides it with `shared_preferences` (memory
  /// only on a shared computer). Tests override it.
  CollapsedGroupsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'collapsedGroupsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$collapsedGroupsRepositoryHash();

  @$internal
  @override
  $ProviderElement<CollapsedGroupsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  CollapsedGroupsRepository create(Ref ref) {
    return collapsedGroupsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CollapsedGroupsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CollapsedGroupsRepository>(value),
    );
  }
}

String _$collapsedGroupsRepositoryHash() =>
    r'4604c7c2a9cd79b058683fb21fac2e37bbfe2227';

/// The account sections whose collapsed state differs from the default
/// ([isSectionCollapsed]) for the signed-in user in the open household,
/// shared by S24 and Home: empty until the device answers, and while nobody
/// is signed in or no household is open. [toggle] keeps the change on this
/// device only (FR-7).

@ProviderFor(CollapsedGroups)
final collapsedGroupsProvider = CollapsedGroupsProvider._();

/// The account sections whose collapsed state differs from the default
/// ([isSectionCollapsed]) for the signed-in user in the open household,
/// shared by S24 and Home: empty until the device answers, and while nobody
/// is signed in or no household is open. [toggle] keeps the change on this
/// device only (FR-7).
final class CollapsedGroupsProvider
    extends $NotifierProvider<CollapsedGroups, Set<String>> {
  /// The account sections whose collapsed state differs from the default
  /// ([isSectionCollapsed]) for the signed-in user in the open household,
  /// shared by S24 and Home: empty until the device answers, and while nobody
  /// is signed in or no household is open. [toggle] keeps the change on this
  /// device only (FR-7).
  CollapsedGroupsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'collapsedGroupsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$collapsedGroupsHash();

  @$internal
  @override
  CollapsedGroups create() => CollapsedGroups();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<String> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<String>>(value),
    );
  }
}

String _$collapsedGroupsHash() => r'576f1436f798de459e2c43c8721ff296427c2bdc';

/// The account sections whose collapsed state differs from the default
/// ([isSectionCollapsed]) for the signed-in user in the open household,
/// shared by S24 and Home: empty until the device answers, and while nobody
/// is signed in or no household is open. [toggle] keeps the change on this
/// device only (FR-7).

abstract class _$CollapsedGroups extends $Notifier<Set<String>> {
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

/// Runs the open household's background tasks after the server snapshots
/// they need, under the [deviceLockProvider]; `null` while there is no
/// [ledgerStoreProvider].

@ProviderFor(backgroundTaskRunner)
final backgroundTaskRunnerProvider = BackgroundTaskRunnerProvider._();

/// Runs the open household's background tasks after the server snapshots
/// they need, under the [deviceLockProvider]; `null` while there is no
/// [ledgerStoreProvider].

final class BackgroundTaskRunnerProvider
    extends
        $FunctionalProvider<
          BackgroundTaskRunner?,
          BackgroundTaskRunner?,
          BackgroundTaskRunner?
        >
    with $Provider<BackgroundTaskRunner?> {
  /// Runs the open household's background tasks after the server snapshots
  /// they need, under the [deviceLockProvider]; `null` while there is no
  /// [ledgerStoreProvider].
  BackgroundTaskRunnerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backgroundTaskRunnerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backgroundTaskRunnerHash();

  @$internal
  @override
  $ProviderElement<BackgroundTaskRunner?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  BackgroundTaskRunner? create(Ref ref) {
    return backgroundTaskRunner(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BackgroundTaskRunner? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BackgroundTaskRunner?>(value),
    );
  }
}

String _$backgroundTaskRunnerHash() =>
    r'f0fa897e065b8d8ff5fffa07e923fa5347ec4852';

/// Where the signed-in user's note suggestions are kept (Story 3.15): in
/// memory by default; `bootstrap` overrides it with the Firestore adapter
/// (`users/{uid}/note_suggestions`). Tests override it.

@ProviderFor(noteSuggestionRepository)
final noteSuggestionRepositoryProvider = NoteSuggestionRepositoryProvider._();

/// Where the signed-in user's note suggestions are kept (Story 3.15): in
/// memory by default; `bootstrap` overrides it with the Firestore adapter
/// (`users/{uid}/note_suggestions`). Tests override it.

final class NoteSuggestionRepositoryProvider
    extends
        $FunctionalProvider<
          NoteSuggestionRepository,
          NoteSuggestionRepository,
          NoteSuggestionRepository
        >
    with $Provider<NoteSuggestionRepository> {
  /// Where the signed-in user's note suggestions are kept (Story 3.15): in
  /// memory by default; `bootstrap` overrides it with the Firestore adapter
  /// (`users/{uid}/note_suggestions`). Tests override it.
  NoteSuggestionRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'noteSuggestionRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$noteSuggestionRepositoryHash();

  @$internal
  @override
  $ProviderElement<NoteSuggestionRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NoteSuggestionRepository create(Ref ref) {
    return noteSuggestionRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NoteSuggestionRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NoteSuggestionRepository>(value),
    );
  }
}

String _$noteSuggestionRepositoryHash() =>
    r'913cf0eb365a2e585bfb977a5f5c74e3202ff55a';

/// The signed-in user's note suggestions for the open household, used last
/// first: empty while nobody is signed in or no household is open, then
/// every change. Only S11 reads it; [suggestNotes] picks what to show.

@ProviderFor(noteSuggestions)
final noteSuggestionsProvider = NoteSuggestionsProvider._();

/// The signed-in user's note suggestions for the open household, used last
/// first: empty while nobody is signed in or no household is open, then
/// every change. Only S11 reads it; [suggestNotes] picks what to show.

final class NoteSuggestionsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<NoteSuggestion>>,
          List<NoteSuggestion>,
          Stream<List<NoteSuggestion>>
        >
    with
        $FutureModifier<List<NoteSuggestion>>,
        $StreamProvider<List<NoteSuggestion>> {
  /// The signed-in user's note suggestions for the open household, used last
  /// first: empty while nobody is signed in or no household is open, then
  /// every change. Only S11 reads it; [suggestNotes] picks what to show.
  NoteSuggestionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'noteSuggestionsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$noteSuggestionsHash();

  @$internal
  @override
  $StreamProviderElement<List<NoteSuggestion>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<NoteSuggestion>> create(Ref ref) {
    return noteSuggestions(ref);
  }
}

String _$noteSuggestionsHash() => r'438bd03d30b141a16758eec3a3b6eb1ca48db7ac';

/// Keeps the note suggestions of the signed-in user in the open household
/// up to date with its ledger ([NoteSuggestionHarvester], Story 3.15);
/// `null` while there is no [backgroundTaskRunnerProvider]. A new household,
/// user or sign-out disposes the old harvester.
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(noteSuggestionHarvester)
final noteSuggestionHarvesterProvider = NoteSuggestionHarvesterProvider._();

/// Keeps the note suggestions of the signed-in user in the open household
/// up to date with its ledger ([NoteSuggestionHarvester], Story 3.15);
/// `null` while there is no [backgroundTaskRunnerProvider]. A new household,
/// user or sign-out disposes the old harvester.
///
/// Watched by the root widget, so it lives as long as the app.

final class NoteSuggestionHarvesterProvider
    extends
        $FunctionalProvider<
          NoteSuggestionHarvester?,
          NoteSuggestionHarvester?,
          NoteSuggestionHarvester?
        >
    with $Provider<NoteSuggestionHarvester?> {
  /// Keeps the note suggestions of the signed-in user in the open household
  /// up to date with its ledger ([NoteSuggestionHarvester], Story 3.15);
  /// `null` while there is no [backgroundTaskRunnerProvider]. A new household,
  /// user or sign-out disposes the old harvester.
  ///
  /// Watched by the root widget, so it lives as long as the app.
  NoteSuggestionHarvesterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'noteSuggestionHarvesterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$noteSuggestionHarvesterHash();

  @$internal
  @override
  $ProviderElement<NoteSuggestionHarvester?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NoteSuggestionHarvester? create(Ref ref) {
    return noteSuggestionHarvester(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NoteSuggestionHarvester? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NoteSuggestionHarvester?>(value),
    );
  }
}

String _$noteSuggestionHarvesterHash() =>
    r'8868b22f77e76c5a85f2f683b60a0c4da34d5fe7';

/// Pins the transfers other members make into the signed-in member's
/// private funds ([PrivateTransferPinner], Story 6.3); `null` while there
/// is no [backgroundTaskRunnerProvider], [ledgerWriterProvider], ledger
/// scope or household (its main currency), and while the member may not
/// write their private zone (`manageOwnPrivateFunds`: a viewer, or writes
/// locked), whose pins the rules would refuse. A new household, user,
/// membership, main currency or right, or sign-out, disposes the old
/// pinner.
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(privateTransferPinner)
final privateTransferPinnerProvider = PrivateTransferPinnerProvider._();

/// Pins the transfers other members make into the signed-in member's
/// private funds ([PrivateTransferPinner], Story 6.3); `null` while there
/// is no [backgroundTaskRunnerProvider], [ledgerWriterProvider], ledger
/// scope or household (its main currency), and while the member may not
/// write their private zone (`manageOwnPrivateFunds`: a viewer, or writes
/// locked), whose pins the rules would refuse. A new household, user,
/// membership, main currency or right, or sign-out, disposes the old
/// pinner.
///
/// Watched by the root widget, so it lives as long as the app.

final class PrivateTransferPinnerProvider
    extends
        $FunctionalProvider<
          PrivateTransferPinner?,
          PrivateTransferPinner?,
          PrivateTransferPinner?
        >
    with $Provider<PrivateTransferPinner?> {
  /// Pins the transfers other members make into the signed-in member's
  /// private funds ([PrivateTransferPinner], Story 6.3); `null` while there
  /// is no [backgroundTaskRunnerProvider], [ledgerWriterProvider], ledger
  /// scope or household (its main currency), and while the member may not
  /// write their private zone (`manageOwnPrivateFunds`: a viewer, or writes
  /// locked), whose pins the rules would refuse. A new household, user,
  /// membership, main currency or right, or sign-out, disposes the old
  /// pinner.
  ///
  /// Watched by the root widget, so it lives as long as the app.
  PrivateTransferPinnerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'privateTransferPinnerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$privateTransferPinnerHash();

  @$internal
  @override
  $ProviderElement<PrivateTransferPinner?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PrivateTransferPinner? create(Ref ref) {
    return privateTransferPinner(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PrivateTransferPinner? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PrivateTransferPinner?>(value),
    );
  }
}

String _$privateTransferPinnerHash() =>
    r'dec7bb4a0653bc9819f6dfce22caf310a6566b3f';

/// Generates the transactions that recurring rules make due
/// ([RecurringGenerator], Story 8.2); `null` while there is no
/// [backgroundTaskRunnerProvider], [ledgerWriterProvider], ledger scope or
/// household (its main currency and period start), and while the user may not
/// record transactions (a viewer, or writes locked), whose writes the rules
/// would refuse. A new household, user, membership, main currency, period
/// start or right, or sign-out, disposes the old generator.
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(recurringGenerator)
final recurringGeneratorProvider = RecurringGeneratorProvider._();

/// Generates the transactions that recurring rules make due
/// ([RecurringGenerator], Story 8.2); `null` while there is no
/// [backgroundTaskRunnerProvider], [ledgerWriterProvider], ledger scope or
/// household (its main currency and period start), and while the user may not
/// record transactions (a viewer, or writes locked), whose writes the rules
/// would refuse. A new household, user, membership, main currency, period
/// start or right, or sign-out, disposes the old generator.
///
/// Watched by the root widget, so it lives as long as the app.

final class RecurringGeneratorProvider
    extends
        $FunctionalProvider<
          RecurringGenerator?,
          RecurringGenerator?,
          RecurringGenerator?
        >
    with $Provider<RecurringGenerator?> {
  /// Generates the transactions that recurring rules make due
  /// ([RecurringGenerator], Story 8.2); `null` while there is no
  /// [backgroundTaskRunnerProvider], [ledgerWriterProvider], ledger scope or
  /// household (its main currency and period start), and while the user may not
  /// record transactions (a viewer, or writes locked), whose writes the rules
  /// would refuse. A new household, user, membership, main currency, period
  /// start or right, or sign-out, disposes the old generator.
  ///
  /// Watched by the root widget, so it lives as long as the app.
  RecurringGeneratorProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recurringGeneratorProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recurringGeneratorHash();

  @$internal
  @override
  $ProviderElement<RecurringGenerator?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  RecurringGenerator? create(Ref ref) {
    return recurringGenerator(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RecurringGenerator? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RecurringGenerator?>(value),
    );
  }
}

String _$recurringGeneratorHash() =>
    r'15e35593939bb7f672a09524a813c0a8ce483894';

/// The camera and gallery of the record form (Story 11.4). Tests override it.

@ProviderFor(photoPicker)
final photoPickerProvider = PhotoPickerProvider._();

/// The camera and gallery of the record form (Story 11.4). Tests override it.

final class PhotoPickerProvider
    extends $FunctionalProvider<PhotoPicker, PhotoPicker, PhotoPicker>
    with $Provider<PhotoPicker> {
  /// The camera and gallery of the record form (Story 11.4). Tests override it.
  PhotoPickerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'photoPickerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$photoPickerHash();

  @$internal
  @override
  $ProviderElement<PhotoPicker> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PhotoPicker create(Ref ref) {
    return photoPicker(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PhotoPicker value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PhotoPicker>(value),
    );
  }
}

String _$photoPickerHash() => r'32dc522148d51631e5412576b028329b50ac25f8';

/// Shrinks a receipt photo before it is kept and uploaded (Story 11.4).
/// Tests override it.

@ProviderFor(photoCompressor)
final photoCompressorProvider = PhotoCompressorProvider._();

/// Shrinks a receipt photo before it is kept and uploaded (Story 11.4).
/// Tests override it.

final class PhotoCompressorProvider
    extends
        $FunctionalProvider<PhotoCompressor, PhotoCompressor, PhotoCompressor>
    with $Provider<PhotoCompressor> {
  /// Shrinks a receipt photo before it is kept and uploaded (Story 11.4).
  /// Tests override it.
  PhotoCompressorProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'photoCompressorProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$photoCompressorHash();

  @$internal
  @override
  $ProviderElement<PhotoCompressor> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PhotoCompressor create(Ref ref) {
    return photoCompressor(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PhotoCompressor value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PhotoCompressor>(value),
    );
  }
}

String _$photoCompressorHash() => r'1ff585408fd6704978614a545f66c0114d806894';

/// Saves a receipt photo to the device (Story 11.4). Tests override it.

@ProviderFor(photoSaver)
final photoSaverProvider = PhotoSaverProvider._();

/// Saves a receipt photo to the device (Story 11.4). Tests override it.

final class PhotoSaverProvider
    extends $FunctionalProvider<PhotoSaver, PhotoSaver, PhotoSaver>
    with $Provider<PhotoSaver> {
  /// Saves a receipt photo to the device (Story 11.4). Tests override it.
  PhotoSaverProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'photoSaverProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$photoSaverHash();

  @$internal
  @override
  $ProviderElement<PhotoSaver> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PhotoSaver create(Ref ref) {
    return photoSaver(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PhotoSaver value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PhotoSaver>(value),
    );
  }
}

String _$photoSaverHash() => r'1218e2db58cfb243ad95b803e48413460fd0f205';

/// Where the compressed bytes of a photo wait for their upload (Story 11.4):
/// files in the app folder, memory on the web. Tests override it.

@ProviderFor(pendingPhotoStore)
final pendingPhotoStoreProvider = PendingPhotoStoreProvider._();

/// Where the compressed bytes of a photo wait for their upload (Story 11.4):
/// files in the app folder, memory on the web. Tests override it.

final class PendingPhotoStoreProvider
    extends
        $FunctionalProvider<
          PendingPhotoStore,
          PendingPhotoStore,
          PendingPhotoStore
        >
    with $Provider<PendingPhotoStore> {
  /// Where the compressed bytes of a photo wait for their upload (Story 11.4):
  /// files in the app folder, memory on the web. Tests override it.
  PendingPhotoStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingPhotoStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingPhotoStoreHash();

  @$internal
  @override
  $ProviderElement<PendingPhotoStore> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PendingPhotoStore create(Ref ref) {
    return pendingPhotoStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PendingPhotoStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PendingPhotoStore>(value),
    );
  }
}

String _$pendingPhotoStoreHash() => r'8b65c874072d03c63d434a53ed1ccae73666f0f8';

/// The file store of receipt photos (Story 11.4): nothing until `bootstrap`
/// overrides it with Cloud Storage. Tests override it.

@ProviderFor(attachmentStorage)
final attachmentStorageProvider = AttachmentStorageProvider._();

/// The file store of receipt photos (Story 11.4): nothing until `bootstrap`
/// overrides it with Cloud Storage. Tests override it.

final class AttachmentStorageProvider
    extends
        $FunctionalProvider<
          AttachmentStorage,
          AttachmentStorage,
          AttachmentStorage
        >
    with $Provider<AttachmentStorage> {
  /// The file store of receipt photos (Story 11.4): nothing until `bootstrap`
  /// overrides it with Cloud Storage. Tests override it.
  AttachmentStorageProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'attachmentStorageProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$attachmentStorageHash();

  @$internal
  @override
  $ProviderElement<AttachmentStorage> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AttachmentStorage create(Ref ref) {
    return attachmentStorage(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AttachmentStorage value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AttachmentStorage>(value),
    );
  }
}

String _$attachmentStorageHash() => r'1a31965dd5fbd78d69d53e0a73aa2d554c098026';

/// The photos shown so far, by attachment ID, so a thumbnail does not read
/// its file again each time it is built; at most [attachmentBytesCacheSize].
/// A new ledger scope (sign-out, another household or user) starts it empty,
/// so no photo of a private zone outlives its holder's session.

@ProviderFor(attachmentBytesCache)
final attachmentBytesCacheProvider = AttachmentBytesCacheProvider._();

/// The photos shown so far, by attachment ID, so a thumbnail does not read
/// its file again each time it is built; at most [attachmentBytesCacheSize].
/// A new ledger scope (sign-out, another household or user) starts it empty,
/// so no photo of a private zone outlives its holder's session.

final class AttachmentBytesCacheProvider
    extends
        $FunctionalProvider<
          Map<String, Uint8List>,
          Map<String, Uint8List>,
          Map<String, Uint8List>
        >
    with $Provider<Map<String, Uint8List>> {
  /// The photos shown so far, by attachment ID, so a thumbnail does not read
  /// its file again each time it is built; at most [attachmentBytesCacheSize].
  /// A new ledger scope (sign-out, another household or user) starts it empty,
  /// so no photo of a private zone outlives its holder's session.
  AttachmentBytesCacheProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'attachmentBytesCacheProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$attachmentBytesCacheHash();

  @$internal
  @override
  $ProviderElement<Map<String, Uint8List>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Map<String, Uint8List> create(Ref ref) {
    return attachmentBytesCache(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, Uint8List> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, Uint8List>>(value),
    );
  }
}

String _$attachmentBytesCacheHash() =>
    r'21c9d638b16f20ab6eac3409be0b4d1ca7906fee';

/// The bytes of receipt photo [id]: the ones kept on the device while the
/// upload waits, otherwise the file at [path] in Storage; `null` when
/// neither can be read (offline and never opened). [status] is the wire name
/// of the photo status: a change (it became uploaded) reads again.

@ProviderFor(attachmentBytes)
final attachmentBytesProvider = AttachmentBytesFamily._();

/// The bytes of receipt photo [id]: the ones kept on the device while the
/// upload waits, otherwise the file at [path] in Storage; `null` when
/// neither can be read (offline and never opened). [status] is the wire name
/// of the photo status: a change (it became uploaded) reads again.

final class AttachmentBytesProvider
    extends
        $FunctionalProvider<
          AsyncValue<Uint8List?>,
          Uint8List?,
          FutureOr<Uint8List?>
        >
    with $FutureModifier<Uint8List?>, $FutureProvider<Uint8List?> {
  /// The bytes of receipt photo [id]: the ones kept on the device while the
  /// upload waits, otherwise the file at [path] in Storage; `null` when
  /// neither can be read (offline and never opened). [status] is the wire name
  /// of the photo status: a change (it became uploaded) reads again.
  AttachmentBytesProvider._({
    required AttachmentBytesFamily super.from,
    required (String, String, String) super.argument,
  }) : super(
         retry: null,
         name: r'attachmentBytesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$attachmentBytesHash();

  @override
  String toString() {
    return r'attachmentBytesProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<Uint8List?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Uint8List?> create(Ref ref) {
    final argument = this.argument as (String, String, String);
    return attachmentBytes(ref, argument.$1, argument.$2, argument.$3);
  }

  @override
  bool operator ==(Object other) {
    return other is AttachmentBytesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$attachmentBytesHash() => r'49a53eb300e271712333355151af02899b3b1d8f';

/// The bytes of receipt photo [id]: the ones kept on the device while the
/// upload waits, otherwise the file at [path] in Storage; `null` when
/// neither can be read (offline and never opened). [status] is the wire name
/// of the photo status: a change (it became uploaded) reads again.

final class AttachmentBytesFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<Uint8List?>,
          (String, String, String)
        > {
  AttachmentBytesFamily._()
    : super(
        retry: null,
        name: r'attachmentBytesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The bytes of receipt photo [id]: the ones kept on the device while the
  /// upload waits, otherwise the file at [path] in Storage; `null` when
  /// neither can be read (offline and never opened). [status] is the wire name
  /// of the photo status: a change (it became uploaded) reads again.

  AttachmentBytesProvider call(String id, String path, String status) =>
      AttachmentBytesProvider._(argument: (id, path, status), from: this);

  @override
  String toString() => r'attachmentBytesProvider';
}

/// Uploads the receipt photos this device holds ([AttachmentUploader], Story
/// 11.4); `null` while there is no [backgroundTaskRunnerProvider],
/// [ledgerWriterProvider] or ledger scope, and while the user may not record
/// transactions (a viewer, or writes locked), whose writes the rules would
/// refuse. A new household, user or right, or sign-out, disposes the old one.
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(attachmentUploader)
final attachmentUploaderProvider = AttachmentUploaderProvider._();

/// Uploads the receipt photos this device holds ([AttachmentUploader], Story
/// 11.4); `null` while there is no [backgroundTaskRunnerProvider],
/// [ledgerWriterProvider] or ledger scope, and while the user may not record
/// transactions (a viewer, or writes locked), whose writes the rules would
/// refuse. A new household, user or right, or sign-out, disposes the old one.
///
/// Watched by the root widget, so it lives as long as the app.

final class AttachmentUploaderProvider
    extends
        $FunctionalProvider<
          AttachmentUploader?,
          AttachmentUploader?,
          AttachmentUploader?
        >
    with $Provider<AttachmentUploader?> {
  /// Uploads the receipt photos this device holds ([AttachmentUploader], Story
  /// 11.4); `null` while there is no [backgroundTaskRunnerProvider],
  /// [ledgerWriterProvider] or ledger scope, and while the user may not record
  /// transactions (a viewer, or writes locked), whose writes the rules would
  /// refuse. A new household, user or right, or sign-out, disposes the old one.
  ///
  /// Watched by the root widget, so it lives as long as the app.
  AttachmentUploaderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'attachmentUploaderProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$attachmentUploaderHash();

  @$internal
  @override
  $ProviderElement<AttachmentUploader?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AttachmentUploader? create(Ref ref) {
    return attachmentUploader(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AttachmentUploader? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AttachmentUploader?>(value),
    );
  }
}

String _$attachmentUploaderHash() =>
    r'5bd18d4e3f50ecf49a9f770b971936d5bd8945a5';

/// The IDs of the receipt photos this device could not upload (Story 11.4):
/// "Chưa tải được" with a retry. Empty while there is no uploader.

@ProviderFor(attachmentFailures)
final attachmentFailuresProvider = AttachmentFailuresProvider._();

/// The IDs of the receipt photos this device could not upload (Story 11.4):
/// "Chưa tải được" with a retry. Empty while there is no uploader.

final class AttachmentFailuresProvider
    extends
        $FunctionalProvider<
          AsyncValue<Set<String>>,
          Set<String>,
          Stream<Set<String>>
        >
    with $FutureModifier<Set<String>>, $StreamProvider<Set<String>> {
  /// The IDs of the receipt photos this device could not upload (Story 11.4):
  /// "Chưa tải được" with a retry. Empty while there is no uploader.
  AttachmentFailuresProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'attachmentFailuresProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$attachmentFailuresHash();

  @$internal
  @override
  $StreamProviderElement<Set<String>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Set<String>> create(Ref ref) {
    return attachmentFailures(ref);
  }
}

String _$attachmentFailuresHash() =>
    r'ee2641485236b7cb3e7ebc8129b56eae8461b831';
