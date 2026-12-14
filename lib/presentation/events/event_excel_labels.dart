import 'dart:ui' show Locale;

import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_excel.dart';
import 'package:our_money/domain/events/event_import.dart';
import 'package:our_money/domain/events/event_suggestions.dart';
import 'package:our_money/domain/events/guest_list.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/events/event_labels.dart';
import 'package:our_money/presentation/events/guest_labels.dart';

/// The words of the event Excel file in [l10n]: the sheet, column and choice
/// names, the guide and the summary lines.
EventExcelLabels eventExcelLabelsOf(AppLocalizations l10n) => EventExcelLabels(
  guestColumn: (column) => switch (column) {
    EventGuestColumn.name => l10n.eventsExcelColName,
    EventGuestColumn.relation => l10n.eventsExcelColRelation,
    EventGuestColumn.gift => l10n.eventsExcelColGift,
    EventGuestColumn.companions => l10n.eventsExcelColCompanions,
    EventGuestColumn.attendance => l10n.eventsExcelColAttendance,
    EventGuestColumn.giftVia => l10n.eventsExcelColGiftVia,
    EventGuestColumn.giftInKind => l10n.eventsExcelColGiftInKind,
    EventGuestColumn.note => l10n.eventsExcelColNote,
    EventGuestColumn.goldQuantity => l10n.eventsExcelColGoldQuantity,
    EventGuestColumn.goldType => l10n.eventsExcelColGoldType,
  },
  costColumn: (column) => switch (column) {
    EventCostColumn.date => l10n.eventsExcelColDate,
    EventCostColumn.content => l10n.eventsExcelColContent,
    EventCostColumn.category => l10n.eventsExcelColCategory,
    EventCostColumn.subcategory => l10n.eventsExcelColSubcategory,
    EventCostColumn.amount => l10n.eventsExcelColAmount,
    EventCostColumn.account => l10n.eventsExcelColAccount,
    EventCostColumn.note => l10n.eventsExcelColNote,
  },
  summaryItem: (item) => switch (item) {
    EventSummaryItem.name => l10n.eventsExcelSumName,
    EventSummaryItem.kind => l10n.eventsExcelSumKind,
    EventSummaryItem.startsOn => l10n.eventsExcelSumStarts,
    EventSummaryItem.endsOn => l10n.eventsExcelSumEnds,
    EventSummaryItem.venue => l10n.eventsExcelSumVenue,
    EventSummaryItem.status => l10n.eventsExcelSumStatus,
    EventSummaryItem.budget => l10n.eventsExcelSumBudget,
    EventSummaryItem.income => l10n.eventsExcelSumIncome,
    EventSummaryItem.spent => l10n.eventsExcelSumSpent,
    EventSummaryItem.net => l10n.eventsExcelSumNet,
    EventSummaryItem.budgetRemaining => l10n.eventsExcelSumBudgetLeft,
    EventSummaryItem.budgetOver => l10n.eventsExcelSumBudgetOver,
    EventSummaryItem.guestGiftTotal => l10n.eventsExcelSumGiftTotal,
    EventSummaryItem.giftDifference => l10n.eventsExcelSumGiftDifference,
    EventSummaryItem.guestCount => l10n.eventsExcelSumGuests,
    EventSummaryItem.attendeeCount => l10n.eventsExcelSumAttendees,
  },
  guideSheet: l10n.eventsExcelSheetGuide,
  guestsSheet: l10n.eventsExcelSheetGuests,
  costsSheet: l10n.eventsExcelSheetCosts,
  summarySheet: l10n.eventsExcelSheetSummary,
  listsSheet: l10n.eventsExcelSheetLists,
  summaryItemHeader: l10n.eventsExcelSumItem,
  summaryValueHeader: l10n.eventsExcelSumValue,
  versionLabel: l10n.eventsExcelVersionLabel,
  guideLines: [
    l10n.eventsExcelGuide1,
    l10n.eventsExcelGuide2,
    l10n.eventsExcelGuide3,
    l10n.eventsExcelGuide4,
  ],
  attendanceYes: l10n.eventsExcelAttendanceYes,
  attendanceNo: l10n.eventsExcelAttendanceNo,
  attendanceUnknown: l10n.eventsExcelAttendanceUnknown,
  viaCash: l10n.eventsExcelViaCash,
  viaTransfer: l10n.eventsExcelViaTransfer,
  statusPlanned: l10n.eventsExcelStatusPlanned,
  statusDone: l10n.eventsExcelStatusDone,
  kindOf: (event) => eventKindLabel(l10n, event),
);

/// The event file words of both languages of the app, so a file made in
/// either is read.
List<EventExcelLabels> allEventExcelLabels() => [
  eventExcelLabelsOf(lookupAppLocalizations(const Locale('vi'))),
  eventExcelLabelsOf(lookupAppLocalizations(const Locale('en'))),
];

/// The template file in the language of [l10n], built from [snapshot] with no
/// network: the drop-downs hold the relations (the fixed ones for [type], all
/// of them without it, and those the household used), the expense categories
/// that are not hidden and the accounts the member may use.
ExportFile eventTemplateFileFor(
  LedgerSnapshot snapshot,
  AppLocalizations l10n, {
  EventType? type,
  Iterable<GoldType> goldTypes = const [],
}) => eventTemplateFile(
  eventExcelLabelsOf(l10n),
  lists: eventTemplateListsOf(
    snapshot,
    goldTypes: goldTypes,
    relations: guestRelationSuggestions(
      snapshot,
      fixed: [
        for (final relation
            in type == null ? FixedRelation.values : fixedRelationsFor(type))
          fixedRelationLabel(l10n, relation),
      ],
    ),
  ),
);

/// The text of [problem] in [l10n].
String eventImportProblemText(
  AppLocalizations l10n,
  EventImportProblem problem,
) => switch (problem) {
  EventImportProblem.missingName => l10n.eventsExcelProblemMissingName,
  EventImportProblem.badAmount => l10n.eventsExcelProblemBadAmount,
  EventImportProblem.badCompanions => l10n.eventsExcelProblemBadCompanions,
  EventImportProblem.badDate => l10n.eventsExcelProblemBadDate,
  EventImportProblem.missingAccount => l10n.eventsExcelProblemMissingAccount,
  EventImportProblem.unknownAccount => l10n.eventsExcelProblemUnknownAccount,
  EventImportProblem.missingCategory => l10n.eventsExcelProblemMissingCategory,
  EventImportProblem.unknownCategory => l10n.eventsExcelProblemUnknownCategory,
  EventImportProblem.badAttendance => l10n.eventsExcelProblemBadAttendance,
  EventImportProblem.badGiftVia => l10n.eventsExcelProblemBadGiftVia,
  EventImportProblem.badNote => l10n.eventsExcelProblemBadNote,
  EventImportProblem.badGoldQuantity => l10n.eventsExcelProblemBadGoldQuantity,
  EventImportProblem.missingGold => l10n.eventsExcelProblemMissingGold,
  EventImportProblem.unknownGoldType => l10n.eventsExcelProblemUnknownGoldType,
  EventImportProblem.missingRate => l10n.eventsExcelProblemMissingRate,
  EventImportProblem.invalid => l10n.eventsExcelProblemInvalid,
};
