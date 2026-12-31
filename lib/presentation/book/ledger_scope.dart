// The book (S13, S14) and the details of an account (S26) are one page with
// two sources: these helpers give its parts the source of theirs, the book
// for a `null` account ID.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:our_money/domain/reports/book_filter.dart';
import 'package:our_money/presentation/accounts/account_page_providers.dart';
import 'package:our_money/presentation/book/book_providers.dart';

/// The page of account [accountId], or the book.
ProviderListenable<BookView?> ledgerViewProvider(String? accountId) =>
    accountId == null ? bookViewProvider : accountBookViewProvider(accountId);

/// The search and filters of the page of account [accountId], or of the
/// book.
ProviderListenable<BookFilter> ledgerFilterProvider(String? accountId) =>
    accountId == null ? bookFilterProvider : accountFilterProvider(accountId);

/// What changes [ledgerFilterProvider].
LedgerFilterActions ledgerFilterActions(WidgetRef ref, String? accountId) =>
    accountId == null
    ? ref.read(bookFilterProvider.notifier)
    : ref.read(accountFilterProvider(accountId).notifier);

/// Shows the range [step] after the one of [view] (before it when negative).
void stepLedger(WidgetRef ref, BookView view, int step) {
  final accountId = view.accountId;
  if (accountId == null) {
    ref.read(bookSelectionProvider.notifier).step(step, shown: view);
  } else {
    ref.read(accountPageSelectionProvider(accountId).notifier).step(step);
  }
}
