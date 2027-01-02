import 'dart:async'
    show
        Completer,
        StreamController,
        StreamSubscription,
        Timer,
        scheduleMicrotask,
        unawaited;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, Locale, WidgetsBinding, WidgetsBindingObserver;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:our_money/app/app_version.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/page_reload.dart';
import 'package:our_money/data/memory/memory_app_lock_repository.dart';
import 'package:our_money/data/memory/memory_collapsed_groups_repository.dart';
import 'package:our_money/data/memory/memory_note_suggestion_repository.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/data/memory/memory_plan_entitlements_repository.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/data/memory/memory_reminder_settings_repository.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/accounts/account_privatizer.dart';
import 'package:our_money/domain/accounts/account_purger.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/accounts/collapsed_groups_repository.dart';
import 'package:our_money/domain/admin/usage_marker.dart';
import 'package:our_money/domain/admin/usage_marker_ports.dart';
import 'package:our_money/domain/admin/usage_marker_recorder.dart';
import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/domain/applock/app_lock_repository.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/attachments/attachment_uploader.dart';
import 'package:our_money/domain/auth/account_repository.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/budgets/budget_use_cases.dart';
import 'package:our_money/domain/categories/category_use_cases.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/consent/consent_repository.dart';
import 'package:our_money/domain/day_notes/day_note_use_cases.dart';
import 'package:our_money/domain/events/event_use_cases.dart';
import 'package:our_money/domain/events/guest_use_cases.dart';
import 'package:our_money/domain/household/current_household.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_choice.dart';
import 'package:our_money/domain/household/household_repository.dart';
import 'package:our_money/domain/household/household_settings_repository.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/installments/installment_use_cases.dart';
import 'package:our_money/domain/integrations/ai_connections.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/ledger/signaling_ledger_writer.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/gold_type_repository.dart';
import 'package:our_money/domain/money/gold_type_use_cases.dart';
import 'package:our_money/domain/money/market_prices_repository.dart';
import 'package:our_money/domain/money/market_rates.dart' as market;
import 'package:our_money/domain/money/market_snapshot.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_store.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/plan/plan_ports.dart';
import 'package:our_money/domain/proposals/ai_proposal.dart';
import 'package:our_money/domain/proposals/confirm_proposal.dart';
import 'package:our_money/domain/recurring/generate_recurring.dart';
import 'package:our_money/domain/recurring/recurring_occurrence_use_cases.dart';
import 'package:our_money/domain/recurring/recurring_use_cases.dart';
import 'package:our_money/domain/reminders/reminder_settings_repository.dart';
import 'package:our_money/domain/settings/theme_entitlement.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/settings/user_settings_repository.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/domain/sync/local_data_repository.dart';
import 'package:our_money/domain/sync/pending_changes_repository.dart';
import 'package:our_money/domain/sync/sync_issues.dart'
    as sync_issues
    show syncReview;
import 'package:our_money/domain/sync/sync_issues.dart' hide syncReview;
import 'package:our_money/domain/templates/template_use_cases.dart';
import 'package:our_money/domain/transactions/bulk_edit.dart';
import 'package:our_money/domain/transactions/note_suggestion_harvester.dart';
import 'package:our_money/domain/transactions/note_suggestion_repository.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/domain/transactions/private_transfer_pins.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/services/admin_api.dart';
import 'package:our_money/services/analytics_service.dart';
import 'package:our_money/services/app_shortcuts.dart';
import 'package:our_money/services/attachment_storage.dart';
import 'package:our_money/services/auth_service.dart';
import 'package:our_money/services/backend_target.dart';
import 'package:our_money/services/biometric_authenticator.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:our_money/services/file_sharer.dart';
import 'package:our_money/services/home_screen_hint_service.dart';
import 'package:our_money/services/impl/file_picker/system_import_file_picker.dart';
import 'package:our_money/services/impl/file_sharer/file_sharer.dart';
import 'package:our_money/services/impl/image_picker/system_photo_picker.dart';
import 'package:our_money/services/impl/pending_photo_store/pending_photo_store.dart';
import 'package:our_money/services/impl/photo/file_picker_photo_saver.dart';
import 'package:our_money/services/impl/photo/image_photo_compressor.dart';
import 'package:our_money/services/impl/plan/firestore_household_plan_reader.dart';
import 'package:our_money/services/impl/plan/free_household_plan.dart';
import 'package:our_money/services/impl/push/device_push_service.dart';
import 'package:our_money/services/impl/theme_entitlement/free_theme_entitlement.dart';
import 'package:our_money/services/impl/theme_entitlement/plan_theme_entitlement.dart';
import 'package:our_money/services/import_file_picker.dart';
import 'package:our_money/services/pending_photo_store.dart';
import 'package:our_money/services/photo_compressor.dart';
import 'package:our_money/services/photo_picker.dart';
import 'package:our_money/services/photo_saver.dart';
import 'package:our_money/services/push_service.dart';
import 'package:our_money/services/quick_notification.dart';
import 'package:our_money/services/quick_record_surface.dart';
import 'package:our_money/services/reminder_scheduler.dart';
import 'package:our_money/services/secure_window.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

part 'providers.g.dart';

/// The flavor resolved at startup. Overridden in `bootstrap`.
@Riverpod(keepAlive: true)
Flavor flavor(Ref ref) =>
    throw UnimplementedError('flavorProvider must be overridden.');

/// The backend the app was started against: a Firebase project or the
/// Emulator. Overridden in `bootstrap`.
@Riverpod(keepAlive: true)
BackendTarget backendTarget(Ref ref) =>
    throw UnimplementedError('backendTargetProvider must be overridden.');

/// The app's single [ErrorReporter]. Overridden in `bootstrap`.
@Riverpod(keepAlive: true)
ErrorReporter errorReporter(Ref ref) =>
    throw UnimplementedError('errorReporterProvider must be overridden.');

/// The app's single [AuthService]. Overridden in `bootstrap` with the
/// Firebase adapter.
@Riverpod(keepAlive: true)
AuthService authService(Ref ref) =>
    throw UnimplementedError('authServiceProvider must be overridden.');

/// Who is signed in: loading until the [AuthService] answers, then the
/// [AuthUser] or `null` after every change.
@Riverpod(keepAlive: true)
Stream<AuthUser?> authState(Ref ref) =>
    ref.watch(authServiceProvider).authStateChanges();

/// Whether the app runs on web. Tests override it to show the web-only
/// parts, such as the shared-computer choice on the sign-in screen.
@Riverpod(keepAlive: true)
bool isWeb(Ref ref) => kIsWeb;

/// The app's single [ConsentRepository]. Overridden in `bootstrap` with the
/// Firestore adapter.
@Riverpod(keepAlive: true)
ConsentRepository consentRepository(Ref ref) =>
    throw UnimplementedError('consentRepositoryProvider must be overridden.');

/// The app's single [AnalyticsService]. Overridden in `bootstrap`: Firebase
/// Analytics on Android, nothing on web.
@Riverpod(keepAlive: true)
AnalyticsService analyticsService(Ref ref) =>
    throw UnimplementedError('analyticsServiceProvider must be overridden.');

/// The signed-in user's [ConsentState]: `null` while nobody is signed in,
/// loading until the repository answers, then every change.
///
/// Firestore is read only after sign-in (the shared-computer settings must
/// reach Firestore before its first use), and only the signed-in user's own
/// records.
@Riverpod(keepAlive: true)
Stream<ConsentState?> consentState(Ref ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  if (uid == null) return Stream.value(null);
  return ref.watch(consentRepositoryProvider).watch(uid);
}

/// The app's single [HouseholdRepository]. Overridden in `bootstrap` with
/// the Firestore adapter.
@Riverpod(keepAlive: true)
HouseholdRepository householdRepository(Ref ref) =>
    throw UnimplementedError('householdRepositoryProvider must be overridden.');

/// The app's single [HouseholdSettingsRepository] (S23, Story 3.6).
/// Overridden in `bootstrap` with the Firestore adapter.
@Riverpod(keepAlive: true)
HouseholdSettingsRepository householdSettingsRepository(Ref ref) =>
    throw UnimplementedError(
      'householdSettingsRepositoryProvider must be overridden.',
    );

/// The app's single [AiConnectionsRepository] (S41, Story 14.1).
/// Overridden in `bootstrap` with the Firebase adapter.
@Riverpod(keepAlive: true)
AiConnectionsRepository aiConnectionsRepository(Ref ref) =>
    throw UnimplementedError(
      'aiConnectionsRepositoryProvider must be overridden.',
    );

/// The app's single [ProposalRepository] (S42, Story 14.4). Overridden in
/// `bootstrap` with the Firestore adapter; without an override it has no
/// proposals.
@Riverpod(keepAlive: true)
ProposalRepository proposalRepository(Ref ref) => const NoProposalRepository();

/// The app's single [CurrencyRatesRepository] (S23, Story 7.8). Overridden
/// in `bootstrap` with the Firestore adapter; without an override it has no
/// rates and saves nothing.
@Riverpod(keepAlive: true)
CurrencyRatesRepository currencyRatesRepository(Ref ref) =>
    const UnavailableCurrencyRates();

/// The stored documents of the secondary currencies of the open household
/// (the owner's rates, untouched by auto-apply), by currency code; empty when
/// it has none or none is open. The editors read these (Story 16.4).
@riverpod
Stream<Map<String, CurrencyRateDoc>> currencyRateDocs(Ref ref) {
  final householdId = ref.watch(
    currentHouseholdProvider.select((household) => household.value?.id),
  );
  if (householdId == null) return Stream.value(const {});
  return ref.watch(currencyRatesRepositoryProvider).watchRateDocs(householdId);
}

/// Whether the owner switched on auto-apply of market prices
/// (`settings/currency.auto_apply_market_prices`); off by default and while
/// loading.
@riverpod
Stream<bool> autoApplyMarketPrices(Ref ref) {
  final householdId = ref.watch(
    currentHouseholdProvider.select((household) => household.value?.id),
  );
  if (householdId == null) return Stream.value(false);
  return ref.watch(currencyRatesRepositoryProvider).watchAutoApply(householdId);
}

/// The current rates of the secondary currencies of the open household, by
/// currency code (empty when it has none or none is open), on every change.
/// Each is the rate in force ([market.effectiveRate]): the stored rate, or
/// the market price when auto-apply is on and the snapshot is newer
/// (Story 16.4). Valuations and pre-fills read this one.
@riverpod
Future<Map<String, String>> currencyRates(Ref ref) async {
  final docs = await ref.watch(currencyRateDocsProvider.future);
  final main = ref.watch(
    currentHouseholdProvider.select(
      (household) => household.value?.mainCurrency,
    ),
  );
  if (main == null) {
    return {for (final MapEntry(:key, :value) in docs.entries) key: value.rate};
  }
  final snapshot = ref.watch(
    marketSnapshotProvider.select((snapshot) => snapshot.value),
  );
  final autoApply = ref.watch(autoApplyMarketPricesProvider).value ?? false;
  final now = ref.watch(appClockProvider)();
  return market.effectiveRates(
    docs,
    snapshot: snapshot ?? const MarketSnapshot(),
    mainCurrency: main,
    now: now,
    autoApply: autoApply,
  );
}

/// The app's single [GoldTypeRepository] (Story 16.1). Overridden in
/// `bootstrap` with the Firestore adapter; without an override it has no
/// gold types and saves nothing.
@Riverpod(keepAlive: true)
GoldTypeRepository goldTypeRepository(Ref ref) => const UnavailableGoldTypes();

/// The Household gold types of the open household (empty when it has none
/// or none is open), on every change.
@Riverpod(keepAlive: true)
Stream<List<GoldType>> householdGoldTypes(Ref ref) {
  final householdId = ref.watch(
    currentHouseholdProvider.select((household) => household.value?.id),
  );
  if (householdId == null) return Stream.value(const []);
  return ref.watch(goldTypeRepositoryProvider).watchHouseholdTypes(householdId);
}

/// The private gold types of the signed-in member in the open household
/// (empty when none), on every change. Only the member reads them.
@Riverpod(keepAlive: true)
Stream<List<GoldType>> privateGoldTypes(Ref ref) {
  final householdId = ref.watch(
    ledgerScopeProvider.select((scope) => scope?.householdId),
  );
  final membershipId = ref.watch(
    ledgerScopeProvider.select((scope) => scope?.membershipId),
  );
  if (householdId == null || membershipId == null) {
    return Stream.value(const []);
  }
  return ref
      .watch(goldTypeRepositoryProvider)
      .watchPrivateTypes(householdId, membershipId);
}

/// The app's single [MarketPricesRepository] (Story 16.3). Overridden in
/// `bootstrap` with the Firestore adapter; without an override it never has
/// a price.
@Riverpod(keepAlive: true)
MarketPricesRepository marketPricesRepository(Ref ref) =>
    const UnavailableMarketPrices();

/// The shared price snapshot, through one listener outside the `LedgerStore`
/// (AD-31). Only a signed-in user may read it, so a signed-out app shows an
/// empty one. Offline it is the cached snapshot.
@Riverpod(keepAlive: true)
Stream<MarketSnapshot> marketSnapshot(Ref ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  if (uid == null) return Stream.value(const MarketSnapshot());
  return ref.watch(marketPricesRepositoryProvider).watch();
}

/// Every gold type the signed-in member can use, by code: the Household
/// ones first, then their private ones (a Household type wins on a clash,
/// [lookupGoldType]). Empty while either list is loading.
@Riverpod(keepAlive: true)
Map<String, GoldType> goldTypesByCode(Ref ref) {
  var shared = ref.watch(householdGoldTypesProvider).value ?? const [];
  final private = ref.watch(privateGoldTypesProvider).value ?? const [];
  // The price of a Household type is the rate in force (Story 16.4); a
  // private type keeps the price of its document.
  final autoApply = ref.watch(autoApplyMarketPricesProvider).value ?? false;
  final main = ref.watch(
    currentHouseholdProvider.select(
      (household) => household.value?.mainCurrency,
    ),
  );
  if (autoApply && main != null && shared.isNotEmpty) {
    shared = market.effectiveGoldTypes(
      shared,
      snapshot:
          ref.watch(marketSnapshotProvider).value ?? const MarketSnapshot(),
      mainCurrency: main,
      vndRate: ref.watch(currencyRatesProvider).value?['VND'],
      now: ref.watch(appClockProvider)(),
      autoApply: true,
    );
  }
  return {
    for (final type in private) type.code: type,
    for (final type in shared) type.code: type,
  };
}

/// The market quote for [code] (an ISO currency or a gold type of the
/// signed-in member): the rate the snapshot suggests and when it was
/// fetched; `null` when the item follows no price, the snapshot has none for
/// it, or none is open (Story 16.4).
@riverpod
market.MarketQuote? marketQuote(Ref ref, String code) {
  final main = ref.watch(
    currentHouseholdProvider.select(
      (household) => household.value?.mainCurrency,
    ),
  );
  final snapshot = ref.watch(marketSnapshotProvider).value;
  if (main == null || snapshot == null) return null;
  if (!isGoldCode(code)) {
    return market.marketRateToMain(snapshot, mainCurrency: main, code: code);
  }
  final type = ref.watch(goldTypesByCodeProvider.select((t) => t[code]));
  if (type == null) return null;
  return market.goldMarketQuote(
    type,
    snapshot,
    mainCurrency: main,
    vndRate: ref.watch(currencyRatesProvider).value?['VND'],
  );
}

/// Whether the signed-in user is the owner of the open household.
@riverpod
bool currentUserIsOwner(Ref ref) => ref.watch(
  currentHouseholdProvider.select(
    (household) => household.value?.role == HouseholdRole.owner,
  ),
);

/// The rows of the price update sheet (S53), and the count of the S24 strip:
/// what the owner could apply now (Story 16.4). Empty for everyone else, for
/// a snapshot that never had a price, and never lists a private gold type.
@riverpod
List<market.PriceSuggestion> priceSuggestions(Ref ref) {
  if (!ref.watch(currentUserIsOwnerProvider)) return const [];
  final main = ref.watch(
    currentHouseholdProvider.select(
      (household) => household.value?.mainCurrency,
    ),
  );
  final snapshot = ref.watch(marketSnapshotProvider).value;
  if (main == null || snapshot == null) return const [];
  return market.priceSuggestions(
    docs: ref.watch(currencyRateDocsProvider).value ?? const {},
    goldTypes: ref.watch(householdGoldTypesProvider).value ?? const [],
    snapshot: snapshot,
    mainCurrency: main,
    now: ref.watch(appClockProvider)(),
    vndRate: ref.watch(currencyRatesProvider).value?['VND'],
  );
}

/// The snapshot time the owner dismissed the S24 strip for ("Để sau"); the
/// strip comes back with a newer snapshot. Kept in memory only.
@Riverpod(keepAlive: true)
class PriceStripDismissed extends _$PriceStripDismissed {
  @override
  DateTime? build() => null;

  /// Hides the strip until a snapshot newer than [updatedAt] arrives.
  // ignore: use_setters_to_change_properties
  void dismiss(DateTime? updatedAt) => state = updatedAt;
}

/// How many items the S24 strip announces: the rows the owner can apply
/// now. Zero (no strip) while auto-apply is on, when nothing can be applied
/// or when the owner dismissed it for this snapshot.
@riverpod
int priceStripCount(Ref ref) {
  if (ref.watch(autoApplyMarketPricesProvider).value ?? false) return 0;
  final updatedAt = ref.watch(
    marketSnapshotProvider.select((snapshot) => snapshot.value?.updatedAt),
  );
  if (updatedAt != null &&
      ref.watch(priceStripDismissedProvider) == updatedAt) {
    return 0;
  }
  return ref
      .watch(priceSuggestionsProvider)
      .where((row) => row.selectable)
      .length;
}

/// Every household membership of the signed-in user, whatever its status:
/// `null` while nobody is signed in, loading until the server answered,
/// then every change.
///
/// Like the consent state, Firestore is read only after sign-in, and only
/// the user's own member documents.
@Riverpod(keepAlive: true)
Stream<List<HouseholdMembership>?> householdMemberships(Ref ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  if (uid == null) return Stream.value(null);
  return ref.watch(householdRepositoryProvider).watchMemberships(uid);
}

/// The invite code of an invite link (`/join/<code>`) the user opened,
/// kept in memory only (never on disk or in `localStorage`) through sign-in
/// and consent, so S4 opens with it afterwards.
///
/// The router keeps the code of every `/join/<code>` location it sees. Only
/// S4 clears it: after joining, on "Mở Hộ" and on its ways out.
@Riverpod(keepAlive: true)
class PendingInviteCode extends _$PendingInviteCode {
  @override
  String? build() => null;

  /// Keeps [code].
  void set(String code) {
    if (state != code) state = code;
  }

  /// Forgets the code.
  void clear() {
    if (state != null) state = null;
  }
}

/// The ID of the OAuth request of a `/connect-ai?request=<id>` link (S43)
/// the user opened before signing in, kept in memory only so S43 opens once
/// sign-in and consent are done. The router keeps it; S43 clears it when it
/// opens.
@Riverpod(keepAlive: true)
class PendingMcpRequest extends _$PendingMcpRequest {
  @override
  String? build() => null;

  /// Keeps [requestId].
  void set(String requestId) {
    if (state != requestId) state = requestId;
  }

  /// Forgets the request.
  void clear() {
    if (state != null) state = null;
  }
}

/// The household of this session ([currentHouseholdIdOf]): the one the user
/// chose in S9, created in S3, or joined or opened in S4; `null` until then.
/// Kept in memory only, and starts again from `null` whenever the signed-in
/// user changes.
@Riverpod(keepAlive: true)
class PreferredHouseholdId extends _$PreferredHouseholdId {
  @override
  String? build() {
    ref.watch(authStateProvider.select((auth) => auth.value?.uid));
    return null;
  }

  /// Opens [householdId] from now on and, when it changed, saves it as the
  /// household the user used last (`users/{uid}.last_household_id`) without
  /// waiting. A refused save is reported by the repository with its error
  /// code only; the session keeps [householdId] all the same.
  void set(String householdId) {
    if (state == householdId) return;
    state = householdId;
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return;
    unawaited(
      ref
          .read(userSettingsRepositoryProvider)
          .saveLastHousehold(uid, householdId),
    );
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
@Riverpod(keepAlive: true)
Future<String?> lastUsedHouseholdId(Ref ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  if (uid == null) return Future.value();
  final Stream<UserSettings> settings;
  try {
    settings = ref.watch(userSettingsRepositoryProvider).watch(uid);
  } on Object {
    // Not readable: the newest household opens instead.
    return Future.value();
  }
  // Answers with the first event, without waiting for the listener to stop
  // (no `cancelOnError`, which would hold the error back until then).
  final first = Completer<String?>();
  void answer(String? householdId) {
    if (!first.isCompleted) first.complete(householdId);
  }

  late final StreamSubscription<UserSettings> subscription;
  subscription = settings.listen(
    (value) {
      answer(value.lastHouseholdId);
      unawaited(subscription.cancel());
    },
    // Not readable: the newest household opens instead.
    onError: (Object _) {
      answer(null);
      unawaited(subscription.cancel());
    },
    onDone: () => answer(null),
  );
  ref.onDispose(() => unawaited(subscription.cancel()));
  return first.future;
}

/// The ID of the household the app shows ([currentHouseholdIdOf], with the
/// [preferredHouseholdIdProvider] and the [lastUsedHouseholdIdProvider]):
/// loading while the memberships or the household used last load (and
/// while nobody is signed in), `null` when the user has no active
/// membership, an error when the memberships cannot be read.
@Riverpod(keepAlive: true)
AsyncValue<String?> currentHouseholdId(Ref ref) {
  final memberships = ref.watch(householdMembershipsProvider);
  final lastUsed = ref.watch(lastUsedHouseholdIdProvider);
  if (memberships.hasError) {
    return AsyncError(memberships.error!, memberships.stackTrace!);
  }
  final list = memberships.value;
  if (memberships.isLoading || list == null || lastUsed.isLoading) {
    return const AsyncLoading();
  }
  return AsyncData(
    currentHouseholdIdOf(
      list,
      preferred: ref.watch(preferredHouseholdIdProvider),
      lastUsed: lastUsed.hasError ? null : lastUsed.value,
    ),
  );
}

/// The household the app shows, as the signed-in user sees it: `null`
/// while there is none, its ID is not known yet or nobody is signed in,
/// loading until it is read, then every change. Screens read it through
/// `shownHouseholdOf`, which treats loading and errors as no household.
@Riverpod(keepAlive: true)
Stream<CurrentHousehold?> currentHousehold(Ref ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  // Signed out, the household ID is not watched: on sign-out it changes in
  // the same frame, which would rebuild this provider twice in that frame.
  if (uid == null) return Stream.value(null);
  final householdId = ref.watch(
    currentHouseholdIdProvider.select((id) => id.value),
  );
  if (householdId == null) return Stream.value(null);
  return ref
      .watch(householdRepositoryProvider)
      .watchHousehold(householdId, uid);
}

/// The household [householdId] as the signed-in user sees it, for the
/// household list (S9): `null` while nobody is signed in or when it cannot
/// be shown, loading until it is read, then every change.
@riverpod
Stream<CurrentHousehold?> householdById(Ref ref, String householdId) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  if (uid == null) return Stream.value(null);
  return ref
      .watch(householdRepositoryProvider)
      .watchHousehold(householdId, uid);
}

/// The households S9 lists ([householdChoicesOf]), the current one marked:
/// loading while the memberships load or while any household of an
/// `active` membership has not been read yet; an error when the
/// memberships cannot be read. A household that cannot be read or shown is
/// left out.
@riverpod
AsyncValue<List<HouseholdChoice>> householdChoices(Ref ref) {
  final memberships = ref.watch(householdMembershipsProvider);
  if (memberships.hasError) {
    return AsyncError(memberships.error!, memberships.stackTrace!);
  }
  final list = memberships.value;
  if (memberships.isLoading || list == null) return const AsyncLoading();
  final currentId = ref.watch(
    currentHouseholdIdProvider.select((id) => id.value),
  );
  final households = <String, CurrentHousehold?>{};
  var loading = false;
  for (final membership in list) {
    if (!membership.isActive) continue;
    final household = ref.watch(householdByIdProvider(membership.householdId));
    if (!household.hasValue && !household.hasError) loading = true;
    households[membership.householdId] = household.hasError
        ? null
        : household.value;
  }
  if (loading) return const AsyncLoading();
  return AsyncData(
    householdChoicesOf(
      memberships: list,
      households: households,
      currentId: currentId,
    ),
  );
}

/// The app's single [HouseholdMembersRepository] (members and invites of
/// a household). Overridden in `bootstrap` with the Firestore adapter.
@Riverpod(keepAlive: true)
HouseholdMembersRepository membersRepository(Ref ref) =>
    throw UnimplementedError('membersRepositoryProvider must be overridden.');

/// The app's single [AccountRepository] (the user's own account, Story
/// 5.4). Overridden in `bootstrap` with the Firestore adapter.
@Riverpod(keepAlive: true)
AccountRepository accountRepository(Ref ref) =>
    throw UnimplementedError('accountRepositoryProvider must be overridden.');

/// Whether the signed-in user's account carries the tombstone of
/// `deleteAccount` (Story 5.4): `false` while nobody is signed in, loading
/// until the repository answers, then every change.
@Riverpod(keepAlive: true)
Stream<bool> accountDeleted(Ref ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  if (uid == null) return Stream.value(false);
  return ref.watch(accountRepositoryProvider).watchAccountDeleted(uid);
}

/// Opens the system share sheet with [text]; returns whether it opened.
typedef TextSharer = Future<bool> Function(String text);

/// Shares through the system share sheet (Android) or the Web Share API
/// (web). `false` when it cannot open, such as a browser without Web
/// Share (no e-mail fallback); every answer of a sheet that opened
/// (shared, dismissed, or `unavailable`, which the plugin gives when the
/// platform cannot tell, as the web always does after a share) is `true`.
/// Tests override it.
@Riverpod(keepAlive: true)
TextSharer textSharer(Ref ref) => (text) async {
  try {
    await SharePlus.instance.share(
      ShareParams(text: text, mailToFallbackEnabled: false),
    );
    return true;
  } on Object {
    return false;
  }
};

/// Hands the files of an export to the user (Story 5.1): the system share
/// sheet on Android, a download of each file on the web
/// ([createFileSharer]). Tests override it.
@Riverpod(keepAlive: true)
FileSharer fileSharer(Ref ref) => createFileSharer();

/// Lets the owner pick the spreadsheet to import (Story 9.1): the system
/// file picker. Tests override it.
@Riverpod(keepAlive: true)
ImportFilePicker importFilePicker(Ref ref) => const SystemImportFilePicker();

/// Where invite links lead: on web, the origin of the page itself (right
/// for a preview build as for production); elsewhere the web app of the
/// flavor ([webOriginOf]). `null` when the page is not http(s), so invites
/// carry only their code. Tests override it.
@Riverpod(keepAlive: true)
Uri? inviteLinkOrigin(Ref ref) {
  if (ref.watch(isWebProvider)) {
    final page = Uri.base;
    final http = page.isScheme('https') || page.isScheme('http');
    return http ? Uri.parse(page.origin) : null;
  }
  return webOriginOf(ref.watch(flavorProvider));
}

/// The privacy policy that S2, S34 and S8 open (Story 5.5):
/// `config/app.privacy_policy_url` when it is set, otherwise the page of the
/// web app ([defaultPrivacyPolicyUrl] of [inviteLinkOriginProvider]: the
/// page origin on web, the web app of the flavor elsewhere); `null` when
/// there is neither.
@Riverpod(keepAlive: true)
Uri? privacyPolicyUrl(Ref ref) =>
    ref.watch(
      consentStateProvider.select(
        (state) => state.value?.policy.privacyPolicyUrl,
      ),
    ) ??
    defaultPrivacyPolicyUrl(ref.watch(inviteLinkOriginProvider));

/// Keeps error reports and usage statistics in line with the consent state
/// (AD-17): each is on only while its consent is on; loading, a read error,
/// no consent and signed out all turn both off.
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
void consentCollection(Ref ref) {
  final reporter = ref.watch(errorReporterProvider);
  final analytics = ref.watch(analyticsServiceProvider);
  bool? errorReportsOn;
  bool? analyticsOn;
  var pending = Future<void>.value();
  ref.listen(consentStateProvider, (_, next) {
    final state = next.isLoading || next.hasError ? null : next.value;
    final errorReports = state?.errorReportsEnabled ?? false;
    final usage = state?.analyticsEnabled ?? false;
    if (errorReports == errorReportsOn && usage == analyticsOn) return;
    errorReportsOn = errorReports;
    analyticsOn = usage;
    // One switch at a time, in order, so a quick on-off cannot end on.
    pending = pending.then((_) async {
      // Neither switch throws by contract; keep the chain alive anyway.
      try {
        await reporter.setCollectionEnabled(enabled: errorReports);
      } on Object {
        // Ignored, see above.
      }
      try {
        await analytics.setCollectionEnabled(enabled: usage);
      } on Object {
        // Ignored, see above.
      }
    });
  }, fireImmediately: true);
}

/// Returns the current local time.
typedef AppClock = DateTime Function();

/// The clock the screens read "today" from, such as the current period in
/// the book. Tests override it.
@Riverpod(keepAlive: true)
AppClock appClock(Ref ref) => DateTime.now;

/// Today on the device's local calendar by the [appClockProvider], worked
/// out again right after each midnight, so the ranges of the book and the
/// reports that hold today follow the day while the app stays open.
@Riverpod(keepAlive: true)
CalendarDay appToday(Ref ref) {
  final now = ref.watch(appClockProvider)();
  final local = now.toLocal();
  final midnight = DateTime(local.year, local.month, local.day + 1);
  final timer = Timer(midnight.difference(local), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return CalendarDay.localDateOf(now);
}

/// Opens a link outside the app; returns whether it opened.
typedef LinkOpener = Future<bool> Function(Uri uri);

/// Opens links in the external browser. Tests override it.
@Riverpod(keepAlive: true)
LinkOpener linkOpener(Ref ref) =>
    (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

/// The app's single [UserSettingsRepository]. Overridden in `bootstrap`
/// with the Firestore adapter.
@Riverpod(keepAlive: true)
UserSettingsRepository userSettingsRepository(Ref ref) =>
    throw UnimplementedError(
      'userSettingsRepositoryProvider must be overridden.',
    );

/// The signed-in user's [UserSettings]: `null` while nobody is signed in,
/// loading until the repository answers, then every change, including
/// changes made on another device.
///
/// Like the consent state, Firestore is read only after sign-in.
@Riverpod(keepAlive: true)
Stream<UserSettings?> userSettings(Ref ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  if (uid == null) return Stream.value(null);
  return ref.watch(userSettingsRepositoryProvider).watch(uid);
}

/// The settings the app applies now: the signed-in user's, or
/// [UserSettings.defaults] (follow the device) while nobody is signed in,
/// while they load and when they cannot be read.
@Riverpod(keepAlive: true)
UserSettings currentUserSettings(Ref ref) {
  final settings = ref.watch(userSettingsProvider);
  if (settings.isLoading || settings.hasError) return UserSettings.defaults;
  return settings.value ?? UserSettings.defaults;
}

/// Whether Remote Config `plan_source_enabled` is on: the Plan then comes
/// from the household's plan document (Story 18.1); off, every household is
/// Free.
@Riverpod(keepAlive: true)
bool planSourceEnabled(Ref ref) => ref.watch(
  currentFeatureFlagsProvider.select((flags) => flags.planSourceEnabled),
);

/// The reader of a household's Plan (AD-29, Story 18.1): the Firestore
/// adapter while `plan_source_enabled` is on, otherwise the Free one. Tests
/// override it.
@Riverpod(keepAlive: true)
PlanReader planReader(Ref ref) {
  if (!ref.watch(planSourceEnabledProvider)) {
    return const FreeHouseholdPlanReader();
  }
  return FirestoreHouseholdPlanReader(
    reporter: ref.watch(errorReporterProvider),
  );
}

/// The user's own Plan sources and the `applyEntitlement` Command (S55).
/// Overridden in `bootstrap` with the Firestore adapter; without an override
/// it has no entitlements.
@Riverpod(keepAlive: true)
PlanEntitlementsRepository planEntitlementsRepository(Ref ref) =>
    MemoryPlanEntitlementsRepository();

/// Whether the user may use the paid colour themes: while the open
/// household has a paid plan once `plan_source_enabled` is on, never before.
@Riverpod(keepAlive: true)
ThemeEntitlement themeEntitlement(Ref ref) {
  if (!ref.watch(planSourceEnabledProvider)) {
    return const FreeThemeEntitlement();
  }
  final reader = ref.watch(planReaderProvider);
  final ids = StreamController<String?>.broadcast();
  ref
    ..listen(currentHouseholdIdProvider, (_, next) {
      if (!next.isLoading) ids.add(next.value);
    })
    ..onDispose(() => unawaited(ids.close()));
  return PlanThemeEntitlement(reader, () async* {
    final current = ref.read(currentHouseholdIdProvider);
    yield current.isLoading ? null : current.value;
    yield* ids.stream;
  });
}

/// Whether the paid colour themes are unlocked now: `false` until the
/// entitlement answers and when it fails.
@Riverpod(keepAlive: true)
Stream<bool> paidThemesUnlocked(Ref ref) =>
    ref.watch(themeEntitlementProvider).watchPaidThemes();

/// The device's language codes, in the user's order (`['vi']`, `['fr',
/// 'en']`), updated as soon as they change while the app is open.
@Riverpod(keepAlive: true)
class DeviceLanguages extends _$DeviceLanguages {
  @override
  List<String> build() {
    final binding = WidgetsBinding.instance;
    final observer = _LocalesObserver((locales) => state = _codesOf(locales));
    binding.addObserver(observer);
    ref.onDispose(() => binding.removeObserver(observer));
    return _codesOf(binding.platformDispatcher.locales);
  }

  static List<String> _codesOf(List<Locale>? locales) => [
    for (final locale in locales ?? const <Locale>[]) locale.languageCode,
  ];
}

class _LocalesObserver with WidgetsBindingObserver {
  new(this.onChange);

  final void Function(List<Locale>? locales) onChange;

  @override
  void didChangeLocales(List<Locale>? locales) => onChange(locales);
}

/// The language the app is shown in: the user's choice when signed in and
/// read, otherwise the first device language the app has, otherwise
/// Vietnamese (FR-43).
@Riverpod(keepAlive: true)
AppLanguage appLanguage(Ref ref) => appLanguageFor(
  chosen: ref.watch(currentUserSettingsProvider.select((s) => s.language)),
  deviceLanguageCodes: ref.watch(deviceLanguagesProvider),
);

/// How category icons are coloured (`category_icon_style`, Story 4.21): the
/// signed-in user's choice, [CategoryIconStyle.byCategory] until they choose
/// or for a value this app does not know. Every `CategoryIcon` watches it, so
/// a change shows at once on every screen.
@Riverpod(keepAlive: true)
CategoryIconStyle categoryIconStyle(Ref ref) =>
    ref.watch(currentUserSettingsProvider.select((s) => s.categoryIconStyle));

/// Keeps the language of the Firebase Auth emails (verification, password
/// reset) in line with the language the app is shown in.
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
void authEmailLanguage(Ref ref) {
  final auth = ref.watch(authServiceProvider);
  ref.listen(
    appLanguageProvider,
    (_, language) => auth.useLanguage(language.code),
    fireImmediately: true,
  );
}

/// The app's single [PendingChangesRepository]: the outbox of the ledger
/// (AD-20), which `bootstrap` overrides it with; by default a
/// [MemoryPendingChangesRepository], where nothing waits. Tests override
/// it.
@Riverpod(keepAlive: true)
PendingChangesRepository pendingChangesRepository(Ref ref) =>
    MemoryPendingChangesRepository();

/// The changes on this device that are not on the server yet, by household:
/// loading until the repository answers, then every change. The book shows the
/// count of the household open; the long-unsynced warning reads the age of
/// the oldest.
@Riverpod(keepAlive: true)
Stream<PendingChanges> pendingChanges(Ref ref) =>
    ref.watch(pendingChangesRepositoryProvider).watch();

/// How many changes on this device, in every household, are not on the
/// server yet: loading until the repository answers, then every change.
/// Sign-out waits for 0; the sidebar footer shows it.
@Riverpod(keepAlive: true)
Stream<int> pendingChangeCount(Ref ref) =>
    ref.watch(pendingChangesRepositoryProvider).watchCount();

/// How long the oldest change may wait before Safari on an iPhone warns
/// about it (EXPERIENCE §Đồng bộ, N = 24 hours).
const Duration staleSyncAfter = Duration(hours: 24);

/// The long-unsynced warning: how many changes wait (`count`) and whether
/// the app runs in a Safari tab (`inTab`), where Safari may delete them.
typedef StaleSyncWarning = ({int count, bool inTab});

/// The long-unsynced warning of Safari on an iPhone (AD-18): non-`null`
/// while the app runs in Safari on an iPhone (a tab or the Home Screen)
/// and the oldest change waiting is at least [staleSyncAfter] old by the
/// [appClockProvider]. It is worked out again right when the oldest change
/// crosses that age.
@Riverpod(keepAlive: true)
StaleSyncWarning? staleSyncWarning(Ref ref) {
  final hint = ref.watch(homeScreenHintServiceProvider);
  if (!hint.onIphoneSafari) return null;
  final pending = ref.watch(pendingChangesProvider).value;
  final oldest = pending?.oldestPendingAt;
  if (pending == null || oldest == null || pending.total == 0) return null;
  final now = ref.watch(appClockProvider)();
  final due = oldest.add(staleSyncAfter);
  if (now.isBefore(due)) {
    final timer = Timer(due.difference(now), ref.invalidateSelf);
    ref.onDispose(timer.cancel);
    return null;
  }
  return (count: pending.total, inTab: hint.inIphoneSafariTab);
}

/// The app's single [SyncIssuesRepository]: the outbox of the ledger
/// (AD-20, Story 3.12), the same instance as the
/// [pendingChangesRepositoryProvider], which `bootstrap` overrides it with;
/// by default a [MemorySyncIssuesRepository], where nothing was refused.
/// Tests override it.
@Riverpod(keepAlive: true)
SyncIssuesRepository syncIssuesRepository(Ref ref) =>
    MemorySyncIssuesRepository();

/// The refused batches and the receipts of this device, every household
/// together: loading until the repository answers, then every change.
/// S36 counts the refused batches of every household.
@Riverpod(keepAlive: true)
Stream<SyncIssues> syncIssues(Ref ref) =>
    ref.watch(syncIssuesRepositoryProvider).watchIssues();

/// What the open household shows of its sync issues
/// ([sync_issues.syncReview]): the rows whose edit was not kept or was
/// refused, the batches to review, and "N thay đổi cần xem lại".
/// [SyncReview.none] while no household is open or the issues or the
/// ledger load.
@Riverpod(keepAlive: true)
SyncReview syncReview(Ref ref) {
  final scope = ref.watch(ledgerScopeProvider);
  if (scope == null) return SyncReview.none;
  final issues = ref.watch(syncIssuesProvider).value;
  if (issues == null) return SyncReview.none;
  final snapshot = ref.watch(ledgerStateProvider).value?.snapshot;
  if (snapshot == null) return SyncReview.none;
  return sync_issues.syncReview(
    issues.of(scope.householdId),
    snapshot,
    scope.uid,
  );
}

/// Runs [PendingChangesRepository.settle] while someone is signed in
/// (AD-20): once at start, when the household shown is known (when one is
/// open, after every channel of its [ledgerStoreProvider] had a snapshot
/// from the server, so a lost cache was noticed first), each time the
/// device is online again, and each time the app comes back to the
/// foreground (Story 3.12: a refused batch is told why, a batch refused for
/// a fast clock goes out once the clock is right).
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
void outboxSettler(Ref ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  if (uid == null) return;
  final outbox = ref.watch(pendingChangesRepositoryProvider);
  var disposed = false;
  ref.onDispose(() => disposed = true);
  void settle() {
    if (!disposed) unawaited(outbox.settle());
  }

  ref.listen(isOnlineProvider, (previous, next) {
    if (next.value == true && previous?.value == false) settle();
  });

  try {
    final lifecycle = AppLifecycleListener(onResume: settle);
    ref.onDispose(lifecycle.dispose);
  } on Object {
    // No widgets binding (a test without one): no foreground to wait for.
  }

  // A store disposed before it synced (another household opened meanwhile)
  // hands over to the store open now.
  void settleOnceSynced() {
    // Signed out meanwhile: nothing to settle for this user.
    if (disposed || ref.read(authStateProvider).value?.uid != uid) return;
    final store = ref.read(ledgerStoreProvider);
    if (store == null) {
      settle();
      return;
    }
    unawaited(
      store.serverSynced(LedgerChannel.values.toSet()).then((synced) {
        if (disposed) return;
        if (synced) {
          settle();
        } else {
          settleOnceSynced();
        }
      }),
    );
  }

  var started = false;
  ref.listen(currentHouseholdIdProvider, (_, next) {
    if (started || next.isLoading) return;
    started = true;
    settleOnceSynced();
  }, fireImmediately: true);
}

/// The app's single [ConnectivityService]: [AlwaysOnlineConnectivityService]
/// unless `bootstrap` overrides it with the platform's (`connectivity_plus`).
/// Tests override it.
@Riverpod(keepAlive: true)
ConnectivityService connectivityService(Ref ref) =>
    const AlwaysOnlineConnectivityService();

/// Whether the device is online: loading until the [ConnectivityService]
/// answers (at once), then every change. The `offline-banner` and its
/// screen-reader announcement read it.
@Riverpod(keepAlive: true)
Stream<bool> isOnline(Ref ref) =>
    ref.watch(connectivityServiceProvider).watchOnline();

/// The app's single [LocalDataRepository], which removes the data kept on
/// the device at sign-out. Overridden in `bootstrap` with the Firestore
/// adapter.
@Riverpod(keepAlive: true)
LocalDataRepository localDataRepository(Ref ref) =>
    throw UnimplementedError('localDataRepositoryProvider must be overridden.');

/// The app's single [PushService] (Story 12.3): removes this browser's Web
/// Push token, from the reminder settings of this device and from the
/// browser. Nothing to remove where the reminder is not Web Push.
@Riverpod(keepAlive: true)
PushService pushService(Ref ref) => DevicePushService(
  scheduler: ref.watch(reminderSchedulerProvider),
  clearStoredToken: () async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return;
    final id = await ref.read(deviceIdStoreProvider).read();
    // No token in the document: nothing to remove (and no document to
    // update, which the rules refuse).
    final saved = await ref
        .read(reminderSettingsRepositoryProvider)
        .watch(uid, id)
        .first;
    if (saved.pushToken == null) return;
    await ref.read(reminderSettingsRepositoryProvider).clearPushToken(uid, id);
  },
);

/// Reloads the web page; does nothing on other platforms.
typedef PageReloader = void Function();

/// Reloads the web page after sign-out, so a terminated Firestore web
/// instance is never used again. Tests override it.
@Riverpod(keepAlive: true)
PageReloader pageReloader(Ref ref) => reloadPage;

/// Restarts the whole app: drops every provider (so every listener
/// closes), awaits [whileStopped], then builds the app again from scratch
/// (on web, reloads the page instead).
typedef AppRestarter = Future<void> Function(
  Future<void> Function() whileStopped,
);

/// Restarts the app, for clearing the Firestore cache once a membership
/// ended (AD-15). `AppRestartScope` overrides it around the app's
/// `ProviderScope`; without that scope (tests) it only runs `whileStopped`.
@Riverpod(keepAlive: true)
AppRestarter appRestarter(Ref ref) =>
    (whileStopped) => whileStopped();

/// The app's single [HomeScreenHintService], which tells whether S5 ("Thêm
/// vào màn hình chính") should show. [NoHomeScreenHintService] (never) by
/// default; overridden in `bootstrap` with the browser's on web. Tests
/// override it.
@Riverpod(keepAlive: true)
HomeScreenHintService homeScreenHintService(Ref ref) =>
    const NoHomeScreenHintService();

/// Where the device keeps the app lock (FR-2, Story 12.1): in memory by
/// default; `bootstrap` overrides it with `shared_preferences`. Tests
/// override it.
@Riverpod(keepAlive: true)
AppLockRepository appLockRepository(Ref ref) => MemoryAppLockRepository();

/// The app lock read from the device before the app runs, so the first frame
/// is already covered: `null` (no lock) by default; `bootstrap` overrides it.
@Riverpod(keepAlive: true)
AppLockConfig? initialAppLock(Ref ref) => null;

/// The device's biometrics, for the app lock: none by default; `bootstrap`
/// overrides it. Tests override it.
@Riverpod(keepAlive: true)
BiometricAuthenticator biometricAuthenticator(Ref ref) =>
    const NoBiometricAuthenticator();

/// The Android window protection of the app lock (`FLAG_SECURE`): none by
/// default; `bootstrap` overrides it on Android. Tests override it.
@Riverpod(keepAlive: true)
SecureWindow secureWindow(Ref ref) => const NoSecureWindow();

/// The daily reminder of this device (Story 12.2): no local reminders by
/// default (web, tests); `bootstrap` overrides it on Android. Tests override
/// it.
@Riverpod(keepAlive: true)
ReminderScheduler reminderScheduler(Ref ref) => const NoReminderScheduler();

/// The surface outside the app that starts a quick record, the Android widget
/// (Story 12.4): none by default; `bootstrap` overrides it on Android. Tests
/// override it.
@Riverpod(keepAlive: true)
QuickRecordSurface quickRecordSurface(Ref ref) => const NoQuickRecordSurface();

/// The shortcuts of the app icon (Story 12.8): none by default; `bootstrap`
/// overrides it on Android. Tests override it.
@Riverpod(keepAlive: true)
AppShortcuts appShortcuts(Ref ref) => const NoAppShortcuts();

/// The ongoing quick-record notification (Story 12.6): none by default;
/// `bootstrap` overrides it on Android. Tests override it.
@Riverpod(keepAlive: true)
QuickNotification quickNotification(Ref ref) => const NoQuickNotification();

/// Where the reminder of this user on this device is kept
/// (`users/{uid}/devices/{deviceId}`): in memory by default; `bootstrap`
/// overrides it with the Firestore adapter. Tests override it.
@Riverpod(keepAlive: true)
ReminderSettingsRepository reminderSettingsRepository(Ref ref) =>
    MemoryReminderSettingsRepository();

/// Where this device keeps its ID (a UUID v7): a fixed one by default;
/// `bootstrap` overrides it with `shared_preferences`. Tests override it.
@Riverpod(keepAlive: true)
DeviceIdStore deviceIdStore(Ref ref) => const MemoryDeviceIdStore();

/// The app's single [FeatureFlags]: [BundledFeatureFlags] (the bundled
/// defaults) unless `bootstrap` overrides it with Remote Config. Tests
/// override it.
@Riverpod(keepAlive: true)
FeatureFlags featureFlags(Ref ref) => const BundledFeatureFlags();

/// The Remote Config values: loading until [FeatureFlags] answers (at once),
/// then every change.
@Riverpod(keepAlive: true)
Stream<FeatureFlagValues> featureFlagValues(Ref ref) =>
    ref.watch(featureFlagsProvider).watch();

/// The Remote Config values the app applies now: the latest, or
/// [FeatureFlagValues.defaults] while they load and if they fail.
@Riverpod(keepAlive: true)
FeatureFlagValues currentFeatureFlags(Ref ref) {
  final values = ref.watch(featureFlagValuesProvider);
  if (values.isLoading || values.hasError) return FeatureFlagValues.defaults;
  return values.value ?? FeatureFlagValues.defaults;
}

/// The version of the running build ([appVersion]). Tests override it.
@Riverpod(keepAlive: true)
AppVersion runningAppVersion(Ref ref) => AppVersion.tryParse(appVersion)!;

/// Whether this build is below `min_app_version`, so S7 replaces the whole
/// app. Never while the values load or fail (fail open).
@Riverpod(keepAlive: true)
bool updateRequired(Ref ref) => isUpdateRequired(
  ref.watch(currentFeatureFlagsProvider.select((v) => v.minAppVersion)),
  ref.watch(runningAppVersionProvider),
);

/// Starts updating the app; returns whether it could start.
typedef AppUpdateLauncher = Future<bool> Function();

/// What the S7 button does: on Android, opens the app's Google Play page
/// ([playStoreListing] of the flavor) through [linkOpenerProvider]; on web,
/// reloads the page into the newest build ([updateWebApp]). Tests override
/// it.
@Riverpod(keepAlive: true)
AppUpdateLauncher appUpdateLauncher(Ref ref) {
  if (ref.watch(isWebProvider)) {
    return () async {
      updateWebApp();
      return true;
    };
  }
  final listing = playStoreListing(ref.watch(flavorProvider));
  final open = ref.watch(linkOpenerProvider);
  return () => open(listing);
}

/// Whether a newer web build is ready, so the app offers to reload into it
/// through [appUpdateLauncherProvider]. Always `false` outside the web.
@Riverpod(keepAlive: true)
class WebUpdateReady extends _$WebUpdateReady {
  @override
  bool build() {
    if (ref.watch(isWebProvider)) {
      // After build: the build may be ready already.
      onWebUpdateReady(() => scheduleMicrotask(() => state = true));
    }
    return false;
  }
}

/// The ledger's data adapter (AD-14). `null` by default, so no ledger is
/// read; `bootstrap` overrides it with the Firestore adapter (its sync marks
/// shared with the [localDataRepositoryProvider]), tests with the memory
/// one.
@Riverpod(keepAlive: true)
LedgerBackend? ledgerBackend(Ref ref) => null;

/// The lock that keeps a background task from running twice at once on this
/// device (AD-21). [InProcessDeviceLock] by default; `bootstrap` overrides
/// it with the platform's (Web Locks on web).
@Riverpod(keepAlive: true)
DeviceLock deviceLock(Ref ref) => InProcessDeviceLock();

/// Whose ledger is open: the signed-in user, the household the app shows
/// ([currentHouseholdIdProvider]) and their `active` membership in it;
/// `null` while any of them is missing or loading.
@Riverpod(keepAlive: true)
LedgerScope? ledgerScope(Ref ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  if (uid == null) return null;
  final householdId = ref.watch(
    currentHouseholdIdProvider.select((id) => id.value),
  );
  if (householdId == null) return null;
  final membershipId = ref.watch(
    householdMembershipsProvider.select((memberships) {
      for (final membership
          in memberships.value ?? const <HouseholdMembership>[]) {
        if (membership.householdId == householdId &&
            membership.uid == uid &&
            membership.isActive) {
          return membership.membershipId;
        }
      }
      return null;
    }),
  );
  if (membershipId == null) return null;
  return LedgerScope(
    householdId: householdId,
    uid: uid,
    membershipId: membershipId,
  );
}

/// The single [LedgerStore] of the open household (AD-2): `null` without a
/// [ledgerBackendProvider] or a [ledgerScopeProvider]. A new scope (another
/// household, user or membership, or sign-out) disposes the old store, which
/// closes every listener and timer of its sync.
///
/// Watched by the root widget, so the sync runs while a household is open.
@Riverpod(keepAlive: true)
LedgerStore? ledgerStore(Ref ref) {
  final backend = ref.watch(ledgerBackendProvider);
  if (backend == null) return null;
  final scope = ref.watch(ledgerScopeProvider);
  if (scope == null) return null;
  final store = LedgerStore(backend.source(scope));
  ref.onDispose(() => unawaited(store.dispose()));
  return store;
}

/// The ledger of the open household: `null` while there is no
/// [ledgerStoreProvider], then the store's state and every change.
@Riverpod(keepAlive: true)
Stream<LedgerState?> ledgerState(Ref ref) {
  final store = ref.watch(ledgerStoreProvider);
  if (store == null) return Stream.value(null);
  return store.watch();
}

/// The [LedgerWriter] use cases write the open household's ledger through:
/// the backend's writer behind an [OptimisticLedgerWriter], so each batch
/// shows in the [ledgerStoreProvider] at once, and finding accounts
/// (deleted ones too) in that store. `null` while there is no store.
@Riverpod(keepAlive: true)
LedgerWriter? ledgerWriter(Ref ref) {
  final store = ref.watch(ledgerStoreProvider);
  final backend = ref.watch(ledgerBackendProvider);
  final scope = ref.watch(ledgerScopeProvider);
  if (store == null || backend == null || scope == null) return null;
  // The content-free "written" signal of the usage markers (Story 18.4).
  return SignalingLedgerWriter(
    OptimisticLedgerWriter(
      backend.writer(scope, (id) => store.current.snapshot.account(id)),
      store,
    ),
    onWritten: () =>
        unawaited(ref.read(usageMarkerRecorderProvider).onLedgerWritten()),
  );
}

/// The data adapter of the nutrition module (AD-35): `null` by default, so
/// nothing is read; `bootstrap` overrides it with the Firestore adapter,
/// tests with the memory one.
@Riverpod(keepAlive: true)
NutritionBackend? nutritionBackend(Ref ref) => null;

/// Whose nutrition data is open: the user and household of the
/// [ledgerScopeProvider], `null` while there is none.
@Riverpod(keepAlive: true)
NutritionScope? nutritionScope(Ref ref) => ref.watch(
  ledgerScopeProvider.select(
    (scope) => scope == null
        ? null
        : NutritionScope(householdId: scope.householdId, uid: scope.uid),
  ),
);

/// `settings/nutrition` of the open household: the module is off until the
/// owner turns it on (AD-35). Empty while there is no backend or scope.
@Riverpod(keepAlive: true)
Stream<NutritionSettings> nutritionSettings(Ref ref) {
  final backend = ref.watch(nutritionBackendProvider);
  final scope = ref.watch(nutritionScopeProvider);
  if (backend == null || scope == null) return const Stream.empty();
  return backend.watchSettings(scope);
}

/// The single [NutritionStore] of the open household (AD-35): `null` while
/// `settings/nutrition.enabled` is not true, and without a backend or scope.
/// Turning the module off, another household or leaving disposes the store,
/// which cancels its five listeners.
@Riverpod(keepAlive: true)
NutritionStore? nutritionStore(Ref ref) {
  final backend = ref.watch(nutritionBackendProvider);
  final scope = ref.watch(nutritionScopeProvider);
  final enabled = ref.watch(
    // While the settings reload (another household), the old value is not
    // this household's: count it as not enabled.
    nutritionSettingsProvider.select(
      (settings) => settings.isLoading ? null : settings.value?.enabled,
    ),
  );
  if (backend == null || scope == null || enabled != true) return null;
  final store = NutritionStore(backend.repository(scope));
  ref.onDispose(() => unawaited(store.dispose()));
  return store;
}

/// The [NutritionWriter] use cases write through: the backend's writer
/// behind an [OptimisticNutritionWriter], so each batch shows in the
/// [nutritionStoreProvider] at once. `null` while there is no store.
@Riverpod(keepAlive: true)
NutritionWriter? nutritionWriter(Ref ref) {
  final store = ref.watch(nutritionStoreProvider);
  final backend = ref.watch(nutritionBackendProvider);
  final scope = ref.watch(nutritionScopeProvider);
  if (store == null || backend == null || scope == null) return null;
  return OptimisticNutritionWriter(backend.writer(scope), store);
}

/// Publishes whether the member of the open [ledgerScopeProvider] takes
/// transfers into their private funds (Story 6.1). `null` by default, so
/// nothing is published; `bootstrap` overrides it with the Firestore
/// adapter bound to the scope, tests with a fake.
@Riverpod(keepAlive: true)
PrivateReceivingPublisher? privateReceivingPublisher(Ref ref) => null;

/// The account use cases (Story 3.4) on the [ledgerWriterProvider], with the
/// membership of the [ledgerScopeProvider] and the
/// [privateReceivingPublisherProvider] for private funds (Story 6.1): `null`
/// while there is no writer.
@Riverpod(keepAlive: true)
AccountUseCases? accountUseCases(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  if (writer == null) return null;
  return AccountUseCases(
    writer,
    membershipId: ref.watch(
      ledgerScopeProvider.select((scope) => scope?.membershipId),
    ),
    receiving: ref.watch(privateReceivingPublisherProvider),
  );
}

/// Deletes accounts for good (`purgeAccount`): `null` by default and while
/// no household is open; `bootstrap` overrides it with the Command.
@Riverpod(keepAlive: true)
AccountPurger? accountPurger(Ref ref) => null;

/// Turns shared accounts into private funds (`moveAccountToPrivate`):
/// `null` by default and while no household is open; `bootstrap` overrides
/// it with the Command.
@Riverpod(keepAlive: true)
AccountPrivatizer? accountPrivatizer(Ref ref) => null;

/// The gold type use cases (Story 16.1) on the [goldTypeRepositoryProvider]
/// and the [ledgerWriterProvider]: `null` while there is no writer.
@Riverpod(keepAlive: true)
GoldTypeUseCases? goldTypeUseCases(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  final scope = ref.watch(ledgerScopeProvider);
  if (writer == null || scope == null) return null;
  return GoldTypeUseCases(
    repository: ref.watch(goldTypeRepositoryProvider),
    writer: writer,
    householdId: scope.householdId,
    membershipId: scope.membershipId,
  );
}

/// The category use cases (Story 3.6) on the [ledgerWriterProvider]:
/// `null` while there is no writer.
@Riverpod(keepAlive: true)
CategoryUseCases? categoryUseCases(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  if (writer == null) return null;
  return CategoryUseCases(
    writer,
    householdId: ref.watch(
      ledgerScopeProvider.select((scope) => scope?.householdId),
    ),
  );
}

/// The transaction use cases (Story 3.8) on the [ledgerWriterProvider],
/// with the membership (Story 6.3) and the user (Story 6.5) of the
/// [ledgerScopeProvider]: `null` while there is no writer.
@Riverpod(keepAlive: true)
TransactionUseCases? transactionUseCases(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  if (writer == null) return null;
  return TransactionUseCases(
    writer,
    membershipId: ref.watch(
      ledgerScopeProvider.select((scope) => scope?.membershipId),
    ),
    uid: ref.watch(ledgerScopeProvider.select((scope) => scope?.uid)),
  );
}

/// The use case that confirms a proposal from an AI (Story 14.4) on the
/// transaction use cases and the [proposalRepositoryProvider]: `null` while
/// there is no writer.
@Riverpod(keepAlive: true)
ConfirmProposal? confirmProposal(Ref ref) {
  final useCases = ref.watch(transactionUseCasesProvider);
  final scope = ref.watch(ledgerScopeProvider);
  if (useCases == null || scope == null) return null;
  return ConfirmProposal(
    useCases,
    ref.watch(proposalRepositoryProvider),
    householdId: scope.householdId,
    membershipId: scope.membershipId,
    uid: scope.uid,
  );
}

/// The bulk edit use case (Story 11.2) on the [ledgerWriterProvider] for the
/// user of the [ledgerScopeProvider]: `null` while there is no writer.
@Riverpod(keepAlive: true)
BulkEditTransactions? bulkEditTransactions(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  if (writer == null) return null;
  return BulkEditTransactions(
    writer,
    uid: ref.watch(ledgerScopeProvider.select((scope) => scope?.uid)),
  );
}

/// The transaction template use cases (Story 3.14) on the
/// [ledgerWriterProvider]: `null` while there is no writer.
@Riverpod(keepAlive: true)
TemplateUseCases? templateUseCases(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  return writer == null ? null : TemplateUseCases(writer);
}

/// The budget use cases (Story 10.1) on the [ledgerWriterProvider]: `null`
/// while there is no writer.
@Riverpod(keepAlive: true)
BudgetUseCases? budgetUseCases(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  return writer == null ? null : BudgetUseCases(writer);
}

/// The day note use cases (Story 11.3) on the [ledgerWriterProvider]: `null`
/// while there is no writer.
@Riverpod(keepAlive: true)
DayNoteUseCases? dayNoteUseCases(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  return writer == null ? null : DayNoteUseCases(writer);
}

/// The event use cases (Story 15.2) on the [ledgerWriterProvider]: `null`
/// while there is no writer.
@Riverpod(keepAlive: true)
EventUseCases? eventUseCases(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  return writer == null ? null : EventUseCases(writer);
}

/// The guest use cases (Story 15.4) on the [ledgerWriterProvider]: `null`
/// while there is no writer.
@Riverpod(keepAlive: true)
EventGuestUseCases? eventGuestUseCases(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  return writer == null ? null : EventGuestUseCases(writer);
}

/// The recurring rule use cases (Story 8.1) on the [ledgerWriterProvider]:
/// `null` while there is no writer. Today comes from [appClockProvider].
@Riverpod(keepAlive: true)
RecurringRuleUseCases? recurringRuleUseCases(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  return writer == null
      ? null
      : RecurringRuleUseCases(writer, clock: ref.watch(appClockProvider));
}

/// The use cases that skip or edit one recurring occurrence (Story 8.3) on
/// the [ledgerWriterProvider]: `null` while there is no writer, ledger scope
/// or household (its main currency).
@Riverpod(keepAlive: true)
RecurringOccurrenceUseCases? recurringOccurrenceUseCases(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  final scope = ref.watch(ledgerScopeProvider);
  final currency = ref.watch(
    currentHouseholdProvider.select(
      (household) => household.value?.mainCurrency,
    ),
  );
  if (writer == null || scope == null || currency == null) return null;
  return RecurringOccurrenceUseCases(
    writer,
    uid: scope.uid,
    mainCurrency: currency,
  );
}

/// The installment use cases (Story 7.4) on the [ledgerWriterProvider]:
/// `null` while there is no writer.
@Riverpod(keepAlive: true)
InstallmentUseCases? installmentUseCases(Ref ref) {
  final writer = ref.watch(ledgerWriterProvider);
  return writer == null ? null : InstallmentUseCases(writer);
}

/// Where the unsaved record form is kept on this device: in memory by
/// default; `bootstrap` overrides it with `shared_preferences` (memory only
/// on a shared computer). Tests override it.
@Riverpod(keepAlive: true)
RecordDraftRepository recordDraftRepository(Ref ref) =>
    MemoryRecordDraftRepository();

/// Whether this run of the app has already looked for a record draft to
/// open again (or opened the record form): it looks once per process, so a
/// draft left by an app that was stopped opens S11 by itself once.
@Riverpod(keepAlive: true)
class RecordDraftChecked extends _$RecordDraftChecked {
  @override
  bool build() => false;

  /// Notes that the check is done.
  void markChecked() {
    if (!state) state = true;
  }
}

/// Where the collapsed account sections are kept on this device: in memory
/// by default; `bootstrap` overrides it with `shared_preferences` (memory
/// only on a shared computer). Tests override it.
@Riverpod(keepAlive: true)
CollapsedGroupsRepository collapsedGroupsRepository(Ref ref) =>
    MemoryCollapsedGroupsRepository();

/// The account sections whose collapsed state differs from the default
/// ([isSectionCollapsed]) for the signed-in user in the open household,
/// of S24: empty until the device answers, and while nobody
/// is signed in or no household is open. [toggle] keeps the change on this
/// device only (FR-7).
@Riverpod(keepAlive: true)
class CollapsedGroups extends _$CollapsedGroups {
  String? _uid;
  String? _householdId;
  bool _changed = false;

  @override
  Set<String> build() {
    final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
    final householdId = ref.watch(
      currentHouseholdIdProvider.select((id) => id.value),
    );
    _uid = uid;
    _householdId = householdId;
    _changed = false;
    if (uid != null && householdId != null) {
      unawaited(
        ref.read(collapsedGroupsRepositoryProvider).read(uid, householdId).then(
          (keys) {
            // A toggle before the device answered wins.
            if (!ref.mounted || _changed) return;
            if (_uid == uid && _householdId == householdId) state = keys;
          },
        ),
      );
    }
    return const {};
  }

  /// Collapses section [key] when it is open, opens it when collapsed.
  void toggle(String key) {
    final uid = _uid;
    final householdId = _householdId;
    if (uid == null || householdId == null) return;
    _changed = true;
    final next = {...state};
    if (!next.remove(key)) next.add(key);
    state = next;
    unawaited(
      ref.read(collapsedGroupsRepositoryProvider).save(uid, householdId, next),
    );
  }
}

/// Runs the open household's background tasks after the server snapshots
/// they need, under the [deviceLockProvider]; `null` while there is no
/// [ledgerStoreProvider].
@Riverpod(keepAlive: true)
BackgroundTaskRunner? backgroundTaskRunner(Ref ref) {
  final store = ref.watch(ledgerStoreProvider);
  final scope = ref.watch(ledgerScopeProvider);
  if (store == null || scope == null) return null;
  return BackgroundTaskRunner(
    store: store,
    lock: ref.watch(deviceLockProvider),
    householdId: scope.householdId,
  );
}

/// Where the signed-in user's note suggestions are kept (Story 3.15): in
/// memory by default; `bootstrap` overrides it with the Firestore adapter
/// (`users/{uid}/note_suggestions`). Tests override it.
@Riverpod(keepAlive: true)
NoteSuggestionRepository noteSuggestionRepository(Ref ref) =>
    MemoryNoteSuggestionRepository();

/// The signed-in user's note suggestions for the open household, used last
/// first: empty while nobody is signed in or no household is open, then
/// every change. Only S11 reads it; [suggestNotes] picks what to show.
@Riverpod(keepAlive: true)
Stream<List<NoteSuggestion>> noteSuggestions(Ref ref) {
  final scope = ref.watch(
    ledgerScopeProvider.select(
      (scope) => scope == null
          ? null
          : (uid: scope.uid, householdId: scope.householdId),
    ),
  );
  if (scope == null) return Stream.value(const []);
  return ref
      .watch(noteSuggestionRepositoryProvider)
      .watch(scope.uid, scope.householdId)
      .map((stored) => stored.items);
}

/// Keeps the note suggestions of the signed-in user in the open household
/// up to date with its ledger ([NoteSuggestionHarvester], Story 3.15);
/// `null` while there is no [backgroundTaskRunnerProvider]. A new household,
/// user or sign-out disposes the old harvester.
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
NoteSuggestionHarvester? noteSuggestionHarvester(Ref ref) {
  final runner = ref.watch(backgroundTaskRunnerProvider);
  final store = ref.watch(ledgerStoreProvider);
  final scope = ref.watch(ledgerScopeProvider);
  if (runner == null || store == null || scope == null) return null;
  final harvester = NoteSuggestionHarvester(
    store: store,
    runner: runner,
    repository: ref.watch(noteSuggestionRepositoryProvider),
    uid: scope.uid,
    householdId: scope.householdId,
  );
  ref.onDispose(() => unawaited(harvester.dispose()));
  return harvester;
}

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
@Riverpod(keepAlive: true)
PrivateTransferPinner? privateTransferPinner(Ref ref) {
  final runner = ref.watch(backgroundTaskRunnerProvider);
  final store = ref.watch(ledgerStoreProvider);
  final writer = ref.watch(ledgerWriterProvider);
  final scope = ref.watch(ledgerScopeProvider);
  final household = ref.watch(
    currentHouseholdProvider.select(
      (household) => household.value == null
          ? null
          : (
              id: household.value!.id,
              currency: household.value!.mainCurrency,
              canPin: household.value!.can(
                HouseholdPermission.manageOwnPrivateFunds,
              ),
            ),
    ),
  );
  if (runner == null ||
      store == null ||
      writer == null ||
      scope == null ||
      household == null ||
      !household.canPin ||
      household.id != scope.householdId) {
    return null;
  }
  final pinner = PrivateTransferPinner(
    store: store,
    runner: runner,
    pin: PinIncomingPrivateTransfers(
      writer,
      store,
      membershipId: scope.membershipId,
      mainCurrency: household.currency,
    ),
  );
  ref.onDispose(() => unawaited(pinner.dispose()));
  return pinner;
}

/// Generates the transactions that recurring rules make due
/// ([RecurringGenerator], Story 8.2); `null` while there is no
/// [backgroundTaskRunnerProvider], [ledgerWriterProvider], ledger scope or
/// household (its main currency and period start), and while the user may not
/// record transactions (a viewer, or writes locked), whose writes the rules
/// would refuse. A new household, user, membership, main currency, period
/// start or right, or sign-out, disposes the old generator.
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
RecurringGenerator? recurringGenerator(Ref ref) {
  final runner = ref.watch(backgroundTaskRunnerProvider);
  final store = ref.watch(ledgerStoreProvider);
  final writer = ref.watch(ledgerWriterProvider);
  final scope = ref.watch(ledgerScopeProvider);
  final household = ref.watch(
    currentHouseholdProvider.select(
      (household) => household.value == null
          ? null
          : (
              id: household.value!.id,
              currency: household.value!.mainCurrency,
              periodStartDay: household.value!.periodStartDay,
              canRecord: household.value!.can(
                HouseholdPermission.recordTransactions,
              ),
            ),
    ),
  );
  if (runner == null ||
      store == null ||
      writer == null ||
      scope == null ||
      household == null ||
      !household.canRecord ||
      household.id != scope.householdId) {
    return null;
  }
  final clock = ref.watch(appClockProvider);
  final generate = GenerateRecurringTransactions(
    writer,
    uid: scope.uid,
    mainCurrency: household.currency,
  );
  final generator = RecurringGenerator(
    store: store,
    runner: runner,
    generate: () async {
      // A rate that does not arrive in time only holds back the rules of
      // other currencies until the next run.
      final rates = await ref
          .read(currencyRatesProvider.future)
          .timeout(const Duration(seconds: 5), onTimeout: () => const {})
          .catchError((Object _) => const <String, String>{});
      await generate(
        snapshot: store.current.snapshot,
        today: CalendarDay.localDateOf(clock()),
        periodStartDay: household.periodStartDay,
        rates: rates,
      );
    },
  );
  ref.onDispose(() => unawaited(generator.dispose()));
  return generator;
}

/// The camera and gallery of the record form (Story 11.4). Tests override it.
@Riverpod(keepAlive: true)
PhotoPicker photoPicker(Ref ref) => const SystemPhotoPicker();

/// Shrinks a receipt photo before it is kept and uploaded (Story 11.4).
/// Tests override it.
@Riverpod(keepAlive: true)
PhotoCompressor photoCompressor(Ref ref) => const ImagePhotoCompressor();

/// Saves a receipt photo to the device (Story 11.4). Tests override it.
@Riverpod(keepAlive: true)
PhotoSaver photoSaver(Ref ref) => const FilePickerPhotoSaver();

/// Where the compressed bytes of a photo wait for their upload (Story 11.4):
/// files in the app folder, memory on the web. Tests override it.
@Riverpod(keepAlive: true)
PendingPhotoStore pendingPhotoStore(Ref ref) => createPendingPhotoStore();

/// The file store of receipt photos (Story 11.4): nothing until `bootstrap`
/// overrides it with Cloud Storage. Tests override it.
@Riverpod(keepAlive: true)
AttachmentStorage attachmentStorage(Ref ref) => const NoAttachmentStorage();

/// The photos shown so far, by attachment ID, so a thumbnail does not read
/// its file again each time it is built; at most [attachmentBytesCacheSize].
/// A new ledger scope (sign-out, another household or user) starts it empty,
/// so no photo of a private zone outlives its holder's session.
@Riverpod(keepAlive: true)
Map<String, Uint8List> attachmentBytesCache(Ref ref) {
  ref.watch(ledgerScopeProvider);
  return {};
}

/// How many photos [attachmentBytesCacheProvider] keeps.
const int attachmentBytesCacheSize = 40;

/// The bytes of receipt photo [id]: the ones kept on the device while the
/// upload waits, otherwise the file at [path] in Storage; `null` when
/// neither can be read (offline and never opened). [status] is the wire name
/// of the photo status: a change (it became uploaded) reads again.
@riverpod
Future<Uint8List?> attachmentBytes(
  Ref ref,
  String id,
  String path,
  String status,
) async {
  final cache = ref.watch(attachmentBytesCacheProvider);
  final cached = cache[id];
  if (cached != null) return cached;
  final pending = ref.watch(pendingPhotoStoreProvider);
  var bytes = await pending.read(id);
  if (bytes == null && status == AttachmentStatus.pendingMove.wireName) {
    // A photo moved before its upload finished: its bytes wait on the
    // device under the ID of the document it moved from (`path` is that
    // document's file).
    final from = ref
        .read(ledgerStoreProvider)
        ?.current
        .snapshot
        .attachments
        .where((other) => other.path == path)
        .firstOrNull;
    if (from != null) bytes = await pending.read(from.id);
  }
  bytes ??= await ref.watch(attachmentStorageProvider).download(path);
  if (bytes != null) {
    cache[id] = bytes;
    while (cache.length > attachmentBytesCacheSize) {
      cache.remove(cache.keys.first);
    }
  }
  return bytes;
}

/// Uploads the receipt photos this device holds ([AttachmentUploader], Story
/// 11.4); `null` while there is no [backgroundTaskRunnerProvider],
/// [ledgerWriterProvider] or ledger scope, and while the user may not record
/// transactions (a viewer, or writes locked), whose writes the rules would
/// refuse. A new household, user or right, or sign-out, disposes the old one.
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
AttachmentUploader? attachmentUploader(Ref ref) {
  final runner = ref.watch(backgroundTaskRunnerProvider);
  final store = ref.watch(ledgerStoreProvider);
  final writer = ref.watch(ledgerWriterProvider);
  final scope = ref.watch(ledgerScopeProvider);
  final household = ref.watch(
    currentHouseholdProvider.select(
      (household) => household.value == null
          ? null
          : (
              id: household.value!.id,
              canRecord: household.value!.can(
                HouseholdPermission.recordTransactions,
              ),
            ),
    ),
  );
  if (runner == null ||
      store == null ||
      writer == null ||
      scope == null ||
      household == null ||
      !household.canRecord ||
      household.id != scope.householdId) {
    return null;
  }
  final uploader = AttachmentUploader(
    store: store,
    runner: runner,
    writer: writer,
    storage: ref.watch(attachmentStorageProvider),
    photos: ref.watch(pendingPhotoStoreProvider),
    uid: scope.uid,
    online: ref.watch(connectivityServiceProvider).watchOnline(),
  );
  ref.onDispose(() => unawaited(uploader.dispose()));
  return uploader;
}

/// The IDs of the receipt photos this device could not upload (Story 11.4):
/// "Chưa tải được" with a retry. Empty while there is no uploader.
@Riverpod(keepAlive: true)
Stream<Set<String>> attachmentFailures(Ref ref) {
  final uploader = ref.watch(attachmentUploaderProvider);
  return uploader == null ? Stream.value(const {}) : uploader.watchFailed();
}

/// The app's single [AdminApi] (Story 18.3): nobody is an admin unless
/// `bootstrap` overrides it with the callable adapter. Tests override it
/// with a fake.
@Riverpod(keepAlive: true)
AdminApi adminApi(Ref ref) => const NoAdminApi();

/// Whether this build has the admin console: the web (Story 18.3, AD-34) and
/// Android (Story 24.18). It says nothing about the user: [adminClaim] does.
/// Tests override it.
@Riverpod(keepAlive: true)
bool adminEnabled(Ref ref) =>
    kIsWeb || defaultTargetPlatform == TargetPlatform.android;

/// Whether the signed-in user has the `admin` claim, read from a refreshed
/// ID token (Story 18.3). `false` where the console is off or nobody is
/// signed in; it reads again when the user changes.
@Riverpod(keepAlive: true)
Future<bool> adminClaim(Ref ref) {
  if (!ref.watch(adminEnabledProvider)) return Future.value(false);
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  if (uid == null) return Future.value(false);
  return ref.watch(adminApiProvider).hasAdminClaim(refresh: true);
}

/// Whether Remote Config `usage_markers_enabled` is on (Story 18.4, AD-34):
/// the app then writes the day of use. Off by default.
@Riverpod(keepAlive: true)
bool usageMarkersEnabled(Ref ref) => ref.watch(
  currentFeatureFlagsProvider.select((flags) => flags.usageMarkersEnabled),
);

/// What this device remembers about the usage markers. `bootstrap` overrides
/// it with the `shared_preferences` store.
@Riverpod(keepAlive: true)
UsageMarkerStore usageMarkerStore(Ref ref) => MemoryUsageMarkerStore();

/// Where the usage markers are written. Nowhere until `bootstrap` overrides
/// it with the Firestore adapter.
@Riverpod(keepAlive: true)
UsageMarkerRepository usageMarkerRepository(Ref ref) =>
    const NoUsageMarkerRepository();

/// The platform of the usage markers: web, iOS or Android.
@Riverpod(keepAlive: true)
UsagePlatform usageMarkerPlatform(Ref ref) => kIsWeb
    ? UsagePlatform.web
    : defaultTargetPlatform == TargetPlatform.iOS
    ? UsagePlatform.ios
    : UsagePlatform.android;

/// The single [UsageMarkerRecorder] (Story 18.4, AD-34). It reads the signed
/// in user, the flag and the clock when an event comes, so it needs no
/// rebuild when they change.
@Riverpod(keepAlive: true)
UsageMarkerRecorder usageMarkerRecorder(Ref ref) => UsageMarkerRecorder(
  store: ref.watch(usageMarkerStoreProvider),
  repository: ref.watch(usageMarkerRepositoryProvider),
  clock: () => ref.read(appClockProvider)(),
  platform: ref.watch(usageMarkerPlatformProvider),
  uid: () => ref.read(authStateProvider).value?.uid,
  enabled: () => ref.read(usageMarkersEnabledProvider),
);

/// The Google Analytics 4 page of this build's project (Story 18.4): where
/// the admin overview sends the user to see the session time.
@Riverpod(keepAlive: true)
Uri ga4Link(Ref ref) => ga4LinkOf(ref.watch(flavorProvider));

/// The Play Console page of this build's app (Story 18.5): where the admin
/// page of a store source sends the user to refund or end it.
@Riverpod(keepAlive: true)
Uri playConsoleLink(Ref ref) => playConsoleLinkOf(ref.watch(flavorProvider));

/// The RevenueCat page of this build's project (Story 18.5), the other link
/// of a store source.
@Riverpod(keepAlive: true)
Uri revenueCatLink(Ref ref) => revenueCatLinkOf(ref.watch(flavorProvider));
