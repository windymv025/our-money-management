// What the ongoing quick-record notification shows (Story 12.6): fixed words
// and three locations, nothing from the ledger. Pure Dart.

import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:our_money/domain/widgets/quick_record_widget_data.dart';

/// The notification: the app name, one line, and the Expense, Income and
/// Transfer buttons. A tap on the body opens the [expense] location. It never
/// carries an amount, a note, or the name of an account, category, fund or
/// household.
@immutable
final class QuickNotificationData {
  /// Creates the data.
  const new({
    required this.title,
    required this.body,
    required this.expense,
    required this.income,
    required this.transfer,
  });

  /// Reads the data from [source], or `null` when it is not valid JSON of
  /// this shape.
  static QuickNotificationData? fromJsonString(String? source) {
    if (source == null || source.isEmpty) return null;
    try {
      final json = jsonDecode(source);
      if (json is! Map<String, Object?>) return null;
      final title = json['title'];
      final body = json['body'];
      final expense = QuickRecordWidgetButton.fromJson(json['expense']);
      final income = QuickRecordWidgetButton.fromJson(json['income']);
      final transfer = QuickRecordWidgetButton.fromJson(json['transfer']);
      if (title is! String ||
          body is! String ||
          expense == null ||
          income == null ||
          transfer == null) {
        return null;
      }
      return QuickNotificationData(
        title: title,
        body: body,
        expense: expense,
        income: income,
        transfer: transfer,
      );
    } on FormatException {
      return null;
    }
  }

  /// The title: the app name.
  final String title;

  /// The line under it, "Chạm để ghi một khoản".
  final String body;

  /// The Expense button; the body of the notification opens it too.
  final QuickRecordWidgetButton expense;

  /// The Income button.
  final QuickRecordWidgetButton income;

  /// The Transfer button.
  final QuickRecordWidgetButton transfer;

  /// The data as the JSON the native side stores.
  String toJsonString() => jsonEncode({
    'title': title,
    'body': body,
    'expense': expense.toJson(),
    'income': income.toJson(),
    'transfer': transfer.toJson(),
  });

  @override
  bool operator ==(Object other) =>
      other is QuickNotificationData && other.toJsonString() == toJsonString();

  @override
  int get hashCode => toJsonString().hashCode;
}
