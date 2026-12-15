import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/proposals/confirm_proposal.dart';
import 'package:our_money/domain/proposals/proposal_card.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart'
    show categoryKindOf;
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Key of the amount field of the edit sheet.
const ValueKey<String> proposalEditAmountKey = ValueKey('proposal-edit-amount');

/// Key of the account row of the edit sheet.
const ValueKey<String> proposalEditAccountKey = ValueKey(
  'proposal-edit-account',
);

/// Key of the destination row of the edit sheet.
const ValueKey<String> proposalEditToAccountKey = ValueKey(
  'proposal-edit-to-account',
);

/// Key of the category row of the edit sheet.
const ValueKey<String> proposalEditCategoryKey = ValueKey(
  'proposal-edit-category',
);

/// Key of the date row of the edit sheet.
const ValueKey<String> proposalEditDateKey = ValueKey('proposal-edit-date');

/// Key of the note field of the edit sheet.
const ValueKey<String> proposalEditNoteKey = ValueKey('proposal-edit-note');

/// Key of the button that closes the edit sheet with the values.
const ValueKey<String> proposalEditDoneKey = ValueKey('proposal-edit-done');

/// The amount of [values] as typed in the amount field: plain digits with
/// a `.` before the decimals of the currency.
String amountFieldText(ProposalValues values) {
  final digits = minorDigitsOf(values.currency);
  final minor = values.amount.abs();
  final sign = values.amount < 0 ? '-' : '';
  if (digits == 0) return '$sign$minor';
  var unit = 1;
  for (var i = 0; i < digits; i++) {
    unit *= 10;
  }
  final fraction = (minor % unit).toString().padLeft(digits, '0');
  return '$sign${minor ~/ unit}.$fraction';
}

/// Opens the sheet that edits the proposed [values] (the same fields as
/// S11: amount, account, category, date, note) and returns the edited
/// values, or `null` when it is closed without Xong.
Future<ProposalValues?> showProposalEditSheet(
  BuildContext context, {
  required ProposalValues values,
}) => showAppModalBottomSheet<ProposalValues>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => ProposalEditSheet(values: values),
);

/// The content of the edit sheet.
class ProposalEditSheet extends ConsumerStatefulWidget {
  /// Creates the sheet over [values].
  const new({super.key, required this.values});

  /// The values to start from.
  final ProposalValues values;

  @override
  ConsumerState<ProposalEditSheet> createState() => _ProposalEditSheetState();
}

class _ProposalEditSheetState extends ConsumerState<ProposalEditSheet> {
  late ProposalValues _values = widget.values;
  late final TextEditingController _amount = TextEditingController(
    text: amountFieldText(widget.values),
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.values.note,
  );
  bool _amountInvalid = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickAccount({required bool destination}) async {
    final household = shownHouseholdOf(ref.read(currentHouseholdProvider));
    final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
    if (household == null || snapshot == null) return;
    final current = destination ? _values.toAccountId : _values.accountId;
    final id = await showAccountPicker(
      context,
      snapshot: snapshot,
      mainCurrency: household.mainCurrency,
      language: ref.read(appLanguageProvider),
      canCreate: false,
      selectedId: current,
    );
    if (!mounted || id == null) return;
    final account = snapshot.account(id);
    final changesCurrency =
        !destination && account != null && account.currency != _values.currency;
    // The typed digits mean something else under other decimals: start over.
    if (changesCurrency) _amount.clear();
    setState(() {
      _values = destination
          ? _values.copyWith(toAccountId: id)
          : _values.copyWith(
              accountId: id,
              currency: account?.currency ?? _values.currency,
            );
    });
  }

  Future<void> _pickCategory() async {
    final household = shownHouseholdOf(ref.read(currentHouseholdProvider));
    final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
    final kind = categoryKindOf(_values.kind);
    if (household == null || snapshot == null || kind == null) return;
    final id = await showCategoryPicker(
      context,
      snapshot: snapshot,
      kind: kind,
      subcategoriesEnabled: household.subcategoriesEnabled,
      canManage: false,
      onOpenCategories: () {},
      selectedId: _values.categoryId,
    );
    if (!mounted || id == null) return;
    setState(() => _values = _values.copyWith(categoryId: id));
  }

  Future<void> _pickDate() async {
    final day = _values.occurredOn;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(day.year, day.month, day.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (!mounted || picked == null) return;
    setState(() {
      _values = _values.copyWith(
        occurredOn: CalendarDay(picked.year, picked.month, picked.day),
      );
    });
  }

  void _done() {
    final amount = parseAmountMinor(_amount.text, _values.currency);
    if (amount == null || amount == 0) {
      setState(() => _amountInvalid = true);
      return;
    }
    Navigator.of(context)
        .pop(_values.copyWith(amount: amount, note: _note.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final snapshot = ref.watch(ledgerStateProvider).value?.snapshot;
    final isTransfer = _values.kind == TransactionKind.transfer;
    String accountName(String? id) {
      if (id == null) return '';
      final account = snapshot?.account(id);
      return account?.name ?? l10n.bookMissingAccount;
    }

    final category = _values.categoryId;
    final categoryName = category == null || snapshot == null
        ? ''
        : (categoryLabel(
                snapshot,
                category,
                deletedSuffix: l10n.categoryDeletedSuffix,
              ) ??
              l10n.bookMissingCategory);
    final day = _values.occurredOn;
    final dateText = formatDay(day.year, day.month, day.day, language);

    Widget row(Key key, String label, String value, VoidCallback onTap) =>
        ListTile(
          key: key,
          title: Text(label),
          subtitle: Text(value),
          onTap: onTap,
        );

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: AppSpacing.spaceMd,
        right: AppSpacing.spaceMd,
        top: AppSpacing.spaceMd,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.spaceMd,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.proposalEditTitle,
            style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          TextField(
            key: proposalEditAmountKey,
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: InputDecoration(
              labelText: l10n.amountInputLabel,
              suffixText: currencySymbolOf(_values.currency),
              errorText: _amountInvalid ? l10n.proposalAmountInvalid : null,
            ),
            onChanged: (_) {
              if (_amountInvalid) setState(() => _amountInvalid = false);
            },
          ),
          row(
            proposalEditAccountKey,
            isTransfer ? l10n.recordFromLabel : l10n.recordAccountLabel,
            accountName(_values.accountId),
            () => unawaited(_pickAccount(destination: false)),
          ),
          if (isTransfer)
            row(
              proposalEditToAccountKey,
              l10n.recordToLabel,
              accountName(_values.toAccountId),
              () => unawaited(_pickAccount(destination: true)),
            )
          else
            row(
              proposalEditCategoryKey,
              l10n.recordCategoryLabel,
              categoryName,
              () => unawaited(_pickCategory()),
            ),
          row(
            proposalEditDateKey,
            l10n.recordDateLabel,
            _values.occurredTime == null
                ? dateText
                : '$dateText ${_values.occurredTime}',
            () => unawaited(_pickDate()),
          ),
          TextField(
            key: proposalEditNoteKey,
            controller: _note,
            decoration: InputDecoration(labelText: l10n.recordNoteLabel),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          FilledButton(
            key: proposalEditDoneKey,
            onPressed: _done,
            child: Text(l10n.proposalEditDone),
          ),
        ],
      ),
    );
  }
}
