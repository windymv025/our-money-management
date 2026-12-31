import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/announcements/announcement_section.dart';
import 'package:our_money/presentation/applock/app_lock_controller.dart';
import 'package:our_money/presentation/applock/app_lock_setup_screen.dart';
import 'package:our_money/presentation/auth/delete_account_flow.dart';
import 'package:our_money/presentation/auth/sign_out_dialog.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/common/danger_zone.dart';
import 'package:our_money/presentation/consent/consent_screen.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/import_export/export_sheet.dart';
import 'package:our_money/presentation/import_export/import_controller.dart';
import 'package:our_money/presentation/plan/plan_labels.dart';
import 'package:our_money/presentation/plan/plan_providers.dart';
import 'package:our_money/presentation/quick_notification/quick_notification_section.dart';
import 'package:our_money/presentation/quick_tile/quick_tile_section.dart';
import 'package:our_money/presentation/reminders/reminder_section.dart';
import 'package:our_money/presentation/settings/category_icon_style_sheet.dart';
import 'package:our_money/presentation/settings/color_theme_screen.dart';
import 'package:our_money/presentation/settings/income_expense_colors_sheet.dart';
import 'package:our_money/presentation/settings/settings_controller.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/settings/withdraw_consent_sheet.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/color_theme_provider.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The sample amount of the preview line: 20.000 ₫.
const Money settingsPreviewAmount = Money(20000, 'VND');

/// The sample day of the preview line: 24 November 2026.
const ({int year, int month, int day}) settingsPreviewDay = (
  year: 2026,
  month: 11,
  day: 24,
);

/// S34, settings (FR-1, FR-43, FR-44, NFR-11, Story 4.18): a list of
/// [SettingsRow]s "name, value". Under "Hiển thị": the app language, light
/// or dark, the color theme (its own screen) and the text size, then a
/// preview line. Tapping a pick-one row opens its choices in a sheet (a dialog
/// on expanded windows) and the choice applies at once. On
/// expanded windows the link to the trash (S33); while a household is
/// open, under "Dữ liệu", "Xuất Excel, CSV, JSON" (the export sheet S19,
/// Stories 5.1 and 5.2); under "Giới thiệu & pháp lý", "Chính sách bảo
/// mật" (the browser) and "Rút lại đồng ý" (Story 5.4); and last, under
/// "Tài khoản", the sign-in email, "Đăng xuất" (S36) and "Xoá tài khoản"
/// (S37, Story 5.4): on a phone, Hộ › Cài đặt › Xoá tài khoản is three taps
/// from the book.
///
/// A choice applies at once and is saved to the user's settings, shared by
/// all their devices. When the server refuses it, a snackbar says so. The
/// other parts of S34 come with later stories.
class SettingsScreen extends StatelessWidget {
  /// Creates S34.
  const new({super.key});

  @override
  Widget build(BuildContext context) => DestinationPage(
    destination: AppDestination.settings,
    body: (context, padding) => _SettingsContent(padding: padding),
  );
}

class _SettingsContent extends ConsumerWidget {
  const new({required this.padding});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageProvider);
    final theme = ref.watch(currentUserSettingsProvider.select((s) => s.theme));
    final email = ref.watch(authStateProvider.select((a) => a.value?.email));
    final textScalePercent = ref.watch(
      currentUserSettingsProvider.select((s) => s.textScalePercent),
    );
    final colorThemeInUse = ref.watch(appColorThemeProvider);
    final incomeExpensePair = ref.watch(appIncomeExpensePairProvider);
    final bookOpeningView = ref.watch(
      currentUserSettingsProvider.select((s) => s.bookOpeningView),
    );
    final categoryIconStyle = ref.watch(categoryIconStyleProvider);
    final widgetOpacity = ref.watch(
      currentUserSettingsProvider.select((s) => s.widgetOpacityPercent),
    );
    // The widgets exist only in the Android app.
    final showWidgetOpacity = ref.watch(quickRecordSurfaceProvider).isSupported;
    // Watched so the controller lives as long as S34 is open.
    ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);

    return SingleChildScrollView(
      padding: padding.add(
        const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
      ),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SecuritySection(),
              const ReminderSection(),
              const QuickNotificationSection(),
              const QuickTileSection(),
              const AnnouncementSection(),
              SettingsGroup(
                title: l10n.settingsDisplayHeading,
                rows: [
                  SettingsRow(
                    key: const ValueKey('settings-language'),
                    label: l10n.settingsLanguageHeading,
                    value: language == AppLanguage.vi
                        ? l10n.languageVietnamese
                        : l10n.languageEnglish,
                    onTap: () => unawaited(
                      _pick<AppLanguage>(
                        context,
                        title: l10n.settingsLanguageHeading,
                        choices: [
                          SettingsChoice(
                            value: AppLanguage.vi,
                            label: l10n.languageVietnamese,
                            labelLocale: Locale(AppLanguage.vi.code),
                          ),
                          SettingsChoice(
                            value: AppLanguage.en,
                            label: l10n.languageEnglish,
                            labelLocale: Locale(AppLanguage.en.code),
                          ),
                        ],
                        selected: language,
                        apply: controller.setLanguage,
                      ),
                    ),
                  ),
                  SettingsRow(
                    key: const ValueKey('settings-theme'),
                    label: l10n.settingsThemeLabel,
                    value: switch (theme) {
                      ThemePreference.system => l10n.settingsThemeSystem,
                      ThemePreference.light => l10n.settingsThemeLight,
                      ThemePreference.dark => l10n.settingsThemeDark,
                    },
                    onTap: () => unawaited(
                      _pick<ThemePreference>(
                        context,
                        title: l10n.settingsThemeLabel,
                        choices: [
                          SettingsChoice(
                            value: ThemePreference.system,
                            label: l10n.settingsThemeSystem,
                          ),
                          SettingsChoice(
                            value: ThemePreference.light,
                            label: l10n.settingsThemeLight,
                          ),
                          SettingsChoice(
                            value: ThemePreference.dark,
                            label: l10n.settingsThemeDark,
                          ),
                        ],
                        selected: theme,
                        apply: controller.setTheme,
                      ),
                    ),
                  ),
                  _ColorThemeRow(
                    name: colorThemeNameOf(
                      l10n,
                      colorThemeNamed(colorThemeInUse.name) ??
                          colorThemes.first,
                    ),
                  ),
                  SettingsRow(
                    key: const ValueKey('settings-category-icon-style'),
                    label: l10n.settingsCategoryIconStyleRow,
                    value: categoryIconStyleNameOf(l10n, categoryIconStyle),
                    trailingIcon: Symbols.chevron_right_rounded,
                    onTap: () => unawaited(
                      _pickCategoryIconStyle(
                        context,
                        selected: categoryIconStyle,
                        apply: controller.setCategoryIconStyle,
                      ),
                    ),
                  ),
                  SettingsRow(
                    key: const ValueKey('settings-income-expense-colors'),
                    label: l10n.settingsIncomeExpenseColorsRow,
                    value: incomeExpensePairNameOf(l10n, incomeExpensePair),
                    trailingIcon: Symbols.chevron_right_rounded,
                    onTap: () => unawaited(
                      _pickIncomeExpenseColors(
                        context,
                        selectedId: incomeExpensePair.id,
                        apply: controller.setIncomeExpenseColors,
                      ),
                    ),
                  ),
                  SettingsRow(
                    key: const ValueKey('settings-book-opening-view'),
                    label: l10n.settingsBookOpeningViewRow,
                    value: bookOpeningView == BookOpeningView.calendar
                        ? l10n.bookViewCalendar
                        : l10n.bookViewDay,
                    onTap: () => unawaited(
                      _pick<BookOpeningView>(
                        context,
                        title: l10n.settingsBookOpeningViewRow,
                        choices: [
                          SettingsChoice(
                            value: BookOpeningView.day,
                            label: l10n.bookViewDay,
                          ),
                          SettingsChoice(
                            value: BookOpeningView.calendar,
                            label: l10n.bookViewCalendar,
                          ),
                        ],
                        selected: bookOpeningView,
                        apply: controller.setBookOpeningView,
                      ),
                    ),
                  ),
                  if (showWidgetOpacity)
                    SettingsRow(
                      key: const ValueKey('settings-widget-opacity'),
                      label: l10n.settingsWidgetOpacityRow,
                      value: l10n.settingsTextSizeValue(widgetOpacity),
                      onTap: () => unawaited(
                        _pick<int>(
                          context,
                          title: l10n.settingsWidgetOpacityRow,
                          choices: [
                            for (
                              var percent = widgetMaxOpacityPercent;
                              percent >= widgetMinOpacityPercent;
                              percent -= widgetOpacityPercentStep
                            )
                              SettingsChoice(
                                value: percent,
                                label: l10n.settingsTextSizeValue(percent),
                              ),
                          ],
                          selected: widgetOpacity,
                          apply: controller.setWidgetOpacity,
                        ),
                      ),
                    ),
                  SettingsRow(
                    key: const ValueKey('settings-text-size'),
                    label: l10n.settingsTextSizeLabel,
                    value: textScalePercent == null
                        ? l10n.settingsTextSizeSystem
                        : l10n.settingsTextSizeValue(textScalePercent),
                    onTap: () => unawaited(
                      _pick<int>(
                        context,
                        title: l10n.settingsTextSizeLabel,
                        choices: [
                          SettingsChoice(
                            value: _followSystem,
                            label: l10n.settingsTextSizeSystem,
                          ),
                          for (
                            var percent = minTextScalePercent;
                            percent <= maxTextScalePercent;
                            percent += textScalePercentStep
                          )
                            SettingsChoice(
                              value: percent,
                              label: l10n.settingsTextSizeValue(percent),
                            ),
                        ],
                        selected: textScalePercent ?? _followSystem,
                        apply: (percent) => controller.setTextScale(
                          percent == _followSystem ? null : percent,
                        ),
                      ),
                    ),
                  ),
                  SettingsRow(
                    key: const ValueKey('settings-clear-note-suggestions'),
                    label: l10n.settingsClearNoteSuggestionsRow,
                    onTap: () => unawaited(
                      _confirmClearNoteSuggestions(
                        context,
                        clear: controller.clearNoteSuggestions,
                      ),
                    ),
                  ),
                  _PreviewRow(language: language),
                ],
              ),
              const _DataSection(),
              const _AiConnectionsSection(),
              const _PlanSection(),
              SettingsGroup(
                title: l10n.settingsAboutHeading,
                rows: [
                  SettingsRow(
                    key: const ValueKey('settings-privacy-policy'),
                    icon: Symbols.privacy_tip_rounded,
                    label: l10n.settingsAboutPrivacyPolicy,
                    trailingIcon: Symbols.open_in_new_rounded,
                    link: true,
                    onTap: () => unawaited(openPrivacyPolicy(context, ref)),
                  ),
                  SettingsRow(
                    key: const ValueKey('settings-withdraw-consent'),
                    icon: Symbols.verified_user_rounded,
                    label: l10n.settingsAboutWithdrawConsent,
                    trailingIcon: Symbols.chevron_right_rounded,
                    onTap: () => unawaited(showWithdrawConsentSheet(context)),
                  ),
                ],
              ),
              SettingsGroup(
                title: l10n.settingsAccountHeading,
                rows: [
                  if (email != null && email.isNotEmpty)
                    // As the user typed it, never translated or reformatted.
                    SettingsRow(
                      key: const ValueKey('settings-signed-in-email'),
                      label: l10n.settingsSignedInEmail,
                      value: email,
                    ),
                  SettingsRow(
                    key: const ValueKey('settings-sign-out'),
                    icon: Symbols.logout_rounded,
                    label: l10n.signOutAction,
                    onTap: () => unawaited(showSignOutDialog(context)),
                  ),
                ],
              ),
              const _AdminSection(),
              Padding(
                padding: const EdgeInsets.only(
                  top:
                      GroupedListTokens.dangerZoneGap -
                      GroupedListTokens.groupGap,
                ),
                child: DangerZone(
                  actions: [
                    DangerZoneAction(
                      title: l10n.deleteUserAccountAction,
                      description: l10n.dangerZoneDeleteAccountConsequence,
                      buttonLabel: l10n.deleteUserAccountAction,
                      buttonKey: const ValueKey('settings-delete-account'),
                      onPressed: () =>
                          unawaited(showDeleteAccountFlow(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Bảo mật" (Story 12.1, FR-2): the switch "Khoá app bằng PIN"
/// (`settings-app-lock`), which opens the setup or asks for the PIN before
/// turning the lock off; while it is on, "Hỏi lại PIN"
/// (`settings-lock-timeout`) and, where the device has them,
/// "Mở khoá bằng sinh trắc"
/// (`settings-lock-biometric`). The lock belongs to this device only.
class _SecuritySection extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appLockControllerProvider.select((s) => s.config));
    final controller = ref.read(appLockControllerProvider.notifier);
    final biometricAvailable =
        ref.watch(biometricAvailableProvider).value ?? false;
    return SettingsGroup(
      title: l10n.appLockHeading,
      rows: [
        SettingsRow(
          key: const ValueKey('settings-app-lock'),
          label: l10n.appLockRowLabel,
          helper: l10n.appLockRowHelper,
          switchValue: config != null,
          onSwitchChanged: (on) => unawaited(
            on ? showAppLockSetup(context) : showAppLockDisable(context),
          ),
        ),
        if (config != null) ...[
          SettingsRow(
            key: const ValueKey('settings-lock-timeout'),
            label: l10n.appLockTimeoutLabel,
            value: appLockTimeoutLabel(l10n, config.timeout),
            onTap: () => unawaited(
              _pick<AppLockTimeout>(
                context,
                title: l10n.appLockTimeoutLabel,
                choices: [
                  for (final timeout in AppLockTimeout.values)
                    SettingsChoice(
                      value: timeout,
                      label: appLockTimeoutLabel(l10n, timeout),
                    ),
                ],
                selected: config.timeout,
                apply: (timeout) async {
                  final saved = await controller.setTimeout(timeout);
                  return saved ? null : const SyncRejectedFailure();
                },
              ),
            ),
          ),
          if (biometricAvailable)
            SettingsRow(
              key: const ValueKey('settings-lock-biometric'),
              label: l10n.appLockBiometricLabel,
              helper: l10n.appLockBiometricHelper,
              switchValue: config.biometric,
              onSwitchChanged: (on) => unawaited(
                _setBiometric(context, controller, l10n, enabled: on),
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _setBiometric(
    BuildContext context,
    AppLockController controller,
    AppLocalizations l10n, {
    required bool enabled,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final done = await controller.setBiometric(enabled: enabled);
    if (!done) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.appLockBiometricFailed)),
      );
    }
  }
}

/// The value of the text size choice that follows the system's size.
const int _followSystem = 0;

/// Opens the choices of a pick-one setting; when another value than
/// [selected] is chosen, runs [apply] at once (the sheet is closed by then)
/// and shows a snackbar when the server refuses it.
Future<void> _pick<T>(
  BuildContext context, {
  required String title,
  required List<SettingsChoice<T>> choices,
  required T selected,
  required Future<Failure?> Function(T value) apply,
}) async {
  final chosen = await showSettingsChoice<T>(
    context,
    title: title,
    choices: choices,
    selected: selected,
  );
  if (chosen == null || chosen == selected || !context.mounted) return;
  await showSaveFailure(context, apply(chosen));
}

/// Asks before clearing the user's own note suggestions; on confirm runs
/// [clear] and shows a snackbar when it fails.
Future<void> _confirmClearNoteSuggestions(
  BuildContext context, {
  required Future<Failure?> Function() clear,
}) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.settingsClearNoteSuggestionsRow),
      content: Text(l10n.settingsClearNoteSuggestionsMessage),
      actions: [
        TextButton(
          key: const ValueKey('clear-note-suggestions-cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: const ValueKey('clear-note-suggestions-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.settingsClearNoteSuggestionsConfirm),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await showSaveFailure(context, clear());
}

/// Opens the Income and Expense colour pairs; when another pair than
/// [selectedId] is chosen (or the default is restored), runs [apply] at once
/// and shows a snackbar when the server refuses it.
Future<void> _pickIncomeExpenseColors(
  BuildContext context, {
  required String selectedId,
  required Future<Failure?> Function(String id) apply,
}) async {
  final chosen = await showIncomeExpenseColorsSheet(
    context,
    selectedId: selectedId,
  );
  if (chosen == null || chosen == selectedId || !context.mounted) return;
  await showSaveFailure(context, apply(chosen));
}

/// Opens the category icon styles; when another style than [selected] is
/// chosen, runs [apply] at once and shows a snackbar when the server refuses
/// it.
Future<void> _pickCategoryIconStyle(
  BuildContext context, {
  required CategoryIconStyle selected,
  required Future<Failure?> Function(CategoryIconStyle style) apply,
}) async {
  final chosen = await showCategoryIconStyleSheet(context, selected: selected);
  if (chosen == null || chosen == selected || !context.mounted) return;
  await showSaveFailure(context, apply(chosen));
}

/// Waits for [save] and, when the server refused the change, shows
/// "Không lưu được cài đặt" in the language shown by then.
Future<void> showSaveFailure(
  BuildContext context,
  Future<Failure?> save,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final failure = await save;
  if (failure == null || !messenger.mounted) return;
  // The messenger outlives S34: the user still hears why the choice snapped
  // back after leaving the screen.
  messenger.showSnackBar(
    SnackBar(
      content: Text(AppLocalizations.of(messenger.context).settingsSaveFailed),
    ),
  );
}

/// "Dữ liệu", its row "Xuất Excel, CSV, JSON" (`settings-export`),
/// which opens the export sheet with JSON offered (Story 5.2) and the
/// book's range as "Kỳ đang xem", and for the owner "Nhập từ file"
/// (`settings-import`, S35, Story 9.1); nothing while no household is open.
class _DataSection extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(bookViewProvider.select((view) => view?.range));
    if (range == null) return const SizedBox.shrink();
    final household = shownHouseholdOf(ref.watch(currentHouseholdProvider));
    final l10n = AppLocalizations.of(context);
    return SettingsGroup(
      title: l10n.settingsDataHeading,
      rows: [
        SettingsRow(
          key: const ValueKey('settings-export'),
          icon: Symbols.file_download_rounded,
          label: l10n.settingsExportRow,
          onTap: () => unawaited(
            showExportSheet(context, viewedRange: range, withJson: true),
          ),
          trailingIcon: Symbols.chevron_right_rounded,
        ),
        if (canImport(household))
          SettingsRow(
            key: const ValueKey('settings-import'),
            icon: Symbols.file_upload_rounded,
            label: l10n.settingsImportRow,
            trailingIcon: Symbols.chevron_right_rounded,
            onTap: () => unawaited(context.push(AppRoutes.importFile)),
          ),
      ],
    );
  }
}

/// "Kết nối AI" (`settings-ai-connections`, S41, Story 14.1): opens the AI
/// connections screen; nothing while no household is open.
class _AiConnectionsSection extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final household = shownHouseholdOf(ref.watch(currentHouseholdProvider));
    if (household == null) return const SizedBox.shrink();
    return SettingsGroup(
      rows: [
        SettingsRow(
          key: const ValueKey('settings-ai-connections'),
          icon: Symbols.hub_rounded,
          label: AppLocalizations.of(context).settingsAiConnectionsRow,
          trailingIcon: Symbols.chevron_right_rounded,
          onTap: () => unawaited(context.push(AppRoutes.aiConnections)),
        ),
      ],
    );
  }
}

/// "Quản trị OurMoney" (`settings-admin`, Story 18.3): the last row, which
/// opens the admin console. Only on the web and with the `admin` claim.
class _AdminSection extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final show =
        ref.watch(adminEnabledProvider) &&
        (ref.watch(adminClaimProvider).value ?? false);
    if (!show) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return SettingsGroup(
      rows: [
        KeyedSubtree(
          key: const ValueKey('admin-entry-settings'),
          child: SettingsRow(
            key: const ValueKey('settings-admin'),
            icon: Symbols.admin_panel_settings_rounded,
            label: l10n.adminEntryLabel,
            trailingIcon: Symbols.chevron_right_rounded,
            onTap: () => context.go(AppRoutes.admin),
          ),
        ),
      ],
    );
  }
}

/// "Gói" (`settings-plan`, S55, Story 18.1): opens the plan screen with the
/// plan of the open household as its value. Nothing while no household is
/// open or `plan_source_enabled` is off.
class _PlanSection extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(planSourceEnabledProvider)) return const SizedBox.shrink();
    final household = shownHouseholdOf(ref.watch(currentHouseholdProvider));
    if (household == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final plan =
        ref.watch(householdEffectivePlanProvider).value ?? EffectivePlan.free;
    return SettingsGroup(
      rows: [
        SettingsRow(
          key: const ValueKey('settings-plan'),
          icon: Symbols.workspace_premium_rounded,
          label: l10n.planRowLabel,
          value: planTierLabel(l10n, plan.tier),
          trailingIcon: Symbols.chevron_right_rounded,
          onTap: () => unawaited(context.push(AppRoutes.plan)),
        ),
      ],
    );
  }
}

/// "Chủ đề màu" (`settings-color-theme`): opens the color theme screen,
/// showing the name of the theme in use.
class _ColorThemeRow extends StatelessWidget {
  const new({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) => SettingsRow(
    key: const ValueKey('settings-color-theme'),
    label: AppLocalizations.of(context).settingsColorThemeRow,
    value: name,
    trailingIcon: Symbols.chevron_right_rounded,
    onTap: () => unawaited(context.push(AppRoutes.colorTheme)),
  );
}

/// A group label inside a section (DESIGN `picker-sheet` group header:
/// `label-md`, `on-surface-variant`).
class _GroupLabel extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      left: AppSpacing.spaceSm,
      right: AppSpacing.spaceSm,
      top: AppSpacing.spaceMd,
      bottom: AppSpacing.spaceXs,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: AppTypography.labelMd.copyWith(
          color: context.appColors.onSurfaceVariant,
        ),
      ),
    ),
  );
}

/// The preview line of the display group, under its own label.
class _PreviewRow extends StatelessWidget {
  const new({required this.language});

  final AppLanguage language;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      left: AppSpacing.spaceMd,
      right: AppSpacing.spaceMd,
      bottom: AppSpacing.spaceMd,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GroupLabel(AppLocalizations.of(context).settingsPreviewLabel),
        _Preview(language: language),
      ],
    ),
  );
}

/// A sample amount and day in [language], as the rest of the app shows
/// them.
class _Preview extends StatelessWidget {
  const new({required this.language});

  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const day = settingsPreviewDay;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Text(
          AppLocalizations.of(context).settingsPreviewSample(
            formatMoney(settingsPreviewAmount, language),
            formatDay(day.year, day.month, day.day, language),
          ),
          style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
        ),
      ),
    );
  }
}
