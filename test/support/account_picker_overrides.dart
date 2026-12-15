import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:our_money/domain/accounts/account_layout.dart' as layout;
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/reports/balances.dart' as balances;
import 'package:our_money/presentation/accounts/accounts_providers.dart'
    show AccountBalanceTable, accountBalancesProvider, accountLayoutProvider;

/// The provider overrides the `AccountPickerSheet` reads its layout and
/// balances from, worked out from [snapshot] in [mainCurrency].
List<Override> accountPickerOverrides(
  LedgerSnapshot snapshot, {
  String mainCurrency = 'VND',
}) => [
  accountLayoutProvider.overrideWithValue(
    layout.accountLayout(snapshot, mainCurrency),
  ),
  accountBalancesProvider.overrideWithValue(
    AccountBalanceTable(balances.accountBalances(snapshot)),
  ),
];
