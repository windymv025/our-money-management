import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_excel.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/events/event_excel_labels.dart';
import 'package:our_money/presentation/events/events_providers.dart';

/// Hands the Excel file of event [eventId] to the user (Story 15.6): the
/// numbers, guests and costs the member can see, in the language of the app.
/// Built on the device; works offline. A failure shows a snackbar.
Future<void> shareEventExport(
  BuildContext context,
  WidgetRef ref,
  String eventId,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final event = ref.read(eventProvider(eventId));
  final household = ref.read(currentHouseholdProvider).value;
  var shared = false;
  if (event != null && household != null) {
    try {
      final goldTypes =
          ref.read(householdGoldTypesProvider).value ?? const <GoldType>[];
      final file = eventExportFile(
        event,
        ref.read(bookSnapshotProvider),
        mainCurrency: household.mainCurrency,
        labels: eventExcelLabelsOf(l10n),
        goldTypes: goldTypes,
      );
      shared = await ref.read(fileSharerProvider).share([file]);
    } on Object {
      shared = false;
    }
  }
  if (!shared) {
    messenger?.showSnackBar(
      SnackBar(content: Text(l10n.eventsExcelExportFailed)),
    );
  }
}

/// Hands the empty event template to the user (Story 15.6): the household's
/// categories and accounts as drop-downs; [type], when the event is known,
/// picks the fixed relations. Built on the device; works offline.
Future<void> shareEventTemplate(
  BuildContext context,
  WidgetRef ref, {
  EventType? type,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  var shared = false;
  try {
    shared = await ref.read(fileSharerProvider).share([
      eventTemplateFileFor(
        ref.read(bookSnapshotProvider),
        l10n,
        type: type,
        goldTypes:
            ref.read(householdGoldTypesProvider).value ?? const <GoldType>[],
      ),
    ]);
  } on Object {
    shared = false;
  }
  if (!shared) {
    messenger?.showSnackBar(
      SnackBar(content: Text(l10n.eventsExcelTemplateFailed)),
    );
  }
}
