import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/primary_tabs.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/nutrition/meal_plan_proposal_views.dart';
import 'package:our_money/presentation/nutrition/nutrition_personal_tab.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/nutrition/nutrition_settings_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_shopping_tab.dart';
import 'package:our_money/presentation/nutrition/nutrition_today_tab.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';

/// Key of the ⋮ button of the module frame.
const ValueKey<String> mealsMoreKey = ValueKey('meals-more');

/// Key of the empty state shown on every tab until the next stories.
const ValueKey<String> mealsEmptyKey = ValueKey('meals-empty');

/// Key of the empty state button "Nhập từ Excel".
const ValueKey<String> mealsEmptyImportKey = ValueKey('meals-empty-import');

/// Key of the empty state button "Thêm người".
const ValueKey<String> mealsEmptyAddPersonKey = ValueKey(
  'meals-empty-add-person',
);

/// Key of the menu entry [name] (`foods`, `import`, `settings`).
ValueKey<String> mealsMenuKey(String name) => ValueKey('meals-menu-$name');

/// The Ăn uống screen on [tab] (UX-DR511): the module frame while the module
/// is on, S70 while it is off (the owner reaches the switch there; a member
/// who gets here without the entry point reads it).
class MealsScreen extends ConsumerWidget {
  /// Creates the screen on [tab].
  const new({super.key, required this.tab});

  /// The tab shown.
  final MealsTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(nutritionEnabledProvider);
    return DestinationPage(
      destination: AppDestination.meals,
      actions: enabled ? [MealsMoreMenu(tab: tab)] : null,
      body: (context, padding) => enabled
          ? MealsFrame(tab: tab, padding: padding)
          : NutritionSettingsBody(padding: padding),
    );
  }
}

/// The tabs Hôm nay · Đi chợ · Cá nhân over their content, which is the
/// empty state until the household has a profile; then Hôm nay shows the
/// day's meals and Cá nhân the Mục tiêu card.
class MealsFrame extends ConsumerWidget {
  /// Creates the frame on [tab], keeping [padding] clear of the bars.
  const new({super.key, required this.tab, this.padding = EdgeInsets.zero});

  /// The tab shown.
  final MealsTab tab;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final canEdit = ref.watch(canEditMealsProvider);
    final hasProfiles = ref.watch(
      liveProfilesProvider.select((profiles) => profiles.isNotEmpty),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ProfileCreatedNotice(),
        Padding(
          padding: EdgeInsets.only(
            top: padding.top,
            left: padding.left,
            right: padding.right,
          ),
          child: PrimaryTabs<MealsTab>(
            keyPrefix: 'meals',
            tabs: [
              PrimaryTabItem('today', l10n.mealsTabToday, MealsTab.today),
              PrimaryTabItem(
                'shopping',
                l10n.mealsTabShopping,
                MealsTab.shopping,
              ),
              PrimaryTabItem('me', l10n.mealsTabMe, MealsTab.me),
            ],
            selected: tab,
            onSelect: (value) {
              ref.read(mealsTabSelectionProvider.notifier).select(value);
              context.go(value.path);
            },
          ),
        ),
        const MealPlanBanner(),
        Expanded(
          child: hasProfiles && tab == MealsTab.today
              ? MealsTodayTab(padding: padding.copyWith(top: 0))
              : hasProfiles && tab == MealsTab.shopping
              ? MealsShoppingTab(padding: padding.copyWith(top: 0))
              : tab == MealsTab.me && hasProfiles
              ? MealsPersonalTab(padding: padding.copyWith(top: 0))
              : EmptyState(
                  key: mealsEmptyKey,
                  icon: AppDestination.meals.icon,
                  title: l10n.mealsEmptyTitle,
                  body: l10n.mealsEmptyBody,
                  padding: padding.copyWith(top: 0),
                  // Both buttons write; a viewer or a locked recorder sees
                  // none.
                  action: canEdit
                      ? Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton(
                              key: mealsEmptyImportKey,
                              onPressed: () => unawaited(
                                context.push(AppRoutes.mealsImport),
                              ),
                              child: Text(l10n.mealsEmptyImport),
                            ),
                            TonalButton(
                              key: mealsEmptyAddPersonKey,
                              onPressed: () => unawaited(
                                context.push(AppRoutes.mealsNewPerson),
                              ),
                              child: Text(l10n.mealsEmptyAddPerson),
                            ),
                          ],
                        )
                      : null,
                ),
        ),
      ],
    );
  }
}

enum _MealsMenuAction { foods, import, settings, clearTicks }

/// The ⋮ menu of the frame: Thực phẩm · Nhập từ Excel · Cài đặt Ăn uống, and
/// on Đi chợ "Bỏ hết dấu đã mua".
/// A viewer and a locked recorder have no "Nhập từ Excel".
class MealsMoreMenu extends ConsumerWidget {
  /// Creates the menu.
  const new({super.key, this.tab = MealsTab.today});

  /// The tab shown: "Bỏ hết dấu đã mua" is on Đi chợ only.
  final MealsTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final canEdit = ref.watch(canEditMealsProvider);
    return PopupMenuButton<_MealsMenuAction>(
      key: mealsMoreKey,
      tooltip: l10n.mealsMoreTooltip,
      icon: const Icon(Symbols.more_vert_rounded),
      onSelected: (action) => unawaited(switch (action) {
        _MealsMenuAction.clearTicks => clearShoppingTicks(context, ref),
        _ => context.push(switch (action) {
          _MealsMenuAction.foods => AppRoutes.mealsFoods,
          _MealsMenuAction.import => AppRoutes.mealsImport,
          _ => AppRoutes.mealsSettings,
        }),
      }),
      itemBuilder: (_) => [
        if (canEdit && tab == MealsTab.shopping)
          PopupMenuItem(
            key: mealsMenuKey('clear-ticks'),
            value: _MealsMenuAction.clearTicks,
            child: Text(l10n.mealsShoppingMenuClear),
          ),
        PopupMenuItem(
          key: mealsMenuKey('foods'),
          value: _MealsMenuAction.foods,
          child: Text(l10n.mealsMenuFoods),
        ),
        if (canEdit)
          PopupMenuItem(
            key: mealsMenuKey('import'),
            value: _MealsMenuAction.import,
            child: Text(l10n.mealsMenuImport),
          ),
        PopupMenuItem(
          key: mealsMenuKey('settings'),
          value: _MealsMenuAction.settings,
          child: Text(l10n.mealsMenuSettings),
        ),
      ],
    );
  }
}
