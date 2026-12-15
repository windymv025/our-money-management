import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/shell/keyboard_hub.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The widest the `record-form-panel` dialog gets (DESIGN
/// `record-form-panel` `dialogMaxWidth`).
const double recordFormPanelMaxWidth = 560;

/// The tallest the `record-form-panel` dialog gets.
const double recordFormPanelMaxHeight = 760;

/// Opens S11 for a new transaction of [kind]: on an expanded window the
/// `record-form-panel` dialog (no numeric keypad), otherwise the
/// full-screen route [AppRoutes.newTransaction]; filled from template
/// [templateId] when given (Story 3.14). Once the form closes, however it
/// closes, the focus goes back to [returnFocus] (the button or template
/// chip that opened it).
///
/// With [date] (a day heading) the form starts on that day; with
/// [accountId] (money account details) it starts with that account, while a
/// new transaction may use it (Story 4.12). With [eventId] (S49, Story 15.3)
/// it starts linked to that event, filled from [eventPrefill] (a planned
/// cost) when given.
Future<void> openRecordForm(
  BuildContext context, {
  required TransactionKind kind,
  FocusNode? returnFocus,
  String? templateId,
  TransferPrefill? transferPrefill,
  CalendarDay? date,
  String? accountId,
  String? eventId,
  EventCostPrefill? eventPrefill,
}) async {
  final expanded = windowClassOf(context) == WindowClass.expanded;
  final hub = _hubOf(context, expanded);
  if (expanded) {
    await showDialog<void>(
      context: context,
      builder: (_) => RecordFormPanel(
        kind: kind,
        templateId: templateId,
        transferPrefill: transferPrefill,
        date: date,
        accountId: accountId,
        eventId: eventId,
        eventPrefill: eventPrefill,
      ),
    );
  } else {
    await context.push<void>(
      AppRoutes.newTransaction(
        kind,
        templateId: templateId,
        fromAccountId: transferPrefill?.fromAccountId,
        toAccountId: transferPrefill?.toAccountId,
        amountMinor: transferPrefill?.amountMinor,
        date: date,
        accountId: accountId,
        eventId: eventId,
        eventCategoryId: eventPrefill?.categoryId,
        eventNote: eventPrefill?.note,
        eventAmountMinor: eventPrefill?.amountMinor,
        eventAccountId: eventPrefill?.accountId,
      ),
    );
  }
  _returnFocus(hub, returnFocus);
}

/// The hub of the app for a form opened in a panel (Story 11.5), with the
/// row saved last forgotten; `null` for a full-screen form.
KeyboardHub? _hubOf(BuildContext context, bool expanded) {
  if (!expanded) return null;
  final hub = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(keyboardHubProvider)..savedTransactionId = null;
  return hub;
}

/// Gives the focus back once a form closed: to the row the panel just saved,
/// when the table shows it, otherwise to [returnFocus].
void _returnFocus(KeyboardHub? hub, FocusNode? returnFocus) {
  final saved = hub?.savedTransactionId;
  if (hub != null) hub.savedTransactionId = null;
  if (saved != null && hub!.focusRow(saved)) return;
  if (returnFocus != null && returnFocus.context != null) {
    returnFocus.requestFocus();
  }
}

/// Opens S11 editing the saved transaction [transactionId] ("Sửa Giao
/// dịch"): on an expanded window the `record-form-panel` dialog, otherwise
/// the full-screen route [AppRoutes.editTransaction]. Once the form closes,
/// however it closes, the focus goes back to [returnFocus] (the "Sửa"
/// button of S12).
Future<void> openEditForm(
  BuildContext context, {
  required String transactionId,
  FocusNode? returnFocus,
}) async {
  if (windowClassOf(context) == WindowClass.expanded) {
    await showDialog<void>(
      context: context,
      builder: (_) => RecordFormPanel(
        kind: TransactionKind.expense,
        transactionId: transactionId,
      ),
    );
  } else {
    await context.push<void>(AppRoutes.editTransaction(transactionId));
  }
  if (returnFocus != null && returnFocus.context != null) {
    returnFocus.requestFocus();
  }
}

/// Opens S11 as a copy of the saved transaction [transactionId] (Story 11.1,
/// "Sao chép Giao dịch"): filled and not saved. With [keepDate] it starts on
/// the day and time of the original, otherwise on now. On an expanded window
/// the `record-form-panel` dialog, otherwise the full-screen route. Once the
/// form closes the focus goes back to [returnFocus].
Future<void> openCopyForm(
  BuildContext context, {
  required String transactionId,
  required bool keepDate,
  FocusNode? returnFocus,
}) async {
  final expanded = windowClassOf(context) == WindowClass.expanded;
  final hub = _hubOf(context, expanded);
  if (expanded) {
    await showDialog<void>(
      context: context,
      builder: (_) => RecordFormPanel(
        kind: TransactionKind.expense,
        copyOfId: transactionId,
        copyKeepDate: keepDate,
      ),
    );
  } else {
    await context.push<void>(
      AppRoutes.newTransaction(
        TransactionKind.expense,
        copyOfId: transactionId,
        keepDate: keepDate,
      ),
    );
  }
  _returnFocus(hub, returnFocus);
}

/// DESIGN `record-form-panel` as a dialog (S11 opened on an expanded
/// window): `surface-container-lowest`, `rounded.xl` corners, `space-lg`
/// padding and the `level-3` shadow, at most [recordFormPanelMaxWidth]
/// wide, holding [RecordFormScreen] with `panel` on.
class RecordFormPanel extends StatelessWidget {
  /// Creates the dialog for a new transaction of [kind] (from template
  /// [templateId] when given), or editing [transactionId].
  const new({
    super.key,
    required this.kind,
    this.transactionId,
    this.templateId,
    this.transferPrefill,
    this.date,
    this.accountId,
    this.copyOfId,
    this.copyKeepDate = false,
    this.eventId,
    this.eventPrefill,
  });

  /// The event a new transaction starts linked to, or `null`.
  final String? eventId;

  /// What a planned cost fills in, or `null`.
  final EventCostPrefill? eventPrefill;

  /// The saved transaction a new one is copied from, or `null`.
  final String? copyOfId;

  /// Whether the copy keeps the day and time of the original.
  final bool copyKeepDate;

  /// The tab the form opens on.
  final TransactionKind kind;

  /// The saved transaction the form edits, or `null` for a new one.
  final String? transactionId;

  /// The template a new transaction starts from, or `null`.
  final String? templateId;

  /// The sides and amount a new transfer starts with, or `null`.
  final TransferPrefill? transferPrefill;

  /// The day a new transaction starts on, or `null`.
  final CalendarDay? date;

  /// The account a new transaction starts with, or `null`.
  final String? accountId;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.xl));
    return Dialog(
      key: const ValueKey('record-form-panel'),
      elevation: 0,
      backgroundColor: Colors.transparent,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(AppSpacing.spaceLg),
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: transactionId != null
            ? AppLocalizations.of(context).recordEditTitle
            : copyOfId != null
            ? AppLocalizations.of(context).recordCopyTitle
            : AppLocalizations.of(context).recordFormTitle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: recordFormPanelMaxWidth,
            maxHeight: recordFormPanelMaxHeight,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              borderRadius: radius,
              boxShadow: context.appElevation.level3,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceLg),
                child: SizedBox.expand(
                  child: RecordFormScreen(
                    kind: kind,
                    panel: true,
                    transactionId: transactionId,
                    templateId: templateId,
                    transferPrefill: transferPrefill,
                    date: date,
                    accountId: accountId,
                    copyOfId: copyOfId,
                    copyKeepDate: copyKeepDate,
                    eventId: eventId,
                    eventPrefill: eventPrefill,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens S11 by itself once per run of the app when a record draft is
/// left on the device (the app was stopped with the form open): as soon as
/// a ledger is open ([ledgerScopeProvider]) and the user may record
/// transactions, it looks for the draft of that user and household once
/// ([recordDraftCheckedProvider]) and opens the form, which fills itself
/// from the draft. Wraps the navigation shell; [child] is shown as is.
///
/// A form opened in this run (a reload of `/transaction/new/...` on the
/// web, which builds no shell) counts as the check.
class RecordDraftResumer extends ConsumerStatefulWidget {
  /// Creates the resumer around [child].
  const new({super.key, required this.child});

  /// The navigation shell.
  final Widget child;

  @override
  ConsumerState<RecordDraftResumer> createState() => _RecordDraftResumerState();
}

class _RecordDraftResumerState extends ConsumerState<RecordDraftResumer> {
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  /// Checks after the frame: providers do not change while widgets build.
  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      _check();
    });
  }

  void _check() {
    if (!mounted || ref.read(recordDraftCheckedProvider)) return;
    final scope = ref.read(ledgerScopeProvider);
    if (scope == null) return;
    final household = shownHouseholdOf(ref.read(currentHouseholdProvider));
    if (household == null ||
        household.id != scope.householdId ||
        !household.can(HouseholdPermission.recordTransactions)) {
      return;
    }
    ref.read(recordDraftCheckedProvider.notifier).markChecked();
    unawaited(_resume(scope));
  }

  Future<void> _resume(LedgerScope scope) async {
    final draft = await ref
        .read(recordDraftRepositoryProvider)
        .read(scope.uid, scope.householdId);
    if (draft == null || !mounted) return;
    await openRecordForm(context, kind: draft.kind);
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(ledgerScopeProvider, (_, _) => _schedule())
      ..listen(currentHouseholdProvider, (_, _) => _schedule());
    return widget.child;
  }
}
