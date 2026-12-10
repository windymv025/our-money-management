// What the Android Period totals widget shows (Story 12.5): one plain value
// the app writes to the store the widget reads. Pure Dart.

import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/widgets/quick_record_widget_data.dart';

/// The figures of the widget, already formatted for the language of the app.
@immutable
final class PeriodTotalsFigures {
  /// Creates the figures.
  const new({
    required this.income,
    required this.expense,
    required this.remaining,
  });

  /// Reads the figures from [json], or `null` when it is not them.
  static PeriodTotalsFigures? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final income = json['income'];
    final expense = json['expense'];
    final remaining = json['remaining'];
    if (income is! String || expense is! String || remaining is! String) {
      return null;
    }
    return PeriodTotalsFigures(
      income: income,
      expense: expense,
      remaining: remaining,
    );
  }

  /// The income of the Period, such as "12.500.000 ₫".
  final String income;

  /// The expense of the Period.
  final String expense;

  /// What remains: income minus expense.
  final String remaining;

  /// The figures as JSON.
  Map<String, Object?> toJson() => {
    'income': income,
    'expense': expense,
    'remaining': remaining,
  };

  @override
  bool operator ==(Object other) =>
      other is PeriodTotalsFigures &&
      other.income == income &&
      other.expense == expense &&
      other.remaining == remaining;

  @override
  int get hashCode => Object.hash(income, expense, remaining);
}

/// Everything the Period totals widget shows. With [figures] it shows the
/// [period] line and the three figures; without them (the app lock is on) it
/// shows [appName] and [note] only, so no amount is on the home screen.
@immutable
final class PeriodTotalsWidgetData {
  /// Creates the data.
  const new({
    required this.appName,
    required this.note,
    required this.period,
    required this.incomeLabel,
    required this.expenseLabel,
    required this.remainingLabel,
    required this.description,
    required this.light,
    required this.dark,
    this.figures,
    this.opacityPercent = widgetMaxOpacityPercent,
  });

  /// Reads the data from [source], or `null` when it is empty or broken (the
  /// widget then shows the app name only).
  static PeriodTotalsWidgetData? fromJsonString(String? source) {
    if (source == null || source.isEmpty) return null;
    try {
      final json = jsonDecode(source);
      if (json is! Map<String, Object?>) return null;
      final appName = json['app_name'];
      final note = json['note'];
      final period = json['period'];
      final incomeLabel = json['income_label'];
      final expenseLabel = json['expense_label'];
      final remainingLabel = json['remaining_label'];
      final description = json['description'];
      final light = QuickRecordWidgetPalette.fromJson(json['light']);
      final dark = QuickRecordWidgetPalette.fromJson(json['dark']);
      if (appName is! String ||
          note is! String ||
          period is! String ||
          incomeLabel is! String ||
          expenseLabel is! String ||
          remainingLabel is! String ||
          description is! String ||
          light == null ||
          dark == null) {
        return null;
      }
      return PeriodTotalsWidgetData(
        appName: appName,
        note: note,
        period: period,
        incomeLabel: incomeLabel,
        expenseLabel: expenseLabel,
        remainingLabel: remainingLabel,
        description: description,
        light: light,
        dark: dark,
        figures: PeriodTotalsFigures.fromJson(json['figures']),
        opacityPercent: widgetOpacityPercentFrom(json['opacity']),
      );
    } on FormatException {
      return null;
    }
  }

  /// The name of the app, in the language of the app.
  final String appName;

  /// "Mở khoá để xem", shown instead of the figures while the app lock is on.
  final String note;

  /// The line of the Period, such as "Kỳ này · 05/11/2026 – 04/12/2026".
  final String period;

  /// "Thu".
  final String incomeLabel;

  /// "Chi".
  final String expenseLabel;

  /// "Còn lại".
  final String remainingLabel;

  /// What a screen reader says for the widget: the whole sentence, or [note]
  /// when there are no figures.
  final String description;

  /// The colours for the light mode.
  final QuickRecordWidgetPalette light;

  /// The colours for the dark mode.
  final QuickRecordWidgetPalette dark;

  /// The figures, or `null` while the app lock is on.
  final PeriodTotalsFigures? figures;

  /// The opacity of the widget background in percent.
  final int opacityPercent;

  /// The data as the JSON the widget reads.
  String toJsonString() => jsonEncode({
    'app_name': appName,
    'note': note,
    'period': period,
    'income_label': incomeLabel,
    'expense_label': expenseLabel,
    'remaining_label': remainingLabel,
    'description': description,
    'light': light.toJson(),
    'dark': dark.toJson(),
    'figures': figures?.toJson(),
    'opacity': opacityPercent,
  });

  @override
  bool operator ==(Object other) =>
      other is PeriodTotalsWidgetData && other.toJsonString() == toJsonString();

  @override
  int get hashCode => toJsonString().hashCode;
}
