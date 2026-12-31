import 'dart:async' show unawaited;

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/sync/offline_banner.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Builds the content of a [DestinationPage]. [padding] keeps the content
/// clear of the bars and the window edges; put it inside the scroll view so
/// the content can scroll under the translucent bars.
typedef DestinationBodyBuilder = Widget Function(
  BuildContext context,
  EdgeInsets padding,
);

/// The screen of one [AppDestination]: its [body], or its [EmptyState] until
/// the feature exists.
///
/// On compact and medium windows it has the [AppTopBar]: on a tab root (and
/// on the funds segment of Accounts, [AppDestination.showsAsTabRoot]) the
/// household switcher and role chip ([HouseholdIdentity]), or the app name
/// while the household loads, when there is none and when it cannot be
/// read ([shownHouseholdOf]), and at the end of the bar, after [actions], the
/// ⚙ button ([HubButton]) that opens the household and settings hub; on a
/// child screen a back button and the destination name
/// ([AppDestination.compactLabel]). The content uses the
/// window class margin and, on medium windows, is at most
/// [mediumMaxContentWidth] wide and centred. On expanded windows there is
/// no top bar (the sidebar navigates): the destination name
/// ([AppDestination.label]) is the page heading, without a back button unless
/// [backOnExpanded], and
/// the [OfflineBanner] sits above it, the full width of the content.
///
/// A screen below a destination, such as S22 under S21 or S12 under Home
/// or the book, passes its own [title], which replaces the destination
/// name in both places and, below a tab root, brings the back button; the
/// sidebar still selects [destination].
///
/// [actions], when given, are buttons of the screen: at the end of the
/// [AppTopBar] on compact and medium windows, at the end of the heading row
/// on expanded windows.
class DestinationPage extends ConsumerWidget {
  /// Creates the screen of [destination], showing [body] when given, under
  /// [title] when given, with [actions] when given.
  const new({
    super.key,
    required this.destination,
    this.body,
    this.title,
    this.actions,
    this.backOnExpanded = false,
  });

  /// Whether the heading of an expanded window has a back button too.
  final bool backOnExpanded;

  /// The destination shown.
  final AppDestination destination;

  /// The title instead of the destination name, or `null` for the
  /// destination name.
  final String? title;

  /// The content; `null` shows the destination's empty state.
  final DestinationBodyBuilder? body;

  /// The buttons of the screen, or `null` for none.
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final windowClass = windowClassOf(context);
    final content = body ?? _emptyBody;
    if (windowClass == WindowClass.expanded) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const OfflineBanner(),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth:
                          expandedMaxContentWidth + 2 * windowClass.margin,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: windowClass.margin,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(
                              top: AppSpacing.spaceLg,
                            ),
                            child: _withActions(
                              context,
                              Semantics(
                                header: true,
                                child: Text(
                                  title ?? destination.label(l10n),
                                  style: AppTypography.headlineSm.copyWith(
                                    color: context.appColors.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(child: content(context, EdgeInsets.zero)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    // A screen with its own title sits below the destination, even below a
    // tab root (S12 under Home or the book).
    final tabRoot = destination.showsAsTabRoot && title == null;
    final household = tabRoot
        ? shownHouseholdOf(ref.watch(currentHouseholdProvider))
        : null;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppTopBar(
        title: tabRoot
            ? l10n.appTitle
            : title ?? destination.compactLabel(l10n),
        titleWidget: household == null
            ? null
            : HouseholdIdentity(household: household),
        leading: tabRoot ? AppTopBarLeading.none : AppTopBarLeading.back,
        onLeadingPressed: tabRoot ? null : () => _goBack(context),
        actions: tabRoot ? [...?actions, const HubButton()] : actions,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final insets = MediaQuery.paddingOf(context);
          final side = windowClass == WindowClass.medium
              ? math.max(
                  windowClass.margin,
                  (constraints.maxWidth -
                          insets.horizontal -
                          mediumMaxContentWidth) /
                      2,
                )
              : windowClass.margin;
          return content(
            context,
            EdgeInsets.fromLTRB(
              insets.left + side,
              insets.top,
              insets.right + side,
              insets.bottom,
            ),
          );
        },
      ),
    );
  }

  /// Back: pops the route; when nothing is below it (a link opened it), goes
  /// to the screen it belongs to.
  void _goBack(BuildContext context) {
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(
        destination == AppDestination.householdHub
            ? AppRoutes.home
            : destination.tab.path,
      );
    }
  }

  /// [heading] with the [actions] after it, or [heading] alone.
  Widget _withActions(BuildContext context, Widget heading) {
    final buttons = actions ?? const <Widget>[];
    if (buttons.isEmpty && !backOnExpanded) return heading;
    return Row(
      children: [
        if (backOnExpanded)
          IconButton(
            key: const ValueKey('page-back'),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Symbols.arrow_back_rounded),
            onPressed: () => _goBack(context),
          ),
        Expanded(child: heading),
        ...buttons,
      ],
    );
  }

  Widget _emptyBody(BuildContext context, EdgeInsets padding) {
    final l10n = AppLocalizations.of(context);
    return EmptyState(
      icon: destination.icon,
      title: destination.emptyTitle(l10n),
      body: destination.emptyBody(l10n),
      padding: padding,
    );
  }
}

/// The ⚙ button at the end of the top bar of a tab root on compact and
/// medium windows (UX-DR443): reads "Hộ và Cài đặt" and opens the hub
/// ([AppRoutes.household]) over the tab, so Back returns to the tab and its
/// scroll position.
class HubButton extends StatelessWidget {
  /// Creates the button.
  const new({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    key: const ValueKey('hub-button'),
    tooltip: AppLocalizations.of(context).navHouseholdAndSettings,
    icon: const Icon(Symbols.settings_rounded),
    onPressed: () => context.push(AppRoutes.household),
  );
}

/// A row of the household hub (`householdHubBody`) that opens
/// [destination]: a `settings-row` with its icon, its name
/// ([AppDestination.compactLabel]) and a chevron.
class HubLinkRow extends ConsumerWidget {
  /// Creates the row that opens [destination].
  const new({super.key, required this.destination});

  /// The destination opened, a child screen of the hub.
  final AppDestination destination;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingsRow(
    icon: destination.icon,
    label: destination.compactLabel(AppLocalizations.of(context)),
    // Ăn uống opens on the tab the member had last (UX-DR511).
    onTap: () => unawaited(
      context.push(
        destination == AppDestination.meals
            ? ref.read(mealsTabSelectionProvider).path
            : destination.path,
      ),
    ),
  );
}
