import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'accounts_providers.g.dart';

/// Whether S24 shows its "Sắp xếp" mode (drag handles and Lên / Xuống
/// buttons). The menu on the top bar turns it on, "Xong" turns it off; it
/// resets when S24 closes.
@riverpod
class MoneyAccountsReordering extends _$MoneyAccountsReordering {
  @override
  bool build() => false;

  /// Turns the mode on.
  void enter() => state = true;

  /// Turns the mode off.
  void leave() => state = false;
}

/// Whether the `net-worth-chart` of S24 is open, kept for the session
/// (Story 4.18, UX-DR440): collapsed to its summary row until opened.
@Riverpod(keepAlive: true)
class NetWorthChartOpen extends _$NetWorthChartOpen {
  @override
  bool build() => false;

  /// Opens or collapses the chart.
  void toggle() => state = !state;
}
