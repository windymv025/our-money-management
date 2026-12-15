import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/household/household.dart' show MemberStatus;
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/import_export/import_runner.dart'
    show ImportRunStatus;
import 'package:our_money/domain/nutrition/nutrition_import.dart';
import 'package:our_money/domain/nutrition/nutrition_workbook.dart';
import 'package:our_money/domain/nutrition/profile_use_cases.dart'
    show memberHasProfile;
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/account_deletion_controller.dart'
    show membersOfHouseholdProvider;
import 'package:our_money/presentation/common/cached_formats.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/nutrition/nutrition_import_controller.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the "Chọn file Excel" button.
const ValueKey<String> mealsImportPickKey = ValueKey('meals-import-pick');

/// Key of "Tiếp" of the mapping step.
const ValueKey<String> mealsImportNextKey = ValueKey('meals-import-next');

/// Key of "Quay lại".
const ValueKey<String> mealsImportBackKey = ValueKey('meals-import-back');

/// Key of "Nhập N dòng".
const ValueKey<String> mealsImportRunKey = ValueKey('meals-import-run');

/// Key of "Thử lại".
const ValueKey<String> mealsImportRetryKey = ValueKey('meals-import-retry');

/// Key of "Xong".
const ValueKey<String> mealsImportFinishKey = ValueKey('meals-import-finish');

/// Key of "Hoàn tác lần nhập" of the import just done.
const ValueKey<String> mealsImportUndoKey = ValueKey('meals-import-undo');

/// Key of the confirm button of the undo dialog.
const ValueKey<String> mealsImportUndoConfirmKey = ValueKey(
  'meals-import-undo-confirm',
);

/// Key of the line "Cần mạng để nhập file".
const ValueKey<String> mealsImportOfflineKey = ValueKey('meals-import-offline');

/// Key of the line of a file that is refused.
const ValueKey<String> mealsImportRejectedKey = ValueKey(
  'meals-import-rejected',
);

/// Key of the line that tells how many records were imported.
const ValueKey<String> mealsImportDoneKey = ValueKey('meals-import-done');

/// Key of the line that tells the import stopped.
const ValueKey<String> mealsImportStoppedKey = ValueKey('meals-import-stopped');

/// Key of the progress text.
const ValueKey<String> mealsImportProgressKey = ValueKey(
  'meals-import-progress',
);

/// Key of the screen when the member may not import.
const ValueKey<String> mealsImportNoAccessKey = ValueKey(
  'meals-import-no-access',
);

/// Key of the line "N dòng đã có, bỏ qua".
const ValueKey<String> mealsImportExistingKey = ValueKey(
  'meals-import-existing',
);

/// Key of the line "Không có gì mới để nhập".
const ValueKey<String> mealsImportNothingKey = ValueKey('meals-import-nothing');

/// Key of the choice for the person [key] of the file.
ValueKey<String> mealsImportPersonKey(String key) =>
    ValueKey('meals-import-person-$key');

/// Key of the agreement checkbox of the person [key] of the file.
ValueKey<String> mealsImportConsentKey(String key) =>
    ValueKey('meals-import-consent-$key');

/// Key of the choice for the food [key] that differs from the app.
ValueKey<String> mealsImportFoodChoiceKey(String key) =>
    ValueKey('meals-import-food-$key');

/// Key of the problem row [index].
ValueKey<String> mealsImportIssueKey(int index) =>
    ValueKey('meals-import-issue-$index');

/// Key of the undo button of the import [batchId] in the list.
ValueKey<String> mealsImportBatchUndoKey(String batchId) =>
    ValueKey('meals-import-batch-undo-$batchId');

final Map<String, NumberFormat> _countFormats = {};

String _count(String locale, int value) =>
    (_countFormats[locale] ??= NumberFormat.decimalPattern(
      locale,
    )).format(value);

/// S69, "Nhập từ Excel" (UX-DR524, FR-78): pick the family workbook, say who
/// is who, read the preview, import, and undo. Only a member who may write
/// sees it; a viewer or a locked recorder gets a short note.
class NutritionImportScreen extends StatelessWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) => DestinationPage(
    destination: AppDestination.meals,
    title: AppLocalizations.of(context).mealsImportTitle,
    body: (context, padding) => NutritionImportBody(padding: padding),
  );
}

/// The content of S69, keeping [padding] clear of the bars.
class NutritionImportBody extends ConsumerWidget {
  /// Creates the content.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (!ref.watch(canEditMealsProvider)) {
      return EmptyState(
        key: mealsImportNoAccessKey,
        icon: AppDestination.meals.icon,
        title: l10n.mealsImportTitle,
        body: l10n.mealsImportNoAccess,
        padding: padding,
      );
    }
    final phase = ref.watch(
      nutritionImportControllerProvider.select((state) => state.phase),
    );
    final locale = l10n.localeName;
    ref.listen(nutritionImportControllerProvider.select((s) => s.written), (
      previous,
      next,
    ) {
      final total = ref.read(nutritionImportControllerProvider).total;
      if (total == 0 || previous == null) return;
      if (next * 4 ~/ total > previous * 4 ~/ total) {
        unawaited(
          SemanticsService.sendAnnouncement(
            View.of(context),
            l10n.mealsImportProgress(
              _count(locale, next),
              _count(locale, total),
            ),
            Directionality.of(context),
          ),
        );
      }
    });
    final issues = phase == NutritionImportPhase.preview
        ? ref.watch(
            nutritionImportControllerProvider.select(
              (state) => state.plan?.issues ?? const <NutritionRowIssue>[],
            ),
          )
        : const <NutritionRowIssue>[];
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
        child: CustomScrollView(
          key: const ValueKey('meals-import-scroll'),
          slivers: [
            SliverPadding(
              padding: padding.copyWith(bottom: 0),
              sliver: SliverToBoxAdapter(child: _Phase(phase: phase)),
            ),
            if (issues.isNotEmpty)
              SliverPadding(
                padding: EdgeInsets.symmetric(
                  horizontal: padding.left + AppSpacing.spaceMd,
                ),
                sliver: SliverList.builder(
                  itemCount: issues.length,
                  itemBuilder: (context, index) =>
                      _IssueRow(issue: issues[index], index: index),
                ),
              ),
            if (phase == NutritionImportPhase.preview)
              SliverPadding(
                padding: padding.copyWith(top: AppSpacing.spaceMd),
                sliver: const SliverToBoxAdapter(child: _PreviewActions()),
              ),
          ],
        ),
      ),
    );
  }
}

/// A heading above a group.
class _Heading extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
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

class _Phase extends ConsumerWidget {
  const new({required this.phase});

  final NutritionImportPhase phase;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final controller = ref.read(nutritionImportControllerProvider.notifier);
    final loaded = ref.watch(nutritionLoadedProvider);
    Widget message(String text, {Key? key, Color? color}) => Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
        child: Text(
          text,
          key: key,
          style: AppTypography.bodyMd.copyWith(
            color: color ?? colors.onSurfaceVariant,
          ),
        ),
      ),
    );
    Widget pick(String label) => TonalButton(
      key: mealsImportPickKey,
      expand: true,
      onPressed: loaded ? () => unawaited(controller.pickFile()) : null,
      child: Text(label),
    );
    switch (phase) {
      case NutritionImportPhase.idle:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            message(l10n.mealsImportIntro),
            const SizedBox(height: AppSpacing.spaceSm),
            pick(l10n.mealsImportPick),
            const _History(),
          ],
        );
      case NutritionImportPhase.reading:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: AppSpacing.spaceSm),
            message(l10n.mealsImportReading),
          ],
        );
      case NutritionImportPhase.rejected:
        final problem = ref.watch(
          nutritionImportControllerProvider.select((s) => s.problem),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            message(
              problem == NutritionFileProblem.notNutritionFile
                  ? l10n.mealsImportNotNutrition
                  : l10n.mealsImportUnreadable,
              key: mealsImportRejectedKey,
              color: colors.error,
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            pick(l10n.mealsImportChooseAnother),
          ],
        );
      case NutritionImportPhase.mapping:
        return const _Mapping();
      case NutritionImportPhase.preview:
        return const _Preview();
      case NutritionImportPhase.importing:
        return const _Progress();
      case NutritionImportPhase.done:
        return const _Done();
      case NutritionImportPhase.interrupted || NutritionImportPhase.failed:
        return _Stopped(interrupted: phase == NutritionImportPhase.interrupted);
    }
  }
}

String _reasonText(AppLocalizations l10n, NutritionRowReason reason) =>
    switch (reason) {
      NutritionRowReason.badDate => l10n.mealsImportReasonBadDate,
      NutritionRowReason.unknownMeal => l10n.mealsImportReasonUnknownMeal,
      NutritionRowReason.unknownDish => l10n.mealsImportReasonUnknownDish,
      NutritionRowReason.invalidDish => l10n.mealsImportReasonInvalidDish,
      NutritionRowReason.badQuantity => l10n.mealsImportReasonBadQuantity,
      NutritionRowReason.badFood => l10n.mealsImportReasonBadFood,
      NutritionRowReason.duplicateFood => l10n.mealsImportReasonDuplicateFood,
      NutritionRowReason.badWeight => l10n.mealsImportReasonBadWeight,
      NutritionRowReason.profileIncomplete =>
        l10n.mealsImportReasonProfileIncomplete,
      NutritionRowReason.unknownStatus => l10n.mealsImportReasonUnknownStatus,
    };

class _IssueRow extends StatelessWidget {
  const new({required this.issue, required this.index});

  final NutritionRowIssue issue;
  final int index;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
      child: Text(
        l10n.mealsImportIssueRow(
          issue.sheet,
          issue.row,
          _reasonText(l10n, issue.reason),
        ),
        key: mealsImportIssueKey(index),
        style: AppTypography.bodySm.copyWith(
          color: issue.isWarning ? colors.onSurfaceVariant : colors.error,
        ),
      ),
    );
  }
}

/// A line of text in a group card.
class _CardLine extends StatelessWidget {
  const new(this.text, {this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.spaceMd,
      vertical: AppSpacing.spaceSmMd,
    ),
    child: Text(
      text,
      style: AppTypography.bodyMd.copyWith(
        color: color ?? context.appColors.onSurface,
      ),
    ),
  );
}

// ---------------------------------------------------------------- mapping

const String _skipValue = 'skip';
const String _newValue = 'new';
const String _profilePrefix = 'p:';
const String _memberPrefix = 'm:';

String _valueOf(PersonChoice choice) => switch (choice) {
  SkipPerson() => _skipValue,
  ExistingProfile(:final profileId) => '$_profilePrefix$profileId',
  NewProfile(membershipId: final id?) => '$_memberPrefix$id',
  NewProfile() => _newValue,
};

PersonChoice _choiceOf(String value) {
  if (value.startsWith(_profilePrefix)) {
    return ExistingProfile(value.substring(_profilePrefix.length));
  }
  if (value.startsWith(_memberPrefix)) {
    return NewProfile(membershipId: value.substring(_memberPrefix.length));
  }
  return value == _newValue ? const NewProfile() : const SkipPerson();
}

String _memberName(AppLocalizations l10n, HouseholdMember member) {
  final name = member.displayName?.trim();
  return name == null || name.isEmpty ? l10n.mealsProfileLinkMember : name;
}

class _Mapping extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final state = ref.watch(nutritionImportControllerProvider);
    final controller = ref.read(nutritionImportControllerProvider.notifier);
    final plan = state.plan;
    final parsed = state.parsed;
    if (plan == null || parsed == null) return const SizedBox.shrink();
    final profiles = ref.watch(liveProfilesProvider);
    final ownId = ref.watch(ownMembershipIdProvider);
    final householdId = ref.watch(
      nutritionScopeProvider.select((scope) => scope?.householdId ?? ''),
    );
    final members = ref.watch(membersOfHouseholdProvider(householdId));
    final linkable = [
      for (final member in members.value ?? const <HouseholdMember>[])
        if (member.status == MemberStatus.active &&
            member.membershipId != null &&
            !memberHasProfile(profiles, member.membershipId!))
          member,
    ];
    final offline = ref.watch(
      isOnlineProvider.select((online) => online.value == false),
    );
    final missing = state.consentsMissing.isNotEmpty;
    final canNext = !plan.blocked && !missing && !offline;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(l10n.mealsImportMappingHeading),
        Text(
          l10n.mealsImportMappingHelper,
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        GroupedList(
          sections: [
            for (final person in plan.people)
              GroupedListSection(
                title: person.name,
                rows: [
                  _PersonChoiceRow(
                    person: person,
                    value: _valueOf(person.choice),
                    options: [
                      (_skipValue, l10n.mealsImportPersonSkip),
                      for (final profile in profiles)
                        (
                          '$_profilePrefix${profile.id}',
                          l10n.mealsImportPersonExisting(profile.displayName),
                        ),
                      (_newValue, l10n.mealsImportPersonNew),
                      for (final member in linkable)
                        (
                          '$_memberPrefix${member.membershipId}',
                          l10n.mealsImportPersonNewFor(
                            _memberName(l10n, member),
                          ),
                        ),
                    ],
                    onChanged: (value) =>
                        controller.choose(person.key, _choiceOf(value)),
                  ),
                  if (person.profileId != null)
                    _CardLine(
                      l10n.mealsImportPersonCounts(
                        person.items,
                        person.weights,
                      ),
                      color: colors.onSurfaceVariant,
                    ),
                  if (person.problem != null)
                    _CardLine(
                      person.problem == PersonProblem.profileIncomplete
                          ? l10n.mealsImportProblemIncomplete
                          : l10n.mealsImportProblemUnavailable,
                      color: colors.error,
                    ),
                  if (person.createsProfile)
                    _ConsentRow(
                      key: mealsImportConsentKey(person.key),
                      text: switch (person.choice) {
                        NewProfile(membershipId: null) =>
                          l10n.mealsProfileConsentGuardian,
                        NewProfile(:final membershipId)
                            when membershipId == ownId =>
                          l10n.mealsProfileConsentSelf,
                        _ => l10n.mealsProfileConsent,
                      },
                      value: state.consents.contains(person.key),
                      onChanged: (value) =>
                          controller.consent(person.key, agreed: value),
                    ),
                ],
              ),
          ],
        ),
        if (missing)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
            child: Text(
              l10n.mealsProfileConsentRequired,
              style: AppTypography.bodySm.copyWith(
                color: colors.onSurfaceMuted,
              ),
            ),
          ),
        if (offline)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
            child: Text(
              l10n.mealsImportOffline,
              key: mealsImportOfflineKey,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.spaceMd),
        FilledButton(
          key: mealsImportNextKey,
          onPressed: canNext ? controller.next : null,
          child: Text(l10n.mealsImportNext, textAlign: TextAlign.center),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        TonalButton(
          key: mealsImportBackKey,
          expand: true,
          onPressed: controller.back,
          child: Text(l10n.mealsImportChooseAnother),
        ),
      ],
    );
  }
}

class _PersonChoiceRow extends StatelessWidget {
  const new({
    required this.person,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final PersonPlan person;
  final String value;
  final List<(String, String)> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.spaceMd,
      vertical: AppSpacing.spaceXs,
    ),
    child: DropdownButton<String>(
      key: mealsImportPersonKey(person.key),
      isExpanded: true,
      value: options.any((option) => option.$1 == value) ? value : null,
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
      items: [
        for (final (id, name) in options)
          DropdownMenuItem<String>(
            value: id,
            child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
      ],
    ),
  );
}

class _ConsentRow extends StatelessWidget {
  const new({
    super.key,
    required this.text,
    required this.value,
    required this.onChanged,
  });

  final String text;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => CheckboxListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceMd),
    controlAffinity: ListTileControlAffinity.leading,
    title: Text(text),
    value: value,
    onChanged: (next) => onChanged(next ?? false),
  );
}

// ---------------------------------------------------------------- preview

class _Preview extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final state = ref.watch(nutritionImportControllerProvider);
    final controller = ref.read(nutritionImportControllerProvider.notifier);
    final plan = state.plan;
    if (plan == null) return const SizedBox.shrink();
    final errors = plan.errors.length;
    final warnings = plan.warnings.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(l10n.mealsImportPreviewHeading),
        GroupedList(
          sections: [
            GroupedListSection(
              rows: [
                if (plan.newProfiles.isNotEmpty)
                  _CardLine(
                    l10n.mealsImportPreviewProfiles(plan.newProfiles.length),
                  ),
                _CardLine(l10n.mealsImportPreviewFoods(plan.newFoods)),
                if (plan.updatedFoods > 0)
                  _CardLine(l10n.mealsImportPreviewUpdates(plan.updatedFoods)),
                _CardLine(l10n.mealsImportPreviewItems(plan.newItems)),
                _CardLine(l10n.mealsImportPreviewWeights(plan.newWeights)),
                if (plan.existing > 0)
                  Padding(
                    key: mealsImportExistingKey,
                    padding: EdgeInsets.zero,
                    child: _CardLine(
                      l10n.mealsImportPreviewExisting(plan.existing),
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                if (!plan.hasRows)
                  Padding(
                    key: mealsImportNothingKey,
                    padding: EdgeInsets.zero,
                    child: _CardLine(
                      l10n.mealsImportPreviewNothing,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            if (plan.foodConflicts.isNotEmpty)
              GroupedListSection(
                title: l10n.mealsImportConflictsHeading,
                rows: [
                  for (final conflict in plan.foodConflicts)
                    _ConflictRow(
                      conflict: conflict,
                      update: state.updateFoods.contains(conflict.key),
                      onChanged: (update) =>
                          controller.updateFood(conflict.key, fromFile: update),
                    ),
                ],
              ),
          ],
        ),
        if (errors > 0) _Heading(l10n.mealsImportIssuesHeading(errors)),
        if (errors == 0 && warnings > 0)
          _Heading(l10n.mealsImportWarningsHeading(warnings)),
      ],
    );
  }
}

class _ConflictRow extends StatelessWidget {
  const new({
    required this.conflict,
    required this.update,
    required this.onChanged,
  });

  final FoodConflict conflict;
  final bool update;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceMd,
        vertical: AppSpacing.spaceSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            conflict.app.name,
            style: AppTypography.labelLg.copyWith(
              color: context.appColors.onSurface,
            ),
          ),
          DropdownButton<bool>(
            key: mealsImportFoodChoiceKey(conflict.key),
            isExpanded: true,
            value: update,
            onChanged: (next) {
              if (next != null) onChanged(next);
            },
            items: [
              DropdownMenuItem<bool>(
                value: false,
                child: Text(
                  l10n.mealsImportConflictKeep,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              DropdownMenuItem<bool>(
                value: true,
                child: Text(
                  l10n.mealsImportConflictUpdate,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PreviewActions extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final controller = ref.read(nutritionImportControllerProvider.notifier);
    final policy = ref.watch(
      consentStateProvider.select((state) => state.value?.policy.version),
    );
    final rows = ref.watch(
      nutritionImportControllerProvider.select((s) => s.plan?.rowCount ?? 0),
    );
    final offline = ref.watch(
      isOnlineProvider.select((online) => online.value == false),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          key: mealsImportRunKey,
          onPressed: rows > 0 && !offline && policy != null
              ? () => unawaited(
                  controller.start(
                    locale: l10n.localeName,
                    policyVersion: policy,
                  ),
                )
              : null,
          child: Text(l10n.mealsImportRun(rows), textAlign: TextAlign.center),
        ),
        if (offline)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: Text(
              l10n.mealsImportOffline,
              key: mealsImportOfflineKey,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.spaceSm),
        TonalButton(
          key: mealsImportBackKey,
          expand: true,
          onPressed: controller.back,
          child: Text(l10n.mealsImportBack),
        ),
      ],
    );
  }
}

// ------------------------------------------------------ run, done, history

class _Progress extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(nutritionImportControllerProvider);
    final locale = l10n.localeName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(
          value: state.total == 0 ? null : state.written / state.total,
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.mealsImportProgress(
              _count(locale, state.written),
              _count(locale, state.total),
            ),
            key: mealsImportProgressKey,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(
              color: context.appColors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _Stopped extends ConsumerWidget {
  const new({required this.interrupted});

  final bool interrupted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final state = ref.watch(nutritionImportControllerProvider);
    final controller = ref.read(nutritionImportControllerProvider.notifier);
    final policy = ref.watch(
      consentStateProvider.select((state) => state.value?.policy.version),
    );
    final online = !ref.watch(
      isOnlineProvider.select((value) => value.value == false),
    );
    final locale = l10n.localeName;
    final written = _count(locale, state.written);
    final total = _count(locale, state.total);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            interrupted
                ? l10n.mealsImportInterrupted(written, total)
                : l10n.mealsImportFailed(written, total),
            key: mealsImportStoppedKey,
            style: AppTypography.bodyMd.copyWith(color: colors.error),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        FilledButton(
          key: mealsImportRetryKey,
          onPressed: online && policy != null
              ? () => unawaited(
                  controller.start(
                    locale: l10n.localeName,
                    policyVersion: policy,
                  ),
                )
              : null,
          child: Text(l10n.mealsImportRetry, textAlign: TextAlign.center),
        ),
        if (!online)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: Text(
              l10n.mealsImportOffline,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

class _Done extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(nutritionImportControllerProvider);
    final controller = ref.read(nutritionImportControllerProvider.notifier);
    final live = ref.watch(
      nutritionImportsProvider.select(
        (batches) => batches
            .where((batch) => state.batchIds.contains(batch.batchId))
            .fold<int>(0, (sum, batch) => sum + batch.liveCount),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.mealsImportDone(state.total),
            key: mealsImportDoneKey,
            style: AppTypography.bodyMd.copyWith(
              color: context.appColors.onSurface,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        _UndoButton(
          key: mealsImportUndoKey,
          batchIds: state.batchIds,
          liveCount: live,
          onUndone: controller.reset,
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        FilledButton(
          key: mealsImportFinishKey,
          onPressed: () {
            controller.reset();
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.meals);
            }
          },
          child: Text(l10n.mealsImportDoneAction, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}

/// "Hoàn tác lần nhập" for the imports [batchIds]: asks first, naming how
/// many records go, and needs the network.
class _UndoButton extends ConsumerWidget {
  const new({
    super.key,
    required this.batchIds,
    required this.liveCount,
    this.onUndone,
  });

  final Set<String> batchIds;
  final int liveCount;
  final VoidCallback? onUndone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final offline = ref.watch(
      isOnlineProvider.select((online) => online.value == false),
    );
    final undo = ref.watch(nutritionImportUndoProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (undo.running)
          _UndoProgress(done: undo.done, total: undo.total)
        else
          TonalButton(
            expand: true,
            onPressed: liveCount > 0 && !offline
                ? () => unawaited(
                    _confirmUndo(context, ref, batchIds, liveCount, onUndone),
                  )
                : null,
            child: Text(l10n.mealsImportUndo),
          ),
        if (offline)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: Text(
              l10n.mealsImportUndoOffline,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMd.copyWith(
                color: context.appColors.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

class _UndoProgress extends StatelessWidget {
  const new({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(value: total == 0 ? null : done / total),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
          child: Semantics(
            liveRegion: true,
            child: Text(
              l10n.mealsImportUndoProgress(
                _count(locale, done),
                _count(locale, total),
              ),
              textAlign: TextAlign.center,
              style: AppTypography.bodyMd.copyWith(
                color: context.appColors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> _confirmUndo(
  BuildContext context,
  WidgetRef ref,
  Set<String> batchIds,
  int liveCount,
  VoidCallback? onUndone,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.mealsImportUndoConfirmTitle),
      content: Text(l10n.mealsImportUndoConfirmBody(liveCount)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: mealsImportUndoConfirmKey,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.mealsImportUndo),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final status = await ref
      .read(nutritionImportUndoProvider.notifier)
      .undo(batchIds);
  if (!context.mounted) return;
  final text = switch (status) {
    ImportRunStatus.completed => l10n.mealsImportUndone,
    ImportRunStatus.offline => l10n.mealsImportUndoOffline,
    ImportRunStatus.failed => l10n.mealsImportUndoFailed,
  };
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  if (status == ImportRunStatus.completed) onUndone?.call();
}

/// The imports that still have live records, each with "Hoàn tác lần nhập".
class _History extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batches = ref.watch(nutritionImportsProvider);
    if (batches.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final offline = ref.watch(
      isOnlineProvider.select((online) => online.value == false),
    );
    final undoing = ref.watch(
      nutritionImportUndoProvider.select((state) => state.running),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.spaceMd),
        if (undoing)
          Consumer(
            builder: (context, ref, _) {
              final undo = ref.watch(nutritionImportUndoProvider);
              return _UndoProgress(done: undo.done, total: undo.total);
            },
          )
        else
          GroupedListSection(
            title: l10n.mealsImportHistoryHeading,
            footer: offline ? l10n.mealsImportUndoOffline : null,
            rows: [
              for (final batch in batches)
                _HistoryRow(
                  batch: batch,
                  at: l10n.mealsImportHistoryAt(
                    dateYMdFormatOf(locale).format(batch.importedAt.toLocal()),
                  ),
                  size: l10n.mealsImportHistoryRow(batch.liveCount),
                  enabled: !offline,
                  colors: colors,
                ),
            ],
          ),
      ],
    );
  }
}

class _HistoryRow extends ConsumerWidget {
  const new({
    required this.batch,
    required this.at,
    required this.size,
    required this.enabled,
    required this.colors,
  });

  final NutritionImportBatch batch;
  final String at;
  final String size;
  final bool enabled;
  final AppColors colors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final stack =
        MediaQuery.textScalerOf(context).scale(1) >=
        GroupedListTokens.dangerActionStackAtScale;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          size,
          style: AppTypography.labelLg.copyWith(color: colors.onSurface),
        ),
        Text(
          at,
          style: AppTypography.bodySm.copyWith(color: colors.onSurfaceMuted),
        ),
      ],
    );
    final button = TonalButton(
      key: mealsImportBatchUndoKey(batch.batchId),
      onPressed: enabled
          ? () => unawaited(
              _confirmUndo(
                context,
                ref,
                {batch.batchId},
                batch.liveCount,
                null,
              ),
            )
          : null,
      child: Text(l10n.mealsImportUndo),
    );
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: stack
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                text,
                const SizedBox(height: AppSpacing.spaceSmMd),
                button,
              ],
            )
          : Row(
              children: [
                Expanded(child: text),
                const SizedBox(width: AppSpacing.spaceSmMd),
                button,
              ],
            ),
    );
  }
}
