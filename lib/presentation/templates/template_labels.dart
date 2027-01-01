// What a transaction template shows besides its name (Story 3.14), shared
// by the rows of S31 and the chips of the template row of the record form.

import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

/// Size of the round icon of a template (DESIGN `template-chip`
/// `iconSize`).
const double templateIconSize = 40;

/// Size of the glyph in the round icon of a template.
const double templateIconGlyphSize = 20;

/// The glyph of a template of [kind]: the arrows of the quick record
/// buttons.
IconData templateKindIcon(TransactionKind kind) => switch (kind) {
  TransactionKind.income => Symbols.arrow_downward_rounded,
  TransactionKind.expense => Symbols.arrow_upward_rounded,
  TransactionKind.transfer => Symbols.swap_horiz_rounded,
};

/// The name of account [id] when it is in [snapshot] and not deleted,
/// otherwise `null` (a deleted account is left out of the detail line).
String? _liveAccountName(LedgerSnapshot snapshot, String? id) {
  if (id == null) return null;
  final account = snapshot.account(id);
  if (account == null || account.deletedAt != null) return null;
  return account.name;
}

/// The accounts part of the detail line of [template]: the account of an
/// income or expense, "Nguồn → Đích" for a transfer (only the side still
/// there when the other was deleted), or `null` when none is left.
String? _accountsPart(
  AppLocalizations l10n,
  LedgerSnapshot snapshot,
  TransactionTemplate template,
) {
  final from = _liveAccountName(snapshot, template.accountId);
  if (template.kind != TransactionKind.transfer) return from;
  final to = _liveAccountName(snapshot, template.toAccountId);
  if (from != null && to != null) return l10n.templateDetailTransfer(from, to);
  return from ?? to;
}

String _joined(AppLocalizations l10n, String? amount, String? accounts) {
  if (amount != null && accounts != null) {
    return l10n.templateDetailAmountAccount(amount, accounts);
  }
  return amount ?? accounts ?? '';
}

/// The detail line of [template] (DESIGN `template-chip` subtitle):
/// "45.000 ₫ · Ví", "2.000.000 ₫ · Bank → Ví" for a transfer; without the
/// amount when the template has none, without an account that was
/// deleted. Empty when nothing is left.
String templateDetail(
  AppLocalizations l10n,
  AppLanguage language,
  LedgerSnapshot snapshot,
  TransactionTemplate template,
) {
  final amount = template.amount;
  return _joined(
    l10n,
    amount == null ? null : formatMoney(amount, language),
    _accountsPart(l10n, snapshot, template),
  );
}

/// What a screen reader says for [template]: its name and its detail line,
/// the amount as spoken ("Đi chợ, 45.000 đồng · Ví"), in one sentence.
String templateSpokenLabel(
  AppLocalizations l10n,
  AppLanguage language,
  LedgerSnapshot snapshot,
  TransactionTemplate template,
) {
  final amount = template.amount;
  final detail = _joined(
    l10n,
    amount == null ? null : spokenMoney(l10n, language, amount),
    _accountsPart(l10n, snapshot, template),
  );
  return detail.isEmpty
      ? template.name
      : l10n.templateChipSpoken(template.name, detail);
}

/// The round icon of a template of [kind] (DESIGN `template-chip`): the
/// glyph of its kind in `on-primary-fixed-variant` on `primary-fixed`.
/// Screen readers skip it: the name is always next to it.
class TemplateKindIcon extends StatelessWidget {
  /// Creates the icon of a template of [kind].
  const new(this.kind, {super.key});

  /// The kind of the template.
  final TransactionKind kind;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return ExcludeSemantics(
      child: Container(
        width: templateIconSize,
        height: templateIconSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.primaryFixed,
          shape: BoxShape.circle,
        ),
        child: Icon(
          templateKindIcon(kind),
          size: templateIconGlyphSize,
          color: colors.onPrimaryFixedVariant,
        ),
      ),
    );
  }
}
