import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Size of the `history` icon of the "Không được giữ" tag.
const double editHistoryTagIconSize = 16;

/// "Lịch sử sửa" of S12 (FR-15, Story 3.12): the [entries] of the
/// transaction ([transactionHistory]: its own and those of its fee, latest
/// first), then always "Tạo · Người tạo · lúc tạo" from [transaction]
/// itself (creating writes no entry; a move into another zone does, Story
/// 6.5).
///
/// Each entry is one block, read as one node: the action (Sửa, Xoá, Khôi
/// phục, Bản sửa không được giữ, Đổi nơi ghi for a move into a private
/// fund, Story 6.5), the member and the device date and time,
/// joined by " · " ("Phí: …" for an entry of the fee; no member while the
/// names load), then one line per changed field "field: before → after"
/// ([historyChanges]; an empty value is "Trống", categories and accounts go
/// by their names as on the rows). A version the server did not keep
/// (`rejected_version`, or the user's own entry at an `edited_at` in
/// [overwrittenEdits]) has the tag "Không được giữ".
class EditHistorySection extends StatelessWidget {
  /// Creates the section of [transaction].
  const new({
    super.key,
    required this.transaction,
    required this.entries,
    required this.labels,
    required this.language,
    this.uid,
    this.overwrittenEdits = const {},
  });

  /// The transaction whose history this is.
  final Transaction transaction;

  /// Its history, latest first.
  final List<HistoryEntry> entries;

  /// Names of the members, accounts and categories.
  final BookLabels labels;

  /// The language of amounts and dates.
  final AppLanguage language;

  /// The signed-in user, whose versions another edit may have overwritten.
  final String? uid;

  /// The `edited_at` of each version of the signed-in user another edit
  /// overwrote, by transaction ID.
  final Map<String, DateTime> overwrittenEdits;

  @override
  Widget build(BuildContext context) {
    final l10n = labels.l10n;
    final colors = context.appColors;
    String moment(DateTime at) {
      final local = at.toLocal();
      return l10n.recordDateOther(
        formatDay(local.year, local.month, local.day, language),
        timeOfDayText(context, at),
      );
    }

    String heading(String action, String by, DateTime at) {
      final name = labels.memberName(by);
      return name == null
          ? l10n.editHistoryHeadingNoName(action, moment(at))
          : l10n.editHistoryHeading(action, name, moment(at));
    }

    final blocks = <Widget>[
      for (final entry in entries)
        _HistoryBlock(
          key: ValueKey('edit-history-${entry.id}'),
          heading: () {
            final line = heading(
              entry.via == 'ai'
                  ? l10n.editHistoryViaAi(_actionOf(l10n, entry))
                  : _actionOf(l10n, entry),
              entry.editedBy,
              entry.editedAt,
            );
            return entry.transactionId == transaction.id
                ? line
                : l10n.editHistoryFeeEntry(line);
          }(),
          changes: [
            // A fee added by an edit of its transfer (or the losing version
            // of one), or a move into the shared book (Story 6.5): what it
            // was added as.
            if (!entry.isMove &&
                (entry.op == WriteOp.create ||
                    entry.op == WriteOp.moveIn ||
                    (entry.op == WriteOp.update && entry.before == null)))
              for (final field in const [
                HistoryField.amount,
                HistoryField.category,
              ])
                l10n.editHistoryValue(
                  _fieldLabel(
                    l10n,
                    HistoryFieldChange(
                      field: field,
                      before: entry.after,
                      after: entry.after,
                    ),
                  ),
                  _valueOf(context, field, entry.after),
                ),
            for (final change in historyChanges(entry))
              l10n.editHistoryChange(
                _fieldLabel(l10n, change),
                _valueOf(context, change.field, change.before),
                _valueOf(context, change.field, change.after),
              ),
          ],
          notKept: entry.rejectedVersion || _overwritten(entry),
        ),
      _HistoryBlock(
        key: const ValueKey('edit-history-create'),
        heading: heading(
          transaction.origin == TransactionOrigin.ai
              ? l10n.editHistoryViaAi(l10n.editHistoryCreate)
              : l10n.editHistoryCreate,
          transaction.createdBy,
          transaction.createdAt,
        ),
        changes: const [],
        notKept: false,
      ),
    ];
    return Column(
      key: const ValueKey('edit-history'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.editHistoryTitle,
            style: AppTypography.labelLg.copyWith(color: colors.onSurface),
          ),
        ),
        for (final block in blocks) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          block,
        ],
      ],
    );
  }

  bool _overwritten(HistoryEntry entry) {
    final lost = overwrittenEdits[entry.transactionId];
    return lost != null &&
        entry.editedBy == uid &&
        entry.editedAt.isAtSameMomentAs(lost);
  }

  static String _actionOf(AppLocalizations l10n, HistoryEntry entry) {
    if (entry.rejectedVersion) return l10n.editHistoryRejected;
    // A move into this zone (Story 6.5): "Đổi nơi ghi" when it shows where
    // it came from, a creation otherwise.
    if (entry.isMove) return l10n.editHistoryMove;
    return switch (entry.op) {
      WriteOp.create || WriteOp.moveIn => l10n.editHistoryCreate,
      WriteOp.delete => l10n.editHistoryDelete,
      WriteOp.restore => l10n.editHistoryRestore,
      _ => l10n.editHistoryUpdate,
    };
  }

  static String _fieldLabel(AppLocalizations l10n, HistoryFieldChange change) =>
      switch (change.field) {
        HistoryField.amount => l10n.editHistoryAmount,
        HistoryField.toAmount => l10n.editHistoryToAmount,
        HistoryField.category => l10n.recordCategoryLabel,
        HistoryField.account =>
          change.after is Transfer
              ? l10n.recordFromLabel
              : l10n.recordAccountLabel,
        HistoryField.destination => l10n.recordToLabel,
        HistoryField.date => l10n.recordDateLabel,
        HistoryField.note => l10n.recordNoteLabel,
        HistoryField.tags => l10n.recordTags,
      };

  String _valueOf(
    BuildContext context,
    HistoryField field,
    Transaction transaction,
  ) {
    final l10n = labels.l10n;
    final value = switch (field) {
      HistoryField.amount => formatMoney(transaction.amount, language),
      HistoryField.toAmount => switch (transaction) {
        Transfer(:final toAmount?) => formatMoney(toAmount, language),
        _ => '',
      },
      HistoryField.category => labels.storedCategoryOf(transaction) ?? '',
      HistoryField.account => switch (transaction) {
        Income(:final account) ||
        Expense(:final account) => labels.accountName(account),
        Transfer(:final from) => labels.accountName(from),
      },
      HistoryField.destination => switch (transaction) {
        Transfer(:final to) => labels.accountName(to),
        _ => '',
      },
      HistoryField.date => l10n.recordDateOther(
        formatDay(
          transaction.occurredOn.year,
          transaction.occurredOn.month,
          transaction.occurredOn.day,
          language,
        ),
        timeOfDayText(context, transaction.occurredAt),
      ),
      HistoryField.note => transaction.note.trim(),
      HistoryField.tags => [
        for (final tag in transaction.tags) '#$tag',
      ].join(' '),
    };
    return value.isEmpty ? l10n.editHistoryEmptyValue : value;
  }
}

/// One entry of the edit history: its [heading] (`label-md`,
/// `on-surface`), one line per change (`body-sm`, `on-surface-variant`),
/// and the "Không được giữ" tag when [notKept]; read as one node.
class _HistoryBlock extends StatelessWidget {
  const new({
    super.key,
    required this.heading,
    required this.changes,
    required this.notKept,
  });

  final String heading;
  final List<String> changes;
  final bool notKept;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final secondary = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Semantics(
      container: true,
      label: [
        heading,
        ...changes,
        if (notKept) l10n.editHistoryNotKept,
      ].join(bookSpokenSeparator),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading,
            style: AppTypography.labelMd.copyWith(color: colors.onSurface),
          ),
          for (final change in changes) Text(change, style: secondary),
          if (notKept) ...[
            const SizedBox(height: AppSpacing.spaceXs),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Symbols.history_rounded,
                  size: editHistoryTagIconSize,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.spaceXs),
                Flexible(
                  child: Text(
                    l10n.editHistoryNotKept,
                    style: AppTypography.labelSm.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
