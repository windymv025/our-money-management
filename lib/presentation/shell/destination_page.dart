import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/sync/offline_banner.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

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
/// On compact and medium windows it has the [AppTopBar]: on a tab root the
/// household switcher and role chip ([HouseholdIdentity]), or the app name
/// while the household loads, when there is none and when it cannot be
/// read ([shownHouseholdOf]); on a child screen a back button and the
/// destination name ([AppDestination.compactLabel]). The content uses the
/// window class margin and, on medium windows, is at most
/// [mediumMaxContentWidth] wide and centred. On expanded windows there is
/// no top bar (the sidebar navigates): the destination name
/// ([AppDestination.label]) is the page heading, without a back button, and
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
  });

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
    final tabRoot = destination.isTabRoot && title == null;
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
        actions: actions,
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

  /// [heading] with the [actions] after it, or [heading] alone.
  Widget _withActions(Widget heading) {
    final buttons = actions;
    if (buttons == null || buttons.isEmpty) return heading;
    return Row(
      children: [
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

/// A row of the household hub (`householdHubBody`) that opens
/// [destination]: its icon, its name ([AppDestination.compactLabel]) and a
/// chevron, at least [hubLinkRowMinHeight] tall.
class HubLinkRow extends StatelessWidget {
  /// Creates the row that opens [destination].
  const new({super.key, required this.destination});

  /// The destination opened, a child screen of the household tab.
  final AppDestination destination;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final row = Material(
      type: MaterialType.transparency,
      child: FocusRing(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
        child: InkWell(
          onTap: () => context.go(destination.path),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: hubLinkRowMinHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spaceSm,
                vertical: AppSpacing.spaceSm,
              ),
              child: Row(
                children: [
                  Icon(destination.icon, color: colors.onSurfaceVariant),
                  const SizedBox(width: AppSpacing.spaceMd),
                  Expanded(
                    child: Text(
                      destination.compactLabel(AppLocalizations.of(context)),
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
    );
    return MergeSemantics(child: Semantics(button: true, child: row));
  }
}

/// Minimum height of a [HubLinkRow] (DESIGN `picker-sheet` `rowMinHeight`).
const double hubLinkRowMinHeight = 56;
