import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_labels.dart';

/// The title of [reason] (Story 3.12), such as "Kiểm tra giờ trên máy";
/// "Đang tìm lý do" while it is not known (`null`).
String syncReasonTitle(AppLocalizations l10n, RejectReason? reason) =>
    switch (reason) {
      null => l10n.syncReasonPendingTitle,
      RejectReason.lostPermission => l10n.syncReasonLostPermissionTitle,
      RejectReason.oldSchema => l10n.syncReasonOldSchemaTitle,
      RejectReason.deleted => l10n.syncReasonDeletedTitle,
      RejectReason.clockSkew => l10n.syncReasonClockSkewTitle,
      RejectReason.olderEdit => l10n.syncReasonOlderEditTitle,
      RejectReason.unknown => l10n.syncReasonUnknownTitle,
    };

/// What the user can do about [reason], one sentence; "App sẽ kiểm tra khi
/// có mạng." while it is not known (`null`).
String syncReasonHint(AppLocalizations l10n, RejectReason? reason) =>
    switch (reason) {
      null => l10n.syncReasonPendingHint,
      RejectReason.lostPermission => l10n.syncReasonLostPermissionHint,
      RejectReason.oldSchema => l10n.syncReasonOldSchemaHint,
      RejectReason.deleted => l10n.syncReasonDeletedHint,
      RejectReason.clockSkew => l10n.syncReasonClockSkewHint,
      RejectReason.olderEdit => l10n.syncReasonOlderEditHint,
      RejectReason.unknown => l10n.syncReasonUnknownHint,
    };

/// One transaction of a refused change as one short line of plain text
/// (the review screen shows it, "Sao chép" copies it): the kind and the
/// amount, the category or "Nguồn → Đích", and the day.
String refusedTransactionLine(
  BookLabels labels,
  Transaction transaction,
  AppLanguage language,
) {
  final day = transaction.occurredOn;
  return labels.l10n.syncReviewTransaction(
    labels.kindOf(transaction),
    formatMoney(transaction.amount, language),
    labels.titleOf(transaction),
    formatDay(day.year, day.month, day.day, language),
  );
}
