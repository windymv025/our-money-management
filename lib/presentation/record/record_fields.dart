import 'package:flutter/services.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Minimum height of a picker field and of the date and time field (DESIGN
/// `date-time-field` `minHeight`).
const double recordFieldMinHeight = 56;

/// Size of the ‹ › buttons of the date and time field (DESIGN
/// `date-time-field` `stepButtonSize`); each keeps a 48 dp touch target.
const double recordDateStepSize = 40;

/// Size of the icon of the tag chip (DESIGN `input-chip` `iconSize`).
const double recordTagChipIconSize = 18;

/// The value of the date and time field for [value] (device time), with
/// [today] the day of the device clock: "Hôm nay, 14:32", "Hôm qua, …",
/// "Ngày mai, …", or the day in [language] (`formatDay`) and the time.
/// [time] is the time of day as the platform writes it.
String recordDateTimeText(
  AppLocalizations l10n,
  AppLanguage language, {
  required DateTime value,
  required DateTime today,
  required String time,
}) {
  final day = DateTime.utc(value.year, value.month, value.day);
  final now = DateTime.utc(today.year, today.month, today.day);
  final days = day.difference(now).inDays;
  return switch (days) {
    0 => l10n.recordDateToday(time),
    -1 => l10n.recordDateYesterday(time),
    1 => l10n.recordDateTomorrow(time),
    _ => l10n.recordDateOther(
      formatDay(value.year, value.month, value.day, language),
      time,
    ),
  };
}

/// The decoration of a field of the record form. The [label] rests inside an
/// empty field and floats on focus or a value, as the other text fields of
/// the app. With [alwaysFloating] it stays above the value: for a field whose
/// box holds a placeholder, prefix or suffix before any text is typed.
InputDecoration recordFieldDecoration(
  String label, {
  Widget? suffixIcon,
  bool alwaysFloating = false,
}) => InputDecoration(
  labelText: label,
  floatingLabelBehavior: alwaysFloating
      ? FloatingLabelBehavior.always
      : FloatingLabelBehavior.auto,
  suffixIcon: suffixIcon,
);

/// Size of the lock of a [RecordPickerField.locked] field.
const double recordFieldLockSize = 18;

/// A field of the record form opened by a tap, such as "Danh mục" and "Tài
/// khoản tiền": a [recordFieldDecoration] box, at least
/// [recordFieldMinHeight] tall, with the [value] or, when it is `null`, the
/// [placeholder] in `on-surface-variant`.
///
/// Screen readers read it as one button: the label, then the value or the
/// placeholder, then [hint] when given. With [locked], a decorative lock
/// comes before the value (another member's private funds, Story 6.3).
class RecordPickerField extends StatelessWidget {
  /// Creates the field.
  const new({
    super.key,
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.locked = false,
    this.hint,
    this.focusNode,
  });

  /// The focus of the field, or `null` for its own; the form moves it here
  /// after a picker it opened by itself closes.
  final FocusNode? focusNode;

  /// Whether a lock shows before the value.
  final bool locked;

  /// What screen readers say after the value, or `null`.
  final String? hint;

  /// The fixed label.
  final String label;

  /// The chosen value, or `null`.
  final String? value;

  /// What shows while nothing is chosen.
  final String placeholder;

  /// Opens the picker; `null` turns the field off.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final value = this.value;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    final text = Text(
      value ?? placeholder,
      style: AppTypography.bodyLg.copyWith(
        color: value == null ? colors.onSurfaceVariant : colors.onSurface,
      ),
    );
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: l10n.recordFieldSemantics(label, value ?? placeholder),
      hint: hint,
      onTap: onTap,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          focusNode: focusNode,
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: recordFieldMinHeight),
            child: InputDecorator(
              decoration: recordFieldDecoration(
                label,
                alwaysFloating: true,
                suffixIcon: Icon(
                  Symbols.chevron_right_rounded,
                  color: colors.onSurfaceVariant,
                ),
              ),
              child: locked
                  ? Row(
                      children: [
                        Icon(
                          Symbols.lock_rounded,
                          size: recordFieldLockSize,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.spaceSm),
                        Expanded(child: text),
                      ],
                    )
                  : text,
            ),
          ),
        ),
      ),
    );
  }
}

/// DESIGN `date-time-field`: ‹ (a day back), the [text] ("Hôm nay, 14:32")
/// under the fixed label "Ngày giờ", › (a day forward). Tapping the value
/// calls [onPick] (the system date picker, then the time picker).
class RecordDateTimeField extends StatelessWidget {
  /// Creates the field.
  const new({
    super.key,
    required this.text,
    required this.onPrevious,
    required this.onNext,
    required this.onPick,
  });

  /// The value as [recordDateTimeText] writes it.
  final String text;

  /// Moves a day back, or `null` when off.
  final VoidCallback? onPrevious;

  /// Moves a day forward, or `null` when off.
  final VoidCallback? onNext;

  /// Opens the pickers, or `null` when off.
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    Widget step({
      required Key key,
      required IconData icon,
      required String label,
      required VoidCallback? onPressed,
    }) => IconButton(
      key: key,
      onPressed: onPressed,
      tooltip: label,
      icon: Icon(icon),
      color: colors.onSurfaceVariant,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(recordDateStepSize),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
    );
    return Row(
      children: [
        step(
          key: const ValueKey('record-form-date-prev'),
          icon: Symbols.chevron_left_rounded,
          label: l10n.recordPreviousDay,
          onPressed: onPrevious,
        ),
        Expanded(
          child: Semantics(
            button: true,
            enabled: onPick != null,
            label: l10n.recordFieldSemantics(l10n.recordDateLabel, text),
            onTap: onPick,
            excludeSemantics: true,
            child: FocusRing(
              borderRadius: radius,
              child: InkWell(
                key: const ValueKey('record-form-date'),
                onTap: onPick,
                borderRadius: radius,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: recordFieldMinHeight,
                  ),
                  child: InputDecorator(
                    decoration:
                        recordFieldDecoration(
                          l10n.recordDateLabel,
                          alwaysFloating: true,
                        ).copyWith(
                          prefixIcon: Icon(
                            Symbols.calendar_today_rounded,
                            color: colors.primary,
                          ),
                        ),
                    child: Text(
                      text,
                      style: AppTypography.bodyLg.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        step(
          key: const ValueKey('record-form-date-next'),
          icon: Symbols.chevron_right_rounded,
          label: l10n.recordNextDay,
          onPressed: onNext,
        ),
      ],
    );
  }
}

/// Size of the round swap button between "Nguồn" and "Đích" (DESIGN
/// `swap-button` `visualSize`); it keeps a 48 dp touch target.
const double recordSwapButtonSize = 40;

/// Minimum height of the header row of a collapsible field (DESIGN
/// `collapsible-field` `headerMinHeight`).
const double recordCollapsibleHeaderMinHeight = 48;

/// DESIGN `swap-button`: the round ⇄ between the source and the destination
/// of a transfer, `primary` `swap_vert` on `surface-container-high`, centred
/// between the two rows. One tap swaps them ([onPressed]); its tooltip and
/// screen reader label are [tooltip], by default "Đổi chiều Nguồn và Đích".
/// Off, it keeps its tooltip, so the reason it is off can be read.
class RecordSwapButton extends StatelessWidget {
  /// Creates the button.
  const new({super.key, required this.onPressed, this.tooltip});

  /// Swaps the source and the destination, or `null` when off.
  final VoidCallback? onPressed;

  /// The tooltip and screen reader label, or `null` for "Đổi chiều Nguồn
  /// và Đích" (such as why it is off).
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return Center(
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip ?? l10n.recordSwap,
        icon: const Icon(Symbols.swap_vert_rounded),
        color: colors.primary,
        disabledColor: colors.outline,
        style: IconButton.styleFrom(
          backgroundColor: colors.surfaceContainerHigh,
          disabledBackgroundColor: colors.surfaceContainerHigh,
          fixedSize: const Size.square(recordSwapButtonSize),
          minimumSize: const Size.square(recordSwapButtonSize),
          shape: const CircleBorder(),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
    );
  }
}

/// DESIGN `collapsible-field` "Phí" of a transfer: a header row (at least
/// [recordCollapsibleHeaderMinHeight] tall) with "Phí" (`label-lg`), the
/// [summary] under it (`body-sm`, `on-surface-variant`) and `expand_more`,
/// turned while [expanded]. Tapping it calls [onToggle], leaving the focus
/// where it is; screen readers read it as a button with its expanded state.
///
/// Open, it shows "Số tiền phí", a plain amount field ([feeController], the
/// keyboard of the platform, never the numeric keypad of the form) in
/// [currency], "Danh mục phí" ([categoryValue] or [categoryPlaceholder];
/// [onPickCategory] opens the picker), and the [caption] ("Ghi là khoản Chi
/// của Techcombank").
class RecordFeeField extends StatelessWidget {
  /// Creates the field.
  const new({
    super.key,
    required this.expanded,
    required this.summary,
    required this.onToggle,
    required this.feeController,
    required this.feeFocusNode,
    required this.currency,
    required this.categoryValue,
    required this.categoryPlaceholder,
    required this.onPickCategory,
    required this.caption,
    this.enabled = true,
  });

  /// Whether the fields show.
  final bool expanded;

  /// What the header says the fee is now ("Phí 3.300 ₫ · Phí").
  final String summary;

  /// Opens or closes the field, or `null` when off.
  final VoidCallback? onToggle;

  /// The text of "Số tiền phí".
  final TextEditingController feeController;

  /// The focus of "Số tiền phí".
  final FocusNode feeFocusNode;

  /// The ISO 4217 code of the fee: the currency of the source.
  final String currency;

  /// The name of the fee category, or `null`.
  final String? categoryValue;

  /// What "Danh mục phí" shows while no category is chosen.
  final String categoryPlaceholder;

  /// Opens the fee category picker, or `null` when off.
  final VoidCallback? onPickCategory;

  /// The line under the fields.
  final String caption;

  /// Whether the fee amount takes input.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final label = l10n.recordFeeLabel;
    final header = Semantics(
      button: true,
      enabled: onToggle != null,
      expanded: expanded,
      label: l10n.recordFieldSemantics(label, summary),
      onTap: onToggle,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          key: const ValueKey('record-form-fee'),
          onTap: onToggle,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: recordCollapsibleHeaderMinHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: AppTypography.labelLg.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        Text(
                          summary,
                          key: const ValueKey('record-form-fee-summary'),
                          style: AppTypography.bodySm.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: reduceMotionOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 150),
                    child: Icon(
                      Symbols.expand_more_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!expanded) return header;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Padding(
          // DESIGN `collapsible-field` `contentPadding`.
          padding: const EdgeInsets.only(
            top: AppSpacing.spaceSm,
            bottom: AppSpacing.spaceMd,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('record-form-fee-amount'),
                controller: feeController,
                focusNode: feeFocusNode,
                enabled: enabled,
                keyboardType: TextInputType.numberWithOptions(
                  decimal: minorDigitsOf(currency) > 0,
                ),
                textInputAction: TextInputAction.done,
                decoration: recordFieldDecoration(
                  l10n.recordFeeAmountLabel,
                  alwaysFloating: true,
                ).copyWith(suffixText: currencySymbolOf(currency)),
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              RecordPickerField(
                key: const ValueKey('record-form-fee-category'),
                label: l10n.recordFeeCategoryLabel,
                value: categoryValue,
                placeholder: categoryPlaceholder,
                onTap: onPickCategory,
              ),
              const SizedBox(height: AppSpacing.spaceXs),
              Text(
                caption,
                key: const ValueKey('record-form-fee-caption'),
                style: AppTypography.bodySm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The collapsible "Trả góp" field of an expense on a credit card (Story
/// 7.3, DESIGN `collapsible-field`): the header says [summary]; open, it
/// takes the number of months and shows the [preview] of one part.
class RecordInstallmentField extends StatelessWidget {
  /// Creates the field.
  const new({
    super.key,
    required this.expanded,
    required this.summary,
    required this.onToggle,
    required this.monthsController,
    required this.preview,
    this.enabled = true,
  });

  /// Whether the months field shows.
  final bool expanded;

  /// What the header says the installments are now.
  final String summary;

  /// Opens or closes the field, or `null` when off.
  final VoidCallback? onToggle;

  /// The text of "Số tháng".
  final TextEditingController monthsController;

  /// "6 × 2.000.000 ₫" once the months and the amount are valid, otherwise
  /// `null`.
  final String? preview;

  /// Whether the months field takes input.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final label = l10n.recordInstallmentLabel;
    final header = Semantics(
      button: true,
      enabled: onToggle != null,
      expanded: expanded,
      label: l10n.recordFieldSemantics(label, summary),
      onTap: onToggle,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          key: const ValueKey('record-form-installment'),
          onTap: onToggle,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: recordCollapsibleHeaderMinHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: AppTypography.labelLg.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        Text(
                          summary,
                          key: const ValueKey(
                            'record-form-installment-summary',
                          ),
                          style: AppTypography.bodySm.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: reduceMotionOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 150),
                    child: Icon(
                      Symbols.expand_more_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!expanded) return header;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Padding(
          // DESIGN `collapsible-field` `contentPadding`.
          padding: const EdgeInsets.only(
            top: AppSpacing.spaceSm,
            bottom: AppSpacing.spaceMd,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('record-form-installment-months'),
                controller: monthsController,
                enabled: enabled,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textInputAction: TextInputAction.done,
                decoration: recordFieldDecoration(
                  l10n.recordInstallmentMonthsLabel,
                ),
              ),
              if (preview != null) ...[
                const SizedBox(height: AppSpacing.spaceXs),
                Text(
                  preview!,
                  key: const ValueKey('record-form-installment-preview'),
                  style: AppTypography.bodySm.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// DESIGN `input-chip` "Tag" ("Tag · 2" with two tags): opens the tag
/// sheet.
class RecordTagChip extends StatelessWidget {
  /// Creates the chip for [count] tags.
  const new({super.key, required this.count, required this.onPressed});

  /// How many tags are chosen.
  final int count;

  /// Opens the tag sheet, or `null` when off.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return ActionChip(
      avatar: Icon(
        Symbols.sell_rounded,
        size: recordTagChipIconSize,
        color: colors.primary,
      ),
      label: Text(
        count == 0 ? l10n.recordTags : l10n.recordTagsCount(count),
        style: AppTypography.labelMd.copyWith(color: colors.onSurface),
      ),
      backgroundColor: colors.surfaceContainerLow,
      side: BorderSide(color: colors.outline),
      shape: const StadiumBorder(),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onPressed: onPressed,
    );
  }
}

/// Opens the tag sheet over the whole app with [tags] chosen and
/// [suggestions] (the tags used before, `knownTags`) to add; returns the
/// tags once "Xong" is pressed, `null` when the sheet is dismissed.
Future<List<String>?> showRecordTagSheet(
  BuildContext context, {
  required List<String> tags,
  required List<String> suggestions,
}) => showAppModalBottomSheet<List<String>>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: pickerSheetConstraintsOf(context),
  builder: (_) => RecordTagSheet(tags: tags, suggestions: suggestions),
);

/// The tag sheet of the record form: a field and "Thêm" (Enter adds too;
/// trimmed, blanks and repeats skipped), the chosen tags as chips with a
/// remove button, then the [suggestions] not chosen yet, a tap adding one.
/// "Xong" closes it and returns the tags.
class RecordTagSheet extends StatefulWidget {
  /// Creates the sheet.
  const new({super.key, required this.tags, required this.suggestions});

  /// The tags chosen when it opens.
  final List<String> tags;

  /// The tags used before.
  final List<String> suggestions;

  @override
  State<RecordTagSheet> createState() => _RecordTagSheetState();
}

class _RecordTagSheetState extends State<RecordTagSheet> {
  late final List<String> _tags = [...widget.tags];
  final TextEditingController _input = TextEditingController();
  final FocusNode _inputFocus = FocusNode(debugLabel: 'RecordTagSheet input');

  @override
  void dispose() {
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _add(String text) {
    final tag = text.trim();
    setState(() {
      if (tag.isNotEmpty &&
          !_tags.contains(tag) &&
          _tags.length < maxTagCount) {
        _tags.add(tag);
      }
      _input.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final suggestions = [
      for (final tag in widget.suggestions)
        if (!_tags.contains(tag)) tag,
    ];
    return PickerSheetFrame(
      title: l10n.recordTags,
      action: TextButton(
        key: const ValueKey('record-tags-done'),
        onPressed: () => Navigator.of(context).pop(List<String>.of(_tags)),
        child: Text(l10n.recordTagsDone),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('record-tags-input'),
                  controller: _input,
                  focusNode: _inputFocus,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.recordTagInputLabel,
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (text) {
                    _add(text);
                    _inputFocus.requestFocus();
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
                child: FilledButton.tonal(
                  key: const ValueKey('record-tags-add'),
                  onPressed: () => _add(_input.text),
                  child: Text(l10n.recordTagAdd),
                ),
              ),
            ],
          ),
          if (_tags.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.spaceMd),
            Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceSm,
              children: [
                for (final tag in _tags)
                  InputChip(
                    key: ValueKey('record-tag-$tag'),
                    label: Text(tag),
                    onDeleted: () => setState(() => _tags.remove(tag)),
                    deleteButtonTooltipMessage: l10n.recordTagRemove(tag),
                  ),
              ],
            ),
          ],
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.spaceMd),
            Semantics(
              header: true,
              child: Text(
                l10n.recordTagsUsed,
                style: AppTypography.labelMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceSm,
              children: [
                for (final tag in suggestions)
                  ActionChip(
                    key: ValueKey('record-tag-suggestion-$tag'),
                    avatar: const Icon(Symbols.add_rounded),
                    label: Text(tag),
                    onPressed: () => setState(() => _tags.add(tag)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Shows the system date picker, then the time picker, from [value]; the
/// day and time chosen, or `null` when the date picker is cancelled. A
/// cancelled time picker keeps the time of [value] on the new day.
Future<DateTime?> pickRecordDateTime(
  BuildContext context,
  DateTime value,
) async {
  final day = await showDatePicker(
    context: context,
    initialDate: value,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100, 12, 31),
  );
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(value),
  );
  final chosen = time ?? TimeOfDay.fromDateTime(value);
  return DateTime(day.year, day.month, day.day, chosen.hour, chosen.minute);
}

/// The collapsible "Tỷ giá" field of an income or expense on an account in a
/// secondary currency (Story 7.9, DESIGN `collapsible-field`): the header
/// says [summary]; open, it takes the rate for this transaction only.
class RecordRateField extends StatelessWidget {
  /// Creates the field.
  const new({
    super.key,
    required this.expanded,
    required this.summary,
    required this.onToggle,
    required this.controller,
    required this.onChanged,
    required this.errorText,
    this.enabled = true,
    this.label,
  });

  /// The name of the field, or `null` for "Tỷ giá" ("Giá quy đổi" on an
  /// account in gold).
  final String? label;

  /// Whether the rate field shows.
  final bool expanded;

  /// What the header says the rate is now ("1 USD = 25000 ₫").
  final String summary;

  /// Opens or closes the field, or `null` when off.
  final VoidCallback? onToggle;

  /// The text of the rate.
  final TextEditingController controller;

  /// Called when the person changes the rate.
  final ValueChanged<String> onChanged;

  /// Why the rate is not usable, or `null`.
  final String? errorText;

  /// Whether the rate takes input.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final label = this.label ?? l10n.recordRateLabel;
    final header = Semantics(
      button: true,
      enabled: onToggle != null,
      expanded: expanded,
      label: l10n.recordFieldSemantics(label, summary),
      onTap: onToggle,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          key: const ValueKey('record-form-rate'),
          onTap: onToggle,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: recordCollapsibleHeaderMinHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: AppTypography.labelLg.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        Text(
                          summary,
                          key: const ValueKey('record-form-rate-summary'),
                          style: AppTypography.bodySm.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: reduceMotionOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 150),
                    child: Icon(
                      Symbols.expand_more_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!expanded) return header;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.spaceSm,
            bottom: AppSpacing.spaceMd,
          ),
          child: TextField(
            key: const ValueKey('record-form-rate-input'),
            controller: controller,
            enabled: enabled,
            onChanged: onChanged,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            decoration: recordFieldDecoration(label)
                .copyWith(errorText: errorText),
          ),
        ),
      ],
    );
  }
}

/// The rate and the destination amount of a transfer between accounts of
/// two currencies (Story 7.9), under the source amount: editing one
/// recalculates the other, and a text label says which one was recalculated
/// (never colour alone).
class RecordCrossCurrencyFields extends StatelessWidget {
  /// Creates the fields.
  const new({
    super.key,
    required this.fromCurrency,
    required this.toCurrency,
    required this.rateController,
    required this.toAmountController,
    required this.onRateChanged,
    required this.onToAmountChanged,
    required this.recalculatedRate,
    required this.recalculatedToAmount,
    required this.rateError,
    required this.toAmountError,
    this.enabled = true,
    this.fromName,
    this.toName,
    this.rateLabel,
    this.toAmountLabel,
  });

  /// How the source currency is named in a label, or `null` for its code
  /// (a gold type has its own name).
  final String? fromName;

  /// How the destination currency is named in a label, or `null` for its
  /// code.
  final String? toName;

  /// The label of the rate instead of "Tỷ giá (a → b)" ("Giá …" in a gold
  /// trade), or `null`.
  final String? rateLabel;

  /// The label of the destination amount, or `null` for the usual one.
  final String? toAmountLabel;

  /// The ISO 4217 code of the source.
  final String fromCurrency;

  /// The ISO 4217 code of the destination.
  final String toCurrency;

  /// The text of the rate, source to destination.
  final TextEditingController rateController;

  /// The text of the amount the destination receives.
  final TextEditingController toAmountController;

  /// Called when the person changes the rate.
  final ValueChanged<String> onRateChanged;

  /// Called when the person changes the destination amount.
  final ValueChanged<String> onToAmountChanged;

  /// Whether the rate was recalculated from the destination amount.
  final bool recalculatedRate;

  /// Whether the destination amount was recalculated from the rate.
  final bool recalculatedToAmount;

  /// Why the rate is not usable, or `null`.
  final String? rateError;

  /// Why the destination amount is not usable, or `null`.
  final String? toAmountError;

  /// Whether the fields take input.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    Widget label(String text, Key key) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
      child: Text(
        text,
        key: key,
        style: AppTypography.bodySm.copyWith(color: colors.onSurfaceVariant),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('record-form-cross-rate'),
          controller: rateController,
          enabled: enabled,
          onChanged: onRateChanged,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: recordFieldDecoration(
            rateLabel ??
                l10n.recordCrossRateLabel(
                  fromName ?? fromCurrency,
                  toName ?? toCurrency,
                ),
          ).copyWith(errorText: rateError),
        ),
        if (recalculatedRate)
          label(
            l10n.recordRecalculated,
            const ValueKey('record-form-cross-rate-recalculated'),
          ),
        const SizedBox(height: AppSpacing.spaceMd),
        TextField(
          key: const ValueKey('record-form-cross-to-amount'),
          controller: toAmountController,
          enabled: enabled,
          onChanged: onToAmountChanged,
          keyboardType: TextInputType.numberWithOptions(
            decimal: minorDigitsOf(toCurrency) > 0,
          ),
          decoration:
              recordFieldDecoration(
                toAmountLabel ?? l10n.recordToAmountLabel(toName ?? toCurrency),
                alwaysFloating: true,
              ).copyWith(
                suffixText: currencySymbolOf(toCurrency),
                errorText: toAmountError,
              ),
        ),
        if (recalculatedToAmount)
          label(
            l10n.recordRecalculated,
            const ValueKey('record-form-cross-to-amount-recalculated'),
          ),
      ],
    );
  }
}
