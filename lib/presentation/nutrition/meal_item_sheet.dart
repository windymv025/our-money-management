import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_item_use_cases.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/nutrition/meal_food_picker.dart';
import 'package:our_money/presentation/nutrition/meal_sheet_common.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the item sheet (S62).
const ValueKey<String> mealsItemSheetKey = ValueKey('meals-item-sheet');

/// Key of the "Đổi món" button.
const ValueKey<String> mealsItemChangeFoodKey = ValueKey(
  'meals-item-change-food',
);

/// Key of the "Cách nấu" field.
const ValueKey<String> mealsItemCookingKey = ValueKey('meals-item-cooking');

/// Key of the "Ghi chú" field.
const ValueKey<String> mealsItemNoteKey = ValueKey('meals-item-note');

/// Key of the "Xoá món" button.
const ValueKey<String> mealsItemDeleteKey = ValueKey('meals-item-delete');

/// Key of the segment [status] of the status control of S62.
ValueKey<String> mealsItemStatusKey(ItemStatus status) =>
    ValueKey('meals-item-status-${status.wireName}');

/// Key of the status icon of the item [itemId], in a meal row or in the list
/// of people.
ValueKey<String> mealsStatusKey(String itemId) =>
    ValueKey('meals-status-$itemId');

/// Key of the list of people of a joined row.
const ValueKey<String> mealsPartsSheetKey = ValueKey('meals-parts-sheet');

/// Key of the row of the item [itemId] in the list of people.
ValueKey<String> mealsPartKey(String itemId) => ValueKey('meals-part-$itemId');

/// The note under an item the member cannot change: "Chỉ sửa được món của
/// bạn" for a member linked to a profile, "Chỉ xem" for one that is not.
String itemReadOnlyNote(AppLocalizations l10n, {required bool hasOwnProfile}) =>
    hasOwnProfile ? l10n.mealsItemOnlyOwn : l10n.mealsItemViewOnly;

/// Moves the status of the item [itemId] one step on (open, eaten, skipped,
/// open): written at once, offline too. A refused write shows a snackbar.
Future<void> cycleMealItem(
  BuildContext context,
  WidgetRef ref,
  String itemId,
) async {
  final item = ref.read(mealItemProvider(itemId));
  final useCases = ref.read(nutritionMealUseCasesProvider);
  final right = ref.read(mealsEditRightProvider);
  if (item == null || item.deletedAt != null || useCases == null) return;
  if (itemEditRight(
        canEditAll: right.all,
        ownProfileId: right.ownProfileId,
        profileId: item.profileId,
      ) ==
      ItemEditRight.none) {
    return;
  }
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context);
  final result = await useCases.cycleStatus(item);
  if (result case Err(:final error)) {
    showMealFailure(messenger, l10n, error);
  }
}

/// What S62 changes while it is open; it is written when the sheet closes.
final class _ItemDraft {
  new(MealPlanItem item)
    : status = item.status,
      quantity = item.quantity,
      foodId = item.foodId,
      cooking = item.cooking ?? '',
      note = item.note ?? '';

  ItemStatus status;
  double quantity;
  String foodId;
  String cooking;
  String note;
  bool delete = false;
}

/// Opens S62 for the item [itemId]: status, quantity, another food, how it is
/// cooked, a note, and delete. The changes are saved when the sheet closes.
/// Nothing opens for an item the member may not change.
Future<void> openMealItem(
  BuildContext context,
  WidgetRef ref,
  String itemId,
) async {
  final item = ref.read(mealItemProvider(itemId));
  final right = ref.read(mealsEditRightProvider);
  if (item == null || item.deletedAt != null) return;
  final access = itemEditRight(
    canEditAll: right.all,
    ownProfileId: right.ownProfileId,
    profileId: item.profileId,
  );
  if (access == ItemEditRight.none) return;
  final container = ProviderScope.containerOf(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context);
  final router = GoRouter.of(context);
  final draft = _ItemDraft(item);
  await showMealSheet<void>(
    context,
    (_) => _MealItemSheet(
      itemId: itemId,
      draft: draft,
      access: access,
      onNewFood: () => unawaited(router.push<void>(AppRoutes.mealsNewFood)),
    ),
  );
  await _commitItem(container, messenger, l10n, item, draft);
}

Future<void> _commitItem(
  ProviderContainer container,
  ScaffoldMessengerState? messenger,
  AppLocalizations l10n,
  MealPlanItem original,
  _ItemDraft draft,
) async {
  final useCases = container.read(nutritionMealUseCasesProvider);
  final fresh = container.read(mealItemProvider(original.id));
  if (useCases == null || fresh == null || fresh.deletedAt != null) return;
  if (draft.delete) {
    final result = await useCases.delete(fresh);
    switch (result) {
      case Ok(:final value):
        messenger
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(l10n.mealsItemDeleted),
              duration: const Duration(seconds: 5),
              action: SnackBarAction(
                label: l10n.mealsFoodUndo,
                onPressed: () =>
                    unawaited(_undoDelete(messenger, l10n, useCases, value)),
              ),
            ),
          );
      case Err(:final error):
        showMealFailure(messenger, l10n, error);
    }
    return;
  }
  // Only what the member changed goes over the stored item: a change made by
  // another device to the rest is kept.
  var edited = fresh;
  if (draft.status != original.status) {
    edited = edited.copyWith(status: draft.status);
  }
  if (draft.quantity != original.quantity) {
    edited = edited.copyWith(quantity: draft.quantity);
  }
  if (draft.foodId != original.foodId) {
    edited = edited.copyWith(foodId: draft.foodId);
  }
  if (draft.cooking.trim() != (original.cooking ?? '').trim()) {
    edited = edited.copyWith(cooking: draft.cooking);
  }
  if (draft.note.trim() != (original.note ?? '').trim()) {
    edited = edited.copyWith(note: draft.note);
  }
  if (edited == fresh) return;
  final result = await useCases.edit(fresh, edited);
  if (result case Err(:final error)) {
    showMealFailure(messenger, l10n, error);
  }
}

Future<void> _undoDelete(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  NutritionMealUseCases useCases,
  MealPlanItem deleted,
) async {
  final result = await useCases.restore(deleted);
  if (result case Err(:final error)) {
    showMealFailure(messenger, l10n, error);
  }
}

class _MealItemSheet extends ConsumerStatefulWidget {
  const new({
    required this.itemId,
    required this.draft,
    required this.access,
    required this.onNewFood,
  });

  final String itemId;
  final _ItemDraft draft;
  final ItemEditRight access;
  final VoidCallback onNewFood;

  @override
  ConsumerState<_MealItemSheet> createState() => _MealItemSheetState();
}

class _MealItemSheetState extends ConsumerState<_MealItemSheet> {
  late final TextEditingController _cooking = TextEditingController(
    text: widget.draft.cooking,
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.draft.note,
  );

  @override
  void dispose() {
    _cooking.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _changeFood() async {
    final pick = await showMealFoodPicker(context);
    if (!mounted || pick == null) return;
    if (pick.createNew) {
      Navigator.of(context).pop();
      widget.onNewFood();
      return;
    }
    final next = ref.read(nutritionFoodProvider(pick.foodId!));
    final old = ref.read(nutritionFoodProvider(widget.draft.foodId));
    setState(() {
      widget.draft.foodId = pick.foodId!;
      // 150 g must not become 150 pieces: a new unit starts at its portion.
      if (next != null && old?.unit.trim() != next.unit.trim()) {
        widget.draft.quantity = defaultMealQuantity(next);
      }
    });
  }

  void _delete() {
    widget.draft.delete = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final colors = context.appColors;
    final draft = widget.draft;
    final item = ref.watch(mealItemProvider(widget.itemId));
    final food = ref.watch(nutritionFoodProvider(draft.foodId));
    final person = ref.watch(
      nutritionProfileProvider(item?.profileId ?? '')
          .select((profile) => profile?.displayName ?? ''),
    );
    final pending = ref.watch(nutritionPendingProvider(widget.itemId));
    if (item == null || food == null) return const SizedBox.shrink();
    final full = widget.access == ItemEditRight.full;
    final nutrients = itemNutrients(
      item.copyWith(quantity: draft.quantity),
      food,
    );
    final shortName = food.shortName?.trim() ?? '';
    var title = shortName.isEmpty ? food.name : shortName;
    if (food.deletedAt != null) title = l10n.mealsItemDeletedFood(title);
    return MealSheetFrame(
      key: mealsItemSheetKey,
      title: title,
      subtitle: l10n.mealsItemOfPerson(person, mealName(l10n, item.meal)),
      children: [
        if (pending)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: PendingSyncPill(l10n.bookPendingSync),
            ),
          ),
        if (!item.unplanned) ...[
          SegmentedControl<ItemStatus>(
            label: l10n.mealsItemStatusLabel,
            keyPrefix: 'meals-item-status',
            values: ItemStatus.values,
            selected: draft.status,
            labelOf: (status) => itemStatusText(l10n, status),
            keyOf: (status) => status.wireName,
            onSelected: (status) => setState(() => draft.status = status),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
        ],
        MealQuantityField(
          key: ValueKey('meals-item-qty-${food.id}'),
          quantity: draft.quantity,
          unit: food.unit,
          keyPrefix: 'meals-item-quantity',
          onChanged: (value) {
            // An invalid number is not saved: the quantity stays the last
            // valid one.
            if (value == null) return;
            setState(() => draft.quantity = value);
          },
        ),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
          child: Text(
            l10n.mealsItemApprox(
              formatWhole(nutrients.grams, locale),
              formatWhole(nutrients.kcal, locale),
              formatWhole(nutrients.protein, locale),
            ),
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        if (full) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          TonalButton.icon(
            key: mealsItemChangeFoodKey,
            expand: true,
            onPressed: () => unawaited(_changeFood()),
            icon: const Icon(Symbols.swap_horiz_rounded),
            label: Text(l10n.mealsItemChangeFood),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          TextField(
            key: mealsItemCookingKey,
            controller: _cooking,
            maxLength: mealCookingMaxLength,
            onChanged: (value) => draft.cooking = value,
            decoration: recordFieldDecoration(l10n.mealsItemCookingLabel),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          TextField(
            key: mealsItemNoteKey,
            controller: _note,
            maxLength: mealNoteMaxLength,
            maxLines: 3,
            minLines: 1,
            onChanged: (value) => draft.note = value,
            decoration: recordFieldDecoration(l10n.mealsItemNoteLabel),
          ),
        ],
        // A linked member deletes only an unplanned item (the Rules).
        if (full || item.unplanned) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          DangerTonalButton(
            key: mealsItemDeleteKey,
            expand: true,
            onPressed: _delete,
            child: Text(l10n.mealsItemDelete),
          ),
        ],
      ],
    );
  }
}

/// Opens the list of people of a joined Cả nhà row (UX-DR527): one line per
/// item, each with its own status icon and a tap on the body for S62.
Future<void> openMealParts(BuildContext context, List<String> itemIds) =>
    showMealSheet<void>(
      context,
      (_) => MealSheetFrame(
        key: mealsPartsSheetKey,
        title: AppLocalizations.of(context).mealsPeopleTitle,
        children: [for (final id in itemIds) _PartTile(itemId: id)],
      ),
    );

class _PartTile extends ConsumerWidget {
  const new({required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final colors = context.appColors;
    final item = ref.watch(mealItemProvider(itemId));
    final food = ref.watch(nutritionFoodProvider(item?.foodId ?? ''));
    final name = ref.watch(
      nutritionProfileProvider(item?.profileId ?? '')
          .select((profile) => profile?.displayName ?? ''),
    );
    final right = ref.watch(mealsEditRightProvider);
    final pending = ref.watch(nutritionPendingProvider(itemId));
    if (item == null || item.deletedAt != null || food == null) {
      return const SizedBox.shrink();
    }
    final access = itemEditRight(
      canEditAll: right.all,
      ownProfileId: right.ownProfileId,
      profileId: item.profileId,
    );
    final kcal = itemNutrients(item, food).kcal;
    final text = l10n.mealsPartRow(
      name,
      quantityText(l10n, item.quantity, food.unit, locale),
      formatWhole(kcal, locale),
    );
    final cycles = access != ItemEditRight.none && !item.unplanned;
    return KeyedSubtree(
      key: mealsPartKey(itemId),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        child: Row(
          children: [
            MealStatusButton(
              key: mealsStatusKey(itemId),
              status: item.status,
              onPressed: cycles
                  ? () => unawaited(cycleMealItem(context, ref, itemId))
                  : null,
            ),
            Expanded(
              child: InkWell(
                onTap: access == ItemEditRight.none
                    ? null
                    : () => unawaited(openMealItem(context, ref, itemId)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.spaceSm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        text,
                        style: AppTypography.bodyMd.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                      if (access == ItemEditRight.none)
                        Text(
                          itemReadOnlyNote(
                            l10n,
                            hasOwnProfile: right.ownProfileId != null,
                          ),
                          style: AppTypography.labelSm.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      if (pending)
                        Padding(
                          padding: const EdgeInsets.only(
                            top: AppSpacing.spaceXs,
                          ),
                          child: PendingSyncPill(l10n.bookPendingSync),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
