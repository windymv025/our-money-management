import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

/// Compares the constants of `transaction-row`, `day-group`, `summary-strip`,
/// `scope-note` and the Home variant of `summary-card` with the DESIGN.md
/// frontmatter (Story 4.13).
void main() {
  final frontmatter = readDesignFrontmatter();
  final components = frontmatter['components'] as YamlMap;

  test('transaction-row constants match the frontmatter', () {
    final row = components['transaction-row'] as YamlMap;
    expect(parsePx(row['minHeight']), TransactionRowTokens.minHeight);
    expect(row['minHeight'], '56px');
    expect(row['padding'], '{spacing.space-sm-md} {spacing.space-md}');
    expect(row['gap'], '{spacing.space-sm-md}');
    expect(row['tiers'], 2);
    expect(
      parsePx(row['leadingIconSize']),
      TransactionRowTokens.leadingIconSize,
    );
    expect(row['leadingIconSize'], '36px');
    expect(row['leadingIcon'], '{components.category-icon}');
    // The neutral icon keys are gone (Story 4.21).
    expect(row.containsKey('leadingIconBackground'), isFalse);
    expect(row.containsKey('leadingIconColor'), isFalse);
    expect(row['titleTypography'], '{typography.label-lg}');
    expect(row['noteTypography'], '{typography.body-md}');
    expect(row['noteMaxLines'], 1);
    expect(row['metaTypography'], '{typography.body-sm}');
    expect(row['amountTypography'], '{typography.currency-body}');
    expect(row['amountWeight'], '600');
    expect(row['amountTransfer'], '{colors.transfer}');
    expect(row['errorAccent'], '{colors.error}');
    expect(row['errorAccentWidth'], '4px');
    expect(row['selectedBackground'], '{colors.surface-container}');
    // The row has no card of its own: the block gives the surface.
    expect(row['background'], 'transparent');
    expect(row['radius'], '0');
    expect(row['shadow'], '{elevation.level-0}');
    // The old values are gone.
    expect(row['minHeight'], isNot('64px'));
    expect(row['leadingIconSize'], isNot('40px'));
  });

  test('the note moves to its own line from 130%, all lines at 200%', () {
    expect(TransactionRowTokens.noteOwnLineScale, 1.3);
    expect(TransactionRowTokens.noteAllLinesScale, 2);
    expect(TransactionRowTokens.noteOwnLineMaxLines, 2);
    expect(transactionRowAmountMaxShare, lessThan(0.5));
  });

  test('the icon of a row is smaller than the one of the pickers', () {
    expect(TransactionRowTokens.leadingIconSize, lessThan(categoryIconSize));
  });

  test('day-group constants match the frontmatter', () {
    final group = components['day-group'] as YamlMap;
    expect(group['background'], '{colors.surface-container-lowest}');
    expect(group['radius'], '{rounded.lg}');
    expect(group['shadow'], '{elevation.level-1}');
    expect(group['padding'], '0');
    expect(group['gap'], '{spacing.space-sm}');
    expect(group['divider'], '{colors.outline-variant}');
    expect(
      parsePx(group['dividerInsetStart']),
      DayGroupTokens.dividerInsetStart,
    );
    expect(group['flat'], ['book', 'account-detail']);
    // space-md + the icon + space-sm-md.
    expect(
      DayGroupTokens.dividerInsetStart,
      AppSpacing.spaceMd +
          TransactionRowTokens.leadingIconSize +
          AppSpacing.spaceSmMd,
    );
  });

  test('summary-strip constants match the frontmatter', () {
    final strip = components['summary-strip'] as YamlMap;
    expect(parsePx(strip['minHeight']), SummaryStripTokens.minHeight);
    expect(strip['background'], '{colors.surface-container-lowest}');
    expect(strip['radius'], '{rounded.lg}');
    expect(strip['padding'], '{spacing.space-sm-md} {spacing.space-md}');
    expect(strip['shadow'], '{elevation.level-1}');
    expect(strip['columns'], 3);
    expect(strip['labelTypography'], '{typography.body-sm}');
    expect(strip['labelColor'], '{colors.on-surface-muted}');
    expect(strip['figureTypography'], '{typography.currency-body}');
    expect(strip['figureIncome'], '{colors.income-text}');
    expect(strip['figureExpense'], '{colors.expense-text}');
    expect(strip['figureRemaining'], '{colors.on-surface}');
    expect(strip['figureNegative'], '{colors.expense-text}');
    expect(
      parsePx(strip['selectableIndicatorHeight']),
      SummaryStripTokens.selectableIndicatorHeight,
    );
    expect(strip['stackAt'], '130%');
    expect(
      SummaryStripTokens.stackAtScale,
      TransactionRowTokens.noteOwnLineScale,
    );
    expect(strip['scope'], '{components.scope-note}');
  });

  test('scope-note constants match the frontmatter', () {
    final note = components['scope-note'] as YamlMap;
    expect(note['typography'], '{typography.body-sm}');
    expect(note['color'], '{colors.on-surface-muted}');
    expect(note['maxLines'], 1);
    expect(note['infoIcon'], 'info');
    expect(parsePx(note['infoIconSize']), ScopeNoteTokens.infoIconSize);
    expect(note['minTouchTarget'], '{spacing.min-touch-target}');
    expect(note['sheet'], '{components.bottom-sheet}');
  });

  test('summary-card: the Home Period card is the hero-card since Calm '
      'Layers', () {
    final card = components['summary-card'] as YamlMap;
    expect(card['homeVariant'], '{components.hero-card}');
    expect(card.containsKey('homeTileIcon'), isFalse);
    expect(card['eyebrowTypography'], '{typography.body-sm}');
    expect(card['eyebrowColor'], '{colors.on-surface-muted}');
    expect(card['scope'], '{components.scope-note}');
    expect(card['background'], '{colors.surface-container-lowest}');
    expect(card['padding'], '{spacing.space-md}');
    expect(card['figureTypography'], '{typography.currency-display}');
    expect(card['shadow'], '{elevation.level-1}');
    expect(periodCardIconSize, greaterThan(0));
  });

  test('the typography the new parts use has the sizes of the frontmatter', () {
    final typography = frontmatter['typography'] as YamlMap;
    for (final (token, style) in [
      ('label-lg', AppTypography.labelLg),
      ('label-md', AppTypography.labelMd),
      ('body-md', AppTypography.bodyMd),
      ('body-sm', AppTypography.bodySm),
      ('currency-body', AppTypography.currencyBody),
      ('currency-display', AppTypography.currencyDisplay),
    ]) {
      expect(
        parsePx((typography[token] as YamlMap)['fontSize']),
        style.fontSize,
        reason: token,
      );
    }
    expect((typography['currency-body'] as YamlMap)['fontWeight'], '700');
  });
}
