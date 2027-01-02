import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart'
    show AccountScope, defaultGroupFor, liveGroupsInOrder;
import 'package:our_money/domain/accounts/account_use_cases.dart'
    show changeableAccountTypes, creatableAccountTypes;
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart' show AppLanguage;
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_type_labels.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/common/cached_formats.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/import_export/import_controller.dart';
import 'package:our_money/presentation/import_export/import_history_view.dart';
import 'package:our_money/presentation/import_export/redo_checklist_view.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// S35, "Nhập từ file" (Story 9.1, FR-57), under Settings and only for the
/// owner: the source "Excel theo mẫu" with "Tải file mẫu", "Chọn file đã
/// điền", or "Money Manager" (Story 9.2, FR-30) with "Chọn file xuất", the
/// preview (rows that will be imported, duplicates skipped, a
/// line for each row with an error, new accounts and categories with the
/// choice to map them to existing ones), and "Nhập N dòng". Nothing is
/// written until that button; it is off with "Cần mạng để nhập file" while
/// offline. While it runs: "Đang nhập 1.204 / 3.500 dòng", announced at
/// every 25%. After a stop, "Thử lại" continues without duplicates.
///
/// For Money Manager the preview also asks, for each new account, its type,
/// currency, "Tính vào tổng" and the balance the owner sees in Money
/// Manager (the file has none of it).
class ImportScreen extends StatelessWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) => DestinationPage(
    destination: AppDestination.settings,
    title: AppLocalizations.of(context).importTitle,
    body: (context, padding) => _ImportBody(padding: padding),
  );
}

/// The text of [problem] in [l10n].
String importRowProblemText(AppLocalizations l10n, ImportRowProblem problem) =>
    switch (problem) {
      ImportRowProblem.badDate => l10n.importProblemBadDate,
      ImportRowProblem.badTime => l10n.importProblemBadTime,
      ImportRowProblem.badKind => l10n.importProblemBadKind,
      ImportRowProblem.badAmount => l10n.importProblemBadAmount,
      ImportRowProblem.badCurrency => l10n.importProblemBadCurrency,
      ImportRowProblem.unknownGoldType => l10n.importProblemUnknownGoldType,
      ImportRowProblem.missingAccount => l10n.importProblemMissingAccount,
      ImportRowProblem.missingToAccount => l10n.importProblemMissingToAccount,
      ImportRowProblem.sameAccount => l10n.importProblemSameAccount,
      ImportRowProblem.missingCategory => l10n.importProblemMissingCategory,
      ImportRowProblem.currencyMismatch => l10n.importProblemCurrencyMismatch,
      ImportRowProblem.missingRate => l10n.importProblemMissingRate,
      ImportRowProblem.badToAmount => l10n.importProblemBadToAmount,
      ImportRowProblem.badFee => l10n.importProblemBadFee,
      ImportRowProblem.badNote => l10n.importProblemBadNote,
      ImportRowProblem.badName => l10n.importProblemBadName,
      ImportRowProblem.invalid => l10n.importProblemInvalid,
    };

class _ImportBody extends ConsumerWidget {
  const new({required this.padding});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final household = shownHouseholdOf(ref.watch(currentHouseholdProvider));
    if (!canImport(household)) {
      return Padding(
        padding: padding.add(const EdgeInsets.all(AppSpacing.spaceMd)),
        child: Text(
          l10n.importOwnerOnly,
          key: const ValueKey('import-owner-only'),
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
      );
    }
    final state = ref.watch(importControllerProvider);
    final controller = ref.read(importControllerProvider.notifier);
    final online = ref.watch(isOnlineProvider).value ?? true;
    final locale = l10n.localeName;
    String count(int value) => decimalFormatOf(locale).format(value);
    ref.listen(importControllerProvider, (previous, next) {
      if (next.phase != ImportPhase.importing || next.total == 0) return;
      final before = previous?.phase == ImportPhase.importing
          ? previous!.written * 4 ~/ next.total
          : 0;
      final now = next.written * 4 ~/ next.total;
      if (now > before) {
        unawaited(
          SemanticsService.sendAnnouncement(
            View.of(context),
            l10n.importMilestone('${now * 25}'),
            Directionality.of(context),
          ),
        );
      }
    });
    final plan = state.plan;
    final errors = plan?.errors ?? const <ImportRowError>[];
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: padding.add(
            const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
          ),
          sliver: SliverToBoxAdapter(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: mediumMaxContentWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Heading(l10n.importSourceHeading),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.spaceSm,
                      ),
                      child: SegmentedControl<ImportSource>(
                        key: const ValueKey('import-source-choice'),
                        label: l10n.importSourceHeading,
                        keyPrefix: 'import-source-choice',
                        values: ImportSource.values,
                        selected: state.source,
                        labelOf: (source) => switch (source) {
                          ImportSource.template => l10n.importSourceTemplate,
                          ImportSource.moneyManager =>
                            l10n.importSourceMoneyManager,
                          ImportSource.moneyManagerBackup =>
                            l10n.importSourceMoneyManagerBackup,
                        },
                        onSelected: controller.selectSource,
                      ),
                    ),
                    _SourceCard(
                      source: state.source,
                      onDownload: () =>
                          unawaited(controller.downloadTemplate(l10n)),
                      templateFailed: state.templateFailed,
                    ),
                    const SizedBox(height: AppSpacing.spaceMd),
                    ..._phaseWidgets(
                      context,
                      ref,
                      state,
                      controller,
                      l10n,
                      online: online,
                      count: count,
                    ),
                    if (state.phase == ImportPhase.idle ||
                        state.phase == ImportPhase.done)
                      const ImportHistoryView(),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (state.phase == ImportPhase.preview && errors.isNotEmpty)
          SliverPadding(
            padding: padding.add(
              const EdgeInsets.symmetric(horizontal: AppSpacing.spaceXs),
            ),
            sliver: SliverList.builder(
              itemCount: errors.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.spaceXs,
                ),
                child: Text(
                  l10n.importErrorRow(
                    '${errors[index].row}',
                    importRowProblemText(l10n, errors[index].problem),
                  ),
                  key: ValueKey('import-error-${errors[index].row}'),
                  style: AppTypography.bodyMd.copyWith(color: colors.error),
                ),
              ),
            ),
          ),
        SliverToBoxAdapter(child: SizedBox(height: padding.bottom)),
      ],
    );
  }

  List<Widget> _phaseWidgets(
    BuildContext context,
    WidgetRef ref,
    ImportState state,
    ImportController controller,
    AppLocalizations l10n, {
    required bool online,
    required String Function(int) count,
  }) {
    final colors = context.appColors;
    Widget message(String text, {Key? key, Color? color}) => Semantics(
      liveRegion: true,
      child: Text(
        text,
        key: key,
        style: AppTypography.bodyMd.copyWith(
          color: color ?? colors.onSurfaceVariant,
        ),
      ),
    );
    Widget pick(String label, {Key? key}) => TonalButton(
      key: key ?? const ValueKey('import-pick'),
      onPressed: () => unawaited(controller.pickFile(l10n)),
      child: Text(label),
    );
    switch (state.phase) {
      case ImportPhase.idle:
        return [
          pick(switch (state.source) {
            ImportSource.template => l10n.importPickFile,
            ImportSource.moneyManager => l10n.importPickExportFile,
            ImportSource.moneyManagerBackup => l10n.importPickBackupFile,
          }),
        ];
      case ImportPhase.reading:
        return [
          const LinearProgressIndicator(),
          const SizedBox(height: AppSpacing.spaceSm),
          message(l10n.importReading, key: const ValueKey('import-reading')),
        ];
      case ImportPhase.rejected:
        return [
          message(
            switch (state.problem) {
              ImportFileProblem.newerVersion => l10n.importNewerVersion,
              ImportFileProblem.otherMainCurrency =>
                l10n.importOtherMainCurrency,
              _ => l10n.importWrongFormat(
                state.source.isMoneyManager
                    ? l10n.importSourceMoneyManager
                    : l10n.importSourceTemplate,
              ),
            },
            key: const ValueKey('import-rejected'),
            color: colors.error,
          ),
          if (state.source == ImportSource.moneyManagerBackup &&
              state.problem != ImportFileProblem.otherMainCurrency) ...[
            const SizedBox(height: AppSpacing.spaceXs),
            message(
              l10n.importBackupHowTo,
              key: const ValueKey('import-backup-howto'),
            ),
          ],
          const SizedBox(height: AppSpacing.spaceSm),
          pick(l10n.importChooseAnother),
        ];
      case ImportPhase.preview:
        return _preview(
          context,
          ref,
          state,
          controller,
          l10n,
          online: online,
          count: count,
        );
      case ImportPhase.importing:
        return [
          LinearProgressIndicator(
            key: const ValueKey('import-progress-bar'),
            value: state.total == 0 ? null : state.written / state.total,
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.importProgress(count(state.written), count(state.total)),
              key: const ValueKey('import-progress'),
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ];
      case ImportPhase.done:
        return [
          message(
            l10n.importDone(count(state.written)),
            key: const ValueKey('import-done'),
          ),
          if (state.source.isMoneyManager) ...[
            const SizedBox(height: AppSpacing.spaceMd),
            RedoChecklistView(state: state),
          ],
          const SizedBox(height: AppSpacing.spaceSm),
          FilledButton(
            key: const ValueKey('import-finish'),
            onPressed: controller.reset,
            child: Text(l10n.importDoneAction),
          ),
        ];
      case ImportPhase.interrupted || ImportPhase.failed:
        final interrupted = state.phase == ImportPhase.interrupted;
        final written = count(state.written);
        final total = count(state.total);
        return [
          message(
            interrupted
                ? l10n.importInterrupted(written, total)
                : l10n.importFailed(written, total),
            key: const ValueKey('import-stopped'),
            color: colors.error,
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          FilledButton(
            key: const ValueKey('import-retry'),
            onPressed: online ? () => unawaited(controller.start(l10n)) : null,
            child: Text(l10n.importRetry),
          ),
          if (!online) ...[
            const SizedBox(height: AppSpacing.spaceXs),
            message(l10n.importOfflineReason),
          ],
        ];
    }
  }

  List<Widget> _preview(
    BuildContext context,
    WidgetRef ref,
    ImportState state,
    ImportController controller,
    AppLocalizations l10n, {
    required bool online,
    required String Function(int) count,
  }) {
    final plan = state.plan;
    if (plan == null) return const [];
    final colors = context.appColors;
    final snapshot = ref.watch(bookSnapshotProvider);
    final accounts = [
      for (final account in snapshot.accounts)
        if (account.deletedAt == null) account,
    ]..sort((a, b) => a.name.compareTo(b.name));
    final categories = [
      for (final category in snapshot.categories)
        if (category.deletedAt == null) category,
    ]..sort((a, b) => a.name.compareTo(b.name));
    Widget line(String text, {Key? key, Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
      child: Text(
        text,
        key: key,
        style: AppTypography.bodyMd.copyWith(color: color ?? colors.onSurface),
      ),
    );
    return [
      _Heading(l10n.importPreviewHeading),
      line(
        l10n.importPreviewRows(count(plan.rowCount)),
        key: const ValueKey('import-preview-rows'),
      ),
      if (plan.duplicateCount > 0)
        line(
          l10n.importPreviewDuplicates(count(plan.duplicateCount)),
          key: const ValueKey('import-preview-duplicates'),
        ),
      if (plan.errors.isNotEmpty)
        line(
          l10n.importPreviewErrors(count(plan.errors.length)),
          key: const ValueKey('import-preview-errors'),
          color: colors.error,
        ),
      if (state.conversion case final conversion?
          when conversion.checkRows.isNotEmpty)
        line(
          state.source == ImportSource.moneyManagerBackup
              ? l10n.importPreviewCheckBackup(
                  count(conversion.checkRows.length),
                )
              : l10n.importPreviewCheck(count(conversion.checkRows.length)),
          key: const ValueKey('import-preview-check'),
          color: colors.onSurfaceVariant,
        ),
      if (state.moneyManager?.backup case final backup?) ...[
        if (backup.deletedRows > 0)
          line(
            l10n.importPreviewBackupDeleted(count(backup.deletedRows)),
            key: const ValueKey('import-preview-backup-deleted'),
            color: colors.onSurfaceVariant,
          ),
        if (backup.heldBackRows > 0)
          line(
            l10n.importPreviewBackupHeldBack(
              count(backup.heldBackRows),
              count(backup.heldBackAccounts),
            ),
            key: const ValueKey('import-preview-backup-held-back'),
            color: colors.onSurfaceVariant,
          ),
        if (backup.otherVersion)
          line(
            l10n.importPreviewBackupVersion(backup.version.toString()),
            key: const ValueKey('import-preview-backup-version'),
            color: colors.onSurfaceVariant,
          ),
        line(
          l10n.importPreviewBackupEdited,
          key: const ValueKey('import-preview-backup-edited'),
          color: colors.onSurfaceVariant,
        ),
      ],
      if (plan.newAccounts.isNotEmpty) ...[
        _Heading(l10n.importNewAccountsHeading),
        for (final entry in plan.newAccounts) ...[
          _MappingRow(
            key: ValueKey('import-map-account-${entry.key}'),
            label: entry.name,
            helper: l10n.importMapTo(entry.name),
            selected: state.mapping.accounts[entry.key],
            createLabel: l10n.importCreateNew,
            options: [
              for (final Account account in accounts)
                (account.id, account.name),
            ],
            onChanged: (id) => controller.mapAccount(entry.key, id, l10n),
          ),
          if (state.conversion?.accounts
                  .where((account) => account.key == entry.key)
                  .firstOrNull
              case final setup? when state.mapping.accounts[entry.key] == null)
            _AccountSetup(
              key: ValueKey('import-setup-${entry.key}'),
              account: setup,
              choice:
                  state.choices[entry.key] ??
                  MoneyManagerChoice(type: setup.suggestedType),
              language: ref.watch(appLanguageProvider),
              groups: [
                for (final group in liveGroupsInOrder(
                  snapshot,
                  scope: AccountScope.shared,
                ))
                  (group.id, group.name),
              ],
              defaultGroupOf: (type) => defaultGroupFor(type, snapshot)?.id,
              onChanged: (choice, {replan = true}) =>
                  controller.setChoice(entry.key, choice, l10n, replan: replan),
            ),
        ],
      ],
      if (plan.newCategories.isNotEmpty) ...[
        _Heading(l10n.importNewCategoriesHeading),
        for (final entry in plan.newCategories)
          _MappingRow(
            key: ValueKey('import-map-category-${entry.key}'),
            label: entry.parentName == null
                ? entry.name
                : l10n.importSubcategoryOf(entry.name, entry.parentName!),
            helper: l10n.importMapTo(entry.name),
            selected: state.mapping.categories[entry.key],
            createLabel: l10n.importCreateNew,
            options: [
              for (final Category category in categories)
                if (category.kind == entry.categoryKind &&
                    (category.parentId == null) == (entry.parentName == null))
                  (category.id, category.name),
            ],
            onChanged: (id) => controller.mapCategory(entry.key, id, l10n),
          ),
      ],
      const SizedBox(height: AppSpacing.spaceMd),
      if (!plan.hasRows)
        line(
          l10n.importNothingToImport,
          key: const ValueKey('import-nothing'),
          color: colors.onSurfaceVariant,
        ),
      FilledButton(
        key: const ValueKey('import-run'),
        onPressed: online && plan.hasRows
            ? () => unawaited(controller.start(l10n))
            : null,
        child: Text(l10n.importRun(count(plan.rowCount))),
      ),
      if (!online) ...[
        const SizedBox(height: AppSpacing.spaceXs),
        Text(
          l10n.importOfflineReason,
          key: const ValueKey('import-offline-reason'),
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      ],
      const SizedBox(height: AppSpacing.spaceSm),
      TonalButton(
        key: const ValueKey('import-choose-another'),
        onPressed: () => unawaited(controller.pickFile(l10n)),
        child: Text(l10n.importChooseAnother),
      ),
    ];
  }
}

class _SourceCard extends StatelessWidget {
  const new({
    required this.source,
    required this.onDownload,
    required this.templateFailed,
  });

  final ImportSource source;
  final VoidCallback onDownload;
  final bool templateFailed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    if (source.isMoneyManager) {
      final backup = source == ImportSource.moneyManagerBackup;
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              backup
                  ? l10n.importSourceMoneyManagerBackup
                  : l10n.importSourceMoneyManager,
              key: const ValueKey('import-source'),
              style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Text(
              backup
                  ? l10n.importSourceMoneyManagerBackupHint
                  : l10n.importSourceMoneyManagerHint,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.spaceSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.importSourceTemplate,
            key: const ValueKey('import-source'),
            style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            l10n.importSourceTemplateHint,
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          TonalButton(
            key: const ValueKey('import-download-template'),
            onPressed: onDownload,
            child: Text(l10n.importDownloadTemplate),
          ),
          if (templateFailed)
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.importTemplateShareFailed,
                key: const ValueKey('import-template-failed'),
                style: AppTypography.bodyMd.copyWith(color: colors.error),
              ),
            ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      left: AppSpacing.spaceSm,
      right: AppSpacing.spaceSm,
      top: AppSpacing.spaceSm,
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

/// A new name of the file and the choice for it: created, or mapped to one
/// of [options] (ID and name).
class _MappingRow extends StatelessWidget {
  const new({
    super.key,
    required this.label,
    required this.helper,
    required this.selected,
    required this.createLabel,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String helper;
  final String? selected;
  final String createLabel;
  final List<(String, String)> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceSm,
        vertical: AppSpacing.spaceXs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
            ),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          Semantics(
            label: helper,
            child: DropdownButton<String?>(
              value: options.any((option) => option.$1 == selected)
                  ? selected
                  : null,
              onChanged: onChanged,
              items: [
                DropdownMenuItem<String?>(child: Text(createLabel)),
                for (final (id, name) in options)
                  DropdownMenuItem<String?>(value: id, child: Text(name)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The setup of one new account of a Money Manager file: type, currency,
/// "Tính vào tổng" and the balance the owner sees in Money Manager. The
/// balance is applied when the field loses focus or is submitted, because
/// every change plans the whole file again.
class _AccountSetup extends StatefulWidget {
  const new({
    super.key,
    required this.account,
    required this.choice,
    required this.language,
    required this.groups,
    required this.defaultGroupOf,
    required this.onChanged,
  });

  final MoneyManagerAccount account;
  final MoneyManagerChoice choice;
  final AppLanguage language;
  final List<(String, String)> groups;

  /// The household's default group of a type, or `null` when the import makes
  /// it.
  final String? Function(AccountType type) defaultGroupOf;
  final void Function(MoneyManagerChoice choice, {bool replan}) onChanged;

  @override
  State<_AccountSetup> createState() => _AccountSetupState();
}

class _AccountSetupState extends State<_AccountSetup> {
  late final TextEditingController _balance = TextEditingController(
    text: widget.choice.seenBalance,
  );

  @override
  void dispose() {
    _balance.dispose();
    super.dispose();
  }

  /// Keeps the typed balance at once, so a tap on "Nhập" never loses it;
  /// the file is planned again when typing ends.
  void _typed(String text) => widget.onChanged(
    widget.choice.copyWith(seenBalance: text),
    replan: false,
  );

  void _commitBalance() =>
      widget.onChanged(widget.choice.copyWith(seenBalance: _balance.text));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final account = widget.account;
    // Cards and gold need data the file does not have.
    final types = [
      for (final type in creatableAccountTypes)
        if (changeableAccountTypes.contains(type)) type,
    ];
    final calculated = formatMoney(
      Money(account.calculatedMinor, account.currency),
      widget.language,
    );
    final type = widget.choice.type;
    final defaultGroup = widget.defaultGroupOf(type);
    final chosenGroup = widget.choice.groupId;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceMd,
        vertical: AppSpacing.spaceXs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(l10n.importAccountType)),
              DropdownButton<AccountType>(
                key: ValueKey('import-type-${account.key}'),
                value: widget.choice.type,
                onChanged: (type) =>
                    widget.onChanged(widget.choice.copyWith(type: type)),
                items: [
                  for (final type in types)
                    DropdownMenuItem(
                      value: type,
                      child: Text(accountTypeChoiceLabel(l10n, type)),
                    ),
                ],
              ),
            ],
          ),
          Row(
            children: [
              Expanded(child: Text(l10n.importAccountCurrency)),
              DropdownButton<String>(
                key: ValueKey('import-currency-${account.key}'),
                value: account.currency,
                onChanged: (code) =>
                    widget.onChanged(widget.choice.copyWith(currency: code)),
                items: [
                  for (final code in account.currencies)
                    DropdownMenuItem(value: code, child: Text(code)),
                ],
              ),
            ],
          ),
          Row(
            children: [
              Expanded(child: Text(l10n.importAccountGroup)),
              DropdownButton<String>(
                key: ValueKey('import-group-${account.key}'),
                // Empty is the default group of the type, made by the import
                // when the household has none.
                value:
                    chosenGroup == noImportGroup ||
                        widget.groups.any((group) => group.$1 == chosenGroup)
                    ? chosenGroup
                    : defaultGroup ?? '',
                onChanged: (id) =>
                    widget.onChanged(widget.choice.copyWith(groupId: id)),
                items: [
                  if (defaultGroup == null)
                    DropdownMenuItem(
                      value: '',
                      child: Text(
                        l10n.accountFormNewGroup(defaultGroupName(l10n, type)),
                      ),
                    ),
                  for (final (id, name) in widget.groups)
                    DropdownMenuItem(value: id, child: Text(name)),
                  DropdownMenuItem(
                    value: noImportGroup,
                    child: Text(l10n.importAccountGroupNone),
                  ),
                ],
              ),
            ],
          ),
          if (account.needsCurrencyChoice)
            Text(
              l10n.importAccountUnitsHint,
              key: ValueKey('import-units-${account.key}'),
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          Row(
            children: [
              Expanded(child: Text(l10n.importAccountIncludeInTotal)),
              Switch(
                key: ValueKey('import-total-${account.key}'),
                value: widget.choice.includeInTotal,
                onChanged: (value) => widget.onChanged(
                  widget.choice.copyWith(includeInTotal: value),
                ),
              ),
            ],
          ),
          Focus(
            onFocusChange: (focused) {
              if (!focused) _commitBalance();
            },
            child: TextField(
              key: ValueKey('import-balance-${account.key}'),
              controller: _balance,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.importAccountSeenBalance,
                helperText: l10n.importAccountCalculated(calculated),
                errorText: account.seenBalanceInvalid
                    ? l10n.importAccountSeenInvalid
                    : null,
              ),
              onChanged: _typed,
              onSubmitted: (_) => _commitBalance(),
            ),
          ),
        ],
      ),
    );
  }
}
