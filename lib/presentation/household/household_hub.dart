import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The rows of the household hub (S20), in the order of UX-DR121:
/// Thành viên & Lời mời · Cài đặt Hộ · Tài khoản tiền · Quỹ · Danh mục ·
/// Mẫu giao dịch · Giao dịch định kỳ · Thùng rác · Cài đặt.
///
/// Only the items that have a screen are listed; the others are left out
/// until their story adds the screen, at their place in that order:
/// recurring transactions.
const List<AppDestination> householdHubItems = [
  AppDestination.householdMembers,
  AppDestination.householdSettings,
  AppDestination.moneyAccounts,
  AppDestination.funds,
  AppDestination.categories,
  AppDestination.templates,
  AppDestination.trash,
  AppDestination.settings,
];

/// The content of the household hub, for `DestinationPage(body:)`.
Widget householdHubBody(BuildContext context, EdgeInsets padding) =>
    HouseholdHub(padding: padding);

/// S20, the household tab on a phone: one [HubLinkRow] per item of
/// [householdHubItems]. On expanded windows the sidebar lists the same
/// screens.
class HouseholdHub extends StatelessWidget {
  /// Creates the hub, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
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
            for (final destination in householdHubItems)
              HubLinkRow(destination: destination),
          ],
        ),
      ),
    ),
  );
}
