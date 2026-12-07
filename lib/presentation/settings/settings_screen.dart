import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/delete_account_flow.dart';
import 'package:our_money/presentation/auth/sign_out_dialog.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/consent/consent_screen.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/import_export/export_sheet.dart';
import 'package:our_money/presentation/import_export/import_controller.dart';
import 'package:our_money/presentation/settings/color_theme_screen.dart';
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/settings/settings_controller.dart';
import 'package:our_money/presentation/settings/withdraw_consent_sheet.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/color_theme_provider.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The sample amount of the preview line: 20.000 ₫.
const Money settingsPreviewAmount = Money(20000, 'VND');

/// The sample day of the preview line: 24 November 2026.
const ({int year, int month, int day}) settingsPreviewDay = (
  year: 2026,
  month: 11,
  day: 24,
);

/// The text size in percent nearest to [scale] (the system text scale) on
/// the slider's steps, from [minTextScalePercent] to [maxTextScalePercent].
int snapTextScalePercent(double scale) {
  final steps = (scale * 100 / textScalePercentStep).round();
  return (steps * textScalePercentStep).clamp(
    minTextScalePercent,
    maxTextScalePercent,
  );
}

/// S34, settings (FR-1, FR-43, FR-44, NFR-11): the app language; under
/// "Hiển thị" light or dark and the text size, with a preview line; on
/// expanded windows the link to the trash (S33); while a household is
/// open, under "Dữ liệu", "Xuất Excel, CSV, JSON" (the export sheet S19,
/// Stories 5.1 and 5.2); under "Giới thiệu & pháp lý", "Chính sách bảo
/// mật" (the browser) and "Rút lại đồng ý" (Story 5.4); and last, under
/// "Tài khoản", the sign-in email, "Đăng xuất" (S36) and "Xoá tài khoản"
/// (S37, Story 5.4): on a phone, Hộ › Cài đặt › Xoá tài khoản is three taps
/// from Home.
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
    final colorThemeInUse = ref.watch(appColorThemeProvider);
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
              _SectionHeading(l10n.settingsLanguageHeading),
              for (final (option, name) in [
                (AppLanguage.vi, l10n.languageVietnamese),
                (AppLanguage.en, l10n.languageEnglish),
              ])
                SettingsChoiceRow(
                  label: name,
                  labelLocale: Locale(option.code),
                  selected: option == language,
                  onSelected: () => unawaited(
                    showSaveFailure(context, controller.setLanguage(option)),
                  ),
                ),
              _SectionHeading(l10n.settingsDisplayHeading),
              _GroupLabel(l10n.settingsThemeLabel),
              for (final (option, name) in [
                (ThemePreference.system, l10n.settingsThemeSystem),
                (ThemePreference.light, l10n.settingsThemeLight),
                (ThemePreference.dark, l10n.settingsThemeDark),
              ])
                SettingsChoiceRow(
                  label: name,
                  selected: option == theme,
                  onSelected: () => unawaited(
                    showSaveFailure(context, controller.setTheme(option)),
                  ),
                ),
              _GroupLabel(l10n.settingsColorThemeRow),
              _ColorThemeRow(
                name: colorThemeNameOf(
                  l10n,
                  colorThemeNamed(colorThemeInUse.name) ?? colorThemes.first,
                ),
              ),
              const _TextSizeSection(),
              _GroupLabel(l10n.settingsPreviewLabel),
              _Preview(language: language),
              // On expanded windows the templates, the recurring transactions
              // and the trash have no hub: they open from here (EXPERIENCE
              // "Settings › Trash").
              if (windowClassOf(context) == WindowClass.expanded) ...[
                const SizedBox(height: AppSpacing.spaceSm),
                const HubLinkRow(destination: AppDestination.templates),
                const SizedBox(height: AppSpacing.spaceSm),
                const HubLinkRow(destination: AppDestination.recurring),
                const SizedBox(height: AppSpacing.spaceSm),
                const HubLinkRow(destination: AppDestination.trash),
              ],
              const _DataSection(),
              _SectionHeading(l10n.settingsAboutHeading),
              _LinkRow(
                key: const ValueKey('settings-privacy-policy'),
                icon: Symbols.privacy_tip_rounded,
                label: l10n.settingsAboutPrivacyPolicy,
                trailing: Symbols.open_in_new_rounded,
                link: true,
                onTap: () => unawaited(openPrivacyPolicy(context, ref)),
              ),
              _LinkRow(
                key: const ValueKey('settings-withdraw-consent'),
                icon: Symbols.verified_user_rounded,
                label: l10n.settingsAboutWithdrawConsent,
                trailing: Symbols.chevron_right_rounded,
                onTap: () => unawaited(showWithdrawConsentSheet(context)),
              ),
              _SectionHeading(l10n.settingsAccountHeading),
              if (email != null && email.isNotEmpty) ...[
                _GroupLabel(l10n.settingsSignedInEmail),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spaceSm,
                  ),
                  // As the user typed it, never translated or reformatted.
                  child: Text(
                    email,
                    style: AppTypography.bodyLg.copyWith(
                      color: context.appColors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceSm),
              ],
              const _SignOutRow(),
              _LinkRow(
                key: const ValueKey('settings-delete-account'),
                icon: Symbols.person_remove_rounded,
                label: l10n.deleteUserAccountAction,
                destructive: true,
                onTap: () => unawaited(showDeleteAccountFlow(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeading(l10n.settingsDataHeading),
        MergeSemantics(
          child: Semantics(
            button: true,
            child: Material(
              type: MaterialType.transparency,
              child: FocusRing(
                borderRadius: radius,
                child: InkWell(
                  key: const ValueKey('settings-export'),
                  borderRadius: radius,
                  onTap: () => unawaited(
                    showExportSheet(
                      context,
                      viewedRange: range,
                      withJson: true,
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: settingsChoiceRowMinHeight,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.spaceSm),
                      child: Row(
                        children: [
                          Icon(
                            Symbols.file_download_rounded,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: AppSpacing.spaceMd),
                          Expanded(
                            child: Text(
                              l10n.settingsExportRow,
                              style: AppTypography.bodyLg.copyWith(
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                          Icon(
                            Symbols.chevron_right_rounded,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (canImport(household))
          _LinkRow(
            key: const ValueKey('settings-import'),
            icon: Symbols.file_upload_rounded,
            label: l10n.settingsImportRow,
            trailing: Symbols.chevron_right_rounded,
            onTap: () => unawaited(context.push(AppRoutes.importFile)),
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
  Widget build(BuildContext context) => _LinkRow(
    key: const ValueKey('settings-color-theme'),
    icon: Symbols.palette_rounded,
    label: name,
    trailing: Symbols.chevron_right_rounded,
    onTap: () => unawaited(context.push(AppRoutes.colorTheme)),
  );
}

/// A section heading of S34 (`headline-sm`).
class _SectionHeading extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      left: AppSpacing.spaceSm,
      right: AppSpacing.spaceSm,
      top: AppSpacing.spaceLg,
      bottom: AppSpacing.spaceXs,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: AppTypography.headlineSm.copyWith(
          color: context.appColors.onSurface,
        ),
      ),
    ),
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

/// "Cỡ chữ": a switch to follow the system text size and, when it is off, a
/// slider from 100% to 200% in steps of 10, saved when the finger lifts.
class _TextSizeSection extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_TextSizeSection> createState() => _TextSizeSectionState();
}

class _TextSizeSectionState extends ConsumerState<_TextSizeSection> {
  /// The value under the finger while dragging.
  double? _dragging;

  /// The value saved last, shown until the settings answer with it.
  int? _saved;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final controller = ref.read(settingsControllerProvider.notifier);
    ref.listen(
      currentUserSettingsProvider.select((s) => s.textScalePercent),
      (_, _) => setState(() => _saved = null),
    );
    final percent = ref.watch(
      currentUserSettingsProvider.select((s) => s.textScalePercent),
    );
    final followSystem = percent == null;
    // While following the system, the root leaves the system text size in
    // place, so this is the system's own.
    final bodySize = AppTypography.bodyLg.fontSize ?? 16;
    // Measured at the body text size: Android 14+ scales large text less
    // (nonlinear), so a scale measured at 100 would understate it.
    final systemPercent = snapTextScalePercent(
      MediaQuery.textScalerOf(context).scale(bodySize) / bodySize,
    );
    final shown =
        _dragging ??
        (_saved ?? (followSystem ? systemPercent : percent)).toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.spaceSm,
            right: AppSpacing.spaceSm,
            top: AppSpacing.spaceMd,
            bottom: AppSpacing.spaceXs,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.settingsTextSizeLabel,
                    style: AppTypography.labelMd.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              ExcludeSemantics(
                child: Text(
                  l10n.settingsTextSizeValue(shown.round()),
                  style: AppTypography.labelMd.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        FocusRing(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
          child: SwitchListTile(
            value: followSystem,
            onChanged: (on) {
              setState(() => _saved = on ? null : systemPercent);
              unawaited(
                showSaveFailure(
                  context,
                  controller.setTextScale(on ? null : systemPercent),
                ),
              );
            },
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.spaceSm,
            ),
            title: Text(
              l10n.settingsTextSizeSystem,
              style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
            ),
          ),
        ),
        Slider(
          value: shown,
          min: minTextScalePercent.toDouble(),
          max: maxTextScalePercent.toDouble(),
          divisions:
              (maxTextScalePercent - minTextScalePercent) ~/
              textScalePercentStep,
          label: l10n.settingsTextSizeValue(shown.round()),
          semanticFormatterCallback: (value) =>
              l10n.settingsTextSizeValue(value.round()),
          onChanged: followSystem
              ? null
              : (value) => setState(() => _dragging = value),
          onChangeEnd: followSystem
              ? null
              : (value) {
                  final chosen = value.round();
                  setState(() {
                    _dragging = null;
                    _saved = chosen;
                  });
                  if (chosen == percent) return;
                  unawaited(
                    showSaveFailure(context, controller.setTextScale(chosen)),
                  );
                },
        ),
      ],
    );
  }
}

/// "Đăng xuất": opens S36.
class _SignOutRow extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final row = Material(
      type: MaterialType.transparency,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          onTap: () => unawaited(showSignOutDialog(context)),
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: hubLinkRowMinHeight),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.spaceSm),
              child: Row(
                children: [
                  Icon(Symbols.logout_rounded, color: colors.onSurfaceVariant),
                  const SizedBox(width: AppSpacing.spaceMd),
                  Expanded(
                    child: Text(
                      AppLocalizations.of(context).signOutAction,
                      style: AppTypography.bodyLg.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return MergeSemantics(child: Semantics(button: true, child: row));
  }
}

/// A row of S34 that opens something: [icon], [label] and an optional
/// [trailing] icon, at least [hubLinkRowMinHeight] tall, one button for
/// screen readers (a link when [link], for a page outside the app). A
/// [destructive] row is in the error colour.
class _LinkRow extends StatelessWidget {
  const new({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
    this.link = false,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final IconData? trailing;
  final bool link;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final trailing = this.trailing;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final row = Material(
      type: MaterialType.transparency,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: hubLinkRowMinHeight),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.spaceSm),
              child: Row(
                children: [
                  Icon(
                    icon,
                    color: destructive ? colors.error : colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.spaceMd),
                  Expanded(
                    child: Text(
                      label,
                      style: AppTypography.bodyLg.copyWith(
                        color: destructive ? colors.error : colors.onSurface,
                      ),
                    ),
                  ),
                  if (trailing != null)
                    Icon(trailing, color: colors.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return MergeSemantics(
      child: Semantics(button: !link, link: link, child: row),
    );
  }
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
