import 'dart:async';

import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:flutter/widgets.dart' show Brightness, Locale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/widgets/period_totals_widget_data.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/applock/app_lock_controller.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/theme/color_theme_provider.dart';
import 'package:our_money/presentation/widgets/quick_record_widget_sync.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'period_totals_widget_sync.g.dart';

CalendarDay _dayOf(DateTime day) => CalendarDay(day.year, day.month, day.day);

/// What the Period totals widget shows (Story 12.5): the Period line and the
/// income, expense and what remains of [period] in [currency], in
/// [language] and the colours of [scheme]. Without [totals]
/// (the app lock is on) only the app name and "Mở khoá để xem".
///
/// The totals follow the one rule of Home's Period card
/// ([incomeExpenseTotals]: a transfer counts only as an expense when its
/// destination counts it so; carry-over is not in them).
PeriodTotalsWidgetData periodTotalsWidgetData({
  required AppLanguage language,
  required FlexScheme scheme,
  required Period period,
  required String currency,
  required ({int income, int expense})? totals,
  int opacityPercent = widgetMaxOpacityPercent,
}) {
  final l10n = lookupAppLocalizations(Locale(language.code));
  final range = l10n.homePeriodRange(
    formatDay(
      period.start.year,
      period.start.month,
      period.start.day,
      language,
    ),
    formatDay(period.end.year, period.end.month, period.end.day, language),
  );
  PeriodTotalsFigures? figures;
  var description = l10n.widgetTotalsLocked;
  if (totals != null) {
    final income = Money(totals.income, currency);
    final expense = Money(totals.expense, currency);
    final remaining = Money(totals.income - totals.expense, currency);
    figures = PeriodTotalsFigures(
      income: formatMoney(income, language),
      expense: formatMoney(expense, language),
      remaining: formatMoney(remaining, language),
    );
    description = l10n.widgetTotalsDescription(
      spokenMoney(l10n, language, income),
      spokenMoney(l10n, language, expense),
      spokenMoney(l10n, language, remaining),
    );
  }
  return PeriodTotalsWidgetData(
    appName: l10n.appTitle,
    note: l10n.widgetTotalsLocked,
    period: l10n.widgetTotalsPeriod(range),
    incomeLabel: l10n.homePeriodIncome,
    expenseLabel: l10n.homePeriodExpense,
    remainingLabel: l10n.bookRemaining,
    description: description,
    light: widgetPalette(scheme, Brightness.light),
    dark: widgetPalette(scheme, Brightness.dark),
    figures: figures,
    opacityPercent: opacityPercent,
  );
}

/// Keeps the store of the Android Period totals widget in line with the app
/// (Story 12.5): written whenever the ledger, the Period, the language, the
/// colour theme or the app lock change, so the widget follows a transaction
/// from another device as soon as it syncs. Signing out empties it (the
/// quick-record widget sync and the sign-out clear every store).
///
/// Reads only what the signed-in user may see: their own `LedgerStore`, so
/// no one else's private fund. Watched by the root widget.
@Riverpod(keepAlive: true)
class PeriodTotalsWidgetSync extends _$PeriodTotalsWidgetSync {
  PeriodTotalsWidgetData? _last;

  @override
  void build() {
    final surface = ref.watch(quickRecordSurfaceProvider);
    if (!surface.isSupported) return;
    final auth = ref.watch(authStateProvider);
    if (!auth.hasValue && !auth.hasError) return;
    final household = ref.watch(currentHouseholdProvider);
    final current = household.value;
    if (auth.value == null || current == null) {
      // The store is empty or about to be; write again once there is data.
      _last = null;
      return;
    }
    final language = ref.watch(appLanguageProvider);
    final scheme = ref.watch(appColorThemeProvider);
    final opacity = ref.watch(currentUserSettingsProvider).widgetOpacityPercent;
    final lockOn = ref.watch(appLockControllerProvider).enabled;
    final today = ref.watch(appTodayProvider);
    final period = currentPeriod(
      startDay: current.periodStartDay,
      today: DateTime.utc(today.year, today.month, today.day),
    );
    ({int income, int expense})? totals;
    if (!lockOn) {
      final ledger = ref.watch(ledgerStateProvider).value;
      if (ledger == null || !ledger.loaded) return;
      totals = incomeExpenseTotals(
        ledger.snapshot,
        from: _dayOf(period.start),
        to: _dayOf(period.end),
        mainCurrency: current.mainCurrency,
      );
    }
    final data = periodTotalsWidgetData(
      language: language,
      scheme: scheme,
      period: period,
      currency: current.mainCurrency,
      totals: totals,
      opacityPercent: opacity,
    );
    if (data == _last) return;
    _last = data;
    unawaited(surface.writePeriodTotals(data));
  }
}
