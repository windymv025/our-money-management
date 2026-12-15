import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/recurring/recurring_use_cases.dart';
import 'package:our_money/domain/recurring/upcoming_occurrences.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/common/value_list.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'recurring_providers.g.dart';

/// The live recurring rules of the open household in the order of S32
/// ([liveRecurringRules]): `==` by value, so a change elsewhere in the ledger
/// (a transaction, an account name) notifies nobody.
@riverpod
ValueList<RecurringRule> recurringRules(Ref ref) =>
    ValueList(liveRecurringRules(ref.watch(bookSnapshotProvider)));

/// The occurrences coming up for those rules ([upcomingOccurrences], as of
/// today): `==` by value, so a ledger change that moves none notifies nobody.
@riverpod
ValueList<UpcomingOccurrence> upcomingRecurring(Ref ref) => ValueList(
  upcomingOccurrences(
    ref.watch(bookSnapshotProvider),
    ref.watch(appTodayProvider),
  ),
);
