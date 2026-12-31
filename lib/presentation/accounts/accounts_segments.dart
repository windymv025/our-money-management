import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/segmented_tabs.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The two parts of the Accounts tab (UX-DR442).
enum AccountsSegment {
  /// The shared accounts (S24, `/accounts`).
  accounts,

  /// The user's own private accounts (S29, `/accounts/funds`).
  funds,
}

/// A body for `DestinationPage(body:)` with the `segmented-tabs` "Tài khoản
/// chung · Tài khoản riêng" at its head ([segment] selected) and [inner]
/// below it.
DestinationBodyBuilder accountsSegmentBody(
  AccountsSegment segment,
  DestinationBodyBuilder inner,
) =>
    (context, padding) =>
        AccountsSegmentBody(segment: segment, inner: inner, padding: padding);

/// The head of the Accounts tab: the `segmented-tabs` and, under it, the
/// content of the segment ([inner], which scrolls).
class AccountsSegmentBody extends StatelessWidget {
  /// Creates the body, keeping [padding] clear of the bars.
  const new({
    super.key,
    required this.segment,
    required this.inner,
    this.padding = EdgeInsets.zero,
  });

  /// The segment shown.
  final AccountsSegment segment;

  /// Builds the content of the segment.
  final DestinationBodyBuilder inner;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            padding.left,
            padding.top + AppSpacing.spaceSm,
            padding.right,
            0,
          ),
          child: SegmentedTabs<AccountsSegment>(
            label: l10n.navAccounts,
            keyPrefix: 'accounts-segment',
            values: AccountsSegment.values,
            selected: segment,
            labelOf: (value) => switch (value) {
              AccountsSegment.accounts => l10n.accountsSegmentShared,
              AccountsSegment.funds => l10n.navFunds,
            },
            onSelected: (value) => context.go(switch (value) {
              AccountsSegment.accounts => AppRoutes.accounts,
              AccountsSegment.funds => AppRoutes.funds,
            }),
          ),
        ),
        Expanded(child: inner(context, padding.copyWith(top: 0))),
      ],
    );
  }
}
