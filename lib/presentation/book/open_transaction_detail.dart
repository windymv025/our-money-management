import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/transaction_detail.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

export 'package:our_money/presentation/book/transaction_detail.dart'
    show TransactionDetailResult;

/// Width of the side panel of S12 on an expanded window.
const double transactionDetailPanelWidth = 440;

/// Opens S12 for transaction [transactionId]: on an expanded window the
/// side panel on the right ([TransactionDetailPanel]); otherwise the child
/// route of the tab open (`/home/transaction/<id>` or
/// `/book/transaction/<id>`, [AppRoutes.transactionDetail]), or of S26
/// when it is open (`<S26>/transaction/<id>`), so the bottom bar keeps
/// that tab; from the review screen ([AppRoutes.syncReview]),
/// it goes to S12 below the book (returning `null` at once). The panel
/// fades in and out (the default 200 ms of [showGeneralDialog]).
///
/// Returns how S12 closed: [TransactionDetailResult.deleted] once the
/// transaction was deleted there, otherwise `null`. Once S12 closes, the
/// focus goes back to [returnFocus] (the row that opened it), except after
/// a delete: the caller then moves it to the next row.
Future<TransactionDetailResult?> showTransactionDetail(
  BuildContext context, {
  required String transactionId,
  FocusNode? returnFocus,
}) async {
  final TransactionDetailResult? result;
  if (windowClassOf(context) == WindowClass.expanded) {
    final l10n = AppLocalizations.of(context);
    result = await showGeneralDialog<TransactionDetailResult>(
      context: context,
      barrierDismissible: true,
      barrierLabel: l10n.commonClose,
      // The scrim of every dialog of the app (`scrim` at its opacity).
      barrierColor:
          Theme.of(context).dialogTheme.barrierColor ?? context.appColors.scrim,
      pageBuilder: (_, _, _) =>
          TransactionDetailPanel(transactionId: transactionId),
      transitionBuilder: (_, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    );
  } else {
    final router = GoRouter.of(context);
    final location = router.state.uri.path;
    if (location == AppRoutes.syncReview) {
      // A root route above the shell: S12 opens in the book instead of on
      // top of it, so the shell is never built twice.
      router.go(
        AppRoutes.transactionDetail(AppDestination.book, transactionId),
      );
      return null;
    }
    if (AppRoutes.isAccountDetailPath(location)) {
      // Below S26, so Back returns to it and the tab stays.
      result = await context.push<TransactionDetailResult>(
        AppRoutes.transactionDetailBelow(location, transactionId),
      );
    } else {
      final tab =
          location == AppRoutes.book ||
              location.startsWith('${AppRoutes.book}/')
          ? AppDestination.book
          : AppDestination.home;
      result = await context.push<TransactionDetailResult>(
        AppRoutes.transactionDetail(tab, transactionId),
      );
    }
  }
  if (result != TransactionDetailResult.deleted &&
      returnFocus != null &&
      returnFocus.context != null) {
    returnFocus.requestFocus();
  }
  return result;
}

/// The side panel of S12 on an expanded window: as tall as the window and
/// [transactionDetailPanelWidth] wide on the right, `surface-container-
/// lowest` with `rounded.xl` corners on its left and the `level-3` shadow;
/// "Chi tiết Giao dịch" (`headline-sm`) with [TransactionDetailActions]
/// (Sao chép) and a ✕ at the top, then [TransactionDetailView] and, at the
/// bottom, the [TransactionDetailBottomBar] (Xoá left, Sửa right). Escape, ✕
/// and a tap outside close it.
class TransactionDetailPanel extends StatelessWidget {
  /// Creates the panel of transaction [transactionId].
  const new({super.key, required this.transactionId});

  /// The ID of the transaction shown.
  final String transactionId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final width = math.min(
      transactionDetailPanelWidth,
      MediaQuery.sizeOf(context).width,
    );
    const radius = BorderRadius.horizontal(left: Radius.circular(AppRadius.xl));
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: SizedBox(
        key: const ValueKey('transaction-detail-panel'),
        width: width,
        height: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: radius,
            boxShadow: context.appElevation.level3,
          ),
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: l10n.transactionDetailTitle,
            child: Material(
              type: MaterialType.transparency,
              child: SafeArea(
                left: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.spaceLg,
                        AppSpacing.spaceMd,
                        AppSpacing.spaceSm,
                        0,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                l10n.transactionDetailTitle,
                                style: AppTypography.headlineSm.copyWith(
                                  color: colors.onSurface,
                                ),
                              ),
                            ),
                          ),
                          TransactionDetailActions(
                            transactionId: transactionId,
                          ),
                          IconButton(
                            key: const ValueKey('transaction-detail-close'),
                            tooltip: l10n.commonClose,
                            icon: const Icon(Symbols.close_rounded),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TransactionDetailView(
                        transactionId: transactionId,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.spaceLg,
                        ),
                        onClose: (result) => Navigator.of(context).pop(result),
                      ),
                    ),
                    TransactionDetailBottomBar(
                      transactionId: transactionId,
                      onClose: (result) => Navigator.of(context).pop(result),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
