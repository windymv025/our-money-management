import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Height of the indicator under the selected top tab (DESIGN
/// `primary-tabs`).
const double primaryTabIndicatorHeight = 3;

/// One tab of [PrimaryTabs]: the [id] that makes its key, the shown [name]
/// and the [value] it stands for.
class PrimaryTabItem<T> {
  /// Creates a tab.
  const new(this.id, this.name, this.value);

  /// The short name in the key `<keyPrefix>-tab-<id>`.
  final String id;

  /// The text of the tab.
  final String name;

  /// What selecting the tab means.
  final T value;
}

/// DESIGN `primary-tabs`: the [tabs] in a row at least 48 tall, a thin
/// `outline-variant` line under it. The [selected] tab is bold, with a
/// [primaryTabIndicatorHeight] `primary` bar under its name, read "Báo cáo,
/// tab 1 trên 3, đã chọn". The other tabs can be tapped to switch
/// ([onSelect]), read "Xu hướng, tab 2 trên 3". Used by the reports and by
/// the event detail.
///
/// Keys: `<keyPrefix>-tab-<id>` for a tab, `<keyPrefix>-tab-indicator` for
/// the bar.
class PrimaryTabs<T> extends StatelessWidget {
  /// Creates the tab row.
  const new({
    super.key,
    required this.keyPrefix,
    required this.tabs,
    required this.selected,
    required this.onSelect,
  });

  /// Starts the keys of the tabs.
  final String keyPrefix;

  /// The tabs, in order.
  final List<PrimaryTabItem<T>> tabs;

  /// The value of the selected tab.
  final T selected;

  /// Called with the value of a tab that is tapped.
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      // Kept: the tabs share the height of the one whose name wraps most.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, tab) in tabs.indexed)
              Expanded(
                child: _PrimaryTab(
                  key: ValueKey('$keyPrefix-tab-${tab.id}'),
                  indicatorKey: ValueKey('$keyPrefix-tab-indicator'),
                  name: tab.name,
                  selected: tab.value == selected,
                  onTap: tab.value == selected
                      ? null
                      : () => onSelect(tab.value),
                  spoken: tab.value == selected
                      ? l10n.reportsTabSelectedSpoken(
                          tab.name,
                          index + 1,
                          tabs.length,
                        )
                      : l10n.reportsTabAvailableSpoken(
                          tab.name,
                          index + 1,
                          tabs.length,
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PrimaryTab extends StatelessWidget {
  const new({
    super.key,
    required this.indicatorKey,
    required this.name,
    required this.selected,
    required this.onTap,
    required this.spoken,
  });

  final Key indicatorKey;
  final String name;
  final bool selected;

  /// Switches to the tab; `null` for the selected tab.
  final VoidCallback? onTap;
  final String spoken;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = Text(
      name,
      textAlign: TextAlign.center,
      style: AppTypography.labelLg.copyWith(
        color: selected ? colors.onSurface : colors.onSurfaceVariant,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
    return Semantics(
      container: true,
      selected: selected,
      label: spoken,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceXs,
                  vertical: AppSpacing.spaceSmMd,
                ),
                child: selected
                    // Kept: the indicator is as wide as the name.
                    ? IntrinsicWidth(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            text,
                            const SizedBox(height: AppSpacing.spaceXs),
                            DecoratedBox(
                              key: indicatorKey,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                borderRadius: const BorderRadius.all(
                                  Radius.circular(AppRadius.full),
                                ),
                              ),
                              child: const SizedBox(
                                height: primaryTabIndicatorHeight,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.only(
                          bottom:
                              AppSpacing.spaceXs + primaryTabIndicatorHeight,
                        ),
                        child: text,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
