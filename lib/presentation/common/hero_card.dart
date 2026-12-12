import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/hero_gradient.dart';

/// [money] as the hero figure shows it: always with its sign, `+` for a
/// positive amount and `−` for a negative one (zero has none), because the
/// hero is white and the sign carries the meaning (DESIGN `hero-card`
/// `figureSign`).
String heroFigureText(Money money, AppLanguage language) {
  final absolute = formatMoney(
    Money(money.minor.abs(), money.currency),
    language,
  );
  if (money.minor == 0) return absolute;
  return money.minor > 0 ? '+$absolute' : '$minusSign$absolute';
}

/// DESIGN `hero-card`: the signature of Calm Layers, one per screen, for the
/// screen's one big number. A radial gradient from the colour theme's
/// `on-primary-fixed-variant` (the LIGHT scheme, in both modes, so the card is
/// dark everywhere and its text white), a 1px champagne hairline at 45%,
/// `rounded.xl` corners and the `level-hero` shadow (none in dark mode).
///
/// With reduced transparency or high contrast the gradient is replaced by
/// the plain base colour. The variants [HeroCard.period], [HeroCard.netWorth]
/// and [HeroCard.transaction] lay out the usual content; a free [child] works
/// too. Pass [onTap] to make the card a button (net worth opens a chart).
class HeroCard extends StatelessWidget {
  /// A hero card around [child].
  const new({super.key, required this.child, this.onTap, this.semanticLabel});

  /// The Period card of Home: an [eyebrow] (the period name), the [figure],
  /// optional Thu / Chi [chips] and an optional day [progress] bar.
  factory period({
    required String eyebrow,
    required Widget figure,
    Key? key,
    List<Widget> chips = const [],
    double? progress,
    String? progressLabel,
    VoidCallback? onTap,
    String? semanticLabel,
  }) => HeroCard(
    key: key,
    onTap: onTap,
    semanticLabel: semanticLabel,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        HeroEyebrow(eyebrow),
        const SizedBox(height: AppSpacing.space2xs),
        figure,
        if (chips.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.spaceSmMd),
          Wrap(
            spacing: AppSpacing.spaceSm,
            runSpacing: AppSpacing.spaceSm,
            children: chips,
          ),
        ],
        if (progress != null) ...[
          const SizedBox(height: AppSpacing.spaceSmMd),
          HeroProgress(value: progress, label: progressLabel),
        ],
      ],
    ),
  );

  /// The net-worth card on top of Tài khoản tiền: an [eyebrow] and the
  /// [figure].
  factory netWorth({
    required String eyebrow,
    required Widget figure,
    Key? key,
    VoidCallback? onTap,
    String? semanticLabel,
  }) => HeroCard(
    key: key,
    onTap: onTap,
    semanticLabel: semanticLabel,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        HeroEyebrow(eyebrow),
        const SizedBox(height: AppSpacing.space2xs),
        figure,
      ],
    ),
  );

  /// The header of Chi tiết Giao dịch: an [icon] on a white 12% tile, an
  /// [eyebrow] (kind and category), the [figure] and a [caption] (date and
  /// time).
  factory transaction({
    required Widget icon,
    required String eyebrow,
    required Widget figure,
    Key? key,
    String? caption,
    String? semanticLabel,
  }) => HeroCard(
    key: key,
    semanticLabel: semanticLabel,
    child: Row(
      children: [
        HeroIconTile(child: icon),
        const SizedBox(width: AppSpacing.spaceSmMd),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              HeroEyebrow(eyebrow),
              figure,
              if (caption != null) HeroEyebrow(caption),
            ],
          ),
        ),
      ],
    ),
  );

  /// The content.
  final Widget child;

  /// Called when the card is tapped, or `null` for a card that is not a
  /// button.
  final VoidCallback? onTap;

  /// What a screen reader reads for the whole card, or `null` to read its
  /// content.
  final String? semanticLabel;

  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(AppRadius.xl),
  );

  @override
  Widget build(BuildContext context) {
    final palette = context.heroPalette;
    final solid = MediaQuery.highContrastOf(context);
    final accent = context.appColors.heroAccent;
    final decorated = DecoratedBox(
      decoration: BoxDecoration(
        color: solid ? palette.base : null,
        gradient: solid ? null : palette.gradient,
        borderRadius: _radius,
        border: Border.all(
          color: accent.withValues(alpha: heroHairlineOpacity),
        ),
        boxShadow: context.appElevation.levelHero,
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: heroForeground),
        child: IconTheme.merge(
          data: const IconThemeData(color: heroForeground),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    );
    if (onTap == null && semanticLabel == null) return decorated;
    return Semantics(
      container: true,
      button: onTap != null,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      onTap: onTap,
      child: onTap == null
          ? decorated
          : FocusRing(
              borderRadius: _radius,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: _radius,
                  focusColor: Colors.transparent,
                  child: decorated,
                ),
              ),
            ),
    );
  }
}

/// The small line above or under the figure of a [HeroCard]: `body-sm` in
/// white at 80%.
class HeroEyebrow extends StatelessWidget {
  /// Creates the line.
  const new(this.text, {super.key});

  /// The text.
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppTypography.bodySm.copyWith(
      color: heroForeground.withValues(alpha: HeroCardTokens.eyebrowOpacity),
    ),
  );
}

/// The big number of a [HeroCard]: `currency-display` in white. [text] must
/// carry its sign (see [heroFigureText]).
class HeroFigure extends StatelessWidget {
  /// Creates the figure.
  const new(this.text, {super.key, this.semanticLabel});

  /// The formatted amount, with its sign.
  final String text;

  /// What a screen reader reads, or `null` to read [text].
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    excludeSemantics: semanticLabel != null,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        text,
        maxLines: 1,
        style: AppTypography.currencyDisplay.copyWith(color: heroForeground),
      ),
    ),
  );
}

/// A Thu or Chi chip on a [HeroCard]: white at 10%, a [label] in `body-sm`
/// and the [figure] in `currency-body`, both in full white.
class HeroChip extends StatelessWidget {
  /// Creates the chip.
  const new({
    super.key,
    required this.label,
    required this.figure,
    this.semanticLabel,
  });

  /// The name, such as "Thu".
  final String label;

  /// The formatted amount.
  final String figure;

  /// What a screen reader reads, or `null` to read label and figure.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    excludeSemantics: semanticLabel != null,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: heroForeground.withValues(alpha: HeroCardTokens.chipOpacity),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceSmMd,
          vertical: AppSpacing.spaceSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTypography.bodySm.copyWith(color: heroForeground),
            ),
            Text(
              figure,
              style: AppTypography.currencyBody.copyWith(color: heroForeground),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The decorative day progress bar of a [HeroCard]: a white 14% track and a
/// champagne fill, [value] from 0 to 1. The [label] ("Ngày 12/31") says the
/// same in words; the bar itself is hidden from screen readers.
class HeroProgress extends StatelessWidget {
  /// Creates the bar.
  const new({super.key, required this.value, this.label});

  /// The share of the bar that is filled, from 0 to 1.
  final double value;

  /// The text that says the same, shown under the bar, or `null`.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final accent = context.appColors.heroAccent;
    const radius = BorderRadius.all(Radius.circular(AppRadius.full));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: radius,
            child: SizedBox(
              height: HeroCardTokens.progressHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: heroForeground.withValues(
                      alpha: HeroCardTokens.progressTrackOpacity,
                    ),
                  ),
                  FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: value.clamp(0, 1),
                    child: ColoredBox(color: accent),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (label case final label?) ...[
          const SizedBox(height: AppSpacing.spaceXs),
          HeroEyebrow(label),
        ],
      ],
    );
  }
}

/// The 56 px tile of a [HeroCard.transaction]: white at 12%, `rounded.md`
/// corners, the category [child] glyph in white.
class HeroIconTile extends StatelessWidget {
  /// Creates the tile.
  const new({super.key, required this.child});

  /// The glyph.
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: heroForeground.withValues(alpha: HeroCardTokens.iconTileOpacity),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
      ),
      child: SizedBox.square(
        dimension: HeroCardTokens.iconTileSize,
        child: Center(child: child),
      ),
    ),
  );
}
