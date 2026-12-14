import 'package:flutter/services.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/nutrition/meal_item_use_cases.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Width of the dialog that holds a sheet on an expanded window.
const double mealDialogWidth = 480;

/// Shows the content of [builder] as a bottom sheet, or as a dialog 480 wide
/// on an expanded window (UX-DR515, UX-DR516).
Future<T?> showMealSheet<T>(BuildContext context, WidgetBuilder builder) {
  final expanded =
      WindowClass.fromWidth(MediaQuery.sizeOf(context).width) ==
      WindowClass.expanded;
  if (expanded) {
    return showDialog<T>(
      context: context,
      builder: (context) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: mealDialogWidth),
          child: builder(context),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: builder(context),
    ),
  );
}

/// The frame of a meal sheet: the [title] with a close button over the
/// [children], which scroll together.
class MealSheetFrame extends StatelessWidget {
  /// Creates the frame.
  const new({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
  });

  /// The heading.
  final String title;

  /// A quiet line under the heading, or `null`.
  final String? subtitle;

  /// The content.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.spaceMd,
              end: AppSpacing.spaceXs,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppTypography.headlineSm.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: AppTypography.bodySm.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.mealsItemSheetClose,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Symbols.close_rounded),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.spaceMd,
                AppSpacing.spaceSm,
                AppSpacing.spaceMd,
                AppSpacing.spaceMd,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows [failure] in a snackbar of [messenger].
void showMealFailure(
  ScaffoldMessengerState? messenger,
  AppLocalizations l10n,
  Failure failure,
) {
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, failure))));
}

/// The status icon of a meal row (UX-DR527): a 48 by 48 button that moves the
/// status on, or a plain icon when [onPressed] is `null` (no right to edit,
/// or an unplanned item, which is always eaten).
class MealStatusButton extends StatelessWidget {
  /// Creates the button for [status].
  const new({super.key, required this.status, required this.onPressed});

  /// The status shown.
  final ItemStatus status;

  /// Called on tap; `null` shows the icon without a button.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final (icon, color) = switch (status) {
      ItemStatus.eaten => (Symbols.check_circle_rounded, colors.incomeText),
      ItemStatus.skipped => (Symbols.cancel_rounded, colors.onSurfaceVariant),
      ItemStatus.open => (
        Symbols.radio_button_unchecked_rounded,
        colors.onSurfaceVariant,
      ),
    };
    final enabled = onPressed != null;
    final glyph = Icon(
      icon,
      size: 24,
      // A disabled icon is quieter, baked into the colour (no Opacity).
      color: enabled ? color : color.withValues(alpha: 0.6),
    );
    if (!enabled) {
      return SizedBox(
        width: AppSpacing.minTouchTarget,
        height: AppSpacing.minTouchTarget,
        child: ExcludeSemantics(child: Center(child: glyph)),
      );
    }
    return Semantics(
      button: true,
      label: l10n.mealsItemMarkAs(itemStatusText(l10n, nextItemStatus(status))),
      excludeSemantics: true,
      onTap: onPressed,
      child: InkResponse(
        onTap: onPressed,
        radius: AppSpacing.minTouchTarget / 2,
        child: SizedBox(
          width: AppSpacing.minTouchTarget,
          height: AppSpacing.minTouchTarget,
          child: Center(child: glyph),
        ),
      ),
    );
  }
}

/// The quantity field of the item and add sheets (UX-DR515): − and + around a
/// number, the unit after it. The buttons move by the step of the unit and stop
/// at the ends of the valid range; [onChanged] gets the number, or `null`
/// while the text is not a valid quantity.
class MealQuantityField extends StatefulWidget {
  /// Creates the field holding [quantity] of a food measured in [unit].
  const new({
    super.key,
    required this.quantity,
    required this.unit,
    required this.onChanged,
    this.keyPrefix = 'meals-quantity',
  });

  /// The quantity to start with.
  final double quantity;

  /// The unit of the food.
  final String unit;

  /// Called with each valid quantity, and with `null` for an invalid one.
  final ValueChanged<double?> onChanged;

  /// The start of the keys of the field and its two buttons.
  final String keyPrefix;

  @override
  State<MealQuantityField> createState() => _MealQuantityFieldState();
}

class _MealQuantityFieldState extends State<MealQuantityField> {
  late final TextEditingController _controller;
  double? _value;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _value = widget.quantity;
    _controller = TextEditingController(
      text: formatQuantityField(
        widget.quantity,
        Localizations.localeOf(context).toString(),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _step({required bool up}) {
    final current = _value ?? widget.quantity;
    final next = steppedQuantity(current, widget.unit, up: up);
    _controller.text = formatQuantityField(
      next,
      Localizations.localeOf(context).toString(),
    );
    setState(() => _value = next);
    widget.onChanged(next);
  }

  void _typed(String text) {
    final parsed = parseQuantityText(text);
    final valid = parsed != null && mealQuantityValid(parsed) ? parsed : null;
    setState(() => _value = valid);
    widget.onChanged(valid);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefix = widget.keyPrefix;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              key: ValueKey('$prefix-less'),
              tooltip: l10n.mealsItemQuantityLess,
              onPressed: () => _step(up: false),
              icon: const Icon(Symbols.remove_rounded),
            ),
            Expanded(
              child: TextField(
                key: ValueKey('$prefix-field'),
                controller: _controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
                  LengthLimitingTextInputFormatter(8),
                ],
                textAlign: TextAlign.center,
                onChanged: _typed,
                decoration: recordFieldDecoration(
                  l10n.mealsItemQuantity,
                  alwaysFloating: true,
                ).copyWith(suffixText: widget.unit),
              ),
            ),
            IconButton(
              key: ValueKey('$prefix-more'),
              tooltip: l10n.mealsItemQuantityMore,
              onPressed: () => _step(up: true),
              icon: const Icon(Symbols.add_rounded),
            ),
          ],
        ),
        if (_value == null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: Semantics(
              liveRegion: true,
              child: FieldError(message: l10n.mealsItemQuantityError),
            ),
          ),
      ],
    );
  }
}
