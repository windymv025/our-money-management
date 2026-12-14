import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/profile_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/nutrition/nutrition_targets_card.dart';
import 'package:our_money/presentation/nutrition/nutrition_weight_card.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the "Thêm người" button under the cards of the Cá nhân tab.
const ValueKey<String> mealsPeopleAddKey = ValueKey('meals-people-add');

/// Key of the card of [name] (`weight`, `deficit`, `weeks`) of the Cá nhân
/// tab.
ValueKey<String> mealsPersonalCardKey(String name) =>
    ValueKey('meals-personal-card-$name');

/// Key of the "Đã hiểu" button of the sheet for a linked member.
const ValueKey<String> mealsSeenGotItKey = ValueKey('meals-seen-got-it');

/// Key of the "Xem hồ sơ" button of the sheet for a linked member.
const ValueKey<String> mealsSeenViewKey = ValueKey('meals-seen-view');

/// The route that edits the profile [id].
String mealsPersonRoute(String id) =>
    '${AppRoutes.meals}/${AppRoutes.mealsPersonSegment}/$id';

/// The Cá nhân tab (UX-DR518): the person chooser when the household has
/// more than one, the Mục tiêu card of the person shown, and the weight,
/// deficit and weekly table cards, which show an empty state until Epic 22.
/// Everyone reads the card; only a member who may edit gets "Sửa hồ sơ" and
/// "Thêm người".
class MealsPersonalTab extends ConsumerWidget {
  /// Creates the tab, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profiles = ref.watch(liveProfilesProvider);
    final shown = ref.watch(shownProfileProvider);
    final canEdit = ref.watch(canEditMealsProvider);
    if (shown == null) return const SizedBox.shrink();
    final names = {
      for (final profile in profiles) profile.id: profile.displayName,
    };
    Widget emptyCard(String name, String title) => GroupedListSection(
      key: mealsPersonalCardKey(name),
      title: title,
      rows: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceMd),
          child: Text(
            l10n.mealsCardEmpty,
            style: AppTypography.bodyMd.copyWith(
              color: context.appColors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
    return ListView(
      padding: padding.copyWith(
        top: AppSpacing.spaceMd,
        bottom: padding.bottom + AppSpacing.spaceLg,
      ),
      children: [
        if (profiles.length > 1) ...[
          SegmentedControl<String>(
            label: l10n.mealsPeopleLabel,
            keyPrefix: 'meals-person',
            values: [for (final profile in profiles) profile.id],
            selected: shown.id,
            labelOf: (id) => names[id] ?? '',
            keyOf: (id) => id,
            onSelected: (id) =>
                ref.read(selectedMealsProfileProvider.notifier).select(id),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
        ],
        GroupedList(
          sections: [
            NutritionTargetsCard(
              profileId: shown.id,
              onEdit: canEdit
                  ? () => unawaited(context.push(mealsPersonRoute(shown.id)))
                  : null,
            ),
            NutritionWeightCard(profileId: shown.id),
            emptyCard('deficit', l10n.mealsDeficitCardTitle),
            emptyCard('weeks', l10n.mealsWeeksCardTitle),
          ],
        ),
        if (canEdit && !profileLimitReached(profiles)) ...[
          const SizedBox(height: AppSpacing.spaceLg),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TonalButton.icon(
              key: mealsPeopleAddKey,
              onPressed: () =>
                  unawaited(context.push(AppRoutes.mealsNewPerson)),
              icon: const Icon(Symbols.person_add_rounded),
              label: Text(l10n.mealsEmptyAddPerson),
            ),
          ),
        ],
      ],
    );
  }
}

/// Tells a member once per device that someone else made the profile linked
/// to them: after the first frame, and when the profile appears later, a
/// sheet with "Đã hiểu" and "Xem hồ sơ" (UX-DR529). It shows nothing itself.
class ProfileCreatedNotice extends ConsumerStatefulWidget {
  /// Creates the notice.
  const new({super.key});

  @override
  ConsumerState<ProfileCreatedNotice> createState() =>
      _ProfileCreatedNoticeState();
}

class _ProfileCreatedNoticeState extends ConsumerState<ProfileCreatedNotice> {
  final Set<String> _asked = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_check(ref.read(ownProfileProvider)));
    });
  }

  Future<void> _check(NutritionProfile? profile) async {
    if (profile == null || !_asked.add(profile.id)) return;
    final uid = ref.read(nutritionScopeProvider)?.uid;
    // Made by the member themselves, or unknown: nothing to tell.
    if (profile.createdBy.isEmpty || profile.createdBy == uid) return;
    final store = ref.read(nutritionSeenStoreProvider);
    if (await store.wasSeen(profile.id)) return;
    if (!mounted) return;
    // Marked before it opens, so it shows once however it is closed.
    await store.markSeen(profile.id);
    if (!mounted) return;
    final view = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => const _SeenSheet(),
    );
    if (view == true && mounted) {
      ref.read(selectedMealsProfileProvider.notifier).select(profile.id);
      ref.read(mealsTabSelectionProvider.notifier).select(MealsTab.me);
      context.go(AppRoutes.mealsMe);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(ownProfileProvider, (_, next) => unawaited(_check(next)));
    return const SizedBox.shrink();
  }
}

class _SeenSheet extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.spaceMd,
          0,
          AppSpacing.spaceMd,
          AppSpacing.spaceMd,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.mealsSeenTitle,
                style: AppTypography.headlineSm.copyWith(
                  color: colors.onSurface,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Text(
              l10n.mealsSeenBody,
              style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: AppSpacing.spaceMd),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceSm,
              children: [
                TextButton(
                  key: mealsSeenGotItKey,
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(l10n.mealsSeenGotIt),
                ),
                FilledButton(
                  key: mealsSeenViewKey,
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(l10n.mealsSeenView),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
