import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/reports/account_detail.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The narrowest a tile of the [BookAccountCard] gets before the tiles
/// wrap onto more lines.
const double bookAccountTileMinWidth = 168;

/// The account card of S14 (DESIGN `summary-card`, Story 4.5, FR-7), above
/// the book table when it is filtered on exactly one [account]: "Tên ·
/// khoảng", then five tiles, Số dư đầu (with the first day of [range]) ·
/// Thu ("N Giao dịch") · Chi ("N Giao dịch + M phí chuyển khoản") ·
/// Chuyển khoản vào · Chuyển khoản ra ("N Chuyển khoản"), then Số dư cuối,
/// large, with the last day, and the formula line. The figures are those
/// of [statement] in the account's currency; a debit card has no balance
/// of its own, so both balances show "—". Each tile reads as one item
/// ("Số dư đầu: 18.240.000 đồng, 05/11/2026").
class BookAccountCard extends StatelessWidget {
  /// Creates the card of [account] over [range].
  const new({
    super.key,
    required this.account,
    required this.statement,
    required this.range,
    required this.language,
  });

  /// The account the book is filtered on.
  final Account account;

  /// What came in and went out over [range].
  final AccountStatement statement;

  /// The days of the statement.
  final DayRange range;

  /// The language of the numbers and dates.
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final currency = account.currency;
    String day(CalendarDay day) =>
        formatDay(day.year, day.month, day.day, language);
    final caption = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );
    final tiles = [
      _Tile(
        key: const ValueKey('book-account-opening'),
        label: l10n.bookAccountOpening,
        figure: _money(statement.opening, currency),
        tone: AmountTone.neutral,
        detail: day(range.first),
        language: language,
      ),
      _Tile(
        key: const ValueKey('book-account-income'),
        label: l10n.homePeriodIncome,
        figure: Money(statement.income, currency),
        tone: AmountTone.income,
        detail: l10n.bookAccountCount(statement.incomeCount),
        language: language,
      ),
      _Tile(
        key: const ValueKey('book-account-expense'),
        label: l10n.homePeriodExpense,
        figure: Money(statement.expense, currency),
        tone: AmountTone.expense,
        detail: statement.feeCount == 0
            ? l10n.bookAccountCount(statement.expenseCount)
            : l10n.bookAccountExpenseCount(
                statement.expenseCount,
                statement.feeCount,
              ),
        language: language,
      ),
      _Tile(
        key: const ValueKey('book-account-transfer-in'),
        label: l10n.bookAccountTransferIn,
        figure: Money(statement.transferIn, currency),
        tone: AmountTone.transfer,
        detail: l10n.bookAccountTransferCount(statement.transferInCount),
        language: language,
      ),
      _Tile(
        key: const ValueKey('book-account-transfer-out'),
        label: l10n.bookAccountTransferOut,
        figure: Money(statement.transferOut, currency),
        tone: AmountTone.transfer,
        detail: l10n.bookAccountTransferCount(statement.transferOutCount),
        language: language,
      ),
    ];
    final closing = _money(statement.closing, currency);
    return DecoratedBox(
      key: const ValueKey('book-account-card'),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
        boxShadow: context.appElevation.level1,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.bookAccountCardTitle(
                  account.name,
                  bookRangeText(l10n, language, range),
                ),
                style: AppTypography.labelLg.copyWith(color: colors.onSurface),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSmMd),
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = AppSpacing.spaceSm;
                final columns =
                    ((constraints.maxWidth + gap) /
                            (bookAccountTileMinWidth + gap))
                        .floor()
                        .clamp(1, tiles.length);
                final width =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final tile in tiles)
                      SizedBox(width: width, child: tile),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.spaceSmMd),
            Semantics(
              key: const ValueKey('book-account-closing'),
              container: true,
              label: l10n.bookAccountTileSpoken(
                l10n.bookAccountClosing,
                _spoken(l10n, closing),
                day(range.last),
              ),
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.bookAccountClosing,
                    style: AppTypography.labelMd.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  _Figure(
                    figure: closing,
                    tone: AmountTone.neutral,
                    language: language,
                    style: AppTypography.currencyDisplay.copyWith(
                      color: colors.primary,
                    ),
                  ),
                  Text(day(range.last), style: caption),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Text(l10n.bookAccountFormula, style: caption),
          ],
        ),
      ),
    );
  }

  static Money? _money(int? minor, String currency) =>
      minor == null ? null : Money(minor, currency);

  String _spoken(AppLocalizations l10n, Money? figure) => figure == null
      ? l10n.bookAccountNoBalance
      : spokenMoney(l10n, language, figure);
}

/// One tile of the account card: [label], [figure] (or "—" when `null`)
/// and [detail], read "[label]: [figure], [detail]".
class _Tile extends StatelessWidget {
  const new({
    super.key,
    required this.label,
    required this.figure,
    required this.tone,
    required this.detail,
    required this.language,
  });

  final String label;
  final Money? figure;
  final AmountTone tone;
  final String detail;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final figure = this.figure;
    return Semantics(
      container: true,
      label: l10n.bookAccountTileSpoken(
        label,
        figure == null
            ? l10n.bookAccountNoBalance
            : spokenMoney(l10n, language, figure),
        detail,
      ),
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceSm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTypography.labelMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              _Figure(
                figure: figure,
                tone: tone,
                language: language,
                style: AppTypography.labelLg,
              ),
              Text(
                detail,
                style: AppTypography.bodySm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [figure] as a [MoneyText], or "—" when there is none.
class _Figure extends StatelessWidget {
  const new({
    required this.figure,
    required this.tone,
    required this.language,
    required this.style,
  });

  final Money? figure;
  final AmountTone tone;
  final AppLanguage language;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final figure = this.figure;
    if (figure == null) {
      return Text(
        bookTableNoValue,
        style: style.copyWith(color: context.appColors.onSurfaceVariant),
      );
    }
    return MoneyText(figure, language: language, tone: tone, style: style);
  }
}
