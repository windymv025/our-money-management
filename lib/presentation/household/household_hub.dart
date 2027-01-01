import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/nutrition/meals_today_card.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The rows of the household and settings hub (S20), in the order of
/// UX-DR121: Thành viên & Lời mời · Cài đặt Hộ · Danh mục · Mẫu giao dịch ·
/// Giao dịch định kỳ · Thùng rác · Cài đặt, with Ăn uống after Đám tiệc
/// (Story 21.3). Money accounts and funds are in the Accounts tab.
///
/// Every item has a screen now.
const List<AppDestination> householdHubItems = [
  AppDestination.householdMembers,
  AppDestination.householdSettings,
  AppDestination.events,
  AppDestination.meals,
  AppDestination.categories,
  AppDestination.templates,
  AppDestination.recurring,
  AppDestination.trash,
  AppDestination.settings,
];

/// Where the hairline between two hub rows starts: under the row text, past
/// the 24 icon and its gap.
const double hubDividerInset = 16 + 24 + 16;

/// The content of the household hub, for `DestinationPage(body:)`.
Widget householdHubBody(BuildContext context, EdgeInsets padding) =>
    HouseholdHub(padding: padding);

/// S20, "Hộ và Cài đặt", the last tab: [MealsTodayCard], then one [HubLinkRow]
/// (`settings-row`) per item of [householdHubItems].
class HouseholdHub extends ConsumerWidget {
  /// Creates the hub, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showMeals = ref.watch(showMealsEntryProvider);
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
              // "Hôm nay ăn gì" while Ăn uống is on and has a profile.
              const MealsTodayCard(),
              GroupedListSection(
                dividerInsetStart: hubDividerInset,
                rows: [
                  for (final destination in householdHubItems)
                    if (destination != AppDestination.meals || showMeals)
                      HubLinkRow(destination: destination),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
