import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/quick_record_entry.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/usage_marker_gate.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/ads/interstitial_providers.dart';
import 'package:our_money/presentation/ads/native_ad_providers.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/presentation/applock/app_lock_gate.dart';
import 'package:our_money/presentation/auth/account_deletion_controller.dart';
import 'package:our_money/presentation/auth/signed_out_elsewhere.dart';
import 'package:our_money/presentation/household/household_exit_gate.dart';
import 'package:our_money/presentation/household/role_change_snackbar.dart';
import 'package:our_money/presentation/quick_notification/quick_notification_controller.dart';
import 'package:our_money/presentation/reminders/reminder_controller.dart';
import 'package:our_money/presentation/shortcuts/app_shortcuts_sync.dart';
import 'package:our_money/presentation/sync/connectivity_announcer.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/color_theme_provider.dart';
import 'package:our_money/presentation/theme/motion.dart';
import 'package:our_money/presentation/update/update_required_gate.dart';
import 'package:our_money/presentation/widgets/period_totals_widget_sync.dart';
import 'package:our_money/presentation/widgets/quick_record_widget_sync.dart';

/// The language shown when neither the user nor the device names one the
/// app has (FR-43).
const Locale fallbackLocale = Locale('vi');

/// Localization delegates of the app.
///
/// Material, Cupertino and widgets localizations come from `material_ui`
/// (`GlobalMaterialLocalizations.delegates`), not from the deprecated ones in
/// `flutter_localizations` that the generated `AppLocalizations` lists.
const List<LocalizationsDelegate<Object?>> appLocalizationsDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

/// Whether the platform asks for reduced motion. [OurMoneyApp] builds above
/// [MaterialApp], so there is no [MediaQuery] yet: the platform is asked
/// directly.
bool _reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ??
    View.of(context).platformDispatcher.accessibilityFeatures.disableAnimations;

/// The [ThemeMode] of [preference].
ThemeMode themeModeOf(ThemePreference preference) => switch (preference) {
  ThemePreference.system => ThemeMode.system,
  ThemePreference.light => ThemeMode.light,
  ThemePreference.dark => ThemeMode.dark,
};

/// [child] with the text size [percent] instead of the system text size, or
/// [child] alone when [percent] is `null` (follow the system).
///
/// The only place the app sets the text size: every screen reads it from
/// `MediaQuery.textScalerOf` (the bottom bar still caps its labels).
Widget applyTextScale(BuildContext context, Widget child, int? percent) {
  if (percent == null) return child;
  return MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(percent / 100)),
    child: child,
  );
}

/// The root widget of OurMoney.
///
/// It keeps error reports and usage statistics in line with the user's
/// consent ([consentCollectionProvider]) and the Firebase Auth email language
/// in line with the app's ([authEmailLanguageProvider]) for as long as the
/// app runs. The language ([appLanguageProvider]), light or dark, and the
/// text size follow the user's settings ([currentUserSettingsProvider]).
/// While this build is below the Remote Config `min_app_version`,
/// [UpdateRequiredGate] shows S7 ("Cần cập nhật OurMoney") instead of
/// everything else, sign-in and consent included. [RoleChangeSnackbar]
/// tells the user when their role in the household shown changes, and
/// [HouseholdExitGate] when one of their memberships ended, then clears
/// the device. [ConnectivityAnnouncer] tells screen readers once each time
/// the device goes offline or online again, and on web
/// [signedOutElsewhereProvider] reloads the page when another tab signed
/// out. [accountDeletionControllerProvider] continues a deletion of the
/// signed-in account that stopped, then clears the device (Story 5.4).
/// While the app lock is locked, [AppLockGate] covers everything with S6
/// (Story 12.1), the forms below it kept.
/// [reminderReconcilerProvider] keeps the daily reminder scheduled (Story
/// 12.2) and [quickRecordEntryProvider] opens the record form for the taps on
/// it, through the router's gates; [quickRecordWidgetSyncProvider] keeps the
/// store of the Android quick-record widget up to date (Story 12.4) and
/// [periodTotalsWidgetSyncProvider] that of the Period totals widget
/// (Story 12.5); [quickNotificationReconcilerProvider] keeps the ongoing
/// quick-record notification shown or removed (Story 12.6) and
/// [appShortcutsSyncProvider] sets or removes the shortcuts of the app icon
/// (Story 12.8). [announcementTopicSyncProvider] keeps this device in its
/// announcement topic (Story 12.9).
/// While a household is open, its [ledgerStoreProvider] syncs the
/// ledger and [noteSuggestionHarvesterProvider] keeps the user's note
/// suggestions up to date, and while someone is signed in
/// [outboxSettlerProvider] checks the changes of an earlier session against
/// the server.
class OurMoneyApp extends ConsumerWidget {
  /// Creates the root widget. Tests may pass other [localizationsDelegates],
  /// such as longer strings for the layout tests.
  const new({
    super.key,
    this.localizationsDelegates = appLocalizationsDelegates,
  });

  /// The localization delegates, [appLocalizationsDelegates] in the app.
  final List<LocalizationsDelegate<Object?>> localizationsDelegates;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(consentCollectionProvider)
      ..watch(adsLifecycleProvider)
      ..listen(interstitialPreloaderProvider, (_, _) {})
      ..listen(nativeAdPoolProvider, (_, _) {})
      ..watch(authEmailLanguageProvider)
      ..listen(signedOutElsewhereProvider, (_, _) {})
      ..listen(accountDeletionControllerProvider, (_, _) {})
      ..listen(ledgerStoreProvider, (_, _) {})
      ..listen(outboxSettlerProvider, (_, _) {})
      ..listen(noteSuggestionHarvesterProvider, (_, _) {})
      ..listen(privateTransferPinnerProvider, (_, _) {})
      ..listen(recurringGeneratorProvider, (_, _) {})
      ..listen(attachmentUploaderProvider, (_, _) {})
      ..listen(reminderReconcilerProvider, (_, _) {})
      ..listen(announcementTopicSyncProvider, (_, _) {})
      ..listen(quickRecordEntryProvider, (_, _) {})
      ..listen(quickNotificationReconcilerProvider, (_, _) {})
      ..listen(quickRecordWidgetSyncProvider, (_, _) {})
      ..listen(appShortcutsSyncProvider, (_, _) {})
      ..listen(periodTotalsWidgetSyncProvider, (_, _) {});
    final language = ref.watch(appLanguageProvider);
    final theme = ref.watch(currentUserSettingsProvider.select((s) => s.theme));
    final colorTheme = ref.watch(appColorThemeProvider);
    final incomeExpensePair = ref.watch(appIncomeExpensePairProvider);
    final textScalePercent = ref.watch(
      currentUserSettingsProvider.select((s) => s.textScalePercent),
    );
    return MaterialApp.router(
      routerConfig: ref.watch(routerProvider),
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      locale: Locale(language.code),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: localizationsDelegates,
      theme: buildAppTheme(
        Brightness.light,
        colorTheme: colorTheme,
        incomeExpensePair: incomeExpensePair,
      ),
      darkTheme: buildAppTheme(
        Brightness.dark,
        colorTheme: colorTheme,
        incomeExpensePair: incomeExpensePair,
      ),
      // The colours fade to the new theme; no fade under reduced motion.
      themeAnimationDuration: _reduceMotion(context)
          ? Duration.zero
          : colorThemeFadeDuration,
      themeMode: themeModeOf(theme),
      builder: (context, child) => applyTextScale(
        context,
        AppLockGate(
          child: UsageMarkerGate(
            child: RoleChangeSnackbar(
              child: ConnectivityAnnouncer(
                child: UpdateRequiredGate(
                  child: HouseholdExitGate(
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ),
        textScalePercent,
      ),
      debugShowCheckedModeBanner: false,
    );
  }
}
