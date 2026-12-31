import 'dart:async';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/app_restart_scope.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/quick_record_location.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/device/shared_preferences_collapsed_groups_repository.dart';
import 'package:our_money/data/device/shared_preferences_record_draft_repository.dart';
import 'package:our_money/data/firestore/firestore_account_repository.dart';
import 'package:our_money/data/firestore/firestore_ai_connections_repository.dart';
import 'package:our_money/data/firestore/firestore_consent_repository.dart';
import 'package:our_money/data/firestore/firestore_currency_rates_repository.dart';
import 'package:our_money/data/firestore/firestore_gold_type_repository.dart';
import 'package:our_money/data/firestore/firestore_household_repository.dart';
import 'package:our_money/data/firestore/firestore_household_settings_repository.dart';
import 'package:our_money/data/firestore/firestore_local_data_repository.dart';
import 'package:our_money/data/firestore/firestore_market_prices_repository.dart';
import 'package:our_money/data/firestore/firestore_members_repository.dart';
import 'package:our_money/data/firestore/firestore_note_suggestion_repository.dart';
import 'package:our_money/data/firestore/firestore_private_receiving_publisher.dart';
import 'package:our_money/data/firestore/firestore_proposal_repository.dart';
import 'package:our_money/data/firestore/firestore_reminder_settings_repository.dart';
import 'package:our_money/data/firestore/firestore_user_settings_repository.dart';
import 'package:our_money/data/firestore/nutrition/firestore_nutrition_backend.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/outbox/firestore_outbox_server.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/data/firestore/outbox/outbox_storage.dart';
import 'package:our_money/data/firestore/sync/firestore_ledger_backend.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/data/import_export/sqlite_loader_io.dart'
    if (dart.library.js_interop) 'package:our_money/data/import_export/sqlite_loader_web.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_deletion.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_excel.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/event_link.dart' show eventIdOf;
import 'package:our_money/domain/events/event_totals.dart' show eventTotals;
import 'package:our_money/domain/events/event_use_cases.dart';
import 'package:our_money/domain/events/guest_use_cases.dart' show GuestDraft;
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/invite.dart';
import 'package:our_money/domain/import_export/csv_encoder.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/import_template.dart';
import 'package:our_money/domain/import_export/ledger_json.dart';
import 'package:our_money/domain/import_export/redo_checklist.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/amount_expression.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart'
    show NutritionBatch, PlanItemChange;
import 'package:our_money/domain/nutrition/shopping_range.dart'
    show MealRangePreset;
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/recurring/recurring_use_cases.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/domain/reports/account_detail.dart';
import 'package:our_money/domain/reports/account_expenses.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/reports/book_filter.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/reports/event_scope.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/reports/report_breakdowns.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_card.dart';
import 'package:our_money/presentation/accounts/account_detail_screen.dart';
import 'package:our_money/presentation/accounts/account_form_screen.dart';
import 'package:our_money/presentation/accounts/balance_adjustment_screen.dart';
import 'package:our_money/presentation/accounts/deleted_accounts_screen.dart';
import 'package:our_money/presentation/accounts/funds_screen.dart';
import 'package:our_money/presentation/accounts/money_accounts_screen.dart';
import 'package:our_money/presentation/accounts/price_strip.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/ai_connections/mcp_authorize_screen.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/presentation/applock/app_lock_controller.dart';
import 'package:our_money/presentation/auth/auth_error_banner.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/auth/sign_out_dialog.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart'
    show
        BookViewMode,
        bookFilterProvider,
        bookSelectionProvider,
        bookViewProvider;
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_summary.dart';
import 'package:our_money/presentation/book/book_table.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/open_transaction_detail.dart';
import 'package:our_money/presentation/book/transaction_detail.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/categories/categories_screen.dart';
import 'package:our_money/presentation/categories/category_form_screen.dart';
import 'package:our_money/presentation/categories/category_icon_picker.dart';
import 'package:our_money/presentation/categories/delete_category_screen.dart';
import 'package:our_money/presentation/common/bottom_action_bar.dart';
import 'package:our_money/presentation/common/category_icon.dart'
    show DuotoneIcon;
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/primary_tabs.dart';
import 'package:our_money/presentation/common/reorder_row.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/consent/consent_screen.dart';
import 'package:our_money/presentation/events/deleted_events_screen.dart';
import 'package:our_money/presentation/events/event_detail_screen.dart';
import 'package:our_money/presentation/events/event_excel_labels.dart';
import 'package:our_money/presentation/events/event_form_screen.dart';
import 'package:our_money/presentation/events/events_providers.dart'
    show EventDetailTab;
import 'package:our_money/presentation/events/events_screen.dart';
import 'package:our_money/presentation/gold/gold_labels.dart'
    show goldQuantityLine;
import 'package:our_money/presentation/home/home_balances.dart';
import 'package:our_money/presentation/home/home_body.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/home_screen_hint/home_screen_hint_sheet.dart';
import 'package:our_money/presentation/household/create_household_screen.dart';
import 'package:our_money/presentation/household/currency_rates_section.dart';
import 'package:our_money/presentation/household/household_hub.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/household/household_settings_screen.dart';
import 'package:our_money/presentation/household/household_switcher_sheet.dart';
import 'package:our_money/presentation/household/join_household_screen.dart';
import 'package:our_money/presentation/household/member_detail_screen.dart';
import 'package:our_money/presentation/household/members_providers.dart'
    show deleteHouseholdProvider;
import 'package:our_money/presentation/household/members_screen.dart';
import 'package:our_money/presentation/household/price_update_sheet.dart';
import 'package:our_money/presentation/import_export/export_labels.dart';
import 'package:our_money/presentation/import_export/export_sheet.dart';
import 'package:our_money/presentation/import_export/import_screen.dart';
import 'package:our_money/presentation/nutrition/meal_add_sheet.dart'
    show mealsAddButtonKey, mealsAddFoodKey, mealsAddSubmitKey;
import 'package:our_money/presentation/nutrition/meal_food_picker.dart'
    show mealsPickerFoodKey;
import 'package:our_money/presentation/nutrition/meal_item_sheet.dart'
    show mealsItemSheetKey, mealsStatusKey;
import 'package:our_money/presentation/nutrition/meal_plan_proposal_screen.dart'
    show mealPlanApplyKey;
import 'package:our_money/presentation/nutrition/meal_plan_proposal_views.dart'
    show mealPlanBannerKey;
import 'package:our_money/presentation/nutrition/meals_screen.dart'
    show mealsEmptyKey, mealsMenuKey, mealsMoreKey;
import 'package:our_money/presentation/nutrition/meals_today_card.dart'
    show mealsTodayCardKey;
import 'package:our_money/presentation/nutrition/nutrition_consent_screen.dart'
    show mealsConsentAcceptKey;
import 'package:our_money/presentation/nutrition/nutrition_deficit_card.dart';
import 'package:our_money/presentation/nutrition/nutrition_food_form_screen.dart'
    show mealsFoodFieldKey, mealsFoodSaveKey;
import 'package:our_money/presentation/nutrition/nutrition_foods_screen.dart'
    show NutritionFoodsBody, mealsFoodRowKey, mealsFoodsSearchKey;
import 'package:our_money/presentation/nutrition/nutrition_import_screen.dart'
    show
        mealsImportBackKey,
        mealsImportBatchUndoKey,
        mealsImportConsentKey,
        mealsImportDoneKey,
        mealsImportExistingKey,
        mealsImportFinishKey,
        mealsImportIssueKey,
        mealsImportNextKey,
        mealsImportPersonKey,
        mealsImportPickKey,
        mealsImportRunKey,
        mealsImportUndoConfirmKey;
import 'package:our_money/presentation/nutrition/nutrition_personal_tab.dart'
    show mealsPersonRoute;
import 'package:our_money/presentation/nutrition/nutrition_profile_form_screen.dart'
    show
        mealsProfileConsentKey,
        mealsProfileFieldKey,
        mealsProfilePurgeKey,
        mealsProfileSaveKey,
        mealsProfileSexKey;
import 'package:our_money/presentation/nutrition/nutrition_profile_purge_dialog.dart'
    show mealsProfilePurgeConfirmKey, mealsProfilePurgeNameKey;
import 'package:our_money/presentation/nutrition/nutrition_providers.dart'
    show
        liveFoodsProvider,
        liveProfilesProvider,
        mealItemProvider,
        nutritionEnabledProvider,
        nutritionImportsProvider,
        nutritionStateProvider,
        shoppingBoughtIdsProvider,
        shoppingListForProvider,
        shoppingRangeChoiceProvider,
        shownProfileProvider,
        weightLogOfProvider;
import 'package:our_money/presentation/nutrition/nutrition_settings_screen.dart'
    show mealsSwitchKey;
import 'package:our_money/presentation/nutrition/nutrition_shopping_tab.dart'
    show
        mealsShoppingClearConfirmKey,
        mealsShoppingPresetKey,
        mealsShoppingRangeKey,
        mealsShoppingShareKey;
import 'package:our_money/presentation/nutrition/nutrition_targets_card.dart'
    show mealsTargetsDailyKey;
import 'package:our_money/presentation/nutrition/nutrition_today_tab.dart'
    show mealsDayNextKey, mealsIntakeKey, mealsRowKey;
import 'package:our_money/presentation/nutrition/nutrition_week_table_card.dart';
import 'package:our_money/presentation/nutrition/nutrition_weight_card.dart'
    show mealsWeightAddKey, mealsWeightCardKey;
import 'package:our_money/presentation/nutrition/weight_chart.dart'
    show mealsWeightChartKey;
import 'package:our_money/presentation/nutrition/weight_sheet.dart'
    show mealsWeightKgKey, mealsWeightSaveKey;
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/recurring/recurring_form_screen.dart';
import 'package:our_money/presentation/recurring/recurring_screen.dart';
import 'package:our_money/presentation/reports/reports_providers.dart';
import 'package:our_money/presentation/reports/reports_screen.dart';
import 'package:our_money/presentation/settings/ai_connections_screen.dart'
    show
        aiConnectionRevokeConfirmKey,
        aiConnectionsConsentAcceptKey,
        aiConnectionsCreateConfirmKey,
        aiConnectionsCreateKey,
        aiConnectionsNameFieldKey,
        aiConnectionsServerUrlKey,
        aiConnectionsSwitchKey,
        tokenRevealDoneKey,
        tokenRevealKey,
        tokenRevealTokenKey;
import 'package:our_money/presentation/settings/color_theme_screen.dart';
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/fab_record.dart';
import 'package:our_money/presentation/shell/window_class.dart'
    show WindowClass;
import 'package:our_money/presentation/sync/offline_banner.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/sync/sync_review_screen.dart';
import 'package:our_money/presentation/templates/template_form_screen.dart';
import 'package:our_money/presentation/templates/templates_screen.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/trash/trash_screen.dart';
import 'package:our_money/presentation/update/update_required_screen.dart';
import 'package:our_money/services/announcement_messaging.dart';
import 'package:our_money/services/backend_target.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:our_money/services/file_sharer.dart';
import 'package:our_money/services/home_screen_hint_service.dart';
import 'package:our_money/services/impl/attachment_storage/firebase_attachment_storage.dart';
import 'package:our_money/services/impl/consent_gated_error_reporter.dart';
import 'package:our_money/services/impl/firebase/firebase_analytics_service.dart';
import 'package:our_money/services/impl/firebase/firebase_auth_service.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart';
import 'package:our_money/services/impl/home_screen_hint/browser_home_screen_hint_service.dart';
import 'package:our_money/services/impl/home_screen_hint/home_screen_hint_service.dart';
import 'package:our_money/services/impl/platform_error_sink.dart';
import 'package:our_money/services/import_file_picker.dart';
import 'package:our_money/services/quick_record_surface.dart';
import 'package:our_money/services/reminder_scheduler.dart';
import 'package:sqlite3/common.dart' show InMemoryFileSystem;

import 'support/fake_app_shortcuts.dart';
import 'support/fake_photo_picker.dart';
import 'support/fake_quick_notification.dart';
import 'support/fake_quick_record_surface.dart';
import 'support/fake_reminder_scheduler.dart';
import 'support/firestore_rest.dart';
import 'support/nutrition_workbook.dart';
import 'support/screenshots.dart';
import 'support/toggle_connectivity_service.dart';
import 'support/web_update_stub.dart';

const String _emulatorHostDefine = String.fromEnvironment('EMULATOR_HOST');

/// The name of the household the flow creates on S3.
const String _householdName = 'Nhà E2E';

/// The second household the invited person creates from S9 (Story 2.5).
const String _secondHouseholdName = 'Nhà E2E 2';

/// The period start day the flow picks on S3.
const int _periodStartDay = 5;

/// Automation tests always run on the Emulator Suite (project
/// `demo-ourmoney`), never on `dev` or `prod`. The target is set here, not
/// from `USE_EMULATOR`, so a run can never reach a real project. Only the
/// host can change (`EMULATOR_HOST=localhost` with `adb reverse` on a
/// physical device).
const BackendTarget _emulator = BackendTarget.emulator(
  emulatorHost: _emulatorHostDefine != ''
      ? _emulatorHostDefine
      : (kIsWeb ? webEmulatorHost : androidEmulatorHost),
);

/// The part of the flow this run takes, from `--dart-define=E2E_SHARD=<n>`.
///
/// Empty (the local QA run and the Android run) runs the whole flow. CI runs
/// shards '1' to '3' in parallel: each runs the common start (sign-up,
/// consent, the household, the invites), then only its own sections of
/// [_sectionShard], plus the earlier sections those need ([_alsoRunsIn]).
const String _shard = String.fromEnvironment('E2E_SHARD');

/// The CI shard of each section of the flow. A shard runs its sections in
/// the order of the flow. Balance the shards with the times the run reports
/// (`section_seconds` in build/integration_response_data.json); the numbers
/// below are from local web runs of 2026-12-15 (each shard also spends
/// about 110 s on the common start, and shards 2 and 3 about 15 s on
/// liveSyncAndOffline).
const Map<String, String> _sectionShard = {
  // Shard 1, about 480 s: the ledger chain, where each section reads what
  // the one before left (counts, totals, the last account used), and the
  // sections that need its accounts, transfer and funds.
  'liveSyncAndOffline': '1',
  'moneyAccounts': '1',
  'funds': '1',
  'categories': '1',
  'recordTransactions': '1',
  'recordTransfer': '1',
  'book': '1',
  'editDeleteRestore': '1',
  'editHistoryAndConflict': '1',
  'accountDetailAndAdjust': '1',
  'deleteAndRestoreAccount': '1',
  'export': '1',
  'deleteTestHousehold': '1',
  // Shard 2, about 450 s: AI and meals, the credit card, currencies and
  // gold, the imports, the account kinds, then the expanded window and the
  // settings up to the sign-out.
  'dayNotes': '2',
  'aiConnections': '2',
  'mealsEnable': '2',
  'mealsProfile': '2',
  'mealsFoods': '2',
  'mealsImport': '2',
  'mealsToday': '2',
  'mealsMark': '2',
  'mealsShopping': '2',
  'mealsWeight': '2',
  'mealsDeficit': '2',
  'mealsAiProposal': '2',
  'mealsDesktop': '2',
  'mealsPurge': '2',
  'aiProposals': '2',
  'mcpOauthConsent': '2',
  'desktopKeyboard': '2',
  'carryOver': '2',
  'creditCard': '2',
  'periodSettings': '2',
  'goldAccountFlow': '2',
  'marketPricesFlow': '2',
  'eventGoldFlow': '2',
  'importFromTemplate': '2',
  'importFromMoneyManager': '2',
  'accountKinds': '2',
  'expandedWindow': '2',
  'appLock': '2',
  'announcements': '2',
  'quickRecord': '2',
  'settingsAndSignOut': '2',
  // Shard 3, about 430 s: the category picker, templates, recurring rules,
  // budgets, events, receipt photos, and the book and report views over that
  // data.
  'categoryPickerEdit': '3',
  'templates': '3',
  'recurring': '3',
  'recurringGeneration': '3',
  'budgets': '3',
  'events': '3',
  'eventLinks': '3',
  'eventGuests': '3',
  'eventSummary': '3',
  'eventExcel': '3',
  'receiptPhotos': '3',
  'noteSuggestions': '3',
  'deleteCategory': '3',
  'bookRangeAndCalendar': '3',
  'bookWeeksAndMonths': '3',
  'bookSummary': '3',
  'bookFilter': '3',
  'dayHeadingRecord': '3',
  'reports': '3',
};

/// Sections that also run in other shards, without screenshots, because
/// later sections of those shards need what they create.
const Map<String, Set<String>> _alsoRunsIn = {
  // "Ví E2E" with an income of today, which most sections record on.
  'liveSyncAndOffline': {'2', '3'},
};

/// Whether the section [name] runs in this shard (always without a shard).
bool _runsHere(String name) {
  final own = _sectionShard[name];
  if (own == null) throw StateError('Section $name has no shard.');
  return _shard.isEmpty ||
      _shard == own ||
      (_alsoRunsIn[name]?.contains(_shard) ?? false);
}

/// Time since the flow started, for the section times.
final Stopwatch _flowClock = Stopwatch();

/// Seconds each section took, reported to the driver.
final Map<String, int> _sectionSeconds = {};

/// The first error Flutter reported in this run.
String? _firstFlutterError;

/// Runs the section [name] of the flow when it belongs to this shard, and
/// prints how long it took.
Future<void> _section(String name, Future<void> Function() body) async {
  if (!_runsHere(name)) return;
  final asPrerequisite = _shard.isNotEmpty && _shard != _sectionShard[name];
  // Only the section's own shard takes its screenshots, so the shards never
  // save the same screenshot twice.
  skipScreenshots = asPrerequisite;
  final watch = Stopwatch()..start();
  final binding = IntegrationTestWidgetsFlutterBinding.instance;
  // The test framework only counts the errors Flutter reports, at the end of
  // the whole flow; here the first one fails its section and says what it is.
  final reported = FlutterError.onError;
  void keepFirstError(FlutterErrorDetails details) {
    _firstFlutterError ??= '$details';
    reported?.call(details);
  }

  FlutterError.onError = keepFirstError;
  try {
    await body();
    if (_firstFlutterError case final error?) fail('In section $name: $error');
  } catch (error, stack) {
    // On web the driver shows no test output: the report data carries the
    // section and the error (CI prints it, see ci.yml).
    binding.reportData = {
      'section_seconds': _sectionSeconds,
      'failed_section': name,
      'error': '$error',
      'first_flutter_error': ?_firstFlutterError,
      'stack': '$stack'.split('\n').take(12).join('\n'),
    };
    rethrow;
  } finally {
    if (FlutterError.onError == keepFirstError) {
      FlutterError.onError = reported;
    }
  }
  skipScreenshots = false;
  _sectionSeconds[name] = watch.elapsed.inSeconds;
  binding.reportData = {'section_seconds': _sectionSeconds};
  final note = asPrerequisite ? ', prerequisite' : '';
  debugPrint(
    'E2E section $name: ${watch.elapsed.inSeconds} s '
    '(at ${_flowClock.elapsed.inSeconds} s$note)',
  );
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await const FirebaseBackendInitializer().initialize(_emulator);
    // The cache of AD-2 is asked for at start, before anything reads.
    final settings = FirebaseFirestore.instance.settings;
    expect(settings.cacheSizeBytes, Settings.CACHE_SIZE_UNLIMITED);
    expect(settings.persistenceEnabled, isTrue);
    if (kIsWeb) {
      expect(
        settings.webPersistentTabManager,
        isA<WebPersistentMultipleTabManager>(),
      );
    }
  });

  testWidgets('sign-in and consent on the Emulator, the navigation frame, '
      'settings, then sign-out', (tester) async {
    // Same flavor resolution as main(): `--flavor dev` on Android,
    // `--dart-define=FLAVOR=dev` on web.
    _flowClock.start();
    // In a shard, only shard 1 takes the screenshots of the common start.
    skipScreenshots = _shard.isNotEmpty && _shard != '1';
    final flavor = currentFlavor();
    expect(flavor, Flavor.dev);
    expect(Firebase.app().options.projectId, emulatorProjectId);
    // The flow reads the Vietnamese strings: the device (an Emulator or the
    // CI Chrome may be in English) is set to Vietnamese until the user
    // picks English on S34.
    tester.platformDispatcher.localesTestValue = const [Locale('vi', 'VN')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final l10n = await AppLocalizations.delegate.load(fallbackLocale);
    final l10nEn = await AppLocalizations.delegate.load(const Locale('en'));

    // A session from an earlier run on this device must not skip S1, and
    // the terms start at version 1 (no config/app).
    await FirebaseAuth.instance.signOut();
    await _deleteAppConfig();
    addTearDown(_deleteAppConfig);

    // The same error reporter, consent repository and analytics as the
    // app; collection stays off until consent.
    final reporter = ConsentGatedErrorReporter(
      sink: createPlatformErrorSink(flavor: flavor),
    );

    // The ledger syncs as in the app (Story 3.3), so signing out, leaving
    // and being removed run with its listeners open; its marks are cleared
    // with the cache.
    final syncMarks = SharedPreferencesSyncMarks();

    // The outbox as in the app (Story 3.3b): every ledger batch is kept on
    // the device until the server answers, and it is the pending-change
    // count; one cache epoch, moved on when the cache is cleared or lost.
    final cacheEpoch = SharedPreferencesCacheEpoch();

    // Sign-out reloads the page on web; here it only counts, so the test
    // keeps running.
    var reloads = 0;
    var restartReloads = 0;

    // Every invite text the app shares.
    final sharedTexts = <String>[];

    // Every link the app opens outside itself: the browser would take the
    // device away from the test (S43 goes back to the AI app this way).
    final openedLinks = <Uri>[];

    // The files of every export (Story 5.1), kept instead of shared.
    final sharedFiles = _KeptFiles();

    // The file the import screen "picks" (Story 9.1): the system picker
    // cannot be driven.
    final importPicker = _KeptPicker();

    // As in a Safari tab on an iPhone, on every platform: S5 shows once,
    // after the first consent.
    final homeScreenHint = _SafariIphoneTab();

    // Remote Config has no Emulator: the test plays it, starting from the
    // bundled defaults. The S7 button never opens Google Play (Android: a
    // counting launcher) or reloads the page (web: a stubbed
    // window.ourMoneyUpdate).
    final remoteConfig = _RemoteConfig();
    addTearDown(remoteConfig.close);
    final announcementMessaging = _FakeAnnouncementMessaging();
    // Stories 12.2 to 12.8: no notification, widget store, tile or shortcut
    // on the Emulator; the fakes play the system. The web has a Web Push
    // reminder and nothing of the Android surfaces.
    final reminderScheduler = FakeReminderScheduler(
      reminderMode: kIsWeb ? ReminderMode.webPush : ReminderMode.local,
      registration: kIsWeb
          ? const PushRegistration(
              token: 'e2e-web-push-token',
              timeZone: 'Asia/Ho_Chi_Minh',
            )
          : null,
    );
    final quickNotification = FakeQuickNotification(supported: !kIsWeb);
    final quickSurface = _AndroidOnlySurface();
    final appShortcuts = FakeAppShortcuts();
    var updateLaunches = 0;

    // The real browser service runs here: headless Chrome is not Safari on
    // an iPhone.
    if (kIsWeb) {
      final browser = createHomeScreenHintService();
      expect(browser, isA<BrowserHomeScreenHintService>());
      expect(browser.inIphoneSafariTab, isFalse);
      // Kept in localStorage: a new service (a later visit) sees it. The
      // browser profile is new for every run.
      expect(browser.wasShown, isFalse);
      browser.markShown();
      expect(createHomeScreenHintService().wasShown, isTrue);
    }

    // Offline is played by hand (Story 2.8): the banner, and the check
    // before every Command, follow it.
    final connectivity = ToggleConnectivityService();
    addTearDown(connectivity.close);
    final outbox = LedgerOutbox(
      storage: SessionAwareOutboxStorage(
        SharedPreferencesOutboxStorage(reporter: reporter),
        keepOnDevice: firestoreKeepsDataOnDevice,
      ),
      epoch: cacheEpoch,
      server: FirestoreOutboxServer(),
      reporter: reporter,
      isOnline: connectivity.isOnline,
    );
    // Nothing of an earlier run on this device.
    await outbox.clear();

    // In the app nothing reads Firestore before sign-in, so the
    // shared-computer choice still reaches the Firestore settings before
    // the instance exists. Not here on web: `useFirestoreEmulator` (in
    // setUpAll) created the instance with the persistent cache, so the
    // choice only changes the requested settings, not the cache in use
    // (docs/firebase-environments.md, Story 2.8).
    await tester.pumpWidget(
      AppRestartScope(
        // A restart reloads the page on web; here it only counts.
        reload: () => restartReloads++,
        overrides: [
          flavorProvider.overrideWithValue(flavor),
          backendTargetProvider.overrideWithValue(_emulator),
          errorReporterProvider.overrideWithValue(reporter),
          authServiceProvider.overrideWithValue(
            FirebaseAuthService(reporter: reporter),
          ),
          connectivityServiceProvider.overrideWithValue(connectivity),
          consentRepositoryProvider.overrideWithValue(
            FirestoreConsentRepository(
              reporter: reporter,
              connectivity: connectivity,
            ),
          ),
          userSettingsRepositoryProvider.overrideWithValue(
            FirestoreUserSettingsRepository(reporter: reporter),
          ),
          noteSuggestionRepositoryProvider.overrideWithValue(
            FirestoreNoteSuggestionRepository(reporter: reporter),
          ),
          householdRepositoryProvider.overrideWithValue(
            FirestoreHouseholdRepository(
              reporter: reporter,
              connectivity: connectivity,
            ),
          ),
          householdSettingsRepositoryProvider.overrideWithValue(
            FirestoreHouseholdSettingsRepository(reporter: reporter),
          ),
          linkOpenerProvider.overrideWithValue((uri) async {
            openedLinks.add(uri);
            return true;
          }),
          aiConnectionsRepositoryProvider.overrideWithValue(
            FirestoreAiConnectionsRepository(
              reporter: reporter,
              connectivity: connectivity,
            ),
          ),
          proposalRepositoryProvider.overrideWithValue(
            FirestoreProposalRepository(reporter: reporter),
          ),
          nutritionBackendProvider.overrideWithValue(
            FirestoreNutritionBackend(
              marks: syncMarks,
              reporter: reporter,
              connectivity: connectivity,
            ),
          ),
          currencyRatesRepositoryProvider.overrideWithValue(
            FirestoreCurrencyRatesRepository(reporter: reporter),
          ),
          goldTypeRepositoryProvider.overrideWithValue(
            FirestoreGoldTypeRepository(reporter: reporter),
          ),
          marketPricesRepositoryProvider.overrideWithValue(
            FirestoreMarketPricesRepository(),
          ),
          membersRepositoryProvider.overrideWithValue(
            FirestoreMembersRepository(
              reporter: reporter,
              connectivity: connectivity,
            ),
          ),
          accountRepositoryProvider.overrideWithValue(
            FirestoreAccountRepository(
              reporter: reporter,
              connectivity: connectivity,
            ),
          ),
          // The system share sheet would leave the app: the test keeps
          // the text instead.
          textSharerProvider.overrideWithValue((text) async {
            sharedTexts.add(text);
            return true;
          }),
          // The share sheet or the download would leave the app: the test
          // keeps the files instead.
          fileSharerProvider.overrideWithValue(sharedFiles),
          photoPickerProvider.overrideWithValue(FakePhotoPicker()),
          // The real Storage adapter, on the Storage Emulator.
          attachmentStorageProvider.overrideWithValue(
            FirebaseAttachmentStorage(),
          ),
          importFilePickerProvider.overrideWithValue(importPicker),
          localDataRepositoryProvider.overrideWithValue(
            FirestoreLocalDataRepository(
              reporter: reporter,
              marks: syncMarks,
              epoch: cacheEpoch,
            ),
          ),
          ledgerBackendProvider.overrideWithValue(
            FirestoreLedgerBackend(
              marks: syncMarks,
              reporter: reporter,
              outbox: outbox,
              epoch: cacheEpoch,
            ),
          ),
          // As in bootstrap: the receiving fields of the member of the open
          // ledger (Story 6.1).
          privateReceivingPublisherProvider.overrideWith((ref) {
            final scope = ref.watch(ledgerScopeProvider);
            return scope == null
                ? null
                : FirestorePrivateReceivingPublisher(
                    householdId: scope.householdId,
                    uid: scope.uid,
                    reporter: reporter,
                  );
          }),
          pendingChangesRepositoryProvider.overrideWithValue(outbox),
          syncIssuesRepositoryProvider.overrideWithValue(outbox),
          collapsedGroupsRepositoryProvider.overrideWithValue(
            SessionAwareCollapsedGroupsRepository(
              SharedPreferencesCollapsedGroupsRepository(),
              keepOnDevice: firestoreKeepsDataOnDevice,
            ),
          ),
          // As the app keeps it: a draft of S11 survives a restart.
          recordDraftRepositoryProvider.overrideWithValue(
            SessionAwareRecordDraftRepository(
              SharedPreferencesRecordDraftRepository(),
              keepOnDevice: firestoreKeepsDataOnDevice,
            ),
          ),
          pageReloaderProvider.overrideWithValue(() => reloads++),
          homeScreenHintServiceProvider.overrideWithValue(homeScreenHint),
          featureFlagsProvider.overrideWithValue(remoteConfig),
          reminderSchedulerProvider.overrideWithValue(reminderScheduler),
          reminderSettingsRepositoryProvider.overrideWithValue(
            FirestoreReminderSettingsRepository(reporter: reporter),
          ),
          quickNotificationProvider.overrideWithValue(quickNotification),
          quickRecordSurfaceProvider.overrideWithValue(quickSurface),
          appShortcutsProvider.overrideWithValue(appShortcuts),
          // Story 12.9: no FCM on the Emulator; the test plays the taps.
          announcementMessagingProvider.overrideWithValue(
            announcementMessaging,
          ),
          // On web the real launcher runs (updateWebApp, then
          // window.ourMoneyUpdate, stubbed below); on Android it would open
          // Google Play, so it only counts.
          if (!kIsWeb)
            appUpdateLauncherProvider.overrideWithValue(() async {
              updateLaunches++;
              return true;
            }),
          analyticsServiceProvider.overrideWithValue(
            kIsWeb ? const NoopAnalyticsService() : FirebaseAnalyticsService(),
          ),
        ],
        child: const OurMoneyApp(),
      ),
    );
    await _pumpUntilFound(tester, find.byType(SignInScreen));
    expect(find.text(l10n.authContinueWithGoogle), findsOneWidget);
    expect(find.text(l10n.authSignInWithEmail), findsOneWidget);
    expect(find.text(l10n.authCreateAccountWithEmail), findsOneWidget);
    await takeScreenshot(binding, tester, '01-sign-in');

    // On web (CI), as on a shared computer.
    if (kIsWeb) {
      await _tap(tester, find.text(l10n.authSharedDevice));
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
      );
    }

    // Create an account with a new email: S2 comes before the app.
    final email = 'e2e-${DateTime.now().millisecondsSinceEpoch}@example.com';
    const password = 'e2e-pass';
    await _tap(tester, find.text(l10n.authCreateAccountWithEmail));
    await tester.enterText(_field(l10n.authEmailLabel), email);
    await tester.enterText(_field(l10n.authPasswordLabel), password);
    await _tap(tester, find.text(l10n.authCreateAccount).last);
    await _pumpUntilFound(tester, find.byType(ConsentScreen));
    expect(FirebaseAuth.instance.currentUser?.email, email);
    final uid = FirebaseAuth.instance.currentUser!.uid;
    // The shared-computer choice asked for a memory cache. This checks only
    // the requested setting: on the Emulator on web the Firestore instance
    // already exists with the persistent cache, which stays in use.
    if (kIsWeb) {
      expect(FirebaseFirestore.instance.settings.persistenceEnabled, isFalse);
    }
    expect(find.text(l10n.consentTitle), findsOneWidget);
    expect(_switchOf(tester, l10n.consentAnalyticsTitle).value, isFalse);
    expect(_switchOf(tester, l10n.consentErrorReportsTitle).value, isFalse);
    await takeScreenshot(binding, tester, '02-consent');

    // Error reports stay off until consent (AD-17).
    expect(reporter.isCollectionEnabled, isFalse);
    if (!kIsWeb) {
      expect(
        FirebaseCrashlytics.instance.isCrashlyticsCollectionEnabled,
        isFalse,
      );
    }

    // The Command runs on the Functions Emulator when functions/ is built.
    // CI web does not build it yet: there the records are written over REST
    // instead, as the Command would (docs/firebase-environments.md).
    final viaCommand = await _commandIsLoaded(recordConsentCommand);

    // Turn on error reports only, then agree.
    await _tap(tester, find.text(l10n.consentErrorReportsTitle));
    expect(_switchOf(tester, l10n.consentErrorReportsTitle).value, isTrue);
    await _agree(tester, l10n, viaCommand: viaCommand, uid: uid, version: 1);

    // No household yet: S3 replaces the old "Chưa có Hộ" Home, with day 1
    // and VND suggested.
    await _pumpUntilFound(tester, find.byType(CreateHouseholdScreen));
    expect(find.byType(AppShell), findsNothing);
    expect(find.text(l10n.createHouseholdPeriodDay(1)), findsOneWidget);
    expect(find.text(l10n.currencyNameVnd), findsOneWidget);
    expect(find.text(l10n.createHouseholdHaveInvite), findsOneWidget);
    await takeScreenshot(binding, tester, '02c-create-household');

    // "Nhà E2E", periods from day 5, VND kept.
    final householdViaCommand = await _commandIsLoaded(createHouseholdCommand);
    await tester.enterText(find.byType(TextFormField), _householdName);
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const ValueKey('create-household-period')));
    await tester.tap(
      find.text(l10n.createHouseholdPeriodDay(_periodStartDay)).last,
    );
    await tester.pumpAndSettle();
    expect(
      find.text(l10n.createHouseholdPeriodDay(_periodStartDay)),
      findsOneWidget,
    );
    await _createHousehold(
      tester,
      l10n,
      viaCommand: householdViaCommand,
      uid: uid,
    );

    // S5 opens once over the app ("Thêm vào màn hình chính"); "Đóng"
    // closes it.
    await _pumpUntilFound(tester, find.byType(HomeScreenHintSheet));
    expect(homeScreenHint.marks, 1);
    expect(find.text(l10n.homeScreenHintTitle), findsOneWidget);
    await takeScreenshot(binding, tester, '02d-home-screen-hint');
    await _tap(
      tester,
      find.descendant(
        of: find.byType(HomeScreenHintSheet),
        matching: find.widgetWithText(TextButton, l10n.commonClose),
      ),
    );
    expect(find.byType(HomeScreenHintSheet), findsNothing);
    await _pumpUntilFound(
      tester,
      find.byKey(const ValueKey('period-card-eyebrow')),
    );
    await _expectNewHome(tester, l10n);
    await takeScreenshot(binding, tester, '03-home');
    await takeScreenshot(binding, tester, 'calm_home');
    await _expectQuickEntryTiles(tester, binding, l10n);

    // The Command wrote the household, the owner, the membership, both
    // settings and the default categories; the user reads them, and no
    // client may write them.
    await _expectHouseholdOnServer(
      tester,
      uid: uid,
      withCategories: householdViaCommand,
    );

    // min_app_version is raised above this build while the app is open: S7
    // replaces the whole app; its button starts the update.
    remoteConfig.setMinAppVersion('999.0.0');
    await _pumpUntilFound(tester, find.byType(UpdateRequiredScreen));
    expect(find.byType(AppShell), findsNothing);
    expect(find.text(l10n.updateRequiredTitle), findsOneWidget);
    final updateAction = kIsWeb
        ? l10n.updateRequiredActionWeb
        : l10n.updateRequiredActionAndroid;
    await takeScreenshot(binding, tester, '03b-update-required');
    // On web: the page script's update function, without the reload.
    installWebUpdateStub();
    await _tap(tester, find.text(updateAction));
    if (kIsWeb) {
      expect(webUpdateStubCalls, 1);
      expect(updateLaunches, 0);
    } else {
      expect(updateLaunches, 1);
    }

    // Lowered again: back on Home, where the user was.
    remoteConfig.setMinAppVersion('0.0.0');
    await _pumpUntilFound(
      tester,
      find.byKey(const ValueKey('period-card-eyebrow')),
    );
    expect(find.byType(UpdateRequiredScreen), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);

    // Error reports are on now; Analytics was not chosen.
    await _pumpUntil(tester, () => reporter.isCollectionEnabled);
    if (!kIsWeb) {
      await _pumpUntil(
        tester,
        () => FirebaseCrashlytics.instance.isCrashlyticsCollectionEnabled,
      );
    }

    // The user reads their own three records; no client may write one.
    final records = await FirebaseFirestore.instance
        .collection(consentsCollection)
        .where('uid', isEqualTo: uid)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 20));
    final accepted = {
      for (final doc in records.docs)
        doc.get('purpose') as String: doc.get('accepted') as bool,
    };
    expect(accepted, {'core': true, 'analytics': false, 'error_reports': true});
    for (final doc in records.docs) {
      expect(doc.get('policy_version'), 1);
      expect(doc.get('locale'), fallbackLocale.languageCode);
      expect(doc.get('platform'), kIsWeb ? 'web' : 'android');
    }
    await expectLater(
      FirebaseFirestore.instance
          .collection(consentsCollection)
          .doc('e2e-forged-$uid')
          .set({'uid': uid, 'purpose': 'core', 'accepted': true})
          .timeout(const Duration(seconds: 20)),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );

    // The placeholder Storage rules deny everything.
    await expectLater(
      FirebaseStorage.instance
          .ref('probe.txt')
          .getDownloadURL()
          .timeout(const Duration(seconds: 20)),
      throwsA(
        isA<FirebaseException>().having((e) => e.code, 'code', 'unauthorized'),
      ),
    );

    // Signed out elsewhere: back to S1, error reports off. On web the page
    // reloads (Story 2.8), so this tab lets go of the shared cache.
    await FirebaseAuth.instance.signOut();
    await _pumpUntilFound(tester, find.byType(SignInScreen));
    await _pumpUntil(tester, () => !reporter.isCollectionEnabled);
    expect(reloads, kIsWeb ? 1 : 0);

    // A wrong password.
    await _tap(tester, find.text(l10n.authSignInWithEmail));
    await tester.enterText(_field(l10n.authEmailLabel), email);
    await tester.enterText(_field(l10n.authPasswordLabel), 'wrong-pass');
    await _tap(tester, find.text(l10n.authSignIn).last);
    await _pumpUntilFound(tester, find.text(l10n.authWrongCredentials));
    await takeScreenshot(binding, tester, '04-wrong-password');

    // Forgot password: the same answer whatever the email.
    await _tap(tester, find.text(l10n.authForgotPasswordLink));
    await _tap(tester, find.text(l10n.authSendResetLink));
    await _pumpUntilFound(tester, find.text(l10n.authResetLinkSent));
    await takeScreenshot(binding, tester, '05-reset-link-sent');
    await _tap(tester, find.text(l10n.authBackToSignIn));
    expect(find.byType(SignInScreen), findsOneWidget);

    // The right password opens Home straight away: consent is on record.
    await _tap(tester, find.text(l10n.authSignInWithEmail));
    await tester.enterText(_field(l10n.authEmailLabel), email);
    await tester.enterText(_field(l10n.authPasswordLabel), password);
    await _tap(tester, find.text(l10n.authSignIn).last);
    await _pumpUntilFound(
      tester,
      find.byKey(const ValueKey('period-card-eyebrow')),
    );
    expect(find.byType(ConsentScreen), findsNothing);
    expect(find.byType(CreateHouseholdScreen), findsNothing);
    expect(FirebaseAuth.instance.currentUser?.email, email);
    // S5 showed already: not again after signing in again.
    expect(find.byType(HomeScreenHintSheet), findsNothing);

    // The terms change while the app is open: back to S2, with the earlier
    // choice filled in, until the user agrees again.
    await _setPolicyVersion(2);
    await _pumpUntilFound(tester, find.byType(ConsentScreen));
    expect(_switchOf(tester, l10n.consentErrorReportsTitle).value, isTrue);
    expect(_switchOf(tester, l10n.consentAnalyticsTitle).value, isFalse);
    await _pumpUntil(tester, () => !reporter.isCollectionEnabled);
    await takeScreenshot(binding, tester, '06-reconsent');
    await _agree(tester, l10n, viaCommand: viaCommand, uid: uid, version: 2);
    await _pumpUntilFound(
      tester,
      find.byKey(const ValueKey('period-card-eyebrow')),
    );
    await _pumpUntil(tester, () => reporter.isCollectionEnabled);
    // Nor after consenting again.
    expect(find.byType(HomeScreenHintSheet), findsNothing);
    expect(homeScreenHint.marks, 1);

    // A phone (and the 390-wide CI browser) is compact: top bar with the
    // household, bottom bar and Home of the new household.
    expect(find.byType(AppShell), findsOneWidget);
    expect(find.byType(AppTopBar), findsOneWidget);
    expect(find.byType(AppBottomNav), findsOneWidget);
    expect(find.byType(AppSidebarNav), findsNothing);
    expect(find.byType(FabRecord), findsOneWidget);
    await _expectNewHome(tester, l10n);

    // The theme follows the system brightness, and text uses the bundled
    // Plus Jakarta Sans.
    final context = tester.element(find.byType(DestinationPage));
    final brightness = MediaQuery.platformBrightnessOf(context);
    expect(Theme.of(context).brightness, brightness);
    final expectedColors = brightness == Brightness.dark
        ? AppColors.defaultDark
        : AppColors.defaultLight;
    expect(context.appColors, expectedColors);
    final pageMaterial = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(DestinationPage),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(pageMaterial.color, expectedColors.surface);
    for (final finder in [
      find.text(_householdName),
      find.byKey(const ValueKey('period-card-eyebrow')),
    ]) {
      final paragraph = tester.renderObject<RenderParagraph>(finder);
      expect(paragraph.text.style!.fontFamily, appFontFamily);
    }

    // Through the other three tabs.
    for (final (destination, shot) in [
      (AppDestination.book, '07-book'),
      (AppDestination.reports, '08-reports'),
      (AppDestination.accounts, '09-accounts'),
    ]) {
      await tester.tap(_inBottomNav(find.text(destination.label(l10n))));
      await tester.pumpAndSettle();
      if (destination == AppDestination.accounts) {
        // Story 4.19: the fifth tab is Tài khoản (S24, segments Tài khoản
        // tiền · Quỹ); the household hub opens from ⚙ on any tab root.
        expect(find.byType(MoneyAccountsBody), findsOneWidget);
        expect(
          find.byKey(const ValueKey('accounts-segment-funds')),
          findsOneWidget,
        );
      } else if (destination == AppDestination.book) {
        // The book since Story 3.10: a new household has an empty period,
        // with "Ghi Giao dịch" for its owner.
        await _pumpUntilFound(tester, find.text(l10n.bookEmptyPeriodTitle));
        expect(find.byType(BookBody), findsOneWidget);
        expect(find.byType(SummaryStrip), findsOneWidget);
        expect(find.byKey(const ValueKey('book-empty-record')), findsOneWidget);
      } else {
        // The reports since Story 4.6: a new household has no income or
        // expense, so the card at 0 and "Không có Giao dịch trong khoảng
        // này".
        expect(destination, AppDestination.reports);
        await _pumpUntilFound(tester, find.text(l10n.reportsEmptyTitle));
        expect(find.byType(ReportsBody), findsOneWidget);
        expect(find.byKey(const ValueKey('reports-summary')), findsOneWidget);
      }
      await takeScreenshot(binding, tester, shot);
    }
    await openHub(tester, l10n);
    await takeScreenshot(binding, tester, '09a-hub');
    // ⚙ › Danh mục › Back returns to the hub, Back again to the tab.
    await _tap(
      tester,
      find.descendant(
        of: find.byType(HubLinkRow),
        matching: find.text(l10n.navCategories),
      ),
    );
    await _pumpUntilFound(tester, find.byType(CategoriesBody));
    expect(find.byType(AppBottomNav), findsNothing);
    await _tap(tester, find.byType(BackButton));
    _expectHub(tester, l10n);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    // The old address of the money accounts leads to the Tài khoản tab.
    _routerOf(tester).go('/household/accounts');
    await tester.pumpAndSettle();
    expect(_routerOf(tester).state.uri.path, AppRoutes.accounts);
    expect(find.byType(MoneyAccountsBody), findsOneWidget);
    expect(
      _inBottomNav(find.text(AppDestination.accounts.label(l10n))),
      findsOneWidget,
    );
    await tester.tap(_inBottomNav(find.text(AppDestination.home.label(l10n))));
    await tester.pumpAndSettle();

    // Another device makes the user a viewer on the server, as
    // `changeRole` does: [+] goes at once, the chip says "Người xem", the
    // app says "Vai trò của bạn giờ là Người xem" (Story 2.6), the bar keeps
    // its four tabs and Home has no "Tạo Tài khoản tiền".
    final householdId = ProviderScope.containerOf(
      tester.element(find.byType(AppShell)),
    ).read(currentHouseholdIdProvider).value!;
    await _setRole(householdId, uid, 'viewer');
    await _pumpUntilFound(
      tester,
      find.text(l10n.yourRoleChanged(l10n.roleViewer)),
    );
    await _pumpUntil(tester, () => find.byType(FabRecord).evaluate().isEmpty);
    await _pumpUntilFound(
      tester,
      find.descendant(
        of: find.byType(RoleChip),
        matching: find.text(l10n.roleViewer),
      ),
    );
    for (final tab in AppDestination.bottomTabs) {
      expect(_inBottomNav(find.text(tab.label(l10n))), findsOneWidget);
    }
    await tester.tap(_inBottomNav(find.text(AppDestination.home.label(l10n))));
    await tester.pumpAndSettle();
    expect(find.text(l10n.homeNoMoneyAccountsOthersBody), findsOneWidget);
    expect(find.text(l10n.homeCreateMoneyAccount), findsNothing);
    expect(find.byType(FabRecord), findsNothing);
    await takeScreenshot(binding, tester, '09b-viewer');

    // The server refuses the viewer's write to the household settings,
    // whatever the app shows.
    await expectLater(
      FirebaseFirestore.instance
          .collection(householdsCollection)
          .doc(householdId)
          .collection(settingsCollection)
          .doc(periodSettingsId)
          .update({
            'start_day': _periodStartDay + 1,
            'server_updated_at': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 20)),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );

    // Owner again: "Vai trò của bạn giờ là Chủ hộ", [+] comes back; on to
    // the household tab as before.
    await _setRole(householdId, uid, 'owner');
    await _pumpUntilFound(
      tester,
      find.text(l10n.yourRoleChanged(l10n.roleOwner)),
    );
    await _pumpUntilFound(tester, find.byType(FabRecord));
    await _pumpUntilFound(
      tester,
      find.descendant(
        of: find.byType(RoleChip),
        matching: find.text(l10n.roleOwner),
      ),
    );
    await openHub(tester, l10n);

    // S21: the owner sees themself with "(Bạn)" and "Chủ hộ", and invites
    // an editor. The link and code show once the Emulator confirmed the
    // invite, and the share sheet got the text with the code.
    await _tap(
      tester,
      find.descendant(
        of: find.byType(HubLinkRow),
        matching: find.text(l10n.membersAndInvitesTitle),
      ),
    );
    await _pumpUntilFound(tester, find.byType(MembersScreenBody));
    final you = find.textContaining(l10n.membersYou(''));
    await _pumpUntilFound(tester, you);
    expect(you, findsOneWidget);
    expect(find.text(l10n.roleOwner), findsWidgets);
    expect(find.text(l10n.pendingInvitesEmpty), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('members-invite')));
    await _tap(
      tester,
      find.descendant(
        of: find.byType(InviteSheet),
        matching: find.text(l10n.roleEditor),
      ),
    );
    await _pumpUntilFound(tester, find.text(l10n.inviteCodeLabel));
    expect(find.text(l10n.inviteNetworkRequired), findsNothing);
    await takeScreenshot(binding, tester, '09c-invite');
    final invites = await _readInvites(householdId);
    expect(invites, hasLength(1));
    final (:inviteId, :fields) = invites.single;
    final code = fields['code']!['stringValue']! as String;
    expect(code, matches(RegExp(r'^[0-9A-HJKMNP-TV-Z]{28}$')));
    expect(fields['role']!['stringValue'], 'editor');
    expect(fields['created_by']!['stringValue'], uid);
    expect(fields['id']!['stringValue'], inviteId);
    expect(fields, contains('created_at'));
    expect(fields, isNot(contains('revoked_at')));
    expect(find.text(formatInviteCode(code)), findsOneWidget);
    expect(sharedTexts, hasLength(1));
    expect(sharedTexts.single, contains(formatInviteCode(code)));
    // The link leads to this web app: the page itself on web, the dev web
    // app on Android.
    final link = inviteLink(
      kIsWeb ? Uri.parse(Uri.base.origin) : Uri.parse(devWebOrigin),
      code,
    ).toString();
    expect(find.text(link), findsOneWidget);
    expect(sharedTexts.single, contains(link));
    expect(sharedTexts.single, contains(_householdName));

    // Done: the invite waits in the list, 7 days left.
    await _tap(tester, find.text(l10n.inviteDoneAction));
    await _pumpUntilFound(tester, find.text(l10n.inviteRemainingDays(7)));
    await takeScreenshot(binding, tester, '09d-pending-invites');

    // Story 19.3: "Vùng nguy hiểm" is the last group, away from "Tạo Lời
    // mời"; scroll back for the revoke below.
    await tester.ensureVisible(find.byKey(const ValueKey('leave-household')));
    await tester.pumpAndSettle();
    await takeScreenshot(binding, tester, 'calm_danger_zone');
    await tester.ensureVisible(find.text(l10n.inviteRevokeAction));
    await tester.pumpAndSettle();

    // Revoke it: it leaves the list at once, and the Emulator has
    // `revoked_at`.
    await _tap(tester, find.text(l10n.inviteRevokeAction));
    expect(find.byType(ConfirmDialog), findsOneWidget);
    await _tap(
      tester,
      find.descendant(
        of: find.byType(ConfirmDialog),
        matching: find.text(l10n.inviteRevokeAction),
      ),
    );
    await _pumpUntilFound(tester, find.text(l10n.pendingInvitesEmpty));
    await _pumpUntilFound(tester, find.text(l10n.inviteRevoked));
    final revoked = await _readInvites(householdId);
    expect(revoked.single.fields, contains('revoked_at'));
    expect(
      revoked.single.fields['revoked_at']!['timestampValue'],
      isA<String>(),
    );

    // Story 2.4: a second person joins through an invite link, when the
    // Functions Emulator runs `redeemInvite` (always on Android; CI web does
    // not build functions/ yet).
    if (await _commandIsLoaded(redeemInviteCommand)) {
      await _joinWithInviteLink(
        tester,
        binding,
        l10n,
        householdId: householdId,
        ownerEmail: email,
        password: password,
      );
    }

    // Story 2.8: changes made elsewhere show on S21 within 5 seconds; the
    // app works offline from the cache, and asks for a connection before
    // anything that needs one.
    await _section('liveSyncAndOffline', () async {
      await _liveSyncAndOffline(
        tester,
        binding,
        l10n,
        householdId: householdId,
        connectivity: connectivity,
      );
      // It ends on S21, where moneyAccounts goes on; the first section of
      // the other shards starts on the hub.
      if (_shard.isNotEmpty && !_runsHere('moneyAccounts')) {
        _routerOf(tester).go(AppRoutes.household);
        await _pumpUntilFound(tester, find.byType(HubLinkRow));
      }
    });

    // Story 3.4: money accounts and their groups, through S24 and S25, and
    // a hidden account brought back.
    await _section('moneyAccounts', () async {
      await _moneyAccounts(tester, binding, l10n, householdId: householdId);
    });

    // Story 3.5: a shared fund through S29 and S25, archived and back.
    await _section('funds', () async {
      await _funds(tester, binding, l10n, householdId: householdId);
    });

    // Story 3.6: two-level categories on S30, and "Danh mục con" on S23;
    // it ends on the hub.
    await _section('categories', () async {
      await _categories(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 3.8: an expense from [+], an income from Home's "Thu", one
    // saved offline, and a form reopened from its draft, then dropped with
    // ✕; it ends on the hub.
    await _section('recordTransactions', () async {
      await _recordTransactions(
        tester,
        binding,
        l10n,
        householdId: householdId,
        connectivity: connectivity,
      );
      _expectHub(tester, l10n);
    });

    // Story 20.1: "Sửa Danh mục" in the category picker, a category made
    // on S30, back to the picker with it chosen; it ends on the hub.
    await _section('categoryPickerEdit', () async {
      await _categoryPickerEdit(
        tester,
        binding,
        l10n,
        householdId: householdId,
      );
      _expectHub(tester, l10n);
    });

    // Story 3.9: a transfer with a fee from Home's "Chuyển khoản"; it ends
    // on the hub.
    await _section('recordTransfer', () async {
      await _recordTransfer(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 3.10: the book by day, S12, Home's recent transactions, a
    // transaction from another device, and S14 on an expanded window; it
    // ends on the hub.
    await _section('book', () async {
      await _book(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 3.11: edit an expense from S12, delete it, restore it from the
    // trash, the same for the transfer with its fee, and a transaction
    // deleted on another device while S12 is open; it ends on the hub.
    await _section('editDeleteRestore', () async {
      await _editDeleteRestore(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 3.12: S12's edit history, then an edit made offline that a
    // later edit of another device beats, seen through Home, the review
    // screen and S12 ("Xuất ra file" of Story 5.1 keeps it in a file), and
    // a change refused as deleted, dropped; it ends on the hub.
    await _section('editHistoryAndConflict', () async {
      await _editHistoryAndConflict(
        tester,
        binding,
        l10n,
        householdId: householdId,
        kept: sharedFiles,
      );
      _expectHub(tester, l10n);
    });

    // Story 3.13: S26 of a money account by day, period and year, then the
    // owner's balance adjustment, and S26 from Home; it ends on the hub.
    await _section('accountDetailAndAdjust', () async {
      await _accountDetailAndAdjust(
        tester,
        binding,
        l10n,
        householdId: householdId,
      );
      _expectHub(tester, l10n);
    });

    // Story 3.14: a template made on S31, then an expense recorded from its
    // chip on Home in at most 3 actions, then the template edited and
    // deleted; it ends on the hub.
    await _section('templates', () async {
      await _templates(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 8.1: a monthly recurring expense made on S32, its schedule
    // edited (version 2) and then deleted; it ends on the hub.
    await _section('recurring', () async {
      await _recurring(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 8.2: a rule whose start day has passed makes its transactions on
    // its own, with no step by the user; it ends on the hub.
    await _section('recurringGeneration', () async {
      await _recurringGeneration(
        tester,
        binding,
        l10n,
        householdId: householdId,
      );
      _expectHub(tester, l10n);
    });

    // Story 10.1: Báo cáo › Ngân sách: the owner sets the limit of an
    // expense category for this period; the document `budgets/{id}` is on the
    // server and the tab shows the limit; it ends on the hub.
    await _section('budgets', () async {
      await _budgets(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 11.3: Sổ › Notes: the owner creates a day note on S15 (a
    // colour, a text); the card is in the list and the document
    // `day_notes/{id}` is on the server; it ends on the hub.
    await _section('dayNotes', () async {
      await _dayNotes(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 15.2: Hộ và Cài đặt › Đám tiệc: the owner creates an event on
    // S50, opens S49, edits, deletes and restores it; it ends on the hub.
    await _section('events', () async {
      await _events(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 15.3: an expense is linked to an event on S11, the book row shows
    // the event chip, S49 "Chi phí" lists it and the reports can leave it out;
    // the expense and the event are deleted again; it ends on the hub.
    await _section('eventLinks', () async {
      await _eventLinks(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 15.4: S49 "Khách mời" starts empty; three guests are added in
    // quick-add mode on S51, searched, sorted by gift money, one is changed,
    // one is deleted and brought back, and S48's guest lookup finds one; it
    // ends on the hub.
    await _section('eventGuests', () async {
      await _eventGuests(tester, binding, l10n);
      _expectHub(tester, l10n);
    });

    // Story 15.5: S49 "Tổng quan" shows Thu, Chi and Tổng and the strip
    // that reconciles the guest list with the book; "Ghi phần chênh vào sổ"
    // opens S11 Thu filled in, Lưu brings the difference to zero; the charts
    // show; S48's event card has Tổng; it ends on the hub.
    await _section('eventSummary', () async {
      await _eventSummary(tester, binding, l10n);
      _expectHub(tester, l10n);
    });

    // Story 15.6: S49 ⋮ downloads the event template; a filled file (two
    // guests and a cost) is previewed, imported and shown on the Overview;
    // the import is undone, then S49 ⋮ exports the event; it ends on the
    // hub.
    await _section('eventExcel', () async {
      await _eventExcel(tester, binding, l10n, sharedFiles, importPicker);
      _expectHub(tester, l10n);
    });

    // Story 14.1: S41 turns AI connections on, creates a connection code and
    // revokes it; it ends on the hub.
    await _section('aiConnections', () async {
      await _aiConnections(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 21.3: the owner turns Ăn uống on through the consent screen; the
    // module opens on an empty Hôm nay; `settings/nutrition` holds the
    // switch and the consent ID that every member's device reads; it ends
    // on the hub.
    await _section('mealsEnable', () async {
      await _mealsEnable(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 21.4: the owner adds a person on S66 with the consent box; the
    // `nutrition_profile` consent is recorded and the profile saved with its
    // ID; Cá nhân shows the ★ target; it ends on the hub.
    await _section('mealsProfile', () async {
      await _mealsProfile(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 21.5: the owner adds a Food on the form, finds it by a search
    // without diacritics on S64, and the server holds it; it ends on the hub.
    await _section('mealsFoods', () async {
      await _mealsFoods(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 21.6: the owner imports a made-up workbook: the errors file shows
    // its bad rows, the sample file maps "Người A" to the profile of the
    // earlier step and "Người B" to a new unlinked profile; a second import
    // writes nothing, and the import is undone; it ends on the hub.
    await _section('mealsImport', () async {
      await _mealsImport(
        tester,
        binding,
        l10n,
        importPicker,
        householdId: householdId,
      );
      _expectHub(tester, l10n);
    });

    // Story 21.7: Home shows "Hôm nay ăn gì" once the module has a person; the
    // card opens S61 on Cả nhà, the next day shows the plan, and one person
    // can be picked; it ends on the hub.
    await _section('mealsToday', () async {
      await _mealsToday(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 21.8: on S61 one dish is marked eaten with the status icon, its
    // quantity is raised on S62, and a dish outside the plan is added on S63;
    // the store holds each change; it ends on the hub.
    await _section('mealsMark', () async {
      await _mealsMark(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 22.1: the Đi chợ tab lists what the plan needs in the default
    // range, and another range chip changes the range; it ends on the hub.
    await _section('mealsShopping', () async {
      await _mealsShopping(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 22.3: on the Cá nhân tab one weigh-in is logged, and the weight
    // chart appears with it; it ends on the hub.
    await _section('mealsWeight', () async {
      await _mealsWeight(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 22.4: the Thâm hụt and Bảng 7 tuần cards of the Cá nhân tab show
    // the deficit and the current week; it ends on the hub.
    await _section('mealsDeficit', () async {
      await _mealsDeficit(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 23.3: a meal plan proposal from an AI (written as the `mcp`
    // function would) shows on the Ăn uống banner; S68 previews it and Áp dụng
    // puts the items in the plan; it ends on the hub.
    await _section('mealsAiProposal', () async {
      await _mealsAiProposal(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 23.5: the module in a 1280 x 800 window; it ends on the hub.
    await _section('mealsDesktop', () async {
      await _expectNoFlutterErrors(
        (stage) => _mealsDesktop(tester, binding, stage),
      );
      _expectHub(tester, l10n);
    });

    // Story 23.4: the owner deletes a profile for good on S66 by typing
    // its name; the store no longer holds it; it ends on the hub.
    await _section('mealsPurge', () async {
      await _expectNoFlutterErrors(
        (stage) => _mealsPurge(tester, binding, l10n, stage),
      );
      _expectHub(tester, l10n);
    });

    // Story 14.4: a proposal from an AI (written as the `mcp` function would)
    // shows on the Home banner and on S42; Xác nhận puts the transaction in
    // the book with `origin: ai`; it ends on the hub.
    await _section('aiProposals', () async {
      await _aiProposals(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 14.5: a claude.ai authorization request (written as the `mcp`
    // function would) opens S43; Cho phép records the decision on the server;
    // it ends on the hub.
    await _section('mcpOauthConsent', () async {
      await _mcpOauthConsent(
        tester,
        binding,
        l10n,
        householdId: householdId,
        openedLinks: openedLinks,
      );
      _expectHub(tester, l10n);
    });

    // Story 11.4: S11 attaches two receipt photos ("Chờ tải" until they
    // upload), S12 shows them and opens the viewer; it ends on the hub.
    await _section('receiptPhotos', () async {
      await _receiptPhotos(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 11.5: the keyboard on an expanded window: the skip link, `N`,
    // `/` and Esc; it ends on the hub.
    await _section('desktopKeyboard', () async {
      await _desktopKeyboard(tester, binding, l10n);
      _expectHub(tester, l10n);
    });

    // Story 8.4: S23's "Chuyển số dư sang Kỳ sau" turns on after its
    // dialog and off again; it ends on the hub.
    await _section('carryOver', () async {
      await _carryOver(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 3.15: the note of that expense became a note suggestion on the
    // server, and S11 offers it under the note field; it ends on the hub.
    await _section('noteSuggestions', () async {
      await _noteSuggestions(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 3.16: "Ví E2E", which has the transfer of Story 3.9, deleted
    // from S25 and restored from S28, then Techcombank with its debit card;
    // it ends on the hub.
    await _section('deleteAndRestoreAccount', () async {
      await _deleteAndRestoreAccount(
        tester,
        binding,
        l10n,
        householdId: householdId,
      );
      _expectHub(tester, l10n);
    });

    // Story 3.18: a category with expenses deleted from S30, their
    // transactions moved to another category, undone; then an empty one
    // deleted; it ends on the hub.
    await _section('deleteCategory', () async {
      await _deleteCategory(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 7.1: a credit card paid from "Ví E2E", statement day 20 and due
    // day 5; an expense of 300.000 on it; S26 leads with Dư nợ 300.000 and
    // the Thẻ block, S24 shows the card at −300.000; the card is deleted
    // again. It ends on the hub.
    await _section('creditCard', () async {
      await _creditCard(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 4.1: S23 › "Ngày bắt đầu Kỳ" to day 25, confirmed, on the
    // server and on Home at once (after a "Huỷ" that writes nothing); then
    // weeks from Sunday; then the period back to day 5 and weeks from
    // Monday; it ends on the hub.
    await _section('periodSettings', () async {
      await _periodSettings(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 4.2: Sổ › Lịch of the period from day 5, today's cell opens
    // "Ngày" at today; ‹ goes to the period before; "Khoảng báo cáo" › Năm,
    // then Tháng (Kỳ) back to the current period; Tuần, then Tuỳ chọn from
    // the date range picker; it ends on the hub.
    await _section('bookRangeAndCalendar', () async {
      await _bookRangeAndCalendar(tester, binding, l10n);
      _expectHub(tester, l10n);
    });

    // Story 4.3: Sổ › Tuần, the row of today's week with its totals; it
    // opens "Ngày" on that week; then Tháng, the year of today by period,
    // and ‹ the year before; it ends on the hub.
    await _section('bookWeeksAndMonths', () async {
      await _bookWeeksAndMonths(tester, binding, l10n);
      _expectHub(tester, l10n);
    });

    // Story 4.4: Sổ › Tổng kết of the period of today: the card with its
    // two scope lines, a line per account with an expense, and "Tổng Chi"
    // equal to the expense of the card; it ends on the hub.
    await _section('bookSummary', () async {
      await _bookSummary(tester, binding, l10n);
      _expectHub(tester, l10n);
    });

    // Story 4.5: Sổ › Ngày searched by a word of a note, then "Loại: Chi":
    // "N Giao dịch khớp" as the domain counts it; no match and "Xoá bộ
    // lọc"; the search gone after Home and back; S14 filtered on one
    // account: its card closes at the balance of the end of the period,
    // the strip at the foot of the table says N. It ends on the hub.
    await _section('bookFilter', () async {
      await _bookFilter(tester, binding, l10n);
      _expectHub(tester, l10n);
    });

    // Story 4.12: Sổ › Ngày, a tap on the heading of today opens S11 on the
    // expense tab with that day, ✕ closes it with no question; on S26 of
    // "Ví E2E", [+] opens S11 with that account, and the heading with the
    // day and the account. Nothing is saved. It ends on the hub.
    await _section('dayHeadingRecord', () async {
      await _dayHeadingRecord(tester, binding, l10n);
      _expectHub(tester, l10n);
    });

    // Story 16.2: a gold type from S54, a gold account with its row and
    // value on S24, and the head of S52 with the buy and sell gold menu. It
    // ends on the hub.
    await _section('goldAccountFlow', () async {
      await _goldAccountFlow(tester, binding, l10n);
      _expectHub(tester, l10n);
    });

    // Story 16.4: a market price from the server is applied from the S24
    // strip and S53; auto-apply follows a newer snapshot without writing
    // `currencies`. It ends on the hub.
    await _section('marketPricesFlow', () async {
      await _marketPricesFlow(tester, binding, l10n);
      _expectHub(tester, l10n);
    });

    // Story 16.5: the gold type and the gold account of the flows above; a
    // guest of an event gives 2 chỉ on S51, S49 shows the gold difference,
    // "Ghi phần vàng chênh vào sổ" opens S11 Thu on the gold account, Lưu
    // brings the difference to zero, Thu and Tổng follow at the stored
    // price and S52 shows the income with the event chip. It ends on the
    // hub.
    await _section('eventGoldFlow', () async {
      await _eventGoldFlow(tester, binding, l10n);
      _expectHub(tester, l10n);
    });

    // Story 4.6: Báo cáo of the period of today: the card's Thu and Chi as
    // the domain adds them up, a row per category of the expense with its
    // amount, a row opened, then Thu, then "Xem dạng bảng". Story 4.7: the
    // tabs Tài khoản tiền, Quỹ and Người tạo as the domain computes them,
    // and the card without balance adjustments; the choice kept after Home
    // and Sổ. It ends on the hub.
    await _section('reports', () async {
      await _reports(tester, binding, l10n);
      _expectHub(tester, l10n);
    });

    // Story 5.1: Sổ › ⋮ › Xuất, CSV of the period of the book: three files
    // with Vietnamese headers, one row per transaction the book shows in
    // that range (a fee on the row of its transfer); Báo cáo › Xuất, Excel:
    // a workbook of four sheets; Cài đặt › Dữ liệu opens the sheet too. It
    // ends on the hub.
    await _section('export', () async {
      await _export(tester, binding, l10n, sharedFiles);
      _expectHub(tester, l10n);
    });

    // Story 9.1: Cài đặt › Nhập từ file: the template downloads with the
    // export columns; a filled file shows its preview (rows, a row with an
    // error, a new account and category) and writes nothing until Nhập;
    // then the rows are in the ledger with one import batch, and the same
    // file again adds nothing. It ends on the hub.
    await _section('importFromTemplate', () async {
      await _importFromTemplate(
        tester,
        binding,
        l10n,
        sharedFiles,
        importPicker,
      );
      _expectHub(tester, l10n);
    });

    // Story 9.2: the same screen with a Money Manager export: a preview, an
    // adjustment row, and the same file again adds nothing. It ends on the
    // hub. (The setup of a new account is covered by the widget tests.)
    await _section('importFromMoneyManager', () async {
      await _importFromMoneyManager(tester, binding, l10n, importPicker);
      _expectHub(tester, l10n);
    });

    // Stories 7.5, 7.7 and 7.9: a loan and a savings account on S25, the
    // savings one counting transfers as expense; a transfer into it; a USD
    // account and a transfer into it across currencies. It runs after the
    // steps that count transactions and ends on the hub.
    await _section('accountKinds', () async {
      await _accountKinds(tester, binding, l10n, householdId: householdId);
      _expectHub(tester, l10n);
    });

    // Story 5.3: S9 › "Tạo Hộ mới" makes a test household; S21 › "Xoá Hộ",
    // step 1 then step 2 (signing in again with the password when asked),
    // deletes it: the app starts again on "Nhà E2E" without the notice,
    // and the server has no household document any more. Android only:
    // the restart reloads the page on web. It ends on the hub.
    await _section('deleteTestHousehold', () async {
      if (!kIsWeb && await _commandIsLoaded(deleteHouseholdCommand)) {
        await _deleteTestHousehold(tester, binding, l10n, password: password);
        _expectHub(tester, l10n);
      }
    });

    // A shard without the funds section still needs the shared fund that
    // the expanded window shows on Quỹ.
    if (_runsHere('expandedWindow') && !_runsHere('funds')) {
      await _seedSharedFund(tester);
    }

    await _section('expandedWindow', () async {
      // An expanded window: the sidebar replaces both bars.
      final ratio = tester.view.devicePixelRatio;
      tester.view.physicalSize = const Size(1280, 800) * ratio;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpAndSettle();
      expect(find.byType(AppSidebarNav), findsOneWidget);
      expect(find.byType(AppBottomNav), findsNothing);
      expect(find.byType(AppTopBar), findsNothing);
      // "+ Ghi giao dịch" at the top of the sidebar opens the record panel;
      // closing it without saving gives the focus back to the button.
      final sidebarRecord = find.byKey(const ValueKey('sidebar-record'));
      expect(sidebarRecord, findsOneWidget);
      await tester.tap(sidebarRecord);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('record-form-panel-close')),
        findsOneWidget,
      );
      await takeScreenshot(binding, tester, '10a-sidebar-record');
      await tester.tap(find.byKey(const ValueKey('record-form-panel-close')));
      await tester.pumpAndSettle();
      // Story 4.11: on Sổ, the app bar carries "Chuyển khoản" and the filled
      // "Giao dịch mới" button; the second opens the record panel.
      await tester.tap(
        find.descendant(
          of: find.byType(AppSidebarNav),
          matching: find.text(AppDestination.book.label(l10n)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('book-transfer')), findsOneWidget);
      final bookNew = find.byKey(const ValueKey('book-new-transaction'));
      expect(bookNew, findsOneWidget);
      await takeScreenshot(binding, tester, '10b-book-record-buttons');
      await tester.tap(bookNew);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('record-form-panel-close')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('record-form-panel-close')));
      await tester.pumpAndSettle();
      // Story 19.5: the expanded Calm Layers frame on Sổ, Báo cáo and the
      // household settings (sidebar card, Book table card, 680 column).
      await takeScreenshot(binding, tester, 'calm_book_expanded');
      await tester.tap(
        find.descendant(
          of: find.byType(AppSidebarNav),
          matching: find.text(AppDestination.reports.label(l10n)),
        ),
      );
      await _pumpUntilFound(tester, find.byType(ReportsBody));
      await takeScreenshot(binding, tester, 'calm_reports_expanded');
      _routerOf(tester).go(AppRoutes.settings);
      await _pumpUntilFound(tester, find.byType(SettingsScreen));
      await takeScreenshot(binding, tester, 'calm_settings_expanded');
      await tester.tap(
        find.descendant(
          of: find.byType(AppSidebarNav),
          matching: find.text(AppDestination.accounts.label(l10n)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('accounts-segment-funds')));
      await tester.pumpAndSettle();
      _expectFunds(tester);
      await takeScreenshot(binding, tester, '10-sidebar');

      // Back to the phone size: Funds stays open, in the Accounts tab.
      final semantics = tester.ensureSemantics();
      tester.view.resetPhysicalSize();
      await tester.pumpAndSettle();
      expect(find.byType(AppBottomNav), findsOneWidget);
      expect(find.byType(AppSidebarNav), findsNothing);
      final accountsTab = tester.getSemantics(
        _inBottomNav(
          find.bySemanticsLabel(
            RegExp('^${RegExp.escape(AppDestination.accounts.label(l10n))}, '),
          ),
        ),
      );
      expect(accountsTab.label, endsWith(', tab 5 trên 5'));
      expect(
        accountsTab,
        isSemantics(isSelected: true, label: accountsTab.label),
      );
      expect(find.byType(BackButton), findsNothing);
      _expectFunds(tester);
      semantics.dispose();

      // ⚙ opens the hub, whose "Cài đặt" row opens S34.
      await openHub(tester, l10n);
      await _tap(
        tester,
        find.descendant(
          of: find.byType(HubLinkRow),
          matching: find.text(l10n.navSettings),
        ),
      );
      await _pumpUntilFound(tester, find.byType(SettingsScreen));
      expect(find.text(l10n.settingsLanguageHeading), findsOneWidget);
      await takeScreenshot(binding, tester, '11-settings');
      await takeScreenshot(binding, tester, 'calm_settings');
    });

    // Story 12.1: the app lock on S34, S6 after leaving the app, the right
    // PIN, then the lock off again for the rest of the run.
    await _section('appLock', () async {
      await _appLock(tester, binding, l10n);
    });

    // Story 12.9: the announcement banner on Home from Remote Config, its
    // button and ✕, and a tap on a push; then back to S34.
    await _section('announcements', () async {
      await _announcements(
        tester,
        binding,
        l10n,
        remoteConfig,
        announcementMessaging,
      );
    });

    // Stories 12.2 to 12.8: the reminder, the ongoing notification and the
    // Quick Settings tile on S34, and every way into the quick record form.
    await _section('quickRecord', () async {
      await _quickRecord(
        tester,
        binding,
        l10n,
        reminderScheduler: reminderScheduler,
        quickNotification: quickNotification,
        surface: quickSurface,
        shortcuts: appShortcuts,
      );
    });

    await _section('settingsAndSignOut', () async {
      // English: the whole app changes at once, without signing in again,
      // and the choice reaches users/{uid} on the Emulator.
      await _chooseSetting(
        tester,
        const ValueKey('settings-language'),
        l10n.languageEnglish,
      );
      await _pumpUntilFound(tester, find.text(l10nEn.settingsLanguageHeading));
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.text(l10nEn.navSettings), findsWidgets);
      await _expectServerSetting(uid, localeField, 'en');

      // Dark.
      await _chooseSetting(
        tester,
        const ValueKey('settings-theme'),
        l10nEn.settingsThemeDark,
      );
      await _pumpUntil(
        tester,
        () =>
            Theme.of(tester.element(find.byType(SettingsScreen))).brightness ==
            Brightness.dark,
      );
      await _expectServerSetting(uid, themeModeField, 'dark');
      await takeScreenshot(binding, tester, '12-settings-en-dark');
      await takeScreenshot(binding, tester, 'calm_settings_dark');

      // Story 4.20: Home and Sổ › Ngày on the lighter dark block.
      _routerOf(tester).go(AppRoutes.home);
      await _pumpUntilFound(tester, find.byType(HomeBody));
      await takeScreenshot(binding, tester, '12-home-dark');
      await takeScreenshot(binding, tester, 'calm_home_dark');
      _routerOf(tester).go(AppRoutes.book);
      await _pumpUntilFound(tester, find.byType(BookBody));
      await takeScreenshot(binding, tester, '12-book-day-dark');
      // Story 19.5: Báo cáo and Tài khoản in dark mode.
      _routerOf(tester).go(AppRoutes.reports);
      await _pumpUntilFound(tester, find.byType(ReportsBody));
      await takeScreenshot(binding, tester, 'calm_reports_dark');
      _routerOf(tester).go(AppRoutes.accounts);
      await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
      await takeScreenshot(binding, tester, 'calm_accounts_dark');
      _routerOf(tester).go(AppRoutes.settings);
      await _pumpUntilFound(tester, find.byType(SettingsScreen));

      // Colour theme (Story 1.11): the grid opens from S34, bigStone applies
      // at once and reaches users/{uid}.
      await _tap(tester, find.byKey(const ValueKey('settings-color-theme')));
      await _pumpUntilFound(tester, find.byType(ColorThemeScreen));
      await takeScreenshot(binding, tester, '12b-color-theme');
      // A theme that will need a plan one day is free for now (Story 24.11).
      final open = colorThemes.firstWhere((theme) => theme.paid);
      await _tap(tester, find.byKey(colorThemeTileKey(open.name)));
      await _expectServerSetting(uid, themeSchemeField, open.name);
      await takeScreenshot(binding, tester, '12c-open-theme');
      await _tap(tester, find.byKey(colorThemeTileKey('bigStone')));
      await _pumpUntil(
        tester,
        () =>
            Theme.of(tester.element(find.byType(ColorThemeScreen)))
                .colorScheme
                .primary ==
            colorSchemeFor(FlexScheme.bigStone, Brightness.dark).primary,
      );
      await _expectServerSetting(uid, themeSchemeField, 'bigStone');
      await _tap(tester, find.byType(BackButton));
      await _pumpUntilFound(tester, find.byType(SettingsScreen));

      // Income/Expense colours (Story 13.1): the pair applies at once, changes
      // the amount colours and reaches users/{uid}.
      await _tap(
        tester,
        find.byKey(const ValueKey('settings-income-expense-colors')),
      );
      await _pumpUntilFound(
        tester,
        find.byKey(const ValueKey('income-expense-pair-red_green')),
      );
      await takeScreenshot(binding, tester, '12d-income-expense-colors');
      await _tap(
        tester,
        find.byKey(const ValueKey('income-expense-pair-red_green')),
      );
      final redGreen = incomeExpensePairNamed('red_green')!;
      await _pumpUntil(
        tester,
        () =>
            Theme.of(tester.element(find.byType(SettingsScreen)))
                .extension<AppColors>()!
                .incomeText ==
            redGreen.dark.incomeText,
      );
      await _expectServerSetting(uid, incomeExpenseColorsField, 'red_green');

      // Opening view of the Sổ (Story 13.2): reaches users/{uid}.
      await _chooseSetting(
        tester,
        const ValueKey('settings-book-opening-view'),
        l10nEn.bookViewCalendar,
      );
      await _expectServerSetting(uid, bookOpeningViewField, 'calendar');
      await takeScreenshot(binding, tester, '12e-book-opening-view');

      // Category icon colours (Story 4.21): the sheet lists the three styles
      // and the choice reaches users/{uid}.
      await _tap(
        tester,
        find.byKey(const ValueKey('settings-category-icon-style')),
      );
      await _pumpUntilFound(
        tester,
        find.byKey(const ValueKey('category-icon-style-by_kind')),
      );
      await takeScreenshot(binding, tester, '12f-category-icon-style');
      await _tap(
        tester,
        find.byKey(const ValueKey('category-icon-style-by_kind')),
      );
      await _expectServerSetting(uid, categoryIconStyleField, 'by_kind');

      // Widget transparency (Story 13.3): Android only, hidden on the web.
      if (kIsWeb) {
        expect(
          find.byKey(const ValueKey('settings-widget-opacity')),
          findsNothing,
        );
      } else {
        await _chooseSetting(
          tester,
          const ValueKey('settings-widget-opacity'),
          l10nEn.settingsTextSizeValue(80),
        );
        await _expectServerSetting(uid, widgetOpacityField, 80);
      }

      // Clear note suggestions (Story 13.4): the confirm dialog, then the
      // cut-off lands on the user's document.
      // Centred on the screen, away from the snackbar of the step before.
      await _tap(
        tester,
        find.byKey(const ValueKey('settings-clear-note-suggestions')),
      );
      expect(find.text(l10nEn.settingsClearNoteSuggestionsMessage), findsOne);
      await takeScreenshot(binding, tester, '12f-clear-note-suggestions');
      await tester.tap(find.text(l10nEn.settingsClearNoteSuggestionsConfirm));
      await tester.pumpAndSettle();
      final cleared = await FirebaseFirestore.instance
          .collection(usersCollection)
          .doc(uid)
          .get(const GetOptions(source: Source.server));
      expect(cleared.data()?[noteSuggestionsClearedAtField], isA<Timestamp>());

      // Own text size, 200% from the choices: on every screen.
      await _chooseSetting(
        tester,
        const ValueKey('settings-text-size'),
        l10nEn.settingsTextSizeValue(200),
      );
      await _pumpUntil(
        tester,
        () =>
            MediaQuery.textScalerOf(tester.element(find.byType(SettingsScreen)))
                .scale(1) ==
            2,
      );
      await _expectServerSetting(uid, textScalePercentField, 200);
      await takeScreenshot(binding, tester, '13-text-200');

      // Sign out from S34 › Account: S36 asks first (nothing waits to sync).
      await _tap(
        tester,
        find.descendant(
          of: find.byType(SettingsScreen),
          matching: find.text(l10nEn.signOutAction),
        ),
      );
      await _pumpUntilFound(tester, find.byType(SignOutDialog));
      expect(find.text(l10nEn.signOutTitle), findsOneWidget);
      await takeScreenshot(binding, tester, '14-sign-out-dialog');

      // Confirm: signed out, the Firestore cache cleared, S1 (in the device
      // language again, since the settings were the user's). The page reloads
      // once more.
      final reloadsBeforeSignOut = reloads;
      await tester.tap(
        find.descendant(
          of: find.byType(SignOutDialog),
          matching: find.widgetWithText(TextButton, l10nEn.signOutAction),
        ),
      );
      await _pumpUntilFound(tester, find.byType(SignInScreen));
      expect(find.byType(SignOutDialog), findsNothing);
      expect(FirebaseAuth.instance.currentUser, isNull);
      expect(reloads, reloadsBeforeSignOut + 1);
      // The restarts of Story 2.7 (Android only) build the app again instead.
      expect(restartReloads, 0);
      expect(find.text(l10n.authSignInWithEmail), findsOneWidget);
      await takeScreenshot(binding, tester, '15-signed-out');

      // On web the terminated Firestore needs the page reload that the test
      // skipped, so the rest runs on Android only. S8 (Story 5.5) still opens
      // there, signed out, without signing in.
      if (kIsWeb) {
        await _publicDeletePage(
          tester,
          binding,
          email: email,
          password: password,
        );
        return;
      }

      // The cache is empty: users/{uid} is no longer on the device.
      await expectLater(
        FirebaseFirestore.instance
            .collection(usersCollection)
            .doc(uid)
            .get(const GetOptions(source: Source.cache))
            .timeout(const Duration(seconds: 20)),
        throwsA(isA<FirebaseException>()),
      );

      // Firestore works again after terminate: signing in again opens the
      // app with the settings read back from the server.
      await _tap(tester, find.text(l10n.authSignInWithEmail));
      await tester.enterText(_field(l10n.authEmailLabel), email);
      await tester.enterText(_field(l10n.authPasswordLabel), password);
      await _tap(tester, find.text(l10n.authSignIn).last);
      await _pumpUntilFound(tester, find.byType(AppShell));
      expect(FirebaseAuth.instance.currentUser?.email, email);
      await _pumpUntilFound(tester, find.text(l10nEn.navAccounts));

      // Story 5.4, the last step: S34 › About & legal › Withdraw consent shows
      // the optional consents (closed again), then S34 › Account › Delete
      // account: step 1, step 2 (the password when asked), and the account
      // is deleted: S1, and the server keeps only the tombstone of
      // users/{uid}. Android only, like the sign-in again above.
      final canDeleteAccount =
          !kIsWeb && await _commandIsLoaded(deleteAccountCommand);
      if (canDeleteAccount) {
        await _deleteAccount(
          tester,
          binding,
          l10nEn,
          uid: uid,
          email: email,
          password: password,
          reporter: reporter,
        );
      }

      // Story 5.5: the public deletion page S8. After the deletion above the
      // deleted account cannot sign in on it, and a fresh account signs in and
      // is deleted there; without the Command, the user is still signed in and
      // S8 offers "Delete account" (not tapped).
      await _publicDeletePage(
        tester,
        binding,
        email: email,
        password: password,
        canDelete: canDeleteAccount,
      );
    });
  });
}

/// Keeps the files of every export instead of sharing them.
class _KeptFiles implements FileSharer {
  final List<List<ExportFile>> shares = [];

  @override
  Future<bool> share(List<ExportFile> files) async {
    shares.add(files);
    return true;
  }
}

/// An [ImportFilePicker] that hands out the file the test sets.
class _KeptPicker implements ImportFilePicker {
  PickedFile? file;

  @override
  Future<PickedFile?> pickSpreadsheet() async => file;

  @override
  Future<PickedFile?> pickBackup() async => file;
}

/// A Safari tab on an iPhone where S5 has not shown yet; remembers
/// [markShown] in memory, as the browser service does without storage.
class _SafariIphoneTab implements HomeScreenHintService {
  int marks = 0;

  @override
  bool get inIphoneSafariTab => true;

  @override
  bool get onIphoneSafari => true;

  @override
  bool get wasShown => marks > 0;

  @override
  void markShown() => marks++;
}

/// Remote Config as the test sets it: the bundled defaults, then every
/// value given to [setMinAppVersion].
class _RemoteConfig implements FeatureFlags {
  final StreamController<FeatureFlagValues> _changes =
      StreamController.broadcast();
  FeatureFlagValues _current = FeatureFlagValues.defaults;

  @override
  Stream<FeatureFlagValues> watch() async* {
    yield _current;
    yield* _changes.stream;
  }

  /// Publishes `min_app_version` [version], as Vuong does in the console.
  void setMinAppVersion(String version) {
    _current = FeatureFlagValues.fromRaw({
      FeatureFlagKeys.minAppVersion: version,
    });
    _changes.add(_current);
  }

  /// Publishes the announcement keys of [values] (Story 12.9), as Vuong
  /// does in the console.
  void setAnnouncement(Map<String, String> values) {
    _current = FeatureFlagValues.fromRaw(values);
    _changes.add(_current);
  }

  Future<void> close() => _changes.close();
}

/// [AnnouncementMessaging] for the Emulator run: no FCM; [tap] plays a tap
/// on an announcement notification.
class _FakeAnnouncementMessaging implements AnnouncementMessaging {
  final StreamController<AnnouncementTap> _taps = StreamController.broadcast();

  void tap(AnnouncementTap tap) => _taps.add(tap);

  @override
  bool get isSupported => false;

  @override
  Future<bool> subscribe(String topic) async => false;

  @override
  Future<bool> unsubscribe(String topic) async => false;

  @override
  Future<void> prepare({required String channelName}) async {}

  @override
  Stream<AnnouncementTap> get taps => _taps.stream;

  @override
  Future<AnnouncementTap?> takeLaunchTap() async => null;
}

/// [FakeQuickRecordSurface] for the run: the widgets, the notification and the
/// tile are Android only, so the web has none.
class _AndroidOnlySurface extends FakeQuickRecordSurface {
  @override
  bool get isSupported => !kIsWeb;
}

/// Stories 12.2 to 12.8 (FR-24, FR-25): "Nhắc ghi sổ" on S34 (on, the time,
/// off, and a refused permission), then on Android "Thông báo ghi nhanh"
/// (on, off, blocked by the system) and "Thêm ô vào Cài đặt nhanh"; then
/// every way into the expense, income and transfer form from outside the
/// app (the reminder, a widget, the notification, the tile, a shortcut, and
/// the installed web app) goes through the router's gate to S11. It ends back
/// on S34.
Future<void> _quickRecord(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required FakeReminderScheduler reminderScheduler,
  required FakeQuickNotification quickNotification,
  required FakeQuickRecordSurface surface,
  required FakeAppShortcuts shortcuts,
}) async {
  final reminder = find.byKey(const ValueKey('settings-reminder'));
  final reminderTime = find.byKey(const ValueKey('settings-reminder-time'));
  final notification = find.byKey(
    const ValueKey('settings-quick-notification'),
  );
  final tile = find.byKey(const ValueKey('settings-quick-tile'));
  await _pumpUntilFound(tester, reminder);

  // 1. The reminder is off; the switch turns it on with the default time,
  // scheduled with the expense form as its target.
  expect(_rowSwitchOn(tester, reminder), isFalse);
  expect(reminderTime, findsNothing);
  await takeScreenshot(binding, tester, '11c-reminder-off');
  await _tap(tester, reminder);
  await _pumpUntilFound(tester, reminderTime);
  expect(_rowSwitchOn(tester, reminder), isTrue);
  expect(reminderScheduler.active, isNotNull);
  expect(reminderScheduler.active!.location, reminderRecordLocation);
  expect(reminderScheduler.active!.time, ReminderTime.defaultTime);
  if (kIsWeb) {
    // Web Push: the server needs the token of this browser.
    await _pumpUntil(tester, () => reminderScheduler.registrations > 0);
    expect(find.text(l10n.reminderWebHelper), findsOneWidget);
  }
  await takeScreenshot(binding, tester, '11d-reminder-on');

  // 2. "Giờ nhắc" opens the time picker; OK keeps the time.
  await _tap(tester, reminderTime);
  final ok = find.text(
    MaterialLocalizations.of(tester.element(find.byType(SettingsScreen)))
        .okButtonLabel,
  );
  await _pumpUntilFound(tester, ok);
  await takeScreenshot(binding, tester, '11e-reminder-time-picker');
  await _tap(tester, ok);
  expect(reminderTime, findsOneWidget);

  // 3. A tap on the reminder opens the expense form.
  reminderScheduler.tap(reminderRecordLocation);
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  expect(_routerOf(tester).state.uri.path, '/transaction/new/expense');
  expect(_routerOf(tester).state.uri.queryParameters['source'], 'reminder');
  await takeScreenshot(binding, tester, '11f-reminder-opens-form');
  _routerOf(tester).go(AppRoutes.settings);
  await _pumpUntilFound(tester, find.byType(SettingsScreen));

  // 4. Off cancels the scheduled reminder. On the web the browser keeps its
  // token while the notifications from OurMoney need it (Story 12.9).
  await _tap(tester, reminder);
  if (!kIsWeb) await _pumpUntil(tester, () => reminderScheduler.active == null);
  await _pumpUntil(tester, () => reminderTime.evaluate().isEmpty);
  expect(_rowSwitchOn(tester, reminder), isFalse);

  // 5. The system refuses the permission: the switch stays off and a line
  // says how to allow it.
  reminderScheduler
    ..permission = false
    ..grantsOnRequest = false;
  await _tap(tester, reminder);
  await _pumpUntilFound(
    tester,
    find.text(
      kIsWeb ? l10n.reminderDeniedWebHelper : l10n.reminderDeniedHelper,
    ),
  );
  expect(_rowSwitchOn(tester, reminder), isFalse);
  if (!kIsWeb) expect(reminderScheduler.active, isNull);
  await takeScreenshot(binding, tester, '11g-reminder-denied');
  reminderScheduler
    ..permission = true
    ..grantsOnRequest = true;

  // 6. Android only: the ongoing notification and the tile.
  if (kIsWeb) {
    expect(notification, findsNothing);
    expect(tile, findsNothing);
  } else {
    await _pumpUntilFound(tester, notification);
    expect(_rowSwitchOn(tester, notification), isFalse);
    await _tap(tester, notification);
    await _pumpUntil(tester, () => quickNotification.shown != null);
    expect(_rowSwitchOn(tester, notification), isTrue);
    await takeScreenshot(binding, tester, '11h-quick-notification-on');
    await _tap(tester, notification);
    await _pumpUntil(tester, () => quickNotification.shown == null);
    expect(_rowSwitchOn(tester, notification), isFalse);

    // Blocked by the system: off, a line and the button to the settings.
    quickNotification.allowed = false;
    await _tap(tester, notification);
    final openSettings = find.byKey(
      const ValueKey('settings-quick-notification-open-settings'),
    );
    await _pumpUntilFound(tester, openSettings);
    expect(_rowSwitchOn(tester, notification), isFalse);
    expect(find.text(l10n.quickNotificationDeniedHelper), findsOneWidget);
    await takeScreenshot(binding, tester, '11i-quick-notification-denied');
    await _tap(tester, openSettings);
    expect(quickNotification.settingsOpened, 1);
    quickNotification.allowed = true;

    // The tile: the system dialog adds it; an old Android says how by hand.
    final manual = find.byKey(const ValueKey('settings-quick-tile-manual'));
    await _tap(tester, tile);
    expect(surface.addTileRequests, 1);
    expect(manual, findsNothing);
    surface.addTileOutcome = QuickTileAddOutcome.needsManual;
    await _tap(tester, tile);
    await _pumpUntilFound(tester, manual);
    expect(surface.addTileRequests, 2);
    await takeScreenshot(binding, tester, '11j-quick-tile-manual');
    await _tap(tester, find.text(l10n.quickTileManualClose));
    expect(manual, findsNothing);
  }

  // 7. Every surface outside the app opens the form of its kind.
  Future<void> opensForm(
    String name,
    void Function() play,
    String path,
    String source,
  ) async {
    _routerOf(tester).go(AppRoutes.settings);
    await _pumpUntilFound(tester, find.byType(SettingsScreen));
    play();
    await _pumpUntilFound(tester, find.byType(RecordFormScreen));
    final uri = _routerOf(tester).state.uri;
    expect(uri.path, path, reason: name);
    expect(uri.queryParameters['source'], source, reason: name);
    await takeScreenshot(binding, tester, '11k-opens-form-$name');
  }

  if (kIsWeb) {
    // The installed web app: the manifest shortcuts open the income form.
    await opensForm(
      'pwa',
      () => _routerOf(tester).go('/transaction/new/income?source=pwa'),
      '/transaction/new/income',
      pwaRecordSource,
    );
  } else {
    await opensForm(
      'widget',
      () => surface.tap(widgetRecordLocation('income')),
      '/transaction/new/income',
      widgetRecordSource,
    );
    await opensForm(
      'notification',
      () => surface.tap(notificationRecordLocation('transfer')),
      '/transaction/new/transfer',
      notificationRecordSource,
    );
    await opensForm(
      'tile',
      () => surface.tap(tileRecordLocation),
      '/transaction/new/expense',
      tileRecordSource,
    );
    await opensForm(
      'shortcut',
      () => shortcuts.tap(shortcutRecordLocation('income')),
      '/transaction/new/income',
      shortcutRecordSource,
    );
    // A location the gate does not know opens Home, never a screen.
    _routerOf(tester).go(AppRoutes.book);
    await _pumpUntilFound(tester, find.byType(BookBody));
    surface.tap('/settings?x=1');
    await _pumpUntil(
      tester,
      () => _routerOf(tester).state.uri.path == AppRoutes.home,
    );
    expect(find.byType(RecordFormScreen), findsNothing);
  }

  _routerOf(tester).go(AppRoutes.settings);
  await _pumpUntilFound(tester, find.byType(SettingsScreen));
}

/// Leaves the app and comes back as Android does, through every state in
/// order (the framework refuses a jump from resumed to hidden).
void _leaveAndReturn(IntegrationTestWidgetsFlutterBinding binding) {
  const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ].forEach(binding.handleAppLifecycleStateChanged);
}

/// Story 12.9 (FR-61): a valid announcement in Remote Config shows the banner
/// on Home; its button opens the Sổ, back on Home the banner is still there,
/// ✕ hides it for good (the ID is kept on the device), a tap on a push with
/// `route=/plan?offering=flash_test` opens Home (there is no plan screen
/// yet), and an announcement taken out of Remote Config leaves nothing. It
/// ends back on S34.
Future<void> _announcements(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
  _RemoteConfig remoteConfig,
  _FakeAnnouncementMessaging messaging,
) async {
  const banner = ValueKey('announcement-banner');
  const values = {
    'announcement_id': 'e2e_news',
    'announcement_title_vi': 'Có tin mới từ OurMoney',
    'announcement_body_vi': 'Mở Sổ để xem thay đổi mới.',
    'announcement_cta_label_vi': 'Mở Sổ',
    'announcement_route': '/book',
  };
  await _openTab(tester, l10n, AppDestination.home);
  expect(find.byKey(banner), findsNothing);

  remoteConfig.setAnnouncement(values);
  await _pumpUntilFound(tester, find.byKey(banner));
  expect(find.text(values['announcement_title_vi']!), findsOneWidget);
  await takeScreenshot(binding, tester, '11a-announcement-banner');

  await _tap(tester, find.byKey(const ValueKey('announcement-banner-cta')));
  expect(_routerOf(tester).state.uri.path, AppRoutes.book);
  await _openTab(tester, l10n, AppDestination.home);
  expect(find.byKey(banner), findsOneWidget);

  await _tap(tester, find.byKey(const ValueKey('announcement-banner-dismiss')));
  expect(find.byKey(banner), findsNothing);
  await takeScreenshot(binding, tester, '11b-announcement-dismissed');
  // Kept on the device, and the same announcement does not come back.
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  expect(
    await container.read(dismissedAnnouncementStoreProvider).read(),
    contains('e2e_news'),
  );
  remoteConfig.setAnnouncement(values);
  await tester.pumpAndSettle();
  expect(find.byKey(banner), findsNothing);

  // A tap on a push for the flash sale: Home, as there is no plan screen.
  _routerOf(tester).go(AppRoutes.book);
  await tester.pumpAndSettle();
  messaging.tap(
    const AnnouncementTap(id: 'flash_test', route: '/plan?offering=flash_test'),
  );
  await tester.pumpAndSettle();
  expect(_routerOf(tester).state.uri.path, AppRoutes.home);

  remoteConfig.setAnnouncement(const {});
  await tester.pumpAndSettle();
  expect(find.byKey(banner), findsNothing);

  // Back to S34 for the rest of the run.
  _routerOf(tester).go(AppRoutes.settings);
  await _pumpUntilFound(tester, find.byType(SettingsScreen));
}

/// Story 12.1 (FR-2): turns the app lock on from S34 with a PIN and the
/// "every time" timeout, leaves and comes back to the app so S6 covers it,
/// shows a wrong PIN and the right one, then turns the lock off.
Future<void> _appLock(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  const pin = '4821';
  Future<void> type(String digits) async {
    for (final digit in digits.split('')) {
      await _tap(tester, find.byKey(ValueKey('pin-key-$digit')));
    }
  }

  final confirm = find.byKey(const ValueKey('pin-pad-confirm'));
  final lockRow = find.byKey(const ValueKey('settings-app-lock'));
  final lockScreen = find.byKey(const ValueKey('lock-screen'));

  // 1. The switch opens the setup: PIN, the same PIN again, the timeout.
  await _tap(tester, lockRow);
  await _pumpUntilFound(tester, find.text(l10n.appLockSetupEnterPin));
  await type(pin);
  await _tap(tester, confirm);
  await _pumpUntilFound(tester, find.text(l10n.appLockSetupConfirmPin));
  await type(pin);
  await _tap(tester, confirm);
  await _pumpUntilFound(tester, find.text(l10n.appLockSetupTimeoutTitle));
  await _tap(tester, find.byKey(const ValueKey('setup-timeout-immediately')));
  await takeScreenshot(binding, tester, '11a-app-lock-setup');
  final turnOn = find.byKey(const ValueKey('setup-turn-on'));
  final carryOn = find.byKey(const ValueKey('setup-timeout-continue'));
  await _pumpUntil(
    tester,
    () => turnOn.evaluate().isNotEmpty || carryOn.evaluate().isNotEmpty,
  );
  if (turnOn.evaluate().isNotEmpty) {
    await _tap(tester, turnOn);
  } else {
    // A device with biometrics offers them; not used in this run.
    await _tap(tester, carryOn);
    await _tap(tester, find.byKey(const ValueKey('setup-skip-biometric')));
  }
  await _pumpUntilFound(tester, find.byType(SettingsScreen));
  expect(lockScreen, findsNothing);

  // 2. Leaving the app and coming back: S6 covers every screen.
  _leaveAndReturn(binding);
  await _pumpUntilFound(tester, lockScreen);
  expect(find.byType(SettingsScreen), findsNothing);
  await takeScreenshot(binding, tester, '11b-app-lock-s6');

  // 3. A wrong PIN says so; the right one opens the app where it was.
  await type('1111');
  await _tap(tester, confirm);
  await _pumpUntilFound(tester, find.text(l10n.pinWrong));
  await type(pin);
  await _tap(tester, confirm);
  await _pumpUntil(tester, () => lockScreen.evaluate().isEmpty);
  expect(find.byType(SettingsScreen), findsOneWidget);

  // 4. The lock off again: it asks for the PIN first.
  await _tap(tester, lockRow);
  await _pumpUntilFound(tester, find.text(l10n.appLockDisablePrompt));
  await type(pin);
  await _tap(tester, confirm);
  await _pumpUntilFound(tester, find.byType(SettingsScreen));
  expect(find.byKey(const ValueKey('settings-lock-timeout')), findsNothing);
}

/// Waits until `users/{uid}.[field]` on the Emulator server is [expected]:
/// a settings write reaches the server shortly after the app shows it.
Future<void> _expectServerSetting(
  String uid,
  String field,
  Object expected, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final deadline = DateTime.now().add(timeout);
  Object? value;
  while (true) {
    final doc = await FirebaseFirestore.instance
        .collection(usersCollection)
        .doc(uid)
        .get(const GetOptions(source: Source.server))
        .timeout(timeout);
    value = doc.data()?[field];
    if (value == expected) return;
    if (DateTime.now().isAfter(deadline)) {
      fail('users/$uid.$field is $value on the server, not $expected');
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
}

/// The switch row titled [title] on S2.
SwitchListTile _switchOf(WidgetTester tester, String title) =>
    tester.widget<SwitchListTile>(
      find.ancestor(
        of: find.text(title),
        matching: find.byType(SwitchListTile),
      ),
    );

/// Agrees on S2 for the terms [version]: through the button (the Command),
/// or, when [viaCommand] is false (CI web without Functions), by writing the
/// three records over REST as the Command would, with error reports on.
Future<void> _agree(
  WidgetTester tester,
  AppLocalizations l10n, {
  required bool viaCommand,
  required String uid,
  required int version,
}) async {
  if (viaCommand) {
    await _tap(tester, find.text(l10n.consentAgree));
    return;
  }
  final now = DateTime.now().toUtc().toIso8601String();
  for (final (purpose, accepted) in [
    ('core', true),
    ('analytics', false),
    ('error_reports', true),
  ]) {
    final id = 'e2e-$uid-v$version-$purpose';
    final response = await http.post(
      Uri.parse('$_firestoreRest/$consentsCollection?documentId=$id'),
      headers: _ownerHeaders,
      body: jsonEncode({
        'fields': {
          'id': {'stringValue': id},
          'uid': {'stringValue': uid},
          'purpose': {'stringValue': purpose},
          'accepted': {'booleanValue': accepted},
          'policy_version': {'integerValue': '$version'},
          'locale': {'stringValue': fallbackLocale.languageCode},
          'platform': {'stringValue': kIsWeb ? 'web' : 'android'},
          'app_version': {'stringValue': 'e2e'},
          'server_time': {'timestampValue': now},
          'server_updated_at': {'timestampValue': now},
        },
      }),
    );
    expect(response.statusCode, 200, reason: response.body);
  }
}

/// Whether the Command [name] is loaded on the Functions Emulator: a call
/// with no data reaches the Command, which refuses it as
/// `invalid-argument`. Any other answer (`not-found` on Android, `internal`
/// on web) means it is not; the answer is printed.
///
/// On Android the Command must be loaded, so the test fails when it is not.
/// CI web does not build functions/ yet: there the test writes what the
/// Command would write over REST instead (docs/firebase-environments.md).
Future<bool> _commandIsLoaded(String name) async {
  var loaded = false;
  try {
    await FirebaseFunctions.instanceFor(region: functionsRegion)
        .httpsCallable(name)
        .call<Object?>(<String, Object?>{})
        .timeout(const Duration(seconds: 20));
    loaded = true;
  } on FirebaseFunctionsException catch (error) {
    debugPrint('$name probe: ${error.code} ${error.message}');
    loaded = error.code == 'invalid-argument';
  } on Object catch (error) {
    debugPrint('$name probe: ${error.runtimeType}');
  }
  if (!loaded) {
    if (!kIsWeb) {
      fail(
        '$name is not loaded on the Functions Emulator. Build it first '
        '(npm ci --prefix functions && npm --prefix functions run build), '
        'then start the Emulator again.',
      );
    }
    debugPrint(
      '$name is not loaded on the Functions Emulator: writing its documents '
      'over REST instead of calling the Command.',
    );
  }
  return loaded;
}

/// Taps "Tạo Hộ" on S3 (the Command), or, when [viaCommand] is false (CI
/// web without Functions), writes over REST what the Command would write
/// for the owner [uid]: the household, the membership, both settings and,
/// last, the member with its `uid`, which the collection-group query of
/// the app reads. The default categories are left to the Command.
Future<void> _createHousehold(
  WidgetTester tester,
  AppLocalizations l10n, {
  required bool viaCommand,
  required String uid,
}) async {
  if (viaCommand) {
    await _tap(tester, find.text(l10n.createHouseholdSubmit).last);
    return;
  }
  final now = {'timestampValue': DateTime.now().toUtc().toIso8601String()};
  final householdId = newId();
  final membershipId = newId();
  final household = '$householdsCollection/$householdId';
  Future<void> write(String path, Map<String, Object?> fields) async {
    final response = await http.patch(
      Uri.parse('$_firestoreRest/$path'),
      headers: _ownerHeaders,
      body: jsonEncode({
        'fields': {...fields, 'server_updated_at': now},
      }),
    );
    expect(response.statusCode, 200, reason: response.body);
  }

  await write(household, {
    'id': {'stringValue': householdId},
    'name': {'stringValue': _householdName},
    'owner_uid': {'stringValue': uid},
    'created_by': {'stringValue': uid},
    'created_at': now,
    'deleted_at': {'nullValue': null},
    'schema_version': {'integerValue': '1'},
  });
  await write('$household/$settingsCollection/$periodSettingsId', {
    'start_day': {'integerValue': '$_periodStartDay'},
  });
  await write('$household/$settingsCollection/$currencySettingsId', {
    'main_currency': {'stringValue': 'VND'},
  });
  await write('$household/memberships/$membershipId', {
    'id': {'stringValue': membershipId},
    'uid': {'stringValue': uid},
    'status': {'stringValue': 'active'},
    'created_at': now,
  });
  await write('$household/$membersCollection/$uid', {
    'uid': {'stringValue': uid},
    'role': {'stringValue': 'owner'},
    'status': {'stringValue': 'active'},
    'membership_id': {'stringValue': membershipId},
    'write_locked': {'booleanValue': false},
    'is_child': {'booleanValue': false},
    'display_name': {'nullValue': null},
    'joined_at': now,
  });
  // The default categories, with the write protocol (Story 3.6).
  final seedWriteId = newId();
  for (final (kind, names) in [
    ('expense', _viExpenseCategories),
    ('income', _viIncomeCategories),
  ]) {
    for (final (index, name) in names.indexed) {
      final id = newId();
      await write('$household/categories/$id', {
        'id': {'stringValue': id},
        'name': {'stringValue': name},
        'kind': {'stringValue': kind},
        'parent_id': {'nullValue': null},
        'sort_order': {'integerValue': '$index'},
        'hidden': {'booleanValue': false},
        'created_by': {'stringValue': uid},
        'created_at': now,
        // A fixed past time, as `createHousehold` writes it.
        'edited_at': {'timestampValue': '1970-01-01T00:00:00Z'},
        'deleted_at': {'nullValue': null},
        'write_op': {'stringValue': 'create'},
        'write_id': {'stringValue': seedWriteId},
        'updated_by': {'stringValue': uid},
        'schema_version': {'integerValue': '1'},
      });
    }
  }
  // S3 goes Home by itself only after its own "Tạo Hộ" (Story 2.5): here
  // the Command's writes came over REST, so go Home as S3 would, once the
  // app shows the household.
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  await _pumpUntil(
    tester,
    () => container.read(currentHouseholdIdProvider).value == householdId,
  );
  container.read(routerProvider).go(AppRoutes.home);
  await tester.pumpAndSettle();
}

/// Expects the household the flow created on the Emulator server, read as
/// the user [uid]: its name, the user as active owner with a membership,
/// periods from day 5 and VND, and (when [withCategories], written by the
/// Command) the 18 default categories in Vietnamese, "Phí" included. A
/// client write to the household is refused.
Future<void> _expectHouseholdOnServer(
  WidgetTester tester, {
  required String uid,
  required bool withCategories,
}) async {
  const server = GetOptions(source: Source.server);
  const timeout = Duration(seconds: 20);
  final container = ProviderScope.containerOf(
    tester.element(find.byType(HomeBody)),
  );
  final householdId = container.read(currentHouseholdIdProvider).value!;
  // One ledger store for the household shown, synced from the server
  // (Story 3.3).
  expect(container.read(ledgerScopeProvider)?.householdId, householdId);
  final store = container.read(ledgerStoreProvider);
  expect(store, isNotNull);
  expect(
    await store!.serverSynced(LedgerChannel.values.toSet()).timeout(timeout),
    isTrue,
  );
  final household = FirebaseFirestore.instance
      .collection(householdsCollection)
      .doc(householdId);
  final data = (await household.get(server).timeout(timeout)).data()!;
  expect(data['name'], _householdName);
  expect(data['owner_uid'], uid);
  final member =
      (await household
              .collection(membersCollection)
              .doc(uid)
              .get(server)
              .timeout(timeout))
          .data()!;
  expect(member['role'], 'owner');
  expect(member['status'], 'active');
  final membership = await household
      .collection('memberships')
      .doc(member['membership_id'] as String)
      .get(server)
      .timeout(timeout);
  expect(membership.get('uid'), uid);
  final settings = household.collection(settingsCollection);
  final period = await settings
      .doc(periodSettingsId)
      .get(server)
      .timeout(timeout);
  expect(period.get('start_day'), _periodStartDay);
  final currency = await settings
      .doc(currencySettingsId)
      .get(server)
      .timeout(timeout);
  expect(currency.get('main_currency'), 'VND');
  if (withCategories) {
    final categories = await household
        .collection('categories')
        .get(server)
        .timeout(timeout);
    expect(categories.docs, hasLength(18));
    expect(
      categories.docs.map((doc) => doc.get('name')),
      containsAll(<String>['Ăn uống', 'Lương', 'Phí']),
    );
  }
  await expectLater(
    household.update({'name': 'Forged'}).timeout(timeout),
    throwsA(
      isA<FirebaseException>().having(
        (e) => e.code,
        'code',
        'permission-denied',
      ),
    ),
  );
}

/// REST base of the Firestore Emulator documents of `demo-ourmoney`.
String get _firestoreRest =>
    'http://${_emulator.emulatorHost}:${EmulatorPorts.firestore}/v1/projects/'
    '$emulatorProjectId/databases/(default)/documents';

/// `Bearer owner` makes the Firestore Emulator skip the rules, as the
/// Admin SDK of a Command does.
const Map<String, String> _ownerHeaders = {
  'Authorization': 'Bearer owner',
  'Content-Type': 'application/json',
};

/// Sets the [role] of member [uid] in household [householdId] on the
/// Emulator, skipping the rules as a Command does.
Future<void> _setRole(String householdId, String uid, String role) async {
  final response = await http.patch(
    Uri.parse(
      '$_firestoreRest/$householdsCollection/$householdId/$membersCollection/'
      '$uid?updateMask.fieldPaths=role',
    ),
    headers: _ownerHeaders,
    body: jsonEncode({
      'fields': {
        'role': {'stringValue': role},
      },
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
}

/// Sets `owner_uid` of household [householdId] to [uid] on the Emulator,
/// skipping the rules as a Command does.
Future<void> _setOwnerUid(String householdId, String uid) async {
  final response = await http.patch(
    Uri.parse(
      '$_firestoreRest/$householdsCollection/$householdId'
      '?updateMask.fieldPaths=owner_uid',
    ),
    headers: _ownerHeaders,
    body: jsonEncode({
      'fields': {
        'owner_uid': {'stringValue': uid},
      },
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
}

/// Sets `config/app.policy_version` to [version], as Vuong does in the
/// console when the terms change.
Future<void> _setPolicyVersion(int version) async {
  final response = await http.patch(
    Uri.parse(
      '$_firestoreRest/$appConfigPath?updateMask.fieldPaths=policy_version',
    ),
    headers: _ownerHeaders,
    body: jsonEncode({
      'fields': {
        'policy_version': {'integerValue': '$version'},
      },
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
}

/// Deletes `config/app`, so the terms are back at version 1.
Future<void> _deleteAppConfig() async {
  final response = await http.delete(
    Uri.parse('$_firestoreRest/$appConfigPath'),
    headers: _ownerHeaders,
  );
  expect(response.statusCode, 200, reason: response.body);
}

/// The text field labelled [label].
Finder _field(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(TextField));

/// Scrolls [finder] into the middle of the view (never under a
/// translucent bar), taps it and lets the app settle.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Story 4.20: Home's "Ghi nhanh" is three equal tiles Chi, Thu, Chuyển in
/// one row; a tap opens S11 on the tab and closing it gives the focus back
/// to the tile.
Future<void> _expectQuickEntryTiles(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final tiles = [
    for (final kind in ['expense', 'income', 'transfer'])
      find.byKey(ValueKey('quick-record-$kind')),
  ];
  for (final tile in tiles) {
    expect(tile, findsOneWidget);
  }
  final rects = [for (final tile in tiles) tester.getRect(tile)];
  expect(rects[0].top, rects[1].top);
  expect(rects[1].top, rects[2].top);
  expect(rects[0].width, closeTo(rects[1].width, 0.01));
  expect(rects[1].width, closeTo(rects[2].width, 0.01));
  expect(rects[0].right, lessThan(rects[1].left));
  expect(rects[1].right, lessThan(rects[2].left));
  expect(
    find.descendant(
      of: tiles[0],
      matching: find.text(l10n.quickEntryExpenseShort),
    ),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: tiles[2],
      matching: find.text(l10n.quickEntryTransferShort),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '03a-home-quick-entry');

  for (final kind in ['expense', 'transfer']) {
    await _tap(tester, find.byKey(ValueKey('quick-record-$kind')));
    await _pumpUntilFound(tester, find.byType(RecordFormScreen));
    await _tap(tester, find.byType(CloseButton));
    await _pumpUntilFound(tester, find.byType(HomeBody));
  }
}

/// Opens the choices of the settings row [rowKey] (S34, Story 4.18) and
/// taps [label]: the choice applies at once and the sheet closes.
Future<void> _chooseSetting(
  WidgetTester tester,
  Key rowKey,
  String label,
) async {
  await _tap(tester, find.byKey(rowKey));
  await _tap(
    tester,
    find.descendant(
      of: find.byType(SettingsChoiceRow),
      matching: find.text(label),
    ),
  );
}

/// Whether the switch of the settings row [row] (S23) is on.
bool _rowSwitchOn(WidgetTester tester, Finder row) => tester
    .widget<Switch>(find.descendant(of: row, matching: find.byType(Switch)))
    .value;

/// Opens the ⋮ menu of S26 or S27 and taps "Điều chỉnh số dư".
Future<void> _tapAdjustBalance(WidgetTester tester) async {
  await _tap(tester, find.byKey(const ValueKey('account-detail-menu')));
  await _tap(tester, find.byKey(const ValueKey('account-detail-adjust')));
}

/// Types [text] into the field [finder] finds, as [WidgetTester.enterText]
/// does, once the focus has settled. On web the browser's own input reports
/// its value, still empty, back to the app a moment after it takes the
/// focus, which would wipe text sent before that.
///
/// A field typed in before that has lost the focus since (to a sheet, say)
/// is tapped first, as the user would: [WidgetTester.showKeyboard] alone
/// asks for the keyboard only when the field is not the binding's
/// [TestWidgetsFlutterBinding.focusedEditable] already, so the text would
/// go nowhere.
Future<void> _enterText(WidgetTester tester, Finder finder, String text) async {
  final editable = tester.state<EditableTextState>(
    find.descendant(
      of: finder,
      matching: find.byType(EditableText),
      matchRoot: true,
    ),
  );
  if (identical(tester.binding.focusedEditable, editable) &&
      !editable.widget.focusNode.hasFocus) {
    await _tap(tester, finder);
  }
  await tester.showKeyboard(finder);
  await tester.idle();
  await tester.pumpAndSettle();
  await tester.enterText(finder, text);
  await tester.pumpAndSettle();
}

/// Pumps until [finder] finds something: sign-in answers come from the
/// Emulator over the network.
Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out after $timeout waiting for $finder');
    }
    await tester.pump();
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}

/// Pumps until [condition] holds: the collection switches answer
/// asynchronously.
Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out after $timeout waiting for a condition');
    }
    await tester.pump();
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

Finder _inBottomNav(Finder matching) =>
    find.descendant(of: find.byType(AppBottomNav), matching: matching);

/// Expects Home of the household the flow created: the switcher with its
/// name and the "Chủ hộ" chip in the top bar, the Period card of a period
/// starting on [_periodStartDay] (read from `settings/period`), and "Chưa có
/// Tài khoản tiền" with "Tạo Tài khoản tiền", once the book has loaded (a
/// slow device reads it after the Period card shows).
Future<void> _expectNewHome(WidgetTester tester, AppLocalizations l10n) async {
  await _pumpUntilFound(tester, find.text(l10n.emptyMoneyAccountsTitle));
  final page = tester.widget<DestinationPage>(find.byType(DestinationPage));
  expect(page.destination, AppDestination.home);
  final topBar = find.byType(AppTopBar);
  expect(
    find.descendant(
      of: find.descendant(of: topBar, matching: find.byType(HouseholdSwitcher)),
      matching: find.text(_householdName),
    ),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: find.descendant(of: topBar, matching: find.byType(RoleChip)),
      matching: find.text(l10n.roleOwner),
    ),
    findsOneWidget,
  );
  expect(find.byKey(const ValueKey('period-card-eyebrow')), findsOneWidget);
  final container = ProviderScope.containerOf(
    tester.element(find.byType(PeriodCard)),
  );
  final language = container.read(appLanguageProvider);
  final period = currentPeriod(
    startDay: _periodStartDay,
    today: container.read(appClockProvider)(),
  );
  String day(DateTime date) =>
      formatDay(date.year, date.month, date.day, language);
  // The first line of the card: "Kỳ này · range · Ngày x/y".
  final card = find.byType(PeriodCard);
  expect(
    find.descendant(
      of: card,
      matching: find.text(
        l10n.homePeriodEyebrow(
          l10n.homePeriodRange(day(period.start), day(period.end)),
          period.dayNumber,
          period.dayCount,
        ),
      ),
    ),
    findsOneWidget,
  );
  expect(find.text(l10n.emptyMoneyAccountsTitle), findsOneWidget);
  expect(find.text(l10n.homeCreateMoneyAccount), findsOneWidget);
}

/// The Vietnamese default expense categories of `createHousehold`, in order.
const List<String> _viExpenseCategories = [
  'Ăn uống',
  'Xã giao',
  'Thú cưng',
  'Đi lại',
  'Văn hoá',
  'Nhà cửa',
  'Quần áo',
  'Làm đẹp',
  'Sức khoẻ',
  'Giáo dục',
  'Quà tặng',
  'Khác',
  'Phí',
];

/// The Vietnamese default income categories of `createHousehold`, in order.
const List<String> _viIncomeCategories = [
  'Trợ cấp',
  'Lương',
  'Tiền lặt vặt',
  'Thưởng',
  'Khác',
];

/// Opens the household and settings hub (S20) from the ⚙ button of the top
/// bar of a tab root (Story 4.19), and expects it. Without a top bar
/// (expanded) it goes to the hub through the router.
Future<void> openHub(WidgetTester tester, AppLocalizations l10n) async {
  final button = find.byKey(const ValueKey('hub-button'));
  if (button.evaluate().isEmpty) {
    _routerOf(tester).go(AppRoutes.household);
  } else {
    await tester.tap(button);
  }
  await tester.pumpAndSettle();
  _expectHub(tester, l10n);
}

GoRouter _routerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(OurMoneyApp)))
        .read(routerProvider);

/// Opens the money accounts (S24, the Tài khoản tab) through the router, from
/// any screen.
Future<void> _openAccounts(WidgetTester tester) async {
  _routerOf(tester).go(AppRoutes.accounts);
  await tester.pumpAndSettle();
}

/// Opens the private accounts (S29, the Tài khoản riêng segment of the Tài
/// khoản tab) through the router, from any screen.
Future<void> _openFunds(WidgetTester tester) async {
  _routerOf(tester).go(AppRoutes.funds);
  await tester.pumpAndSettle();
}

/// Taps the bottom-bar tab [tab], or goes there through the router when
/// there is no bottom bar (a hub screen).
Future<void> _openTab(
  WidgetTester tester,
  AppLocalizations l10n,
  AppDestination tab,
) async {
  if (find.byType(AppBottomNav).evaluate().isEmpty) {
    _routerOf(tester).go(tab.path);
    await tester.pumpAndSettle();
  } else {
    await _tap(tester, _inBottomNav(find.text(tab.label(l10n))));
  }
}

/// Expects the household and settings hub (S20): "Thành viên & Lời mời",
/// "Cài đặt Hộ", "Đám tiệc", "Ăn uống" (always there for the owner, Story
/// 21.3), "Danh mục", "Mẫu giao dịch", "Giao dịch định kỳ", "Thùng rác", then
/// "Cài đặt".
void _expectHub(WidgetTester tester, AppLocalizations l10n) {
  final page = tester.widget<DestinationPage>(find.byType(DestinationPage));
  expect(page.destination, AppDestination.householdHub);
  expect(find.byType(HouseholdHub), findsOneWidget);
  expect(
    [
      for (final row in tester.widgetList<HubLinkRow>(find.byType(HubLinkRow)))
        row.destination.compactLabel(l10n),
    ],
    [
      l10n.membersAndInvitesTitle,
      l10n.navHouseholdSettings,
      l10n.navEvents,
      l10n.navMeals,
      l10n.navCategories,
      l10n.navTemplates,
      l10n.navRecurring,
      l10n.navTrash,
      l10n.navSettings,
    ],
  );
}

/// The invites of household [householdId] on the Emulator, read past the
/// rules: each document's ID and its REST fields.
Future<List<({String inviteId, Map<String, Map<String, Object?>> fields})>>
_readInvites(String householdId) async {
  final response = await http.get(
    Uri.parse(
      '$_firestoreRest/$householdsCollection/$householdId/$invitesCollection',
    ),
    headers: _ownerHeaders,
  );
  expect(response.statusCode, 200, reason: response.body);
  final body = jsonDecode(response.body) as Map<String, Object?>;
  final documents = (body['documents'] as List<Object?>?) ?? const [];
  return [
    for (final document in documents.cast<Map<String, Object?>>())
      (
        inviteId: (document['name']! as String).split('/').last,
        fields: (document['fields']! as Map<String, Object?>).map(
          (key, value) => MapEntry(key, value! as Map<String, Object?>),
        ),
      ),
  ];
}

/// Story 2.4 on the Emulator, from S21 of the owner signed in as
/// [ownerEmail]: the owner makes an editor invite through the app (its code
/// read over REST), signs out, and a second person opens the invite link,
/// creates an account on S1, agrees on S2, sees on S4 the household and the
/// role, and joins: Home of "Nhà E2E" with "Người ghi", and on the server
/// the member, the membership and the used invite. The link opened again
/// says they are in the household already; a wrong code is refused.
///
/// Story 2.5: the second person opens S9 ("Nhà E2E" as "Người ghi"),
/// creates "Nhà E2E 2" from it (Home as its owner), switches back to "Nhà
/// E2E" (as "Người ghi" again), and the server keeps "Nhà E2E" as the
/// household they used last; signed out and in again, they are back on
/// "Nhà E2E". Then the owner signs in again and S21 lists the new member as
/// "Người ghi".
///
/// Story 2.6, when the Functions Emulator runs `changeRole` and
/// `transferOwnership` ([_changeRoleAndTransfer]): the owner makes the new
/// member a viewer on S22, then hands the household over to them, and the
/// flow ends back on S21 with the roles of before.
///
/// Story 2.7, when the Functions Emulator also runs `removeMember` and
/// `leaveHousehold` ([_removeAndLeave]): the owner removes the new member;
/// the member leaves; the member is removed while the app is open; the
/// flow ends back on S21 of the owner, without the member.
Future<void> _joinWithInviteLink(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
  required String ownerEmail,
  required String password,
}) async {
  // The owner makes a new editor invite.
  await _tap(tester, find.byKey(const ValueKey('members-invite')));
  await _tap(
    tester,
    find.descendant(
      of: find.byType(InviteSheet),
      matching: find.text(l10n.roleEditor),
    ),
  );
  await _pumpUntilFound(tester, find.text(l10n.inviteCodeLabel));
  await _tap(tester, find.text(l10n.inviteDoneAction));
  final pending = [
    for (final invite in await _readInvites(householdId))
      if (!invite.fields.containsKey('revoked_at')) invite,
  ];
  expect(pending, hasLength(1));
  final inviteId = pending.single.inviteId;
  final code = pending.single.fields['code']!['stringValue']! as String;

  // Signed out elsewhere, then the invite link opens: S1 keeps it.
  final router = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  ).read(routerProvider);
  await FirebaseAuth.instance.signOut();
  await _pumpUntilFound(tester, find.byType(SignInScreen));
  router.go(AppRoutes.joinWith(code));
  await tester.pumpAndSettle();
  expect(find.byType(SignInScreen), findsOneWidget);

  // A second person creates an account and agrees: S4 with that code.
  final email = 'e2e-join-${DateTime.now().millisecondsSinceEpoch}@example.com';
  await _tap(tester, find.text(l10n.authCreateAccountWithEmail));
  await tester.enterText(_field(l10n.authEmailLabel), email);
  await tester.enterText(_field(l10n.authPasswordLabel), password);
  await _tap(tester, find.text(l10n.authCreateAccount).last);
  await _pumpUntilFound(tester, find.byType(ConsentScreen));
  final uid = FirebaseAuth.instance.currentUser!.uid;
  await _tap(tester, find.text(l10n.consentAgree));
  await _pumpUntilFound(tester, find.byType(JoinHouseholdScreen));
  final invited = find.text(l10n.joinInvited(_householdName, l10n.roleEditor));
  await _pumpUntilFound(tester, invited);
  expect(find.byType(CreateHouseholdScreen), findsNothing);
  await takeScreenshot(binding, tester, '09e-join-invite');

  // "Vào Hộ": Home of the household, as an editor.
  await _tap(tester, find.text(l10n.joinAction));
  await _pumpUntilFound(
    tester,
    find.descendant(
      of: find.byType(RoleChip),
      matching: find.text(l10n.roleEditor),
    ),
  );
  expect(
    find.descendant(
      of: find.byType(HouseholdSwitcher),
      matching: find.text(_householdName),
    ),
    findsOneWidget,
  );
  expect(find.byType(JoinHouseholdScreen), findsNothing);
  await takeScreenshot(binding, tester, '09f-joined');

  // On the server: the member, the membership and the used invite.
  final household = '$householdsCollection/$householdId';
  final member = await _readDocument('$household/$membersCollection/$uid');
  expect(member['role']!['stringValue'], 'editor');
  expect(member['status']!['stringValue'], 'active');
  expect(member['uid']!['stringValue'], uid);
  final membershipId = member['membership_id']!['stringValue']! as String;
  final membership = await _readDocument(
    '$household/memberships/$membershipId',
  );
  expect(membership['uid']!['stringValue'], uid);
  expect(membership['status']!['stringValue'], 'active');
  final invite = await _readDocument('$household/$invitesCollection/$inviteId');
  expect(invite['used_by']!['stringValue'], uid);
  expect(invite['used_at']!['timestampValue'], isA<String>());

  // The link again: already in the household; "Mở Hộ" opens it.
  router.go(AppRoutes.joinWith(code));
  await _pumpUntilFound(
    tester,
    find.text(l10n.joinAlreadyMember(_householdName)),
  );
  await _tap(tester, find.text(l10n.joinOpenHousehold));
  await _pumpUntilFound(tester, find.byType(AppShell));

  // A wrong code is refused.
  router.go(AppRoutes.joinWith('0000000000000000000000000000'));
  await _pumpUntilFound(tester, find.text(l10n.joinCodeWrong));
  await _tap(tester, find.text(l10n.commonCancel));
  await _pumpUntilFound(tester, find.byType(AppShell));

  await _switchHouseholds(
    tester,
    binding,
    l10n,
    householdId: householdId,
    uid: uid,
  );

  // Signed out and in again: Home of "Nhà E2E", the household used last,
  // not the newer "Nhà E2E 2".
  await FirebaseAuth.instance.signOut();
  await _pumpUntilFound(tester, find.byType(SignInScreen));
  await FirebaseAuth.instance.signInWithEmailAndPassword(
    email: email,
    password: password,
  );
  await _pumpUntilFound(
    tester,
    find.descendant(
      of: find.byType(HouseholdSwitcher),
      matching: find.text(_householdName),
    ),
  );
  expect(
    find.descendant(
      of: find.byType(HouseholdSwitcher),
      matching: find.text(_secondHouseholdName),
    ),
    findsNothing,
  );
  expect(
    find.descendant(
      of: find.byType(RoleChip),
      matching: find.text(l10n.roleEditor),
    ),
    findsOneWidget,
  );

  // The owner signs in again, back on S21.
  await FirebaseAuth.instance.signOut();
  await _pumpUntilFound(tester, find.byType(SignInScreen));
  await FirebaseAuth.instance.signInWithEmailAndPassword(
    email: ownerEmail,
    password: password,
  );
  await _pumpUntilFound(tester, find.byType(AppShell));
  await _pumpUntilFound(
    tester,
    find.descendant(
      of: find.byType(RoleChip),
      matching: find.text(l10n.roleOwner),
    ),
  );
  router.go(AppRoutes.householdMembers);
  await _pumpUntilFound(tester, find.byType(MembersScreenBody));

  // S21 lists the new member: no display name, "Người ghi".
  final newMember = find.text(l10n.membersUnnamed);
  await _pumpUntilFound(tester, newMember);
  expect(newMember, findsOneWidget);
  expect(
    find.descendant(
      of: find.ancestor(of: newMember, matching: find.byType(TwoLineRow)).first,
      matching: find.text(l10n.roleEditor),
    ),
    findsOneWidget,
  );

  if (await _commandIsLoaded(changeRoleCommand) &&
      await _commandIsLoaded(transferOwnershipCommand)) {
    await _changeRoleAndTransfer(
      tester,
      binding,
      l10n,
      householdId: householdId,
      ownerUid: FirebaseAuth.instance.currentUser!.uid,
      memberUid: uid,
      memberRow: newMember,
    );
    if (await _commandIsLoaded(removeMemberCommand) &&
        await _commandIsLoaded(leaveHouseholdCommand)) {
      await _removeAndLeave(
        tester,
        binding,
        l10n,
        householdId: householdId,
        memberUid: uid,
        memberEmail: email,
        ownerEmail: ownerEmail,
        password: password,
        memberRow: newMember,
      );
    }
  }
}

/// Story 2.6 on the Emulator, from S21 of the owner [ownerUid] of
/// [householdId], where [memberRow] is the editor [memberUid]:
///
/// 1. the row opens S22 with both roles and "Chuyển quyền Chủ hộ";
/// 2. "Người xem" asks first (the dialog), then `changeRole` makes them a
///    viewer: the check moves, "Đã đổi Vai trò thành Người xem", and the
///    server has `role: viewer`;
/// 3. "Chuyển quyền Chủ hộ", confirmed, calls `transferOwnership`: "Vai trò
///    của bạn giờ là Người ghi" and the actions go; the server has the
///    member as owner, the old owner as editor, and `owner_uid` the member;
/// 4. the roles of before come back over REST (the user owner again, the
///    member an editor, `owner_uid` the user), the app says "Vai trò của bạn
///    giờ là Chủ hộ", and back goes to S21 for the rest of the flow.
Future<void> _changeRoleAndTransfer(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
  required String ownerUid,
  required String memberUid,
  required Finder memberRow,
}) async {
  final household = '$householdsCollection/$householdId';
  Finder inDetail(Finder matching) =>
      find.descendant(of: find.byType(MemberDetailBody), matching: matching);
  Finder roleRow(String role) => find
      .ancestor(
        of: inDetail(find.text(role)),
        matching: find.byType(TwoLineRow),
      )
      .last;
  final transfer = find.text(l10n.transferOwnershipAction);

  // 1. S22 of the new member.
  await _tap(tester, memberRow);
  await _pumpUntilFound(tester, inDetail(transfer));
  expect(find.text(l10n.memberDetailTitle), findsOneWidget);
  expect(inDetail(find.text(l10n.memberDetailRoleHeading)), findsOneWidget);
  expect(
    find.descendant(
      of: roleRow(l10n.roleEditor),
      matching: find.byIcon(Symbols.check_rounded),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '09i-member-detail');

  // 2. Người xem, after the dialog.
  await _tap(tester, inDetail(find.text(l10n.roleViewer)));
  expect(find.byType(ConfirmDialog), findsOneWidget);
  expect(find.text(l10n.changeRoleTitle(l10n.roleViewer)), findsOneWidget);
  await takeScreenshot(binding, tester, '09j-change-role');
  await _tap(
    tester,
    find.descendant(
      of: find.byType(ConfirmDialog),
      matching: find.text(l10n.changeRoleAction),
    ),
  );
  await _pumpUntilFound(tester, find.text(l10n.roleChanged(l10n.roleViewer)));
  await _pumpUntilFound(
    tester,
    find.descendant(
      of: roleRow(l10n.roleViewer),
      matching: find.byIcon(Symbols.check_rounded),
    ),
  );
  final viewer = await _readDocument(
    '$household/$membersCollection/$memberUid',
  );
  expect(viewer['role']!['stringValue'], 'viewer');

  // 3. Chuyển quyền Chủ hộ, after the dialog.
  await _tap(tester, inDetail(transfer));
  expect(find.byType(ConfirmDialog), findsOneWidget);
  await _tap(
    tester,
    find.descendant(
      of: find.byType(ConfirmDialog),
      matching: find.text(l10n.transferOwnershipConfirm),
    ),
  );
  await _pumpUntilFound(
    tester,
    find.text(l10n.yourRoleChanged(l10n.roleEditor)),
  );
  await _pumpUntil(tester, () => inDetail(transfer).evaluate().isEmpty);
  expect(inDetail(find.text(l10n.memberDetailRoleHeading)), findsNothing);
  expect(inDetail(find.text(l10n.roleOwner)), findsOneWidget);
  await takeScreenshot(binding, tester, '09k-transferred');
  final newOwner = await _readDocument(
    '$household/$membersCollection/$memberUid',
  );
  expect(newOwner['role']!['stringValue'], 'owner');
  final oldOwner = await _readDocument(
    '$household/$membersCollection/$ownerUid',
  );
  expect(oldOwner['role']!['stringValue'], 'editor');
  final transferred = await _readDocument(household);
  expect(transferred['owner_uid']!['stringValue'], memberUid);

  // 4. The roles of before, over REST, for the rest of the flow.
  await _setRole(householdId, memberUid, 'editor');
  await _setRole(householdId, ownerUid, 'owner');
  await _setOwnerUid(householdId, ownerUid);
  await _pumpUntilFound(
    tester,
    find.text(l10n.yourRoleChanged(l10n.roleOwner)),
  );
  await _pumpUntilFound(tester, inDetail(transfer));
  await _tap(tester, find.byType(BackButton));
  await _pumpUntilFound(tester, find.byType(MembersScreenBody));
}

/// Story 2.7 on the Emulator, from S21 of the owner [ownerEmail] of
/// [householdId] (on the device right after [_changeRoleAndTransfer]),
/// where [memberRow] is the editor [memberUid] ([memberEmail]), who also
/// owns "Nhà E2E 2":
///
/// 1. the owner removes them on S22 ("Xoá khỏi Hộ", the dialog): back on
///    S21 without their row; the server has `members` and `memberships`
///    `removed`;
/// 2. back to `active` over REST, the member signs in, opens "Nhà E2E", and
///    leaves it from S21 ("Rời Hộ", the dialog): the app clears the device
///    and starts again on Home of "Nhà E2E 2", without the "no longer in"
///    screen; the server has `left`;
/// 3. back to `active`, the member opens "Nhà E2E" again; `removed` over
///    REST shows "Bạn không còn trong Hộ Nhà E2E", and "Đã hiểu" clears the
///    device and starts again on Home of "Nhà E2E 2";
/// 4. the owner signs in again, back on S21 for the rest of the flow.
///
/// On web only step 1 runs: steps 2 and 3 restart the app, which reloads
/// the page there, and the test cannot follow a reload (nor use the
/// terminated Firestore again). The owner stays on S21 without the member
/// row, as after step 4.
Future<void> _removeAndLeave(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
  required String memberUid,
  required String memberEmail,
  required String ownerEmail,
  required String password,
  required Finder memberRow,
}) async {
  final household = '$householdsCollection/$householdId';
  final memberPath = '$household/$membersCollection/$memberUid';
  Finder inDialog(Finder matching) =>
      find.descendant(of: find.byType(ConfirmDialog), matching: matching);
  Finder switcherWith(String name) => find.descendant(
    of: find.byType(HouseholdSwitcher),
    matching: find.text(name),
  );
  Finder chip(String role) =>
      find.descendant(of: find.byType(RoleChip), matching: find.text(role));
  final noLongerIn = find.text(l10n.householdExitTitle(_householdName));
  GoRouter router() =>
      ProviderScope.containerOf(tester.element(find.byType(OurMoneyApp)))
          .read(routerProvider);

  // 1. The owner removes the member on S22.
  await _tap(tester, memberRow);
  final remove = find.text(l10n.memberRemoveAction);
  await _pumpUntilFound(tester, remove);
  await _tap(tester, remove);
  expect(
    inDialog(find.text(l10n.memberRemoveTitle(l10n.membersUnnamed))),
    findsOneWidget,
  );
  expect(
    inDialog(find.text(l10n.memberRemoveBody(l10n.membersUnnamed))),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '09l-remove-member');
  await _tap(tester, inDialog(find.text(l10n.memberRemoveAction)));
  await _pumpUntilFound(tester, find.byType(MembersScreenBody));
  await _pumpUntilFound(
    tester,
    find.text(l10n.memberRemoved(l10n.membersUnnamed)),
  );
  await _pumpUntil(tester, () => memberRow.evaluate().isEmpty);
  final removed = await _readDocument(memberPath);
  expect(removed['status']!['stringValue'], 'removed');
  expect(removed['ended_at']!['timestampValue'], isA<String>());
  expect(removed['role']!['stringValue'], 'editor');
  final membershipId = removed['membership_id']!['stringValue']! as String;
  final membershipPath = '$household/memberships/$membershipId';
  expect(
    (await _readDocument(membershipPath))['status']!['stringValue'],
    'removed',
  );
  // On web the restart of steps 2 and 3 reloads the page, which the test
  // cannot follow.
  if (kIsWeb) return;

  // 2. Active again; the member signs in on "Nhà E2E" and leaves it.
  await _setStatus(householdId, memberUid, 'active');
  await FirebaseAuth.instance.signOut();
  await _pumpUntilFound(tester, find.byType(SignInScreen));
  await FirebaseAuth.instance.signInWithEmailAndPassword(
    email: memberEmail,
    password: password,
  );
  await _pumpUntilFound(tester, find.byType(AppShell));
  await _openHousehold(tester, _householdName);
  await _pumpUntilFound(tester, chip(l10n.roleEditor));
  router().go(AppRoutes.householdMembers);
  await _pumpUntilFound(tester, find.byType(MembersScreenBody));
  final leave = find.byKey(const ValueKey('leave-household'));
  await _pumpUntilFound(tester, leave);
  await _tap(tester, leave);
  expect(
    inDialog(find.text(l10n.leaveHouseholdTitle(_householdName))),
    findsOneWidget,
  );
  expect(inDialog(find.text(l10n.leaveHouseholdBody)), findsOneWidget);
  await takeScreenshot(binding, tester, '09m-leave-household');
  await _tap(tester, inDialog(find.text(l10n.leaveHouseholdAction)));
  // The device is cleared, then the app starts again on the other household.
  await _pumpUntilFound(
    tester,
    switcherWith(_secondHouseholdName),
    timeout: const Duration(seconds: 60),
  );
  await _pumpUntilFound(tester, chip(l10n.roleOwner));
  expect(noLongerIn, findsNothing);
  expect(find.text(l10n.householdExitCleaning), findsNothing);
  await takeScreenshot(binding, tester, '09n-left');
  expect((await _readDocument(memberPath))['status']!['stringValue'], 'left');
  expect(
    (await _readDocument(membershipPath))['status']!['stringValue'],
    'left',
  );

  // 3. Active again; removed while "Nhà E2E" is open.
  await _setStatus(householdId, memberUid, 'active');
  await _openHousehold(tester, _householdName);
  await _pumpUntilFound(tester, chip(l10n.roleEditor));
  await _setStatus(householdId, memberUid, 'removed');
  await _pumpUntilFound(tester, noLongerIn);
  expect(find.text(l10n.householdExitBody), findsOneWidget);
  expect(find.byType(AppShell), findsNothing);
  await takeScreenshot(binding, tester, '09o-no-longer-member');
  await _tap(tester, find.text(l10n.householdExitConfirm));
  await _pumpUntilFound(
    tester,
    switcherWith(_secondHouseholdName),
    timeout: const Duration(seconds: 60),
  );
  await _pumpUntilFound(tester, chip(l10n.roleOwner));
  expect(noLongerIn, findsNothing);

  // 4. The owner signs in again, back on S21.
  await FirebaseAuth.instance.signOut();
  await _pumpUntilFound(tester, find.byType(SignInScreen));
  await FirebaseAuth.instance.signInWithEmailAndPassword(
    email: ownerEmail,
    password: password,
  );
  await _pumpUntilFound(tester, find.byType(AppShell));
  await _pumpUntilFound(tester, chip(l10n.roleOwner));
  await _pumpUntilFound(tester, switcherWith(_householdName));
  router().go(AppRoutes.householdMembers);
  await _pumpUntilFound(tester, find.byType(MembersScreenBody));
  await _pumpUntil(tester, () => memberRow.evaluate().isEmpty);
}

/// Opens the household [name] through S9, unless it is open already.
///
/// A membership change made just before (on the Emulator) can rebuild the
/// shell while this runs, taking the switcher or its sheet away for a few
/// frames; the switcher is then tapped again once it is back.
Future<void> _openHousehold(WidgetTester tester, String name) async {
  final switcher = find.byType(HouseholdSwitcher);
  final current = find.descendant(of: switcher, matching: find.text(name));
  await _pumpUntilFound(tester, switcher);
  if (current.evaluate().isNotEmpty) return;
  final sheet = find.byType(HouseholdSwitcherSheet);
  final row = find.descendant(of: sheet, matching: find.text(name));
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (row.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out after 30 seconds waiting for $row');
    }
    // Tapped in the same frame as it is found, so it cannot go in between.
    if (sheet.evaluate().isEmpty && switcher.evaluate().isNotEmpty) {
      await tester.tap(switcher);
    }
    await tester.pump();
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
  await _tap(tester, row);
  await _pumpUntilFound(tester, current);
}

/// Sets the `status` of member [uid] in household [householdId] on the
/// Emulator, skipping the rules as a Command does.
Future<void> _setStatus(String householdId, String uid, String status) async {
  final response = await http.patch(
    Uri.parse(
      '$_firestoreRest/$householdsCollection/$householdId/$membersCollection/'
      '$uid?updateMask.fieldPaths=status',
    ),
    headers: _ownerHeaders,
    body: jsonEncode({
      'fields': {
        'status': {'stringValue': status},
      },
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
}

/// Story 2.5 for the second person [uid], an editor of "Nhà E2E"
/// ([householdId]) on its Home: S9 lists "Nhà E2E" as "Người ghi"; "Tạo Hộ
/// mới" opens S3 (with "Huỷ"), and "Nhà E2E 2" opens Home as its owner; S9
/// then lists both, and "Nhà E2E" opens Home as "Người ghi" again. On the
/// server, `users/{uid}.last_household_id` is "Nhà E2E".
Future<void> _switchHouseholds(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
  required String uid,
}) async {
  final sheet = find.byType(HouseholdSwitcherSheet);
  Finder inSheet(Finder matching) =>
      find.descendant(of: sheet, matching: matching);
  Finder chip(String role) =>
      find.descendant(of: find.byType(RoleChip), matching: find.text(role));
  Finder switcherWith(String name) => find.descendant(
    of: find.byType(HouseholdSwitcher),
    matching: find.text(name),
  );

  // S9: "Nhà E2E" as "Người ghi", then the two ways.
  await _tap(tester, find.byType(HouseholdSwitcher));
  await _pumpUntilFound(tester, inSheet(find.text(_householdName)));
  expect(inSheet(find.text(l10n.roleEditor)), findsOneWidget);
  expect(inSheet(find.byIcon(Symbols.check_rounded)), findsOneWidget);
  expect(inSheet(find.text(l10n.householdSwitcherCreate)), findsOneWidget);
  expect(inSheet(find.text(l10n.householdSwitcherJoin)), findsOneWidget);
  await takeScreenshot(binding, tester, '09g-switcher');

  // "Tạo Hộ mới": S3 with "Huỷ"; "Nhà E2E 2" opens Home as its owner.
  await _tap(tester, inSheet(find.text(l10n.householdSwitcherCreate)));
  await _pumpUntilFound(tester, find.byType(CreateHouseholdScreen));
  expect(find.text(l10n.commonCancel), findsOneWidget);
  await tester.enterText(find.byType(TextFormField), _secondHouseholdName);
  await tester.pumpAndSettle();
  await _tap(tester, find.text(l10n.createHouseholdSubmit).last);
  await _pumpUntilFound(
    tester,
    switcherWith(_secondHouseholdName),
    timeout: const Duration(seconds: 60),
  );
  await _pumpUntilFound(tester, chip(l10n.roleOwner));
  expect(find.byType(CreateHouseholdScreen), findsNothing);

  // S9 lists both; "Nhà E2E" opens Home as "Người ghi" again.
  await _tap(tester, find.byType(HouseholdSwitcher));
  await _pumpUntilFound(tester, inSheet(find.text(_householdName)));
  expect(inSheet(find.text(_secondHouseholdName)), findsOneWidget);
  await _tap(tester, inSheet(find.text(_householdName)));
  await _pumpUntilFound(tester, chip(l10n.roleEditor));
  expect(sheet, findsNothing);
  expect(switcherWith(_householdName), findsOneWidget);
  expect(find.byType(FabRecord), findsOneWidget);
  await takeScreenshot(binding, tester, '09h-switched');

  // On the server: "Nhà E2E" is the household used last.
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  Object? lastUsed;
  while (true) {
    final user = await _readDocument('$usersCollection/$uid');
    lastUsed = user[lastHouseholdIdField]?['stringValue'];
    if (lastUsed == householdId || DateTime.now().isAfter(deadline)) break;
    await tester.pump(const Duration(milliseconds: 200));
  }
  expect(lastUsed, householdId);
}

/// The REST fields of the document at [path] on the Emulator, read past
/// the rules.
Future<Map<String, Map<String, Object?>>> _readDocument(String path) async {
  final response = await http.get(
    Uri.parse('$_firestoreRest/$path'),
    headers: _ownerHeaders,
  );
  expect(response.statusCode, 200, reason: response.body);
  final body = jsonDecode(response.body) as Map<String, Object?>;
  return (body['fields']! as Map<String, Object?>).map(
    (key, value) => MapEntry(key, value! as Map<String, Object?>),
  );
}

/// The REST fields of the document at [path] once they pass [test], read
/// past the rules every 200 ms for at most 20 s; the last fields read
/// (`null` while the document is missing) when they never do.
Future<Map<String, Map<String, Object?>>?> _readFieldsWhere(
  String path,
  bool Function(Map<String, Map<String, Object?>> fields) test,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  while (true) {
    final response = await http.get(
      Uri.parse('$_firestoreRest/$path'),
      headers: _ownerHeaders,
    );
    Map<String, Map<String, Object?>>? fields;
    if (response.statusCode == 200) {
      final body = jsonDecode(response.body) as Map<String, Object?>;
      fields = ((body['fields'] as Map<String, Object?>?) ?? const {}).map(
        (key, value) => MapEntry(key, value! as Map<String, Object?>),
      );
    }
    if ((fields != null && test(fields)) || DateTime.now().isAfter(deadline)) {
      return fields;
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
}

/// The member [_liveSyncAndOffline] adds over REST, as if they joined on
/// another device.
const String _syncMemberUid = 'e2e-sync-member';

/// The display name of [_syncMemberUid].
const String _syncMemberName = 'Mai E2E';

/// How long a change made elsewhere may take to show (NFR-2).
const Duration _liveSyncLimit = Duration(seconds: 5);

/// Story 2.8 from S21 of the owner of "Nhà E2E" ([householdId]), with no
/// pending invite:
///
/// 1. Live sync: a member joins, their role changes and an invite is made
///    elsewhere (over REST, past the rules, as the Commands would); each
///    shows on S21 within [_liveSyncLimit], without a snackbar.
/// 2. Offline ([connectivity] off and the Firestore network disabled): the
///    banner shows. On Android the app is built again (as if reopened):
///    Home of "Nhà E2E" with its Period card, and S21 with the new member,
///    all from the cache. On both platforms a new invite says at once that
///    it needs a connection, and nothing reaches the server.
/// 3. Online again: the banner goes.
/// 4. The invite is revoked and the member removed over REST; the flow
///    goes on from S21 as before.
Future<void> _liveSyncAndOffline(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
  required ToggleConnectivityService connectivity,
}) async {
  await _pumpUntilFound(tester, find.byType(MembersScreenBody));
  await _pumpUntilFound(tester, find.text(l10n.pendingInvitesEmpty));
  final memberRow = find.ancestor(
    of: find.text(_syncMemberName),
    matching: find.byType(TwoLineRow),
  );
  final banner = find.text(l10n.offlineBanner);
  expect(banner, findsNothing);
  // A snackbar of an earlier step (such as "Đã thu hồi Lời mời") goes
  // first, so any snackbar below would come from the changes made
  // elsewhere.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);

  // 1. Live sync, timed from the server write to the row on screen.
  final membershipId = await _addSyncMember(householdId);
  await _expectWithinLiveSync(tester, find.text(_syncMemberName), 'joined');
  expect(
    find.descendant(of: memberRow, matching: find.text(l10n.roleEditor)),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '16a-member-joined');

  await _setRole(householdId, _syncMemberUid, 'viewer');
  await _expectWithinLiveSync(
    tester,
    find.descendant(of: memberRow, matching: find.text(l10n.roleViewer)),
    'role changed',
  );

  final inviteId = await _addSyncInvite(householdId);
  await _expectWithinLiveSync(
    tester,
    find.text(l10n.inviteRemainingDays(7)),
    'invite made',
  );

  // 2. Offline: the banner, under the top bar.
  connectivity.online = false;
  await FirebaseFirestore.instance.disableNetwork();
  await _pumpUntilFound(tester, banner);
  expect(
    find.descendant(
      of: find.byType(AppTopBar),
      matching: find.byType(OfflineBanner),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '16b-offline');

  // Android: the app built again while offline opens the household from
  // the cache. (On web a restart reloads the page, which the test cannot.)
  if (!kIsWeb) {
    final restart = ProviderScope.containerOf(
      tester.element(find.byType(OurMoneyApp)),
    ).read(appRestarterProvider);
    // Not awaited at once: the restart waits for a frame, which only the
    // test pumps.
    final restarted = restart(() async {});
    await _pumpUntilFound(tester, find.byType(PeriodCard));
    await restarted;
    await _expectNewHome(tester, l10n);
    expect(banner, findsOneWidget);
    ProviderScope.containerOf(tester.element(find.byType(OurMoneyApp)))
        .read(routerProvider)
        .go(AppRoutes.householdMembers);
    await _pumpUntilFound(tester, find.byType(MembersScreenBody));
    await _pumpUntilFound(tester, memberRow);
    expect(
      find.descendant(of: memberRow, matching: find.text(l10n.roleViewer)),
      findsOneWidget,
    );
    expect(banner, findsOneWidget);
    await takeScreenshot(binding, tester, '16c-offline-reopened');
  }

  // A new invite needs a connection: said at once, nothing written.
  final invitesBefore = (await _readInvites(householdId)).length;
  await _tap(tester, find.byKey(const ValueKey('members-invite')));
  final asked = Stopwatch()..start();
  await tester.tap(
    find.descendant(
      of: find.byType(InviteSheet),
      matching: find.text(l10n.roleEditor),
    ),
  );
  await _pumpUntilFound(
    tester,
    find.text(l10n.inviteNetworkRequired),
    timeout: const Duration(seconds: 2),
  );
  asked.stop();
  debugPrint(
    'Story 2.8: needs-network answer in ${asked.elapsedMilliseconds} ms',
  );
  expect(find.text(l10n.inviteCodeLabel), findsNothing);
  expect(await _readInvites(householdId), hasLength(invitesBefore));
  await takeScreenshot(binding, tester, '16d-needs-network');
  await _tap(
    tester,
    find.descendant(
      of: find.byType(InviteSheet),
      matching: find.text(l10n.commonClose),
    ),
  );
  expect(find.byType(InviteSheet), findsNothing);

  // Story 3.3b: a money account and an income written offline wait in the
  // outbox; Home says "2 Giao dịch chờ đồng bộ".
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  await _writeOffline(container.read(ledgerWriterProvider)!);
  // Kept on the device, except on a shared computer (web here), where the
  // outbox lives in memory only (AD-15).
  final kept = await SharedPreferencesOutboxStorage().readAll();
  expect(
    kept.where((e) => e.status == OutboxStatus.pending),
    hasLength(kIsWeb ? 0 : 2),
  );
  container.read(routerProvider).go(AppRoutes.home);
  final pendingLine = find.text(l10n.homePendingSyncCount(2));
  await _pumpUntilFound(tester, pendingLine);
  expect(
    find.ancestor(of: pendingLine, matching: find.byType(PendingSyncPill)),
    findsOneWidget,
  );
  // Story 3.10: the income written offline is a recent row of Home with
  // its own "Chờ đồng bộ" pill.
  final rowPill = find.descendant(
    of: find.byType(TransactionRow),
    matching: find.byType(PendingSyncPill),
  );
  expect(rowPill, findsOneWidget);
  expect(
    find.descendant(
      of: find.byType(TransactionRow),
      matching: find.text(l10n.bookPendingSync),
    ),
    findsOneWidget,
  );
  expect(find.byType(PendingSyncPill), findsNWidgets(2));
  if (find.byType(AppSidebarNav).evaluate().isNotEmpty) {
    expect(
      find.descendant(
        of: find.byType(AppSidebarNav),
        matching: find.text(l10n.pendingSyncCount(2)),
      ),
      findsOneWidget,
    );
  }
  await takeScreenshot(binding, tester, '16e-pending-sync');

  // Signing out with the 2 changes waiting (S36): the dialog says so and
  // offers to sync first; offline, that waits for the network, and "Huỷ"
  // stops it: still signed in, the changes still waiting.
  container.read(routerProvider).go(AppRoutes.settings);
  await _pumpUntilFound(tester, find.byType(SettingsScreen));
  await _tap(
    tester,
    find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.text(l10n.signOutAction),
    ),
  );
  await _pumpUntilFound(tester, find.byType(SignOutDialog));
  expect(find.text(l10n.signOutPendingTitle(2)), findsOneWidget);
  // The waiting line has a progress ring that never settles: pump only.
  await tester.tap(find.text(l10n.signOutSyncThenSignOut));
  final waiting = find.text(l10n.signOutWaitingForNetwork(2));
  await _pumpUntil(tester, () => waiting.evaluate().isNotEmpty);
  expect(find.text(l10n.signOutSyncThenSignOut), findsNothing);
  await takeScreenshot(binding, tester, '16f-sign-out-waiting');
  await tester.tap(
    find.descendant(
      of: find.byType(SignOutDialog),
      matching: find.text(l10n.commonCancel),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.byType(SignOutDialog), findsNothing);
  expect(find.byType(SettingsScreen), findsOneWidget);
  expect(FirebaseAuth.instance.currentUser, isNotNull);
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, pendingLine);

  // 3. Online again: the banner goes, the outbox empties and the line with
  // it; the cancelled sign-out does not come back.
  await FirebaseFirestore.instance.enableNetwork();
  connectivity.online = true;
  await _pumpUntil(tester, () => banner.evaluate().isEmpty);
  await _pumpUntil(tester, () => pendingLine.evaluate().isEmpty);
  await _pumpUntil(tester, () => rowPill.evaluate().isEmpty);
  expect(find.byType(TransactionRow), findsOneWidget);
  expect(find.byType(PendingSyncPill), findsNothing);
  // The server took both batches: none was refused.
  final outbox = container.read(pendingChangesRepositoryProvider);
  expect(
    (outbox as LedgerOutbox).entries.where(
      (e) => e.status == OutboxStatus.rejected,
    ),
    isEmpty,
  );
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
  expect(FirebaseAuth.instance.currentUser, isNotNull);
  expect(find.byType(HomeBody), findsOneWidget);
  container.read(routerProvider).go(AppRoutes.householdMembers);
  await _pumpUntilFound(tester, find.byType(MembersScreenBody));

  // 4. Clean up: the invite revoked and the member removed elsewhere.
  await _revokeOnServer(householdId, inviteId);
  await _setStatus(householdId, _syncMemberUid, 'removed');
  await _setMembershipStatus(householdId, membershipId, 'removed');
  await _pumpUntil(tester, () => memberRow.evaluate().isEmpty);
  await _pumpUntilFound(tester, find.text(l10n.pendingInvitesEmpty));
  expect(await _readInvites(householdId), hasLength(invitesBefore));
}

/// Story 3.4 from S21 of the owner of "Nhà E2E" ([householdId]), which
/// has "Ví E2E" (no group, 250.000 ₫) from Story 3.3b:
///
/// 1. Hộ › Tài khoản tiền (S24): "Ví E2E" under "Chưa xếp nhóm".
/// 2. "Tạo Tài khoản tiền" opens S25: a bank account "Techcombank" with
///    1.000.000 ₫; saved, S24 shows the new group "Ngân hàng" and the total.
/// 3. A debit card "Thẻ TCB" linked to Techcombank, in its own group, its
///    line naming the bank, with no amount. Hidden through S26 › "Sửa", it
///    waits in the collapsed "Đã ẩn (1)"; "Hiện lại" puts it back.
/// 4. Home's "Số dư": the total and the groups.
/// 5. The server (REST, past the rules) has the groups and the accounts
///    with the right `group_id`, `sort_order` and `default_for_type`.
///
/// Ends on S21, as it started.
Future<void> _moneyAccounts(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final language = AppLanguage.fromCode(l10n.localeName) ?? AppLanguage.vi;
  String money(int minor) => formatMoney(Money(minor, 'VND'), language);

  // 1. S24: the Tài khoản tab.
  await _openAccounts(tester);
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  await _pumpUntilFound(tester, find.text('Ví E2E'));
  expect(find.text(l10n.accountSectionUngrouped), findsOneWidget);

  // 2. A bank account through S25.
  await _tap(tester, find.byKey(const ValueKey('money-accounts-create')));
  await _pumpUntilFound(tester, find.byType(AccountFormScreen));
  expect(find.byType(AppBottomNav), findsNothing);
  await _tap(tester, find.byKey(const ValueKey('account-form-type')));
  await tester.tap(find.text(l10n.accountTypeBank).last);
  await tester.pumpAndSettle();
  expect(
    find.text(l10n.accountFormNewGroup(l10n.accountGroupDefaultBank)),
    findsOneWidget,
  );
  // Only savings, insurance, investment and loan can count transfers as
  // expense (Story 7.7).
  expect(
    find.byKey(const ValueKey('account-form-transfer-as-expense')),
    findsNothing,
  );
  await tester.enterText(
    find.byKey(const ValueKey('account-form-name')),
    'Techcombank',
  );
  await tester.enterText(
    find.byKey(const ValueKey('account-form-balance')),
    '1000000',
  );
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '17a-account-form');
  await _tap(tester, find.byKey(const ValueKey('account-form-save')));
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  await _pumpUntilFound(tester, find.text(l10n.accountGroupDefaultBank));
  expect(find.text('Techcombank'), findsOneWidget);
  // The total: Ví E2E 250.000 + Techcombank 1.000.000.
  // The net worth chart (Stories 7.6, 4.18 and 19.5) is a hero card; with
  // less than three Periods of data it cannot open.
  expect(find.byKey(const ValueKey('net-worth-chart')), findsOneWidget);
  expect(find.byKey(const ValueKey('net-worth-row-summary')), findsOneWidget);
  expect(find.text(money(1250000)), findsOneWidget);
  expect(find.byKey(const ValueKey('net-worth-lines')), findsNothing);
  await _tap(tester, find.byKey(const ValueKey('net-worth-row')));
  expect(find.byKey(const ValueKey('net-worth-lines')), findsNothing);
  await takeScreenshot(binding, tester, '17b-money-accounts');
  await takeScreenshot(binding, tester, 'calm_accounts');

  // 3. A debit card on Techcombank.
  await _tap(tester, find.byKey(const ValueKey('money-accounts-create')));
  await _pumpUntilFound(tester, find.byType(AccountFormScreen));
  await _tap(tester, find.byKey(const ValueKey('account-form-type')));
  await tester.tap(find.text(l10n.accountTypeDebitCard).last);
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('account-form-balance')), findsNothing);
  await tester.enterText(
    find.byKey(const ValueKey('account-form-name')),
    'Thẻ TCB',
  );
  await _tap(tester, find.byKey(const ValueKey('account-form-linked')));
  await tester.tap(find.text('Techcombank').last);
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('account-form-save')));
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  await _pumpUntilFound(
    tester,
    find.text(l10n.accountDebitCardLine('Techcombank')),
  );
  expect(find.text(l10n.accountGroupDefaultDebitCard), findsOneWidget);
  expect(find.text(money(1250000)), findsOneWidget);

  // 3b. "Thẻ TCB" hidden through S26 › "Sửa": S24 keeps it in "Đã ẩn (1)",
  // collapsed; opened, "Hiện lại" puts it back in its group.
  final cardId = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .accounts
      .singleWhere((account) => account.name == 'Thẻ TCB')
      .id;
  final cardTile = find.byKey(ValueKey('account-card-$cardId'));
  final hiddenHeader = find.byKey(
    const ValueKey('account-group-header-$hiddenSectionKey'),
  );
  expect(hiddenHeader, findsNothing);
  await _tap(tester, cardTile);
  await _pumpUntilFound(tester, find.byType(AccountDetailBody));
  await _tap(tester, find.byKey(const ValueKey('account-detail-edit')));
  await _pumpUntilFound(tester, find.byType(AccountFormScreen));
  await _tap(tester, find.byKey(const ValueKey('account-form-hidden')));
  await _tap(tester, find.byKey(const ValueKey('account-form-save')));
  await _pumpUntil(
    tester,
    () => find.byType(AccountFormScreen).evaluate().isEmpty,
  );
  container.read(routerProvider).go(AppRoutes.accounts);
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  await _pumpUntilFound(tester, hiddenHeader);
  expect(
    find.descendant(
      of: hiddenHeader,
      matching: find.text(l10n.accountSectionHidden(1)),
    ),
    findsOneWidget,
  );
  expect(cardTile, findsNothing);
  await _tap(tester, hiddenHeader);
  await _pumpUntilFound(tester, cardTile);
  final unhide = find.descendant(
    of: cardTile,
    matching: find.text(l10n.accountUnhide),
  );
  expect(unhide, findsOneWidget);
  await takeScreenshot(binding, tester, '17b2-hidden-account');
  await _tap(tester, unhide);
  await _pumpUntil(tester, () => hiddenHeader.evaluate().isEmpty);
  await _pumpUntilFound(tester, cardTile);
  expect(unhide, findsNothing);
  expect(
    container
        .read(ledgerStoreProvider)!
        .current
        .snapshot
        .account(cardId)!
        .hidden,
    isFalse,
  );

  // 4. Home's "Số dư" (Story 4.15): a row per group, collapsed; a tap
  // opens it in place; "Xem Tài khoản tiền" opens S24.
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBalances));
  await Scrollable.ensureVisible(
    tester.element(find.text(l10n.moneyAccountsTotal)),
    alignment: 0.2,
  );
  await tester.pumpAndSettle();
  final homeGroup = find.text(l10n.accountGroupDefaultBank);
  expect(homeGroup, findsOneWidget);
  expect(find.text(money(1250000)), findsWidgets);
  final homeBank = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .accounts
      .firstWhere(
        (account) => account.deletedAt == null && account.name == 'Techcombank',
      );
  final homeBankCard = find.byKey(ValueKey('account-card-${homeBank.id}'));
  expect(homeBankCard, findsNothing);
  await _tap(tester, homeGroup);
  await _pumpUntilFound(tester, homeBankCard);
  await takeScreenshot(binding, tester, '17c-home-balances');
  final seeAccounts = find.byKey(const ValueKey('home-see-accounts'));
  await tester.ensureVisible(seeAccounts);
  await tester.pumpAndSettle();
  await _tap(tester, seeAccounts);
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));

  // 5. The server.
  final groups = await _readLedgerDocs(householdId, 'account_groups', 2);
  final accounts = await _readLedgerDocs(householdId, 'accounts', 3);
  Map<String, Map<String, Object?>> named(
    List<Map<String, Map<String, Object?>>> docs,
    String name,
  ) => docs.singleWhere((doc) => doc['name']!['stringValue'] == name);
  final bankGroup = named(groups, l10n.accountGroupDefaultBank);
  final cardGroup = named(groups, l10n.accountGroupDefaultDebitCard);
  expect(bankGroup['default_for_type']!['stringValue'], 'bank');
  expect(bankGroup['sort_order']!['integerValue'], '0');
  expect(cardGroup['default_for_type']!['stringValue'], 'debit_card');
  expect(cardGroup['sort_order']!['integerValue'], '1');
  expect(bankGroup['write_op']!['stringValue'], 'create');
  expect(bankGroup['server_updated_at']!['timestampValue'], isA<String>());
  final bank = named(accounts, 'Techcombank');
  final card = named(accounts, 'Thẻ TCB');
  final wallet = named(accounts, 'Ví E2E');
  expect(bank['group_id']!['stringValue'], bankGroup['id']!['stringValue']);
  expect(bank['sort_order']!['integerValue'], '0');
  expect(bank['initial_balance']!['integerValue'], '1000000');
  expect(card['group_id']!['stringValue'], cardGroup['id']!['stringValue']);
  expect(card['sort_order']!['integerValue'], '0');
  expect(card['linked_account_id']!['stringValue'], bank['id']!['stringValue']);
  expect(card['initial_balance']!['integerValue'], '0');
  expect(wallet['group_id'], {'nullValue': null});

  // Back to S21 for the rest of the flow.
  container.read(routerProvider).go(AppRoutes.householdMembers);
  await _pumpUntilFound(tester, find.byType(MembersScreenBody));
}

/// The shared fund [_funds] creates; it is on S24.
const String _fundName = 'Quỹ chi tiêu nhà';

/// The owner's private fund [_funds] creates, then deletes (Story 6.1).
const String _privateFundName = 'Tài khoản riêng E2E';

/// The owner's second private fund [_funds] creates, then deletes
/// (Story 6.1).
const String _secondPrivateFundName = 'Quỹ dự phòng E2E';

/// Expects S29, which never shows the shared fund [_funds] created.
void _expectFunds(WidgetTester tester) {
  final page = tester.widget<DestinationPage>(find.byType(DestinationPage));
  expect(page.destination, AppDestination.funds);
  expect(find.byType(FundsBody), findsOneWidget);
  expect(find.text(_fundName), findsNothing);
}

/// Story 3.5 from S21 of the owner of "Nhà E2E" ([householdId]), which has
/// no fund yet:
///
/// 1. Tài khoản riêng shows the empty state (`18a-funds-empty`).
/// 2. On Tài khoản chung, "+" opens S25; with the type "Quỹ" the group is
///    "Nhóm mới: Quỹ"; the owner types "Quỹ chi tiêu nhà", 500.000
///    (`18b-fund-form`) and saves: S24 shows the card (`18c-funds`).
/// 3. Editing the fund with "Lưu trữ" on hides it; off brings it back.
/// 4. The server has the "Quỹ" group (`default_for_type: fund`) and the
///    account (`type: fund`) in it, not hidden.
/// 5. Story 6.1: "Tạo Tài khoản riêng" with a name and 200.000 makes a
///    private account: S29 shows its card with the `private-fund-badge` and
///    the total (`18d-private-fund`). Story 6.2: an expense of
///    50.000 from it through S11 lowers the fund and the S29 total, and is
///    on the server in the owner's private zone, not in the shared book
///    (`18e-private-fund-expense`). "Điều chỉnh số dư" on its S26 lands in
///    the private zone (`18e2-private-fund-adjusted`), and a transfer from
///    the shared fund to it is `pf:` in the shared book with its side in
///    the private zone (`18e3-transfer-to-own-fund`); both are deleted
///    again. Story 6.3: S12 of the transfer to Lan keeps the destination
///    locked for its creator (`18f2-member-fund-locked`), and a transfer
///    Lan makes into the owner's funds is pinned to the default receiving
///    fund (`18f3-transfer-from-member-pinned`). Once Lan is gone, the
///    destination picker no longer lists her
///    (`18g3-member-gone-from-picker`). Story 6.5: an expense of 20.000 on
///    the shared fund moves through S11 into the private fund (the shared
///    book keeps a `move_out` tombstone without the amount, the private
///    zone the same ID, `18h-moved-to-private-fund`) and back (`move_in`),
///    then is deleted. A second private fund makes deleting the default
///    one ask for a new default (`18i-delete-default-fund`); deleting the
///    last one warns nobody can transfer to the owner. The later steps see
///    the ledger as it was.
/// 6. Story 6.6, with the `removeMember` Command loaded: after the Story
///    6.3 and 6.4 steps, the owner removes "Lan" through the real Command.
///    Her private zone is gone on the server (404), the transfer to her
///    `pf:` alias stays in the shared book, and the book still shows it as
///    "Tài khoản riêng của Lan E2E" with the badge
///    (`18g2-member-removed-transfer-kept`). Without the Command (CI web),
///    Lan leaves over REST instead.
///
/// Ends on S21.
Future<void> _funds(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final language = AppLanguage.fromCode(l10n.localeName) ?? AppLanguage.vi;
  String money(int minor) => formatMoney(Money(minor, 'VND'), language);

  // 1. S29, the Tài khoản riêng segment: nothing yet.
  await _openFunds(tester);
  await _pumpUntilFound(tester, find.byType(FundsBody));
  await _pumpUntilFound(tester, find.text(l10n.emptyFundsTitle));
  expect(find.text(l10n.emptyFundsBody), findsOneWidget);
  await takeScreenshot(binding, tester, '18a-funds-empty');

  // 2. A shared fund through S24 and S25.
  await _openAccounts(tester);
  await _tap(tester, find.byKey(const ValueKey('money-accounts-create')));
  await _pumpUntilFound(tester, find.byType(AccountFormScreen));
  expect(find.byType(AppBottomNav), findsNothing);
  await _tap(tester, find.byKey(const ValueKey('account-form-type')));
  await _tap(tester, find.text(l10n.accountTypeChoiceFund).last);
  expect(find.text(l10n.fundFormScopeShared), findsOneWidget);
  expect(
    find.text(l10n.accountFormNewGroup(l10n.accountGroupDefaultFund)),
    findsOneWidget,
  );
  expect(find.text(l10n.fundFormArchive), findsOneWidget);
  await tester.enterText(
    find.byKey(const ValueKey('account-form-name')),
    _fundName,
  );
  await tester.enterText(
    find.byKey(const ValueKey('account-form-balance')),
    '500000',
  );
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '18b-fund-form');
  await _tap(tester, find.byKey(const ValueKey('account-form-save')));
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  await _pumpUntilFound(tester, find.text(_fundName));
  await takeScreenshot(binding, tester, '18c-funds');

  // 3. Archive it from S25, then bring it back.
  final createdFundId = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .accounts
      .singleWhere((account) => account.name == _fundName)
      .id;
  for (final shown in [false, true]) {
    container
        .read(routerProvider)
        .go(AppRoutes.editMoneyAccount(createdFundId));
    await _pumpUntilFound(tester, find.text(l10n.fundFormArchive));
    await _tap(tester, find.byKey(const ValueKey('account-form-hidden')));
    await _tap(tester, find.byKey(const ValueKey('account-form-save')));
    await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
    await tester.pumpAndSettle();
    // Hidden, it is in "Đã ẩn (1)", which an earlier step left open.
    expect(
      find.text(l10n.accountSectionHidden(1)),
      shown ? findsNothing : findsOneWidget,
    );
  }

  // 4. The server, once the unarchive has landed.
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  Map<String, Map<String, Object?>>? fund;
  while (true) {
    final accounts = await _readLedgerDocs(householdId, 'accounts', 4);
    fund = accounts
        .where((doc) => doc['name']!['stringValue'] == _fundName)
        .firstOrNull;
    final landed =
        fund != null &&
        fund['hidden']!['booleanValue'] == false &&
        fund['write_op']!['stringValue'] == 'update';
    if (landed || DateTime.now().isAfter(deadline)) break;
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  expect(fund, isNotNull);
  final groups = await _readLedgerDocs(householdId, 'account_groups', 3);
  final fundGroup = groups.singleWhere(
    (doc) => doc['name']!['stringValue'] == l10n.accountGroupDefaultFund,
  );
  expect(fundGroup['default_for_type']!['stringValue'], 'fund');
  expect(fundGroup['server_updated_at']!['timestampValue'], isA<String>());
  expect(fund!['type']!['stringValue'], 'fund');
  expect(fund['group_id']!['stringValue'], fundGroup['id']!['stringValue']);
  expect(fund['initial_balance']!['integerValue'], '500000');
  expect(fund['hidden']!['booleanValue'], isFalse);
  expect(fund['write_op']!['stringValue'], 'update');
  expect(fund['server_updated_at']!['timestampValue'], isA<String>());

  // 5. A private account of the owner (Story 6.1), then deleted again.
  await _openFunds(tester);
  await _tap(tester, find.byKey(const ValueKey('funds-create')));
  await _pumpUntilFound(tester, find.byType(AccountFormScreen));
  expect(find.text(l10n.fundFormScopePrivateHelper), findsOneWidget);
  await tester.enterText(
    find.byKey(const ValueKey('account-form-name')),
    _privateFundName,
  );
  await tester.enterText(
    find.byKey(const ValueKey('account-form-balance')),
    '200000',
  );
  await tester.pumpAndSettle();
  final receiving = find.byKey(
    const ValueKey('account-form-receiving-default'),
  );
  await tester.ensureVisible(receiving);
  await tester.pumpAndSettle();
  // The first private fund is the default receiving fund: on and locked.
  expect(tester.widget<SwitchListTile>(receiving).value, isTrue);
  expect(tester.widget<SwitchListTile>(receiving).onChanged, isNull);
  await _tap(tester, find.byKey(const ValueKey('account-form-save')));
  await _pumpUntilFound(tester, find.byType(FundsBody));
  await _pumpUntilFound(tester, find.text(_privateFundName));
  final privateCard = find.ancestor(
    of: find.text(_privateFundName),
    matching: find.byType(AccountCard),
  );
  expect(
    find.descendant(of: privateCard, matching: find.byType(PrivateFundBadge)),
    findsOneWidget,
  );
  // The shared fund is not here.
  expect(find.text(_fundName), findsNothing);
  await takeScreenshot(binding, tester, '18d-private-fund');
  // The server: the zone document names the fund, and the member takes
  // private transfers.
  final scope = container.read(ledgerScopeProvider)!;
  final privateFund = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .accounts
      .singleWhere((account) => account.name == _privateFundName);
  final zonePath =
      '$householdsCollection/$householdId/private/${scope.membershipId}';
  final memberPath =
      '$householdsCollection/$householdId/$membersCollection/${scope.uid}';
  final zoneCreated = await _readFieldsWhere(
    zonePath,
    (fields) =>
        fields['default_receiving_fund_id']?['stringValue'] == privateFund.id,
  );
  expect(
    zoneCreated?['default_receiving_fund_id']?['stringValue'],
    privateFund.id,
  );
  final accepting = await _readFieldsWhere(
    memberPath,
    (fields) => fields['accepts_private_transfers']?['booleanValue'] == true,
  );
  expect(accepting?['accepts_private_transfers']?['booleanValue'], isTrue);
  expect(accepting?['private_receiving_currency']?['stringValue'], 'VND');

  // Story 6.2: an expense of 50.000 from the private fund through S11.
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _tap(tester, find.byKey(const ValueKey('fab-record')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  for (final key in [AmountKey.ofDigit(5), AmountKey.ofDigit(0)]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-${key.name}')));
  }
  await _tap(
    tester,
    find.byKey(ValueKey('keypad-key-${AmountKey.tripleZero.name}')),
  );
  final categoryPicker = find.byType(CategoryPickerSheet);
  await _tap(tester, find.byKey(const ValueKey('record-form-category')));
  await _pumpUntilFound(tester, categoryPicker);
  await _tap(
    tester,
    find.descendant(
      of: categoryPicker,
      matching: find.text(_viExpenseCategories[0]),
    ),
  );
  final accountPicker = find.byType(AccountPickerSheet);
  await _tap(tester, find.byKey(const ValueKey('record-form-account')));
  await _pumpUntilFound(tester, accountPicker);
  await _tap(
    tester,
    find.descendant(of: accountPicker, matching: find.text(_privateFundName)),
  );
  expect(find.text(l10n.recordSaveAmount(money(50000))), findsOneWidget);
  await takeScreenshot(binding, tester, 'calm_record_form');
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await _pumpUntilFound(
    tester,
    find.text(l10n.recordSaved(l10n.categoryKindExpense, money(50000))),
  );
  // S29: the account and the total are down by 50.000.
  container.read(routerProvider).go(AppRoutes.funds);
  await _pumpUntilFound(tester, find.byType(FundsBody));
  await _pumpUntilFound(tester, find.text(_privateFundName));
  expect(
    find.descendant(of: privateCard, matching: find.text(money(150000))),
    findsOneWidget,
  );
  // The server: the expense is in the owner's private zone, not in the
  // shared book.
  final privateTransactions = await _readLedgerDocs(
    householdId,
    'private/${scope.membershipId}/transactions',
    1,
  );
  final privateExpense = privateTransactions.singleWhere(
    (doc) => doc['account_id']?['stringValue'] == privateFund.id,
  );
  expect(privateExpense['kind']!['stringValue'], 'expense');
  expect(privateExpense['amount']!['integerValue'], '50000');
  expect(privateExpense['created_by']!['stringValue'], scope.uid);
  final sharedTransactions = await _readLedgerDocs(
    householdId,
    'transactions',
    0,
  );
  expect(
    sharedTransactions.where(
      (doc) => doc['account_id']?['stringValue'] == privateFund.id,
    ),
    isEmpty,
  );
  await takeScreenshot(binding, tester, '18e-private-fund-expense');

  // Story 6.2: "Điều chỉnh số dư" on S26 of the private fund, from 150.000
  // to 180.000: the adjustment lands in the owner's private zone, and its
  // row is tagged "Điều chỉnh". Deleted again on S12 afterwards.
  final privateDetailBalance = find.byKey(
    const ValueKey('summary-strip-closing'),
  );
  container
      .read(routerProvider)
      .go(AppRoutes.accountDetail(AppDestination.home, privateFund.id));
  await _pumpUntilFound(tester, find.byType(AccountDetailBody));
  await _pumpUntilFound(
    tester,
    find.descendant(
      of: privateDetailBalance,
      matching: find.text(money(150000)),
    ),
  );
  await _tapAdjustBalance(tester);
  await _pumpUntilFound(tester, find.byType(BalanceAdjustmentScreen));
  // The "Đã ghi" snackbar of the expense covers the keypad until it goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  for (final key in [
    AmountKey.ofDigit(1),
    AmountKey.ofDigit(8),
    AmountKey.ofDigit(0),
    AmountKey.tripleZero,
  ]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-${key.name}')));
  }
  expect(
    find.text(
      l10n.balanceAdjustmentDifference(
        formatSignedMoney(
          const Money(30000, 'VND'),
          AmountTone.income,
          language,
        ),
      ),
    ),
    findsOneWidget,
  );
  await _tap(tester, find.byKey(const ValueKey('balance-adjustment-save')));
  await _pumpUntilFound(tester, find.byType(AccountDetailBody));
  await _pumpUntilFound(
    tester,
    find.descendant(
      of: privateDetailBalance,
      matching: find.text(money(180000)),
    ),
  );
  await _pumpUntilFound(tester, find.text(l10n.bookAdjustmentTag));
  await takeScreenshot(binding, tester, '18e2-private-fund-adjusted');
  // The server: the adjustment is in the private zone, not in the shared
  // book.
  final privateAdjustment = (await _readLedgerDocs(
    householdId,
    'private/${scope.membershipId}/transactions',
    2,
  )).singleWhere((doc) => doc['origin']?['stringValue'] == 'adjustment');
  expect(privateAdjustment['kind']!['stringValue'], 'income');
  expect(privateAdjustment['account_id']!['stringValue'], privateFund.id);
  expect(privateAdjustment['amount']!['integerValue'], '30000');
  expect(
    (await _readLedgerDocs(
      householdId,
      'transactions',
      0,
    )).where((doc) => doc['account_id']?['stringValue'] == privateFund.id),
    isEmpty,
  );
  final adjustmentId = privateAdjustment['id']!['stringValue']! as String;
  container
      .read(routerProvider)
      .go(AppRoutes.transactionDetail(AppDestination.book, adjustmentId));
  await _pumpUntilFound(tester, find.byType(TransactionDetailView));
  await _tap(tester, find.byKey(const ValueKey('transaction-detail-delete')));
  await _pumpUntilFound(tester, find.text(l10n.transactionDeleteTitle));
  await _tap(tester, find.byKey(const ValueKey('transaction-delete-confirm')));
  await _readFieldsWhere(
    '$zonePath/transactions/$adjustmentId',
    (fields) => fields['write_op']?['stringValue'] == 'delete',
  );

  // Story 6.2: a transfer of 25.000 from the shared fund to the owner's own
  // private fund through S11: the shared book holds it with the fund side
  // `pf:{membership}`, and the private zone the side pinned to the fund, in
  // the same batch. The book names the fund. Deleted again afterwards.
  final sharedFundId = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .accounts
      .singleWhere((account) => account.name == _fundName)
      .id;
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _tap(tester, find.byKey(const ValueKey('quick-record-transfer')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  // The "Đã xoá" snackbar covers the keypad until it goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  for (final key in [
    AmountKey.ofDigit(2),
    AmountKey.ofDigit(5),
    AmountKey.tripleZero,
  ]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-${key.name}')));
  }
  await _tap(tester, find.byKey(const ValueKey('record-form-from')));
  await _pumpUntilFound(tester, accountPicker);
  await _tap(tester, find.byKey(ValueKey('account-picker-$sharedFundId')));
  await _tap(tester, find.byKey(const ValueKey('record-form-to')));
  await _pumpUntilFound(tester, accountPicker);
  await _tap(tester, find.byKey(ValueKey('account-picker-${privateFund.id}')));
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await _pumpUntilFound(
    tester,
    find.text(l10n.recordSaved(l10n.recordKindTransfer, money(25000))),
  );
  final toOwnFund = await _readTransactionWhere(
    householdId,
    (doc) =>
        doc['to_account_id']?['stringValue'] == 'pf:${scope.membershipId}' &&
        doc['amount']?['integerValue'] == '25000',
  );
  expect(toOwnFund['account_id']!['stringValue'], sharedFundId);
  final toOwnFundId = toOwnFund['id']!['stringValue']! as String;
  final ownSide = await _readFieldsWhere(
    '$zonePath/transfer_sides/$toOwnFundId',
    (fields) => fields['fund_id']?['stringValue'] == privateFund.id,
  );
  expect(ownSide?['fund_id']?['stringValue'], privateFund.id);
  expect(ownSide?['side']?['stringValue'], 'dest');
  container.read(routerProvider).go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  await _pumpUntilFound(
    tester,
    find.text(l10n.bookTransferSides(_fundName, _privateFundName)),
  );
  await takeScreenshot(binding, tester, '18e3-transfer-to-own-fund');
  container
      .read(routerProvider)
      .go(AppRoutes.transactionDetail(AppDestination.book, toOwnFundId));
  await _pumpUntilFound(tester, find.byType(TransactionDetailView));
  // Since Story 19.4 "Xoá" is in the bottom bar, which the "Đã lưu" snackbar
  // of the step before covers until it goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  await _tap(tester, find.byKey(const ValueKey('transaction-detail-delete')));
  await _pumpUntilFound(tester, find.text(l10n.transactionDeleteTitle));
  await _tap(tester, find.byKey(const ValueKey('transaction-delete-confirm')));
  await _readTransactionWhere(
    householdId,
    (doc) =>
        doc['id']?['stringValue'] == toOwnFundId &&
        doc['write_op']?['stringValue'] == 'delete',
  );

  // Story 6.3: "Lan" joins elsewhere and takes private transfers; the owner
  // sends 30.000 from the shared fund to "Tài khoản riêng của Lan" through S11.
  final lanMembership = await _addSyncMember(
    householdId,
    uid: _lanUid,
    name: _lanName,
    acceptsPrivateTransfers: true,
    privateReceivingCurrency: 'VND',
  );
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _tap(tester, find.byKey(const ValueKey('quick-record-transfer')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  // The "Đã xoá" snackbar of the step before covers the keypad until it
  // goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  for (final key in [AmountKey.ofDigit(3), AmountKey.ofDigit(0)]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-${key.name}')));
  }
  await _tap(
    tester,
    find.byKey(ValueKey('keypad-key-${AmountKey.tripleZero.name}')),
  );
  await _tap(tester, find.byKey(const ValueKey('record-form-from')));
  await _pumpUntilFound(tester, accountPicker);
  await _tap(tester, find.byKey(ValueKey('account-picker-$sharedFundId')));
  await _tap(tester, find.byKey(const ValueKey('record-form-to')));
  await _pumpUntilFound(tester, accountPicker);
  final lanRow = find.byKey(ValueKey('account-picker-member-$lanMembership'));
  await _pumpUntilFound(tester, lanRow);
  expect(find.text(l10n.recordMemberFundsSection), findsOneWidget);
  await _tap(tester, lanRow);
  final lanFund = l10n.bookPrivateFundOf(_lanName);
  expect(
    tester
        .widget<RecordPickerField>(find.byKey(const ValueKey('record-form-to')))
        .value,
    lanFund,
  );
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await _pumpUntilFound(
    tester,
    find.text(l10n.recordSaved(l10n.recordKindTransfer, money(30000))),
  );
  // The book: "Quỹ chi tiêu nhà → Tài khoản riêng của Lan" with the badge.
  container.read(routerProvider).go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  final lanRowTitle = find.text(l10n.bookTransferSides(_fundName, lanFund));
  await _pumpUntilFound(tester, lanRowTitle);
  expect(
    find.descendant(
      of: find.ancestor(of: lanRowTitle, matching: find.byType(TransactionRow)),
      matching: find.byType(PrivateFundBadge),
    ),
    findsOneWidget,
  );
  // The server: the shared book holds the transfer with Lan's alias.
  final toLanDocs = await _readLedgerDocs(householdId, 'transactions', 1);
  final toLan = toLanDocs.singleWhere(
    (doc) => doc['to_account_id']?['stringValue'] == 'pf:$lanMembership',
  );
  expect(toLan['account_id']!['stringValue'], sharedFundId);
  expect(toLan['amount']!['integerValue'], '30000');
  await takeScreenshot(binding, tester, '18f-transfer-to-member-fund');
  // S12 of that transfer for its creator: "Sửa" and "Xoá", no reason line;
  // S11 keeps the destination, Lan's fund, locked.
  final toLanId = toLan['id']!['stringValue']! as String;
  container
      .read(routerProvider)
      .go(AppRoutes.transactionDetail(AppDestination.book, toLanId));
  await _pumpUntilFound(tester, find.byType(TransactionDetailView));
  expect(
    find.byKey(const ValueKey('transaction-detail-delete')),
    findsOneWidget,
  );
  expect(
    find.byKey(const ValueKey('transaction-detail-private-reason')),
    findsNothing,
  );
  // A snackbar of the step before covers the bottom bar until it goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  await _tap(tester, find.byKey(const ValueKey('transaction-detail-edit')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  final lockedTo = tester.widget<RecordPickerField>(
    find.byKey(const ValueKey('record-form-to')),
  );
  expect(lockedTo.value, lanFund);
  expect(lockedTo.onTap, isNull);
  // Screen readers hear why; a lock shows before the value.
  expect(lockedTo.hint, l10n.recordToMemberFundLocked);
  expect(lockedTo.locked, isTrue);
  await takeScreenshot(binding, tester, '18f2-member-fund-locked');
  await _tap(tester, find.byType(CloseButton));
  await _pumpUntilFound(tester, find.byType(TransactionDetailView));

  // Story 6.3: Lan sends 40.000 from the shared fund to the owner's private
  // funds (`pf:{owner's membership}`), written over REST as her device
  // would. The owner's device pins it to the default receiving fund: the
  // side lands in the owner's private zone, the book names the fund, and
  // the fund is up by 40.000 on S29. Lan then deletes it again.
  final fromLanId = newId();
  await _writeTransferFromLan(
    householdId,
    toLan,
    id: fromLanId,
    toAccountId: 'pf:${scope.membershipId}',
    amount: 40000,
  );
  final pinned = await _readFieldsWhere(
    '$zonePath/transfer_sides/$fromLanId',
    (fields) => fields['fund_id']?['stringValue'] == privateFund.id,
  );
  expect(pinned?['fund_id']?['stringValue'], privateFund.id);
  expect(pinned?['side']?['stringValue'], 'dest');
  expect(pinned?['created_by']?['stringValue'], scope.uid);
  container.read(routerProvider).go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  await _pumpUntilFound(
    tester,
    find.text(l10n.bookTransferSides(_fundName, _privateFundName)),
  );
  container.read(routerProvider).go(AppRoutes.funds);
  await _pumpUntilFound(tester, find.byType(FundsBody));
  await _pumpUntilFound(
    tester,
    find.descendant(of: privateCard, matching: find.text(money(190000))),
  );
  await takeScreenshot(binding, tester, '18f3-transfer-from-member-pinned');
  await _writeTransferFromLan(
    householdId,
    toLan,
    id: fromLanId,
    toAccountId: 'pf:${scope.membershipId}',
    amount: 40000,
    deleted: true,
  );
  await _pumpUntilFound(
    tester,
    find.descendant(of: privateCard, matching: find.text(money(150000))),
  );

  // Story 6.4: Lan's own private fund and an expense in it, written to her
  // private zone on the server as her device would write them (skipping
  // the rules, as a seed does). The
  // owner's device never reads them: Home and the book show neither the
  // note nor the fund's name, only "Tài khoản riêng của Lan E2E" on the
  // transfer and the note "Không gồm Tài khoản riêng của người khác".
  final lanFundId = newId();
  final lanExpenseId = newId();
  await _writeLanPrivateExpense(
    householdId,
    lanMembership,
    fundId: lanFundId,
    expenseId: lanExpenseId,
    categoryId: privateExpense['category_id']!['stringValue']! as String,
  );
  await Future<void>.delayed(const Duration(seconds: 2));
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  expect(find.text(l10n.scopeNoteLine), findsOneWidget);
  expect(find.textContaining(_lanPrivateNote), findsNothing);
  expect(find.textContaining(_lanPrivateFundName), findsNothing);
  container.read(routerProvider).go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  await _pumpUntilFound(tester, lanRowTitle);
  expect(find.text(l10n.scopeNoteLine), findsOneWidget);
  expect(find.textContaining(_lanPrivateNote), findsNothing);
  expect(find.textContaining(_lanPrivateFundName), findsNothing);
  final ownerLedger = container.read(ledgerStoreProvider)!.current.snapshot;
  expect(ownerLedger.account(lanFundId), isNull);
  expect(ownerLedger.transaction(lanExpenseId), isNull);
  await takeScreenshot(binding, tester, '18g-private-fund-sealed');
  // Story 6.6: the owner removes Lan with the real `removeMember`. Her
  // private zone is gone for good, the transfer to `pf:{her membership}`
  // stays in the shared book, and the book still reads "Tài khoản riêng của Lan
  // E2E" with the badge. Without the Command (CI web), Lan leaves over
  // REST, as the flow had no such member.
  if (await _commandIsLoaded(removeMemberCommand)) {
    await FirebaseFunctions.instanceFor(region: functionsRegion)
        .httpsCallable(removeMemberCommand)
        .call<Object?>(
          removeMemberPayload(householdId: householdId, memberUid: _lanUid),
        );
    final lanZone = '$householdsCollection/$householdId/private/$lanMembership';
    for (final path in [
      '$lanZone/accounts/$lanFundId',
      '$lanZone/transactions/$lanExpenseId',
    ]) {
      final response = await http.get(
        Uri.parse('$_firestoreRest/$path'),
        headers: _ownerHeaders,
      );
      expect(response.statusCode, 404, reason: '$path: ${response.body}');
    }
    final keptDocs = await _readLedgerDocs(householdId, 'transactions', 1);
    expect(
      keptDocs.where(
        (doc) => doc['to_account_id']?['stringValue'] == 'pf:$lanMembership',
      ),
      hasLength(1),
    );
    final lan = await _readDocument(
      '$householdsCollection/$householdId/$membersCollection/$_lanUid',
    );
    expect(lan['status']!['stringValue'], 'removed');
    // Wait until the device itself sees Lan removed before checking the book.
    await container
        .read(membersRepositoryProvider)
        .watchMembers(householdId)
        .firstWhere(
          (members) => members.any(
            (m) => m.uid == _lanUid && m.status == MemberStatus.removed,
          ),
        )
        .timeout(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    container.read(routerProvider).go(AppRoutes.home);
    await _pumpUntilFound(tester, find.byType(HomeBody));
    container.read(routerProvider).go(AppRoutes.book);
    await _pumpUntilFound(tester, find.byType(BookBody));
    await _pumpUntilFound(tester, lanRowTitle);
    expect(
      find.descendant(
        of: find.ancestor(
          of: lanRowTitle,
          matching: find.byType(TransactionRow),
        ),
        matching: find.byType(PrivateFundBadge),
      ),
      findsOneWidget,
    );
    expect(find.textContaining(l10n.bookOthersPrivateFund), findsNothing);
    await takeScreenshot(binding, tester, '18g2-member-removed-transfer-kept');
  } else {
    await _setStatus(householdId, _lanUid, 'removed');
    await _setMembershipStatus(householdId, lanMembership, 'removed');
    await container
        .read(membersRepositoryProvider)
        .watchMembers(householdId)
        .firstWhere(
          (members) => members.any(
            (m) => m.uid == _lanUid && m.status == MemberStatus.removed,
          ),
        )
        .timeout(const Duration(seconds: 20));
  }
  // Stories 6.3 and 6.6: Lan no longer takes transfers, so the destination
  // picker of a new transfer has no "Tài khoản riêng của Lan E2E" any more.
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _tap(tester, find.byKey(const ValueKey('quick-record-transfer')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  await _tap(tester, find.byKey(const ValueKey('record-form-to')));
  await _pumpUntilFound(tester, accountPicker);
  expect(find.byKey(ValueKey('account-picker-$sharedFundId')), findsOneWidget);
  expect(
    find.byKey(ValueKey('account-picker-member-$lanMembership')),
    findsNothing,
  );
  expect(find.text(l10n.recordMemberFundsSection), findsNothing);
  await takeScreenshot(binding, tester, '18g3-member-gone-from-picker');
  await _tap(
    tester,
    find.descendant(of: accountPicker, matching: find.text(l10n.commonClose)),
  );
  expect(accountPicker, findsNothing);
  await _tap(tester, find.byType(CloseButton));
  await _pumpUntilFound(tester, find.byType(HomeBody));

  // Story 6.5: the owner records an expense of 20.000 on the shared fund,
  // then moves it into their private fund and back through S11. Each move
  // keeps the ID: a tombstone where it was, the document where it goes.
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _tap(tester, find.byKey(const ValueKey('fab-record')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  for (final key in [AmountKey.ofDigit(2), AmountKey.ofDigit(0)]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-${key.name}')));
  }
  await _tap(
    tester,
    find.byKey(ValueKey('keypad-key-${AmountKey.tripleZero.name}')),
  );
  await _tap(tester, find.byKey(const ValueKey('record-form-category')));
  await _pumpUntilFound(tester, categoryPicker);
  await _tap(
    tester,
    find.descendant(
      of: categoryPicker,
      matching: find.text(_viExpenseCategories[0]),
    ),
  );
  await _tap(tester, find.byKey(const ValueKey('record-form-account')));
  await _pumpUntilFound(tester, accountPicker);
  await _tap(tester, find.byKey(ValueKey('account-picker-$sharedFundId')));
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await _pumpUntilFound(
    tester,
    find.text(l10n.recordSaved(l10n.categoryKindExpense, money(20000))),
  );
  final toMove = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .transactions
      .singleWhere(
        (tx) =>
            tx is Expense &&
            tx.deletedAt == null &&
            tx.amount.minor == 20000 &&
            tx.account == AccountRef.owned(sharedFundId),
      );
  final movedPath = '$zonePath/transactions/${toMove.id}';
  Future<void> moveTo(Finder account) async {
    // The "saved" snackbar of the step before covers the bottom bar.
    await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
    await _tap(tester, find.byKey(const ValueKey('transaction-detail-edit')));
    await _pumpUntilFound(tester, find.byType(RecordFormScreen));
    await _tap(tester, find.byKey(const ValueKey('record-form-account')));
    await _pumpUntilFound(tester, accountPicker);
    await _tap(tester, account);
    await _tap(tester, find.byKey(const ValueKey('record-form-save')));
    await _pumpUntilFound(tester, find.byType(TransactionDetailView));
  }

  container
      .read(routerProvider)
      .go(AppRoutes.transactionDetail(AppDestination.book, toMove.id));
  await _pumpUntilFound(tester, find.byType(TransactionDetailView));
  // S11 offers the private fund to the expense the owner recorded.
  await moveTo(
    find.descendant(of: accountPicker, matching: find.text(_privateFundName)),
  );
  final tombstone = await _readTransactionWhere(
    householdId,
    (doc) =>
        doc['id']?['stringValue'] == toMove.id &&
        doc['write_op']?['stringValue'] == 'move_out',
  );
  expect(tombstone['moved']!['booleanValue'], isTrue);
  expect(tombstone.containsKey('amount'), isFalse);
  expect(tombstone.containsKey('account_id'), isFalse);
  expect(tombstone.containsKey('note'), isFalse);
  final inPrivate = await _readFieldsWhere(
    movedPath,
    (fields) => fields['write_op']?['stringValue'] == 'create',
  );
  expect(inPrivate?['account_id']?['stringValue'], privateFund.id);
  expect(inPrivate?['amount']?['integerValue'], '20000');
  expect(inPrivate?['created_by']?['stringValue'], scope.uid);
  await takeScreenshot(binding, tester, '18h-moved-to-private-fund');

  // Back to the shared fund: over the tombstone of the shared book.
  await moveTo(find.byKey(ValueKey('account-picker-$sharedFundId')));
  final movedBack = await _readTransactionWhere(
    householdId,
    (doc) =>
        doc['id']?['stringValue'] == toMove.id &&
        doc['write_op']?['stringValue'] == 'move_in',
  );
  expect(movedBack['account_id']!['stringValue'], sharedFundId);
  expect(movedBack['amount']!['integerValue'], '20000');
  expect(movedBack.containsKey('moved'), isFalse);
  final leftPrivate = await _readFieldsWhere(
    movedPath,
    (fields) => fields['write_op']?['stringValue'] == 'move_out',
  );
  expect(leftPrivate?['moved']?['booleanValue'], isTrue);
  // Deleted again, so the rest of the flow sees the ledger it had. The
  // "saved" snackbar covers the delete button until it goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  await _tap(tester, find.byKey(const ValueKey('transaction-detail-delete')));
  await _pumpUntilFound(tester, find.text(l10n.transactionDeleteTitle));
  await _tap(tester, find.byKey(const ValueKey('transaction-delete-confirm')));
  await _readTransactionWhere(
    householdId,
    (doc) =>
        doc['id']?['stringValue'] == toMove.id &&
        doc['write_op']?['stringValue'] == 'delete',
  );
  container.read(routerProvider).go(AppRoutes.funds);
  await _pumpUntilFound(tester, find.byType(FundsBody));
  await _pumpUntilFound(tester, find.text(_privateFundName));

  // Story 6.1: a second private fund, not the default: its "Quỹ nhận mặc
  // định" switch is off and can be turned on.
  await _tap(tester, find.byKey(const ValueKey('funds-create')));
  await _pumpUntilFound(tester, find.byType(AccountFormScreen));
  // The "Đã xoá" snackbar of the step before covers "Lưu" until it goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  await tester.enterText(
    find.byKey(const ValueKey('account-form-name')),
    _secondPrivateFundName,
  );
  await tester.enterText(
    find.byKey(const ValueKey('account-form-balance')),
    '100000',
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(receiving);
  await tester.pumpAndSettle();
  expect(tester.widget<SwitchListTile>(receiving).value, isFalse);
  expect(tester.widget<SwitchListTile>(receiving).onChanged, isNotNull);
  await _tap(tester, find.byKey(const ValueKey('account-form-save')));
  await _pumpUntilFound(tester, find.byType(FundsBody));
  await _pumpUntilFound(tester, find.text(_secondPrivateFundName));
  final secondFund = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .accounts
      .singleWhere((account) => account.name == _secondPrivateFundName);
  expect(
    container
        .read(ledgerStoreProvider)!
        .current
        .snapshot
        .privateZone
        ?.defaultReceivingFundId,
    privateFund.id,
  );

  // Deleting the default receiving fund while another private fund is
  // left: "Xoá" stays off until a new default is chosen.
  final deletePrivate = find.byKey(const ValueKey('account-form-delete'));
  container.read(routerProvider).go(AppRoutes.editMoneyAccount(privateFund.id));
  await _pumpUntilFound(tester, find.text(l10n.fundFormEditTitle));
  await tester.ensureVisible(deletePrivate);
  await tester.pumpAndSettle();
  await _tap(tester, deletePrivate);
  final newReceiving = find.byKey(
    const ValueKey('account-delete-new-receiving'),
  );
  await _pumpUntilFound(tester, newReceiving);
  final confirmDelete = find.byKey(const ValueKey('account-delete-confirm'));
  expect(tester.widget<TextButton>(confirmDelete).onPressed, isNull);
  expect(
    find.byKey(const ValueKey('account-delete-no-receiving')),
    findsNothing,
  );
  await _tap(tester, newReceiving);
  await _tap(tester, find.text(_secondPrivateFundName).last);
  expect(tester.widget<TextButton>(confirmDelete).onPressed, isNotNull);
  await takeScreenshot(binding, tester, '18i-delete-default-fund');
  await _tap(tester, confirmDelete);
  await _pumpUntilFound(tester, find.byType(FundsBody));
  await _pumpUntilFound(tester, find.text(_secondPrivateFundName));
  expect(find.text(_privateFundName), findsNothing);
  // The server: the second fund is the default now, and the member still
  // takes private transfers.
  final zoneMoved = await _readFieldsWhere(
    zonePath,
    (fields) =>
        fields['default_receiving_fund_id']?['stringValue'] == secondFund.id,
  );
  expect(
    zoneMoved?['default_receiving_fund_id']?['stringValue'],
    secondFund.id,
  );
  final stillAccepting = await _readFieldsWhere(
    memberPath,
    (fields) => fields['accepts_private_transfers']?['booleanValue'] == true,
  );
  expect(stillAccepting?['accepts_private_transfers']?['booleanValue'], isTrue);

  // Deleting the last one warns that nobody can transfer to the owner.
  container.read(routerProvider).go(AppRoutes.editMoneyAccount(secondFund.id));
  await _pumpUntilFound(tester, find.text(l10n.fundFormEditTitle));
  await tester.ensureVisible(deletePrivate);
  await tester.pumpAndSettle();
  await _tap(tester, deletePrivate);
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('account-delete-no-receiving')),
  );
  expect(newReceiving, findsNothing);
  await _tap(tester, confirmDelete);
  await _pumpUntilFound(tester, find.byType(FundsBody));
  await _pumpUntilFound(tester, find.text(l10n.emptyFundsTitle));
  expect(find.text(_privateFundName), findsNothing);
  expect(find.text(_secondPrivateFundName), findsNothing);
  // The server: no default receiving fund any more, and the member no
  // longer takes private transfers.
  final zoneEmptied = await _readFieldsWhere(
    zonePath,
    (fields) =>
        fields['default_receiving_fund_id']?.containsKey('nullValue') ?? false,
  );
  expect(
    zoneEmptied?['default_receiving_fund_id']?.containsKey('nullValue'),
    isTrue,
  );
  final notAccepting = await _readFieldsWhere(
    memberPath,
    (fields) => fields['accepts_private_transfers']?['booleanValue'] == false,
  );
  expect(notAccepting?['accepts_private_transfers']?['booleanValue'], isFalse);

  // Back to S21 for the rest of the flow, once the "Đã xoá" snackbar has
  // gone so it covers nothing there.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  container.read(routerProvider).go(AppRoutes.householdMembers);
  await _pumpUntilFound(tester, find.byType(MembersScreenBody));
}

/// The subcategory the flow adds under "Ăn uống" (Story 3.6).
const String _subcategoryName = 'Đi chợ';

/// The ID of the category row showing [name] on S30.
String _categoryIdOf(WidgetTester tester, String name) {
  final row = tester.widget<CategoryRow>(
    find.ancestor(of: find.text(name), matching: find.byType(CategoryRow)),
  );
  final key = row.key! as ValueKey<String>;
  return key.value.substring('category-row-'.length);
}

/// Step 19 (Story 3.6), from S21: the default categories on S30, a
/// subcategory added under "Ăn uống" and hidden, the reorder mode, and
/// "Danh mục con" turned off on S23; then the server documents. Ends on
/// the household hub.
Future<void> _categories(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final food = _viExpenseCategories[0];
  final second = _viExpenseCategories[1];

  // 1. S30 from the hub: the expense tab with the defaults, in order.
  await _tap(tester, find.byType(BackButton));
  _expectHub(tester, l10n);
  await _tap(
    tester,
    find.descendant(
      of: find.byType(HubLinkRow),
      matching: find.text(l10n.navCategories),
    ),
  );
  await _pumpUntilFound(tester, find.byType(CategoriesBody));
  await _pumpUntilFound(tester, find.text(food));
  expect([
    for (final row in tester.widgetList<CategoryRow>(find.byType(CategoryRow)))
      row.title,
  ], _viExpenseCategories);
  await takeScreenshot(binding, tester, '19a-categories');

  // The list builds its rows as they scroll into view: the last one is
  // reached by scrolling, then the list goes back to the top.
  final categoriesScroll = find
      .descendant(
        of: find.byType(CategoriesBody),
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(
    find.text(_viExpenseCategories.last),
    200,
    scrollable: categoriesScroll,
  );
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, 'categories_scrolled_end');
  await _pumpUntilFound(tester, categoriesScroll);
  await tester.drag(categoriesScroll, const Offset(0, 5000));
  await tester.pumpAndSettle();

  // 2. "Thêm Danh mục con" on "Ăn uống": "Đi chợ" shows under it.
  final foodId = _categoryIdOf(tester, food);
  await _tap(tester, find.byKey(ValueKey('category-add-child-$foodId')));
  await _pumpUntilFound(tester, find.byType(CategoryFormScreen));
  expect(find.byType(AppBottomNav), findsNothing);
  expect(find.text(l10n.categoryKindExpense), findsOneWidget);
  expect(find.text(food), findsOneWidget);
  await tester.enterText(
    find.byKey(const ValueKey('category-form-name')),
    _subcategoryName,
  );
  await tester.pumpAndSettle();
  // Story 4.9: the icon picker, and the chosen icon on the form.
  await _tap(tester, find.byKey(const ValueKey('category-form-icon')));
  await _pumpUntilFound(tester, find.byKey(categoryIconSearchKey));
  await takeScreenshot(binding, tester, '19b-category-form-icon-picker');
  await _tap(tester, find.byKey(categoryIconTileKey('shopping-cart')));
  await _pumpUntil(
    tester,
    () => find.byKey(categoryIconSearchKey).evaluate().isEmpty,
  );
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('category-form-icon')),
      matching: find.byType(DuotoneIcon),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '19b-category-form-icon');
  await _tap(tester, find.byKey(const ValueKey('category-form-save')));
  await _pumpUntilFound(tester, find.byType(CategoriesBody));
  await _pumpUntilFound(tester, find.text(_subcategoryName));
  final foodTop = tester.getTopLeft(find.text(food)).dy;
  final childTop = tester.getTopLeft(find.text(_subcategoryName)).dy;
  expect(childTop, greaterThan(foodTop));
  expect(childTop, lessThan(tester.getTopLeft(find.text(second)).dy));

  // 3. Hide it from its form: it moves to "Đã ẩn (1)".
  await _tap(tester, find.text(_subcategoryName));
  await _pumpUntilFound(tester, find.text(l10n.categoryFormEditTitle));
  await _tap(tester, find.byKey(const ValueKey('category-form-hidden')));
  await _tap(tester, find.byKey(const ValueKey('category-form-save')));
  await _pumpUntilFound(tester, find.byType(CategoriesBody));
  await _pumpUntilFound(tester, find.text(l10n.accountSectionHidden(1)));
  expect(find.text(_subcategoryName), findsNothing);

  // 4. The reorder mode: "Xuống" on the first parent.
  await _tap(tester, find.byKey(const ValueKey('categories-reorder')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('categories-reorder-done')),
  );
  await _tap(
    tester,
    find.descendant(
      of: find.ancestor(of: find.text(food), matching: find.byType(ReorderRow)),
      matching: find.text(l10n.reorderMoveDown),
    ),
  );
  await _pumpUntil(
    tester,
    () =>
        tester.getTopLeft(find.text(second)).dy <
        tester.getTopLeft(find.text(food)).dy,
  );
  await takeScreenshot(binding, tester, '19c-categories-sort');
  await _tap(tester, find.byKey(const ValueKey('categories-reorder-done')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('categories-create')),
  );
  expect(
    tester.getTopLeft(find.text(second)).dy,
    lessThan(tester.getTopLeft(find.text(food)).dy),
  );

  // 5. S23 from the hub: turn "Danh mục con" off.
  await _tap(tester, find.byType(BackButton));
  _expectHub(tester, l10n);
  await _tap(
    tester,
    find.descendant(
      of: find.byType(HubLinkRow),
      matching: find.text(l10n.navHouseholdSettings),
    ),
  );
  await _pumpUntilFound(tester, find.byType(HouseholdSettingsBody));
  final subcategories = find.byKey(
    const ValueKey('household-settings-subcategories'),
  );
  expect(_rowSwitchOn(tester, subcategories), isTrue);
  await _tap(tester, subcategories);
  await _pumpUntil(tester, () => !_rowSwitchOn(tester, subcategories));
  await takeScreenshot(binding, tester, '19d-household-settings');
  await takeScreenshot(binding, tester, 'calm_household_settings');

  // 6. The server: the hidden subcategory under "Ăn uống" and the setting.
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  Map<String, Map<String, Object?>>? child;
  while (true) {
    final categories = await _readLedgerDocs(householdId, 'categories', 19);
    child = categories
        .where((doc) => doc['name']!['stringValue'] == _subcategoryName)
        .firstOrNull;
    final landed =
        child != null &&
        child['hidden']!['booleanValue'] == true &&
        child['write_op']!['stringValue'] == 'update';
    if (landed || DateTime.now().isAfter(deadline)) break;
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  expect(child, isNotNull);
  expect(child!['parent_id']!['stringValue'], foodId);
  expect(child['kind']!['stringValue'], 'expense');
  expect(child['hidden']!['booleanValue'], isTrue);
  // Story 4.9: the key picked in the icon picker reached the server.
  expect(child['icon']!['stringValue'], 'shopping-cart');
  expect(child['server_updated_at']!['timestampValue'], isA<String>());
  Map<String, Object?>? display;
  final displayDeadline = DateTime.now().add(const Duration(seconds: 20));
  while (true) {
    final response = await http.get(
      Uri.parse(
        '$_firestoreRest/$householdsCollection/$householdId/'
        '$settingsCollection/$displaySettingsId',
      ),
      headers: _ownerHeaders,
    );
    if (response.statusCode == 200) {
      final body = jsonDecode(response.body) as Map<String, Object?>;
      display = body['fields']! as Map<String, Object?>;
      final value = display['subcategories_enabled'] as Map<String, Object?>?;
      if (value?['booleanValue'] == false) break;
    }
    if (DateTime.now().isAfter(displayDeadline)) break;
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  expect(display, isNotNull);
  expect(
    (display!['subcategories_enabled']!
        as Map<String, Object?>)['booleanValue'],
    isFalse,
  );

  // Back to the hub.
  await _tap(tester, find.byType(BackButton));
}

/// Story 3.8 on the Emulator, from the hub of [householdId] (accounts and
/// categories made by the steps before, "Danh mục con" off): S11 from `[+]`
/// with the keypad, the category and account pickers, saved with its
/// snackbar and on the server; then an income from Home's "Thu"; then one
/// saved offline ("Đã lưu trên máy này", the row pending until the network
/// is back); then a form with an amount, reopened from its draft after an
/// app restart (Android), closed with ✕, asking "Bỏ Giao dịch này?".
Future<void> _recordTransactions(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
  required ToggleConnectivityService connectivity,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final language = AppLanguage.fromCode(l10n.localeName) ?? AppLanguage.vi;
  String money(int minor) => formatMoney(Money(minor, 'VND'), language);
  final uid = FirebaseAuth.instance.currentUser!.uid;
  final today = CalendarDay.localDateOf(DateTime.now()).iso;

  /// The ID of the live category [name] of [kind], from the ledger.
  String categoryIdOf(String name, CategoryKind kind) => container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .categories
      .singleWhere(
        (category) =>
            category.name == name &&
            category.kind == kind &&
            category.deletedAt == null,
      )
      .id;
  final walletId = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .accounts
      .singleWhere((account) => account.name == 'Ví E2E')
      .id;
  Future<void> typeOnKeypad(String keys) async {
    for (final key in keys.split('')) {
      final name = switch (key) {
        '+' => AmountKey.plus.name,
        'k' => AmountKey.tripleZero.name,
        _ => AmountKey.ofDigit(int.parse(key)).name,
      };
      await _tap(tester, find.byKey(ValueKey('keypad-key-$name')));
    }
  }

  Future<void> choose(Finder sheet, String name) =>
      _tap(tester, find.descendant(of: sheet, matching: find.text(name)));
  final categories = find.byType(CategoryPickerSheet);
  final accounts = find.byType(AccountPickerSheet);

  // 1. [+] on Home: S11 on the expense tab, with the last account used.
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _tap(tester, find.byKey(const ValueKey('fab-record')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  expect(find.byType(AppBottomNav), findsNothing);
  expect(find.text(l10n.recordFormTitle), findsOneWidget);
  // The owner's latest live transaction is the transfer from the shared
  // fund to Lan's private funds (Story 6.3, [_funds]).
  expect(
    tester
        .widget<RecordPickerField>(
          find.byKey(const ValueKey('record-form-account')),
        )
        .value,
    _fundName,
  );
  // Story 4.10: the picker fields end in a chevron; the outlined text
  // fields (note) carry none.
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('record-form-account')),
      matching: find.byIcon(Symbols.chevron_right_rounded),
    ),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('record-form-category')),
      matching: find.byIcon(Symbols.chevron_right_rounded),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '20a-record-form');

  // 2. 350000 + 42000 on the keypad, "Xong" opens the category picker by
  // itself (Story 4.17), "Ăn uống", "Ví E2E", then save.
  await typeOnKeypad('350k+42k');
  expect(categories, findsNothing);
  // With a screen reader on (web keeps its semantics on) it stays closed
  // and "Danh mục" opens it instead.
  final screenReader = MediaQuery.accessibleNavigationOf(
    tester.element(find.byType(RecordFormScreen)),
  );
  await _tap(tester, find.byKey(const ValueKey('record-form-hide-keypad')));
  expect(find.byType(AmountKeypad), findsNothing);
  if (screenReader) {
    await tester.pumpAndSettle();
    expect(categories, findsNothing);
    await _tap(tester, find.byKey(const ValueKey('record-form-category')));
  }
  await _pumpUntilFound(tester, categories);
  await takeScreenshot(binding, tester, '20a2-category-opens-by-itself');
  await choose(categories, _viExpenseCategories[0]);
  await _tap(tester, find.byKey(const ValueKey('record-form-account')));
  await _pumpUntilFound(tester, accounts);
  await choose(accounts, 'Ví E2E');
  final save = find.byKey(const ValueKey('record-form-save'));
  expect(find.text(l10n.recordSaveAmount(money(392000))), findsOneWidget);
  await takeScreenshot(binding, tester, '20b-record-form-filled');
  await _tap(tester, save);
  await _pumpUntilFound(
    tester,
    find.text(l10n.recordSaved(l10n.categoryKindExpense, money(392000))),
  );
  expect(find.byType(RecordFormScreen), findsNothing);
  expect(find.byType(HomeBody), findsOneWidget);
  await takeScreenshot(binding, tester, '20c-record-saved');
  final expense = await _readTransactionWhere(
    householdId,
    (doc) => doc['amount']?['integerValue'] == '392000',
  );
  expect(expense['kind']!['stringValue'], 'expense');
  expect(expense['currency']!['stringValue'], 'VND');
  expect(
    expense['category_id']!['stringValue'],
    categoryIdOf(_viExpenseCategories[0], CategoryKind.expense),
  );
  expect(expense['account_id']!['stringValue'], walletId);
  expect(expense['occurred_on']!['stringValue'], today);
  expect(expense['created_by']!['stringValue'], uid);
  expect(expense['write_op']!['stringValue'], 'create');
  expect(expense['server_updated_at']!['timestampValue'], isA<String>());

  // 3. "Thu" under "Ghi nhanh": S11 on the income tab.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('quick-record-income')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  await typeOnKeypad('5000k');
  await _tap(tester, find.byKey(const ValueKey('record-form-category')));
  await _pumpUntilFound(tester, categories);
  await choose(categories, _viIncomeCategories[1]);
  await takeScreenshot(binding, tester, '20d-record-income');
  await _tap(tester, save);
  await _pumpUntilFound(
    tester,
    find.text(l10n.recordSaved(l10n.categoryKindIncome, money(5000000))),
  );
  final income = await _readTransactionWhere(
    householdId,
    (doc) => doc['amount']?['integerValue'] == '5000000',
  );
  expect(income['kind']!['stringValue'], 'income');
  expect(income['created_by']!['stringValue'], uid);
  expect(
    income['category_id']!['stringValue'],
    categoryIdOf(_viIncomeCategories[1], CategoryKind.income),
  );
  expect(income['account_id']!['stringValue'], walletId);
  expect(income['occurred_on']!['stringValue'], today);

  // 3b. Offline: an income of 77.000 saved on S11 stays on this device;
  // the snackbar says so and its row on Home shows "Chờ đồng bộ" until the
  // network is back and the server has it.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  connectivity.online = false;
  await FirebaseFirestore.instance.disableNetwork();
  await _pumpUntilFound(tester, find.text(l10n.offlineBanner));
  await _tap(tester, find.byKey(const ValueKey('quick-record-income')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  await typeOnKeypad('77k');
  await _tap(tester, find.byKey(const ValueKey('record-form-category')));
  await _pumpUntilFound(tester, categories);
  await choose(categories, _viIncomeCategories[0]);
  await _tap(tester, save);
  await _pumpUntilFound(tester, find.text(l10n.recordSavedOffline));
  expect(find.byType(RecordFormScreen), findsNothing);
  final offlineId = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .transactions
      .singleWhere((t) => t is Income && t.amount.minor == 77000)
      .id;
  final homeList = find
      .descendant(of: find.byType(HomeBody), matching: find.byType(Scrollable))
      .first;
  tester.state<ScrollableState>(homeList).position.jumpTo(0);
  await tester.pumpAndSettle();
  final offlineRow = find.byKey(ValueKey('home-recent-$offlineId'));
  await tester.scrollUntilVisible(offlineRow, 200, scrollable: homeList);
  await tester.pumpAndSettle();
  final offlinePill = find.descendant(
    of: offlineRow,
    matching: find.byType(PendingSyncPill),
  );
  expect(offlinePill, findsOneWidget);
  await takeScreenshot(binding, tester, '20d2-record-offline');
  await FirebaseFirestore.instance.enableNetwork();
  connectivity.online = true;
  await _pumpUntil(
    tester,
    () => offlinePill.evaluate().isEmpty,
    timeout: const Duration(seconds: 60),
  );
  final synced = await _readTransactionWhere(
    householdId,
    (doc) => doc['id']?['stringValue'] == offlineId,
  );
  expect(synced['kind']!['stringValue'], 'income');
  expect(synced['amount']!['integerValue'], '77000');
  expect(synced['account_id']!['stringValue'], walletId);

  // 4. An amount, then ✕: "Bỏ Giao dịch này?"; "Bỏ" goes back Home.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('fab-record')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  await typeOnKeypad('5');
  // Android: the app stopped with the form open opens it again by itself,
  // filled from the draft kept on the device. (On web a restart reloads
  // the page, which the test cannot.)
  if (!kIsWeb) {
    final restart = container.read(appRestarterProvider);
    // Not awaited at once: the restart waits for a frame, which only the
    // test pumps.
    final restarted = restart(() async {});
    await _pumpUntilFound(
      tester,
      find.byKey(const ValueKey('record-form-restored')),
    );
    await restarted;
    expect(find.text(l10n.recordDraftRestored), findsOneWidget);
    expect(find.text(l10n.recordSaveAmount(money(5))), findsOneWidget);
    await takeScreenshot(binding, tester, '20e0-draft-restored');
  }
  await _tap(tester, find.byType(CloseButton));
  await _pumpUntilFound(tester, find.text(l10n.recordDiscardTitle));
  await takeScreenshot(binding, tester, '20e-record-discard');
  await _tap(tester, find.text(l10n.discardChangesDiscard));
  await _pumpUntilFound(tester, find.byType(HomeBody));
  expect(find.byType(RecordFormScreen), findsNothing);

  // Back to the hub (after the restart, through its new providers).
  ProviderScope.containerOf(tester.element(find.byType(OurMoneyApp)))
      .read(routerProvider)
      .go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 20.1: the owner opens S11, types an amount, the picker opens by
/// itself, "Sửa Danh mục" opens S30 on the expense segment, a new category
/// is made, and on return the picker has it chosen; the form is then
/// discarded. Ends on the hub.
Future<void> _categoryPickerEdit(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  const name = 'Cà phê sáng';
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final categories = find.byType(CategoryPickerSheet);
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _tap(tester, find.byKey(const ValueKey('fab-record')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  for (final key in [AmountKey.ofDigit(8).name, AmountKey.tripleZero.name]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-$key')));
  }
  await _tap(tester, find.byKey(const ValueKey('record-form-hide-keypad')));
  final screenReader = MediaQuery.accessibleNavigationOf(
    tester.element(find.byType(RecordFormScreen)),
  );
  if (screenReader) {
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const ValueKey('record-form-category')));
  }
  await _pumpUntilFound(tester, categories);
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('category-picker-edit')),
  );
  await takeScreenshot(binding, tester, 'category_picker_edit_button');

  // "Sửa Danh mục": S30 on the expense segment, over the form.
  await _tap(tester, find.byKey(const ValueKey('category-picker-edit')));
  await _pumpUntilFound(tester, find.byType(CategoriesBody));
  expect(find.byType(CategoryPickerSheet), findsNothing);
  await _tap(tester, find.byKey(const ValueKey('categories-create')));
  await _pumpUntilFound(tester, find.byType(CategoryFormScreen));
  await tester.enterText(
    find.byKey(const ValueKey('category-form-name')),
    name,
  );
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('category-form-save')));
  await _pumpUntilFound(tester, find.byType(CategoriesBody));
  // The list builds rows as they scroll into view; the new one is last.
  await tester.scrollUntilVisible(
    find.text(name),
    200,
    scrollable: find
        .descendant(
          of: find.byType(CategoriesBody),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
  await _tap(tester, find.byType(BackButton));

  // Back on the form: the picker is open again, with the new category chosen.
  await _pumpUntilFound(tester, categories);
  await _pumpUntilFound(
    tester,
    find.descendant(of: categories, matching: find.text(name)),
  );
  await takeScreenshot(binding, tester, 'category_picker_after_edit');
  await _tap(tester, find.text(l10n.commonClose));
  await _pumpUntil(tester, () => categories.evaluate().isEmpty);
  expect(
    tester
        .widget<RecordPickerField>(
          find.byKey(const ValueKey('record-form-category')),
        )
        .value,
    name,
  );
  // The form is discarded, so the totals of the later steps stay as they are.
  await _tap(tester, find.byType(CloseButton));
  await _pumpUntilFound(tester, find.text(l10n.recordDiscardTitle));
  await _tap(tester, find.text(l10n.discardChangesDiscard));
  await _pumpUntilFound(tester, find.byType(HomeBody));
  final snapshot = container.read(ledgerStoreProvider)!.current.snapshot;
  expect(
    snapshot.categories.where(
      (category) => category.name == name && category.deletedAt == null,
    ),
    hasLength(1),
  );
  await tester.pump(const Duration(seconds: 5));
  await openHub(tester, l10n);
}

/// Story 3.9 on the Emulator, from the hub of [householdId] (the accounts
/// of the steps before, "Ví E2E" the last one used): Home's "Chuyển khoản"
/// opens S11 on the transfer tab; 2.000.000 on the keypad, "Nguồn" "Ví
/// E2E", "Đích" Techcombank (with "Ví E2E" off in its picker), ⇄ twice,
/// then a fee of 3.300 in the default fee category "Phí"; saved with its
/// snackbar, the transfer and its fee expense on the server in one batch.
Future<void> _recordTransfer(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final language = AppLanguage.fromCode(l10n.localeName) ?? AppLanguage.vi;
  String money(int minor) => formatMoney(Money(minor, 'VND'), language);
  final snapshot = container.read(ledgerStoreProvider)!.current.snapshot;
  String accountIdOf(String name) =>
      snapshot.accounts.singleWhere((account) => account.name == name).id;
  final walletId = accountIdOf('Ví E2E');
  final bankId = accountIdOf('Techcombank');
  final feeCategoryId = snapshot.categories
      .singleWhere(
        (category) =>
            category.name == 'Phí' &&
            category.kind == CategoryKind.expense &&
            category.deletedAt == null,
      )
      .id;
  String fieldValue(String key) {
    final field = tester.widget<RecordPickerField>(find.byKey(ValueKey(key)));
    return field.value ?? field.placeholder;
  }

  final accounts = find.byType(AccountPickerSheet);
  Finder row(String id) => find.byKey(ValueKey('account-picker-$id'));

  // 1. "Chuyển khoản" under "Ghi nhanh": S11 on the transfer tab, the last
  // account used as "Nguồn", no "Đích" yet.
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('quick-record-transfer')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  expect(
    tester
        .widget<SegmentedControl<TransactionKind>>(
          find.byKey(const ValueKey('record-form-kind')),
        )
        .selected,
    TransactionKind.transfer,
  );
  expect(find.byKey(const ValueKey('record-form-category')), findsNothing);
  expect(fieldValue('record-form-from'), 'Ví E2E');
  expect(fieldValue('record-form-to'), l10n.recordPickTo);
  await takeScreenshot(binding, tester, '21a-transfer-form');

  // 2. 2.000.000 on the keypad; "Nguồn" "Ví E2E"; in the "Đích" picker
  // "Ví E2E" is off, then Techcombank.
  for (final key in '2000k'.split('')) {
    final name = key == 'k'
        ? AmountKey.tripleZero.name
        : AmountKey.ofDigit(int.parse(key)).name;
    await _tap(tester, find.byKey(ValueKey('keypad-key-$name')));
  }
  await _tap(tester, find.byKey(const ValueKey('record-form-from')));
  await _pumpUntilFound(tester, accounts);
  await _tap(tester, row(walletId));
  await _tap(tester, find.byKey(const ValueKey('record-form-to')));
  await _pumpUntilFound(tester, accounts);
  expect(tester.widget<PickerRow>(row(walletId)).enabled, isFalse);
  expect(
    find.descendant(
      of: row(walletId),
      matching: find.text(l10n.recordToIsFrom),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '21b-transfer-to-picker');
  await _tap(tester, row(bankId));
  expect(fieldValue('record-form-to'), 'Techcombank');

  // 3. ⇄ twice: back where it was.
  final swap = find.byKey(const ValueKey('record-form-swap'));
  await _tap(tester, swap);
  expect(fieldValue('record-form-from'), 'Techcombank');
  expect(fieldValue('record-form-to'), 'Ví E2E');
  await _tap(tester, swap);
  expect(fieldValue('record-form-from'), 'Ví E2E');
  expect(fieldValue('record-form-to'), 'Techcombank');

  // 4. "Phí" opened: 3.300, its category already "Phí".
  await _tap(tester, find.byKey(const ValueKey('record-form-hide-keypad')));
  await _tap(tester, find.byKey(const ValueKey('record-form-fee')));
  final feeAmount = find.byKey(const ValueKey('record-form-fee-amount'));
  await Scrollable.ensureVisible(tester.element(feeAmount), alignment: 0.5);
  await tester.pumpAndSettle();
  await _enterText(tester, feeAmount, '3300');
  expect(fieldValue('record-form-fee-category'), 'Phí');
  expect(find.text(l10n.recordFeeCaption('Ví E2E')), findsOneWidget);
  expect(find.text(l10n.recordFeeSummary(money(3300), 'Phí')), findsOneWidget);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  final save = find.byKey(const ValueKey('record-form-save'));
  expect(find.text(l10n.recordSaveAmount(money(2000000))), findsOneWidget);
  await takeScreenshot(binding, tester, '21c-transfer-fee');

  // 5. Saved: the snackbar, then both documents on the server, one batch.
  await _tap(tester, save);
  await _pumpUntilFound(
    tester,
    find.text(l10n.recordSaved(l10n.recordKindTransfer, money(2000000))),
  );
  expect(find.byType(RecordFormScreen), findsNothing);
  await takeScreenshot(binding, tester, '21d-transfer-saved');
  // The flow has other transfers by now (Story 6.3, [_funds]).
  final transfer = await _readTransactionWhere(
    householdId,
    (doc) =>
        doc['kind']?['stringValue'] == 'transfer' &&
        doc['amount']?['integerValue'] == '2000000',
  );
  final transferId = transfer['id']!['stringValue']! as String;
  expect(transfer['amount']!['integerValue'], '2000000');
  expect(transfer['account_id']!['stringValue'], walletId);
  expect(transfer['to_account_id']!['stringValue'], bankId);
  expect(transfer['category_id'], {'nullValue': null});
  final fee = await _readTransactionWhere(
    householdId,
    (doc) => doc['fee_of']?['stringValue'] == transferId,
  );
  expect(fee['id']!['stringValue'], transferFeeId(transferId));
  expect(fee['kind']!['stringValue'], 'expense');
  expect(fee['origin']!['stringValue'], 'fee');
  expect(fee['amount']!['integerValue'], '3300');
  expect(fee['category_id']!['stringValue'], feeCategoryId);
  expect(fee['account_id']!['stringValue'], walletId);
  expect(fee['write_id']!['stringValue'], transfer['write_id']!['stringValue']);

  // Back to the hub.
  container.read(routerProvider).go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 3.10 on the Emulator, from the hub of [householdId], whose book
/// has today the income written offline (Story 3.3b), the expense of
/// 392.000 and the income of 5.000.000 (Story 3.8), and the transfer of
/// 2.000.000 with its fee of 3.300 (Story 3.9):
///
/// 1. The book tab: the Period card with the fee in its expense and the
///    transfer left out, today's heading with its totals, the expense, the
///    income and the transfer rows, "Phí −3.300 ₫" on the transfer row and
///    no row of its own for the fee.
/// 2. The expense row opens S12 at `/book/transaction/<id>`: its fields,
///    who created it, and "Sửa" / "Xoá" for the owner; back to the book.
///    The transfer's S12 has "Nguồn", "Đích" and its fee.
/// 3. Home: "Giao dịch gần đây" with at most 5 rows; "Xem tất cả trong Sổ"
///    opens the book.
/// 4. An expense written on the server as another device would: its row
///    shows within 5 seconds, without the pending pill.
/// 5. An expanded window: the book table; Tab into it, Enter opens S12 in
///    the side panel, Escape closes it.
///
/// Ends on the hub.
Future<void> _book(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final language = AppLanguage.fromCode(l10n.localeName) ?? AppLanguage.vi;
  String signed(int minor, AmountTone tone) =>
      formatSignedMoney(Money(minor, 'VND'), tone, language);
  final snapshot = container.read(ledgerStoreProvider)!.current.snapshot;
  final today = CalendarDay.localDateOf(DateTime.now());
  Transaction only(bool Function(Transaction transaction) test) =>
      snapshot.transactions.singleWhere(
        (transaction) => transaction.deletedAt == null && test(transaction),
      );
  final expense = only((t) => t is Expense && t.amount.minor == 392000);
  final income = only((t) => t is Income && t.amount.minor == 5000000);
  // The transfer of Story 3.9; the flow has others (Story 6.3, [_funds]).
  final transfer = only((t) => t is Transfer && t.amount.minor == 2000000);
  final walletId = snapshot.accounts
      .singleWhere((account) => account.name == 'Ví E2E')
      .id;
  final foodId = (expense as Expense).categoryId;
  final day = bookDays(
    snapshot,
    from: today,
    to: today,
    mainCurrency: 'VND',
  ).single;
  Finder row(String id) => find.byKey(ValueKey('book-row-$id'));
  final bookList = find.descendant(
    of: find.byKey(const ValueKey('book-list')),
    matching: find.byType(Scrollable),
  );
  Future<void> scrollTo(Finder finder) async {
    await tester.scrollUntilVisible(finder, 200, scrollable: bookList.first);
    await tester.pumpAndSettle();
  }

  // 1. The book tab.
  await _openTab(tester, l10n, AppDestination.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  await _pumpUntilFound(tester, find.byType(DayGroupHeader));
  expect(find.byType(SummaryStrip), findsOneWidget);
  // Story 4.13: one block per day, the strip Thu · Chi · Còn lại over them,
  // and the info button of the scope note.
  expect(find.byType(DayGroup), findsWidgets);
  await takeScreenshot(binding, tester, '13a-book-day-blocks');
  // In the day view the info button sits at the foot of the list.
  await scrollTo(find.byKey(const ValueKey('scope-note-info')));
  await _tap(tester, find.byKey(const ValueKey('scope-note-info')));
  await _pumpUntilFound(tester, find.text(l10n.scopeNoteSheetTitle));
  await _tap(tester, find.text(l10n.commonClose));
  expect(find.text(l10n.scopeNoteSheetTitle), findsNothing);
  await tester.drag(bookList.first, const Offset(0, 5000));
  await tester.pumpAndSettle();
  final header = find.byType(DayGroupHeader).first;
  expect(tester.widget<DayGroupHeader>(header).day, today);
  // Story 24.14: the number of the day, "Hôm nay" and the balance.
  expect(
    find.descendant(of: header, matching: find.text('${today.day}')),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: header,
      matching: find.textContaining(l10n.bookDayTodayLabel),
    ),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: header,
      matching: find.byKey(ValueKey('account-detail-day-closing-${today.iso}')),
    ),
    findsOneWidget,
  );
  // Today's expense: 392.000 and the fee 3.300; the transfer is left out.
  expect(day.expense, 395300);
  expect(day.income, greaterThanOrEqualTo(5000000));
  expect(
    find.descendant(
      of: header,
      matching: find.text(signed(day.income, AmountTone.income)),
    ),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: header,
      matching: find.text(signed(395300, AmountTone.expense)),
    ),
    findsOneWidget,
  );
  // The strip (everything so far is today's): the fee is in the expense,
  // the transfer is not, as its scope note says.
  final periodCard = find.byType(SummaryStrip);
  expect(tester.widget<SummaryStrip>(periodCard).expense, 395300);
  expect(tester.widget<SummaryStrip>(periodCard).income, day.income);
  for (final text in [
    signed(395300, AmountTone.expense),
    signed(day.income, AmountTone.income),
  ]) {
    expect(
      find.descendant(of: periodCard, matching: find.text(text)),
      findsOneWidget,
      reason: text,
    );
  }
  // The scope note is not in the strip: at the foot of the day list (4.13).
  await scrollTo(find.text(l10n.scopeNoteLine));
  expect(find.text(l10n.scopeNoteLine), findsOneWidget);
  await tester.drag(bookList.first, const Offset(0, 5000));
  await tester.pumpAndSettle();
  final ids = [for (final entry in day.entries) entry.transaction.id];
  expect(ids, containsAll([expense.id, income.id, transfer.id]));
  expect(ids, isNot(contains(transferFeeId(transfer.id))));
  await scrollTo(row(expense.id));
  await takeScreenshot(binding, tester, '22a-book-day');
  await scrollTo(row(transfer.id));
  expect(
    find.descendant(
      of: row(transfer.id),
      matching: find.text(l10n.recordKindTransfer),
    ),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: row(transfer.id),
      matching: find.text(l10n.bookRowFee(signed(3300, AmountTone.expense))),
    ),
    findsOneWidget,
  );
  await scrollTo(row(income.id));
  expect(row(transferFeeId(transfer.id)), findsNothing);

  // 2. S12 of the expense.
  await scrollTo(row(expense.id));
  await _tap(tester, row(expense.id));
  await _pumpUntilFound(tester, find.byType(TransactionDetailView));
  expect(
    container.read(routerProvider).state.uri.path,
    AppRoutes.transactionDetail(AppDestination.book, expense.id),
  );
  expect(find.text(l10n.transactionDetailTitle), findsOneWidget);
  for (final label in [
    l10n.recordCategoryLabel,
    l10n.recordAccountLabel,
    l10n.recordDateLabel,
    l10n.recordNoteLabel,
    l10n.recordTags,
    l10n.transactionDetailCreatedBy,
  ]) {
    expect(find.text(label), findsOneWidget, reason: label);
  }
  expect(find.text('Ví E2E'), findsOneWidget);
  // On for the owner since Story 3.11; since Story 19.4 "Xoá" and "Sửa" are
  // in the bottom action bar and "Sao chép" stays in the top bar, with no
  // "Người sửa cuối" line. The keys did not change.
  for (final key in const [
    ValueKey('transaction-detail-edit'),
    ValueKey('transaction-detail-delete'),
  ]) {
    expect(find.byKey(key), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(BottomActionBar),
        matching: find.byKey(key),
      ),
      findsOneWidget,
    );
  }
  expect(
    find.descendant(
      of: find.byType(AppTopBar),
      matching: find.byKey(const ValueKey('transaction-detail-copy')),
    ),
    findsOneWidget,
  );
  expect(
    tester
        .widget<FilledButton>(
          find.byKey(const ValueKey('transaction-detail-edit')),
        )
        .onPressed,
    isNotNull,
  );
  expect(find.text('Người sửa cuối'), findsNothing);
  await takeScreenshot(binding, tester, '22b-transaction-detail');
  await takeScreenshot(binding, tester, 'calm_transaction_detail');
  // Story 11.1: "Sao chép Giao dịch" › "Lấy hôm nay" opens S11 filled with
  // the expense and not saved; closing it changes nothing.
  await _tap(tester, find.byKey(const ValueKey('transaction-detail-copy')));
  await _tap(tester, find.byKey(const ValueKey('transaction-copy-today')));
  await _pumpUntilFound(tester, find.text(l10n.recordCopyTitle));
  await takeScreenshot(binding, tester, '22b1-transaction-copy');
  await _tap(tester, find.byType(CloseButton));
  await _pumpUntilFound(tester, find.byType(TransactionDetailView));
  await _tap(tester, find.byType(BackButton));
  await _pumpUntilFound(tester, find.byType(BookBody));
  // Story 11.2: a long press starts the selection mode with the batch
  // action bar "Đã chọn 1"; ✕ leaves it.
  await scrollTo(row(expense.id));
  await tester.longPress(row(expense.id));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('batch-action-bar')));
  expect(find.text(l10n.bookSelectionCount(1)), findsOneWidget);
  await takeScreenshot(binding, tester, '22b2-batch-selection');
  await _tap(tester, find.byKey(const ValueKey('batch-exit')));
  expect(find.byKey(const ValueKey('batch-action-bar')), findsNothing);

  // S12 of the transfer: "Nguồn", "Đích" and its fee, no category.
  await scrollTo(row(transfer.id));
  await _tap(tester, row(transfer.id));
  await _pumpUntilFound(tester, find.byType(TransactionDetailView));
  for (final label in [l10n.recordFromLabel, l10n.recordToLabel]) {
    expect(find.text(label), findsOneWidget, reason: label);
  }
  expect(find.text(l10n.recordCategoryLabel), findsNothing);
  expect(find.text('Ví E2E'), findsOneWidget);
  expect(find.text('Techcombank'), findsOneWidget);
  expect(
    find.text(
      l10n.transactionDetailFee(
        formatMoney(const Money(3300, 'VND'), language),
        'Phí',
      ),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '22b2-transfer-detail');
  await _tap(tester, find.byType(BackButton));
  await _pumpUntilFound(tester, find.byType(BookBody));

  // 3. Home's recent transactions.
  container.read(routerProvider).go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  final recentHeading = find.text(l10n.homeRecentHeading);
  await _pumpUntilFound(tester, recentHeading);
  await tester.ensureVisible(recentHeading);
  await tester.pumpAndSettle();
  // Exactly the newest rows of the ledger, in order, the fee not one.
  final expected = [
    for (final entry in recentEntries(
      container.read(ledgerStoreProvider)!.current.snapshot,
    ))
      entry.transaction.id,
  ];
  expect(expected, isNotEmpty);
  final shown = find.byWidgetPredicate(
    (widget) =>
        widget is TransactionRow &&
        widget.key is ValueKey<String> &&
        (widget.key! as ValueKey<String>).value.startsWith('home-recent-'),
  );
  expect(shown, findsNWidgets(expected.length));
  final tops = [
    for (final id in expected)
      tester.getTopLeft(find.byKey(ValueKey('home-recent-$id'))).dy,
  ];
  for (var i = 1; i < tops.length; i++) {
    expect(tops[i], greaterThan(tops[i - 1]), reason: expected[i]);
  }
  expect(
    find.byKey(ValueKey('home-recent-${transferFeeId(transfer.id)}')),
    findsNothing,
  );
  // Story 4.15: the newest row comes first, "Số dư" comes after the rows;
  // on an expanded window Home has two columns, the balances on the right.
  expect(
    tester.getTopLeft(find.text(l10n.homeBalancesHeading)).dy,
    greaterThan(
      tester
          .getBottomLeft(find.byKey(ValueKey('home-recent-${expected.last}')))
          .dy,
    ),
  );
  await takeScreenshot(binding, tester, '22c-home-recent');
  final homeRatio = tester.view.devicePixelRatio;
  final homeSize = tester.view.physicalSize;
  tester.view.physicalSize = const Size(1280, 800) * homeRatio;
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('home-right-column')), findsOneWidget);
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('home-right-column')),
      matching: find.byType(HomeBalances),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '22c2-home-expanded');
  tester.view.physicalSize = homeSize;
  await tester.pumpAndSettle();
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('home-recent-see-all')),
  );
  await _tap(tester, find.byKey(const ValueKey('home-recent-see-all')));
  await _pumpUntilFound(tester, find.byType(BookBody));

  // 4. An expense from another device, through the server.
  final remoteId = newId();
  await _writeTransactionOnServer(
    householdId,
    id: remoteId,
    accountId: walletId,
    categoryId: foodId,
    amount: 12000,
    day: today,
  );
  await _expectWithinLiveSync(tester, row(remoteId), 'transaction');
  expect(
    find.descendant(of: row(remoteId), matching: find.byType(PendingSyncPill)),
    findsNothing,
  );
  expect(
    find.descendant(
      of: row(remoteId),
      matching: find.textContaining(_syncMemberName),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '22d-book-from-elsewhere');

  // 5. S14 on an expanded window: Tab into the table, Enter, Escape.
  final ratio = tester.view.devicePixelRatio;
  tester.view.physicalSize = const Size(1280, 800) * ratio;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpAndSettle();
  await _pumpUntilFound(tester, find.byType(BookTable));
  final tableFocus = Focus.of(
    tester.element(find.byKey(const ValueKey('book-table'))),
  );
  // Nothing has the focus yet after the resize (the "Xem tất cả" button it
  // was on is gone): the first Tab starts at the top of the page.
  if (FocusManager.instance.primaryFocus == FocusManager.instance.rootScope) {
    FocusScope.of(tester.element(find.byType(BookBody))).nextFocus();
    await tester.pumpAndSettle();
  }
  for (var i = 0; i < 100 && !tableFocus.hasPrimaryFocus; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
  }
  expect(tableFocus.hasPrimaryFocus, isTrue);
  await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
  await tester.pumpAndSettle();
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await _pumpUntilFound(tester, find.byType(TransactionDetailPanel));
  await takeScreenshot(binding, tester, '22e-book-table-panel');
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
  expect(find.byType(TransactionDetailPanel), findsNothing);
  expect(tableFocus.hasPrimaryFocus, isTrue);
  tester.view.resetPhysicalSize();
  await tester.pumpAndSettle();

  // Back to the hub.
  container.read(routerProvider).go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 3.11 on the expense of Story 3.8 (392.000 ₫): S12 → "Sửa" → S11
/// filled, the kind locked → 400.000 ₫ and a note → "Lưu" writes an update
/// by the owner; "Xoá" → confirm → the row leaves the book and the
/// document is soft-deleted; Hộ › Thùng rác lists it with 30 days left →
/// "Khôi phục" writes restore and it is back in the book. The transfer of
/// Story 3.9: its fee edited, then deleted ("Huỷ" first) and restored, the
/// fee with it each time. Then an expense from another device, deleted
/// there while its S12 is open: "Giao dịch này đã bị xoá" → "Mở Thùng rác"
/// lists it. Ends on the hub.
Future<void> _editDeleteRestore(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final uid = container.read(ledgerScopeProvider)!.uid;
  final language = AppLanguage.fromCode(l10n.localeName) ?? AppLanguage.vi;
  String plain(int minor) => formatMoney(Money(minor, 'VND'), language);
  final snapshot = container.read(ledgerStoreProvider)!.current.snapshot;
  final today = CalendarDay.localDateOf(DateTime.now());
  final expense = snapshot.transactions.singleWhere(
    (t) => t.deletedAt == null && t is Expense && t.amount.minor == 392000,
  ) as Expense;
  final walletId = snapshot.accounts
      .singleWhere((account) => account.name == 'Ví E2E')
      .id;
  Finder row(String id) => find.byKey(ValueKey('book-row-$id'));
  final bookList = find.descendant(
    of: find.byKey(const ValueKey('book-list')),
    matching: find.byType(Scrollable),
  );
  Future<void> showBookRow(String id) async {
    router.go(AppRoutes.book);
    await _pumpUntilFound(tester, find.byType(BookBody));
    await tester.scrollUntilVisible(row(id), 200, scrollable: bookList.first);
    await tester.pumpAndSettle();
  }

  Future<void> openBookRow(String id) async {
    await showBookRow(id);
    await _tap(tester, row(id));
    await _pumpUntilFound(tester, find.byType(TransactionDetailView));
  }

  // 1. S12 → "Sửa": S11 filled, the kind locked.
  await openBookRow(expense.id);
  // A snackbar of the step before covers the bottom bar until it goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  await _tap(tester, find.byKey(const ValueKey('transaction-detail-edit')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  expect(router.state.uri.path, AppRoutes.editTransaction(expense.id));
  expect(find.text(l10n.recordEditTitle), findsOneWidget);
  expect(find.text(l10n.recordEditKindLocked), findsOneWidget);
  expect(find.text(l10n.recordSaveAmount(plain(392000))), findsOneWidget);
  await takeScreenshot(binding, tester, '23a-edit-form');

  // 2. 400.000 and a note, "Lưu": an update by the owner.
  final backspace = find.byKey(const ValueKey('keypad-key-backspace'));
  await Scrollable.ensureVisible(tester.element(backspace), alignment: 0.5);
  await tester.pump();
  await tester.longPress(backspace);
  await tester.pumpAndSettle();
  for (final key in ['digit4', 'digit0', 'digit0', 'tripleZero']) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-$key')));
  }
  final note = find.byKey(const ValueKey('record-form-note'));
  await Scrollable.ensureVisible(tester.element(note), alignment: 0.5);
  await tester.pump();
  await _enterText(tester, note, 'Chợ sáng');
  expect(find.text(l10n.recordSaveAmount(plain(400000))), findsOneWidget);
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await _pumpUntilFound(tester, find.byType(TransactionDetailView));
  expect(
    find.text(
      formatSignedMoney(
        const Money(400000, 'VND'),
        AmountTone.expense,
        language,
      ),
    ),
    findsOneWidget,
  );
  expect(find.text('Chợ sáng'), findsOneWidget);
  final edited = await _readTransactionWhere(
    householdId,
    (doc) =>
        doc['id']?['stringValue'] == expense.id &&
        doc['write_op']?['stringValue'] == 'update',
  );
  expect(edited['amount']!['integerValue'], '400000');
  expect(edited['note']!['stringValue'], 'Chợ sáng');
  expect(edited['updated_by']!['stringValue'], uid);
  expect(edited['created_by']!['stringValue'], expense.createdBy);
  expect(edited['kind']!['stringValue'], 'expense');
  await takeScreenshot(binding, tester, '23b-edited-detail');

  // 2b. Story 20.3: back in the book the row shows the new note and amount,
  // and S12 opens again from it.
  await _tap(tester, find.byType(BackButton));
  await _pumpUntilFound(tester, find.byType(BookBody));
  await tester.scrollUntilVisible(
    row(expense.id),
    200,
    scrollable: bookList.first,
  );
  await tester.pumpAndSettle();
  expect(
    find.descendant(of: row(expense.id), matching: find.text('Chợ sáng')),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: row(expense.id),
      matching: find.text(
        formatSignedMoney(
          const Money(400000, 'VND'),
          AmountTone.expense,
          language,
        ),
      ),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, 'book_after_edit_perf');
  // The "saved" snackbar of the edit may cover the row until it goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  await _tap(tester, row(expense.id));
  await _pumpUntilFound(tester, find.byType(TransactionDetailView));

  // 3. "Xoá" → confirm: the row leaves the book, the document is deleted.
  // The "saved" snackbar covers the delete button until it goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  await _tap(tester, find.byKey(const ValueKey('transaction-detail-delete')));
  await _pumpUntilFound(tester, find.text(l10n.transactionDeleteTitle));
  await takeScreenshot(binding, tester, '23c-delete-confirm');
  await _tap(tester, find.byKey(const ValueKey('transaction-delete-confirm')));
  await _pumpUntilFound(tester, find.byType(BookBody));
  expect(
    find.byKey(const ValueKey('transaction-deleted-snackbar')),
    findsOneWidget,
  );
  expect(row(expense.id), findsNothing);
  await _readTransactionWhere(
    householdId,
    (doc) =>
        doc['id']?['stringValue'] == expense.id &&
        doc['write_op']?['stringValue'] == 'delete' &&
        doc['deleted_at']?['timestampValue'] != null,
  );

  // 4. Hộ › Thùng rác: 30 days left; "Khôi phục" brings it back.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HouseholdHub));
  await _tap(tester, find.text(l10n.navTrash));
  await _pumpUntilFound(tester, find.byType(TrashBody));
  final trashRow = find.byKey(ValueKey('trash-row-${expense.id}'));
  await _pumpUntilFound(tester, trashRow);
  expect(
    find.descendant(of: trashRow, matching: find.text(l10n.trashDaysLeft(30))),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '23d-trash');
  await _tap(tester, find.byKey(ValueKey('trash-restore-${expense.id}')));
  expect(trashRow, findsNothing);
  expect(find.byKey(const ValueKey('trash-restored-snackbar')), findsOneWidget);
  await _readTransactionWhere(
    householdId,
    (doc) =>
        doc['id']?['stringValue'] == expense.id &&
        doc['write_op']?['stringValue'] == 'restore' &&
        doc['deleted_at']?['timestampValue'] == null,
  );
  await showBookRow(expense.id);
  expect(row(expense.id), findsOneWidget);

  // 4b. The transfer of Story 3.9 and its fee: "Sửa" changes the fee to
  // 5.500; "Xoá" says the fee goes with it, "Huỷ" keeps both, confirmed
  // both are deleted; "Khôi phục" in the trash brings both back.
  // The flow has other transfers too (Story 6.3, [_funds]).
  final transfer = snapshot.transactions.singleWhere(
    (t) => t.deletedAt == null && t is Transfer && t.amount.minor == 2000000,
  );
  final feeId = transferFeeId(transfer.id);
  await openBookRow(transfer.id);
  // A snackbar of the step before covers the bottom bar until it goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  await _tap(tester, find.byKey(const ValueKey('transaction-detail-edit')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  expect(find.text(l10n.recordEditTitle), findsOneWidget);
  final hideKeypad = find.byKey(const ValueKey('record-form-hide-keypad'));
  if (hideKeypad.evaluate().isNotEmpty) await _tap(tester, hideKeypad);
  final feeAmount = find.byKey(const ValueKey('record-form-fee-amount'));
  await _pumpUntilFound(tester, feeAmount);
  await Scrollable.ensureVisible(tester.element(feeAmount), alignment: 0.5);
  await tester.pumpAndSettle();
  await _enterText(tester, feeAmount, '5500');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '23b2-edit-transfer-fee');
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await _pumpUntilFound(tester, find.byType(TransactionDetailView));
  await _pumpUntilFound(
    tester,
    find.text(l10n.transactionDetailFee(plain(5500), 'Phí')),
  );
  final feeEdited = await _readTransactionWhere(
    householdId,
    (doc) =>
        doc['id']?['stringValue'] == feeId &&
        doc['amount']?['integerValue'] == '5500',
  );
  expect(feeEdited['write_op']!['stringValue'], 'update');
  expect(feeEdited['fee_of']!['stringValue'], transfer.id);

  // The "saved" snackbar covers the delete button until it goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  await _tap(tester, find.byKey(const ValueKey('transaction-detail-delete')));
  await _pumpUntilFound(tester, find.text(l10n.transactionDeleteBodyWithFee));
  await takeScreenshot(binding, tester, '23c2-delete-transfer-confirm');
  await _tap(tester, find.byKey(const ValueKey('transaction-delete-cancel')));
  expect(find.text(l10n.transactionDeleteBodyWithFee), findsNothing);
  expect(find.byType(TransactionDetailView), findsOneWidget);
  await _tap(tester, find.byKey(const ValueKey('transaction-detail-delete')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('transaction-delete-confirm')),
  );
  await _tap(tester, find.byKey(const ValueKey('transaction-delete-confirm')));
  await _pumpUntilFound(tester, find.byType(BookBody));
  expect(row(transfer.id), findsNothing);
  for (final id in [transfer.id, feeId]) {
    await _readTransactionWhere(
      householdId,
      (doc) =>
          doc['id']?['stringValue'] == id &&
          doc['write_op']?['stringValue'] == 'delete' &&
          doc['deleted_at']?['timestampValue'] != null,
    );
  }

  router.go(AppRoutes.trash);
  await _pumpUntilFound(tester, find.byType(TrashBody));
  final transferTrashRow = find.byKey(ValueKey('trash-row-${transfer.id}'));
  await _pumpUntilFound(tester, transferTrashRow);
  expect(find.byKey(ValueKey('trash-row-$feeId')), findsNothing);
  await _tap(tester, find.byKey(ValueKey('trash-restore-${transfer.id}')));
  expect(transferTrashRow, findsNothing);
  for (final id in [transfer.id, feeId]) {
    await _readTransactionWhere(
      householdId,
      (doc) =>
          doc['id']?['stringValue'] == id &&
          doc['write_op']?['stringValue'] == 'restore' &&
          doc['deleted_at']?['timestampValue'] == null,
    );
  }
  await showBookRow(transfer.id);
  expect(
    find.descendant(
      of: row(transfer.id),
      matching: find.text(
        l10n.bookRowFee(
          formatSignedMoney(
            const Money(5500, 'VND'),
            AmountTone.expense,
            language,
          ),
        ),
      ),
    ),
    findsOneWidget,
  );

  // 5. Deleted on another device while its S12 is open. The snackbar of
  // the restore goes first: the live sync check wants none.
  tester
      .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
      .clearSnackBars();
  await tester.pumpAndSettle();
  final remoteId = newId();
  await _writeTransactionOnServer(
    householdId,
    id: remoteId,
    accountId: walletId,
    categoryId: expense.categoryId,
    amount: 21000,
    day: today,
  );
  await _expectWithinLiveSync(tester, row(remoteId), 'transaction');
  await openBookRow(remoteId);
  await _softDeleteTransactionOnServer(householdId, remoteId);
  await _pumpUntilFound(tester, find.text(l10n.transactionDeleted));
  expect(find.text(l10n.transactionDeletedBody(30)), findsOneWidget);
  await takeScreenshot(binding, tester, '23e-deleted-elsewhere');
  await _tap(
    tester,
    find.byKey(const ValueKey('transaction-detail-open-trash')),
  );
  await _pumpUntilFound(tester, find.byType(TrashBody));
  await _pumpUntilFound(tester, find.byKey(ValueKey('trash-row-$remoteId')));
  expect(router.state.uri.path, AppRoutes.trash);

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 3.12: the edit history in S12, then an edit made offline that a
/// later edit of another device beats: the row and Home say so, a snackbar
/// tells once, the server keeps the losing version as `rejected_version`,
/// the review screen opens S12 at its history, and once seen Home has
/// nothing left to review. Then an offline edit of a transaction another
/// device deletes: refused as deleted, and dropped from the review screen.
/// It starts and ends on the hub.
Future<void> _editHistoryAndConflict(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
  required _KeptFiles kept,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final language = AppLanguage.fromCode(l10n.localeName) ?? AppLanguage.vi;
  String plain(int minor) => formatMoney(Money(minor, 'VND'), language);
  final store = container.read(ledgerStoreProvider)!;
  // The expense Story 3.11 edited online (392.000 → 400.000), then deleted
  // and restored.
  final expense = store.current.snapshot.transactions.singleWhere(
    (t) => t.deletedAt == null && t is Expense && t.amount.minor == 400000,
  );
  Finder row(String id) => find.byKey(ValueKey('book-row-$id'));
  final history = find.byKey(const ValueKey('edit-history'));
  Future<void> showHistory() async {
    await _pumpUntilFound(tester, find.byType(TransactionDetailView));
    await _pumpUntilFound(tester, history);
    await Scrollable.ensureVisible(tester.element(history));
    await tester.pumpAndSettle();
  }

  // 1. S12 "Lịch sử sửa": the online edit, amount before → after.
  router.go(AppRoutes.transactionDetail(AppDestination.book, expense.id));
  await showHistory();
  expect(find.text(l10n.editHistoryTitle), findsOneWidget);
  expect(
    find.text(
      l10n.editHistoryChange(
        l10n.editHistoryAmount,
        plain(392000),
        plain(400000),
      ),
    ),
    findsOneWidget,
  );
  expect(
    find.textContaining(RegExp('^${RegExp.escape(l10n.editHistoryCreate)} · ')),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '24a-edit-history');

  // 2. Offline, the user edits it; meanwhile another device saves a later
  // edit of it. Online again, the server refuses the older edit.
  router.go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  await FirebaseFirestore.instance.disableNetwork();
  final stored = store.current.snapshot.transaction(expense.id)!;
  final written = await container.read(ledgerWriterProvider)!.write([
    LedgerOperation(
      TransactionChange.update(
        before: stored,
        after: stored.copyWith(note: 'Bản của tôi'),
      ),
    ),
  ]);
  final batch = switch (written) {
    Ok(:final value) => value.single,
    Err(:final error) => fail('$error'),
  };
  await _editTransactionOnServer(
    householdId,
    expense.id,
    note: 'Bản của máy khác',
    editedAt: batch.editedAt.add(const Duration(seconds: 30)),
  );
  await FirebaseFirestore.instance.enableNetwork();

  // One snackbar tells it, the row says it, Home counts it.
  await _pumpUntil(
    tester,
    () => container.read(syncReviewProvider).lostIds.contains(expense.id),
    timeout: const Duration(seconds: 60),
  );
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('sync-issue-snackbar')),
  );
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('sync-issue-snackbar')),
      matching: find.text(l10n.syncLostEdit),
    ),
    findsOneWidget,
  );
  final bookList = find.descendant(
    of: find.byKey(const ValueKey('book-list')),
    matching: find.byType(Scrollable),
  );
  await tester.scrollUntilVisible(
    row(expense.id),
    200,
    scrollable: bookList.first,
  );
  await tester.pumpAndSettle();
  expect(
    find.descendant(
      of: row(expense.id),
      matching: find.text(l10n.syncLostEdit),
    ),
    findsOneWidget,
  );
  // The server keeps the losing version in the edit history.
  final versionId = companionId(expense.id, 'rejected:${batch.writeId}');
  await _pumpUntil(
    tester,
    () => store.current.snapshot.history.any(
      (entry) => entry.id == versionId && entry.rejectedVersion,
    ),
    timeout: const Duration(seconds: 60),
  );
  final versions = await _readLedgerDocs(householdId, 'history', 0);
  final version = versions.singleWhere(
    (doc) => doc['id']?['stringValue'] == versionId,
  );
  expect(version['rejected_version']?['booleanValue'], isTrue);
  expect(version['transaction_id']?['stringValue'], expense.id);
  tester
      .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
      .clearSnackBars();
  router.go(AppRoutes.home);
  final reviewRow = find.byKey(const ValueKey('home-sync-review'));
  await _pumpUntilFound(tester, reviewRow);
  expect(
    find.descendant(
      of: reviewRow,
      matching: find.text(l10n.syncReviewCount(1)),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '24b-not-kept');

  // 3. The review screen, then "Xem Lịch sử sửa": S12 with the version that
  // was not kept.
  await _tap(tester, reviewRow);
  await _pumpUntilFound(tester, find.byType(SyncReviewBody));
  final card = find.byKey(ValueKey('sync-review-rejected-${batch.writeId}'));
  await _pumpUntilFound(tester, card);
  expect(
    find.descendant(
      of: card,
      matching: find.text(l10n.syncReasonOlderEditTitle),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '24c-review');

  // Story 5.1: "Xuất ra file" keeps the change in a workbook of one sheet,
  // the row of the expense with the note of this device.
  final sharesBefore = kept.shares.length;
  await _tap(
    tester,
    find.byKey(ValueKey('sync-review-export-${batch.writeId}')),
  );
  await _pumpUntil(tester, () => kept.shares.length > sharesBefore);
  final unsynced = kept.shares.last.single;
  expect(unsynced.name, startsWith('ourmoney-unsynced-'));
  expect(unsynced.name, endsWith('.xlsx'));
  expect(unsynced.mimeType, xlsxMimeType);
  final unsyncedBook = ZipDecoder().decodeBytes(unsynced.bytes);
  expect(unsyncedBook.findFile('xl/worksheets/sheet2.xml'), isNull);
  final unsyncedRows = utf8.decode(
    unsyncedBook.findFile('xl/worksheets/sheet1.xml')!.content,
  );
  expect(unsyncedRows, contains(expense.id));
  expect(unsyncedRows, contains('Bản của tôi'));
  expect(find.byKey(const ValueKey('export-failed-snackbar')), findsNothing);
  await _tap(
    tester,
    find.byKey(ValueKey('sync-review-history-${batch.writeId}')),
  );
  await showHistory();
  final notKept = find.textContaining(
    RegExp('^${RegExp.escape(l10n.editHistoryRejected)} · '),
  );
  await _pumpUntilFound(tester, notKept);
  await Scrollable.ensureVisible(tester.element(notKept), alignment: 0.5);
  await tester.pumpAndSettle();
  expect(
    find.text(
      l10n.editHistoryChange(l10n.recordNoteLabel, 'Chợ sáng', 'Bản của tôi'),
    ),
    findsOneWidget,
  );
  expect(find.text(l10n.editHistoryNotKept), findsWidgets);
  await takeScreenshot(binding, tester, '24d-history-not-kept');

  // 4. Seen: nothing left to review on Home, the row says nothing more.
  router.go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _pumpUntil(tester, () => reviewRow.evaluate().isEmpty);
  final outbox = container.read(syncIssuesRepositoryProvider) as LedgerOutbox;
  expect(outbox.currentIssues.rejected, isEmpty);

  // 5. An expense of another device, edited here offline while that device
  // deletes it: the review card says it was deleted, with no history to
  // open; "Bỏ" asks first, then drops the change, and Home has nothing
  // left to review.
  final goneId = newId();
  await _writeTransactionOnServer(
    householdId,
    id: goneId,
    accountId: store.current.snapshot.accounts
        .singleWhere((account) => account.name == 'Ví E2E')
        .id,
    categoryId: (expense as Expense).categoryId,
    amount: 31000,
    day: CalendarDay.localDateOf(DateTime.now()),
  );
  await _pumpUntil(
    tester,
    () => store.current.snapshot.transaction(goneId) != null,
  );
  await FirebaseFirestore.instance.disableNetwork();
  final gone = store.current.snapshot.transaction(goneId)!;
  final refused = await container.read(ledgerWriterProvider)!.write([
    LedgerOperation(
      TransactionChange.update(
        before: gone,
        after: gone.copyWith(note: 'Sửa khi offline'),
      ),
    ),
  ]);
  final refusedBatch = switch (refused) {
    Ok(:final value) => value.single,
    Err(:final error) => fail('$error'),
  };
  await _softDeleteTransactionOnServer(householdId, goneId);
  await FirebaseFirestore.instance.enableNetwork();
  await _pumpUntil(
    tester,
    () => outbox.currentIssues.rejected.any(
      (change) => change.writeId == refusedBatch.writeId,
    ),
    timeout: const Duration(seconds: 60),
  );
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('sync-issue-snackbar')),
  );
  tester
      .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
      .clearSnackBars();
  await tester.pumpAndSettle();
  await _pumpUntilFound(tester, reviewRow);
  await _tap(tester, reviewRow);
  await _pumpUntilFound(tester, find.byType(SyncReviewBody));
  final goneCard = find.byKey(
    ValueKey('sync-review-rejected-${refusedBatch.writeId}'),
  );
  await _pumpUntilFound(tester, goneCard);
  expect(
    find.descendant(
      of: goneCard,
      matching: find.text(l10n.syncReasonDeletedTitle),
    ),
    findsOneWidget,
  );
  expect(
    find.byKey(ValueKey('sync-review-history-${refusedBatch.writeId}')),
    findsNothing,
  );
  await takeScreenshot(binding, tester, '24e-review-deleted');
  await _tap(
    tester,
    find.byKey(ValueKey('sync-review-drop-${refusedBatch.writeId}')),
  );
  await _pumpUntilFound(tester, find.text(l10n.syncReviewDropTitle));
  await _tap(tester, find.byKey(const ValueKey('sync-review-drop-confirm')));
  await _pumpUntil(tester, () => goneCard.evaluate().isEmpty);
  expect(outbox.currentIssues.rejected, isEmpty);
  router.go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _pumpUntil(tester, () => reviewRow.evaluate().isEmpty);

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 3.15, from the hub: the background task gathered the note "Mẫu
/// E2E" of the expense recorded from the template (Story 3.14) into
/// `users/{uid}/note_suggestions` on the server, with this household's
/// `household_id`. On Home, "+" opens S11; "Mẫu" typed in the note field
/// shows the row "Mẫu E2E" under it (`27a`); a tap puts it in the field and
/// closes the list (`27b`); ✕ and "Bỏ" go back to Home. Ends on the hub.
Future<void> _noteSuggestions(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final uid = FirebaseAuth.instance.currentUser!.uid;
  const note = 'Mẫu E2E';

  // 1. The server has the suggestion, written by this device in the
  // background, with exactly its four fields.
  final stored = await _readNoteSuggestionWhere(
    uid,
    (doc) =>
        doc['text']?['stringValue'] == note &&
        doc['household_id']?['stringValue'] == householdId,
  );
  expect(
    stored.keys,
    unorderedEquals(['id', 'household_id', 'text', 'last_used_at']),
  );
  expect(stored['last_used_at']?.containsKey('timestampValue'), isTrue);

  // 2. S11 for an expense: "Mẫu" in the note field shows the suggestion.
  router.go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _tap(tester, find.byKey(const ValueKey('fab-record')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  final field = find.byKey(const ValueKey('record-form-note'));
  await Scrollable.ensureVisible(tester.element(field), alignment: 0.3);
  await tester.pumpAndSettle();
  await _enterText(tester, field, 'Mẫu');
  final list = find.byKey(const ValueKey('record-note-suggestions'));
  final row = find.descendant(of: list, matching: find.text(note));
  // The system keyboard slides in meanwhile; the list scrolls back above
  // it and the Save bar.
  await _pumpUntilFound(tester, row.hitTestable());
  await takeScreenshot(binding, tester, '27a-note-suggestions');

  // 3. A tap fills the note and closes the list.
  await _tap(tester, row);
  expect(tester.widget<TextField>(field).controller!.text, note);
  expect(list, findsNothing);
  await takeScreenshot(binding, tester, '27b-note-filled');

  // 4. ✕ and "Bỏ": back to Home, nothing recorded; then the hub.
  await _tap(tester, find.byType(CloseButton));
  await _pumpUntilFound(tester, find.text(l10n.recordDiscardTitle));
  await _tap(tester, find.text(l10n.discardChangesDiscard));
  await _pumpUntilFound(tester, find.byType(HomeBody));
  expect(find.byType(RecordFormScreen), findsNothing);
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 4.1: hub › "Cài đặt Hộ" (S23) › "Ngày bắt đầu Kỳ": day 25 from the
/// sheet, "Huỷ" in the dialog keeps day [_periodStartDay] on S23 and on the
/// server; again, the dialog saying reports will be worked out again,
/// "Đổi"; the server's `settings/period` has `start_day: 25`, and Home's
/// Period card runs from day 25 at once. Back on S23, "Ngày đầu tuần" ›
/// Sunday, so the server has `week_start_day: 7`; then the period goes back
/// to day [_periodStartDay] and the weeks to Monday for the steps after.
/// Ends on the hub.
Future<void> _periodSettings(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final periodPath =
      '$householdsCollection/$householdId/'
      '$settingsCollection/$periodSettingsId';
  final periodRow = find.byKey(
    const ValueKey('household-settings-period-start'),
  );
  final weekRow = find.byKey(const ValueKey('household-settings-week-start'));
  final periodValue = find.byKey(
    const ValueKey('household-settings-period-start-value'),
  );
  final weekValue = find.byKey(
    const ValueKey('household-settings-week-start-value'),
  );
  final dialog = find.byKey(householdSettingsConfirmKey);
  String textOf(Finder finder) => tester.widget<Text>(finder).data!;

  /// Waits until the server's `settings/period` has [field] == [value].
  Future<Map<String, Map<String, Object?>>> serverPeriodWith(
    String field,
    int value,
  ) async {
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (true) {
      final fields = await _readDocument(periodPath);
      if (fields[field]?['integerValue'] == '$value' ||
          DateTime.now().isAfter(deadline)) {
        return fields;
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  /// Opens the sheet of [row], chooses [value] and confirms with "Đổi".
  Future<void> change(
    Finder row,
    int value, {
    String? sheetShot,
    String? dialogShot,
  }) async {
    await _tap(tester, row);
    await _pumpUntilFound(
      tester,
      find.byKey(householdSettingsChoiceKey(value)),
    );
    if (sheetShot != null) await takeScreenshot(binding, tester, sheetShot);
    await _tap(tester, find.byKey(householdSettingsChoiceKey(value)));
    await _pumpUntilFound(tester, dialog);
    if (dialogShot != null) await takeScreenshot(binding, tester, dialogShot);
    await _tap(tester, find.text(l10n.householdSettingsChange));
    expect(dialog, findsNothing);
  }

  // 1. S23 from the hub: the period from day 5, weeks from Monday.
  await _tap(
    tester,
    find.descendant(
      of: find.byType(HubLinkRow),
      matching: find.text(l10n.navHouseholdSettings),
    ),
  );
  await _pumpUntilFound(tester, find.byType(HouseholdSettingsBody));
  expect(textOf(periodValue), l10n.createHouseholdPeriodDay(_periodStartDay));
  expect(textOf(weekValue), l10n.bookWeekday('${DateTime.monday}'));
  await takeScreenshot(binding, tester, '29a-household-settings-period');

  // 2. Day 25, then "Huỷ" in the dialog: nothing written, still day 5.
  await _tap(tester, periodRow);
  await _pumpUntilFound(tester, find.byKey(householdSettingsChoiceKey(25)));
  await _tap(tester, find.byKey(householdSettingsChoiceKey(25)));
  await _pumpUntilFound(tester, dialog);
  await _tap(
    tester,
    find.descendant(of: dialog, matching: find.text(l10n.commonCancel)),
  );
  expect(dialog, findsNothing);
  expect(textOf(periodValue), l10n.createHouseholdPeriodDay(_periodStartDay));
  final kept = await _readDocument(periodPath);
  expect(kept['start_day']!['integerValue'], '$_periodStartDay');

  // 3. Day 25, confirmed: S23 shows it at once, then the server has it.
  await change(
    periodRow,
    25,
    sheetShot: '29b-period-start-sheet',
    dialogShot: '29c-period-start-confirm',
  );
  await _pumpUntil(
    tester,
    () => textOf(periodValue) == l10n.createHouseholdPeriodDay(25),
  );
  final changed = await serverPeriodWith('start_day', 25);
  expect(changed['start_day']!['integerValue'], '25');
  expect(changed['server_updated_at']!['timestampValue'], isA<String>());

  // 4. Home: the Period card runs from day 25 now.
  router.go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(PeriodCard));
  final language = container.read(appLanguageProvider);
  final period = currentPeriod(
    startDay: 25,
    today: container.read(appClockProvider)(),
  );
  String day(DateTime date) =>
      formatDay(date.year, date.month, date.day, language);
  await _pumpUntilFound(
    tester,
    find.descendant(
      of: find.byType(PeriodCard),
      matching: find.text(
        l10n.homePeriodEyebrow(
          l10n.homePeriodRange(day(period.start), day(period.end)),
          period.dayNumber,
          period.dayCount,
        ),
      ),
    ),
  );
  await takeScreenshot(binding, tester, '29d-home-period-from-25');

  // 5. Weeks from Sunday: S23 and the server.
  router.go(AppRoutes.householdSettings);
  await _pumpUntilFound(tester, find.byType(HouseholdSettingsBody));
  await change(weekRow, DateTime.sunday);
  await _pumpUntil(
    tester,
    () => textOf(weekValue) == l10n.bookWeekday('${DateTime.sunday}'),
  );
  final week = await serverPeriodWith('week_start_day', DateTime.sunday);
  expect(week['week_start_day']!['integerValue'], '7');
  expect(week['start_day']!['integerValue'], '25');
  await takeScreenshot(binding, tester, '29e-household-settings-week');

  // 6. The period back to day 5 and the weeks to Monday for the steps
  // after.
  await change(periodRow, _periodStartDay);
  await _pumpUntil(
    tester,
    () => textOf(periodValue) == l10n.createHouseholdPeriodDay(_periodStartDay),
  );
  final restored = await serverPeriodWith('start_day', _periodStartDay);
  expect(restored['start_day']!['integerValue'], '$_periodStartDay');
  await change(weekRow, DateTime.monday);
  await _pumpUntil(
    tester,
    () => textOf(weekValue) == l10n.bookWeekday('${DateTime.monday}'),
  );
  final monday = await serverPeriodWith('week_start_day', DateTime.monday);
  expect(monday['week_start_day']!['integerValue'], '${DateTime.monday}');

  // 7. Story 7.8: add the secondary currency USD at a typed rate. Nothing
  // is written until "Lưu"; then S23 shows the rate and the server has it as
  // a decimal string.
  await _tap(
    tester,
    find.byKey(const ValueKey('household-settings-currency-add')),
  );
  await _pumpUntilFound(tester, find.byKey(currencyRatesDialogKey));
  await _enterText(tester, find.byKey(currencyRateFieldKey('USD')), '25000,50');
  await tester.pump();
  await takeScreenshot(binding, tester, '29f-currency-rate-dialog');
  await _tap(tester, find.byKey(currencyRatesSaveKey));
  await _pumpUntilFound(tester, find.byKey(currencyRateValueKey('USD')));
  expect(
    textOf(find.byKey(currencyRateValueKey('USD'))),
    l10n.householdSettingsRateValue('USD', '25000.5', '₫'),
  );
  final usdPath =
      '$householdsCollection/$householdId/$currenciesCollection/USD';
  final usd = await _readFieldsWhere(
    usdPath,
    (fields) => fields['fx_to_main']?['stringValue'] == '25000.5',
  );
  expect(usd?['fx_to_main']?['stringValue'], '25000.5');
  await takeScreenshot(binding, tester, '29g-household-currencies');

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HouseholdHub));
}

/// Story 16.2: a gold account from S54 to the detail of S52.
///
/// 1. S23 › "Thêm Loại vàng" opens S54; "SJC miếng", chỉ, 8.520.000 ₫ per
///    chỉ; saving goes back to S23, whose gold group lists it.
/// 2. S24 › "Tạo Tài khoản" › type Vàng › the gold type › 10 chỉ opening
///    quantity; S24 shows the gold row with the quantity and its value.
/// 3. S52 shows the quantity, the value, the other units and the price; the
///    menu has "Mua vàng" and "Bán vàng".
///
/// It ends on the hub.
Future<void> _goldAccountFlow(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider)
    ..go(AppRoutes.householdSettings);

  // 1. The gold type, from S23.
  await _pumpUntilFound(tester, find.byType(HouseholdSettingsBody));
  await _tap(tester, find.byKey(const ValueKey('household-settings-gold-add')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('gold-type-name')));
  await _enterText(
    tester,
    find.byKey(const ValueKey('gold-type-name')),
    'SJC miếng',
  );
  await _enterText(
    tester,
    find.byKey(const ValueKey('gold-type-price')),
    '8520000',
  );
  await takeScreenshot(binding, tester, '16a-gold-type-editor');
  await _tap(tester, find.byKey(const ValueKey('gold-type-save')));
  await _pumpUntilFound(tester, find.text('SJC miếng'));

  // 2. The gold account, from S24.
  router.go(AppRoutes.accounts);
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('money-accounts-create')),
  );
  await _tap(tester, find.byKey(const ValueKey('money-accounts-create')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('account-form-type')),
  );
  await _tap(tester, find.byKey(const ValueKey('account-form-type')));
  await _tap(tester, find.text(l10n.accountTypeGold).last);
  await _enterText(
    tester,
    find.byKey(const ValueKey('account-form-name')),
    'Vàng nhà',
  );
  await _tap(tester, find.byKey(const ValueKey('account-form-gold-type')));
  await _tap(tester, find.text('SJC miếng').last);
  await _enterText(
    tester,
    find.byKey(const ValueKey('account-form-balance')),
    '10',
  );
  await takeScreenshot(binding, tester, '16b-gold-account-form');
  await _tap(tester, find.byKey(const ValueKey('account-form-save')));
  await _pumpUntilFound(tester, find.text('Vàng nhà'));
  final gold = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .accounts
      .singleWhere((account) => account.type == AccountType.gold);
  expect(isGoldCode(gold.currency), isTrue);
  expect(gold.initialBalance.minor, 1000);
  expect(find.byKey(ValueKey('gold-quantity-${gold.id}')), findsOneWidget);
  expect(find.byKey(ValueKey('gold-value-${gold.id}')), findsOneWidget);
  await takeScreenshot(binding, tester, '16c-gold-accounts');

  // 3. S52.
  router.go(AppRoutes.accountDetail(AppDestination.accounts, gold.id));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('gold-detail-value')),
  );
  expect(find.byKey(const ValueKey('gold-detail-units')), findsOneWidget);
  expect(find.byKey(const ValueKey('gold-price-freshness')), findsOneWidget);
  await _tap(tester, find.byKey(const ValueKey('account-detail-menu')));
  expect(find.text(l10n.goldDetailBuy), findsOneWidget);
  expect(find.text(l10n.goldDetailSell), findsOneWidget);
  await takeScreenshot(binding, tester, '16d-gold-detail-menu');
  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HouseholdHub));
}

/// Story 16.4: a market price from the server is a suggestion; the owner
/// applies it from the S24 strip and S53, and auto-apply follows a newer
/// snapshot without writing `currencies`.
///
/// 1. The gold type follows the price key `sjc` (set over REST, as the
///    editor of a later story will) and the server writes
///    `market_prices/latest` with the Emulator REST API.
/// 2. S24 shows the strip; "Xem" opens S53 with both rows; "Áp dụng 2 giá"
///    writes `rate_source: market` on the gold type and USD.
/// 3. S52 values 10 chỉ at the new price.
/// 4. Auto-apply on (S23 › "Cập nhật giá"), a newer snapshot written over
///    REST: S52 follows it while the gold type document keeps the applied
///    price.
///
/// It ends on the hub. The Writer chip "Dùng giá thị trường" is covered by
/// the widget tests.
Future<void> _marketPricesFlow(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final rest = FirestoreRest(_emulator.emulatorHost!);
  final householdId = container.read(currentHouseholdIdProvider).value!;
  final gold = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .accounts
      .singleWhere((account) => account.type == AccountType.gold);
  final goldPath =
      '$householdsCollection/$householdId/$currenciesCollection/'
      '${gold.currency}';

  Future<void> writeSnapshot(String buy, String usd) async {
    final now = DateTime.now().toUtc();
    await rest.set('market_prices/latest', {
      'schema_version': 1,
      'updated_at': now,
      'gold': {
        'sjc': {
          'label_vi': 'SJC',
          'label_en': 'SJC',
          'buy': buy,
          'sell': buy,
          'source': 'sjc',
          'fetched_at': now,
        },
      },
      'fx': {
        'USD': {
          'vnd_per_unit': usd,
          'source': 'vietcombank',
          'fetched_at': now,
        },
      },
    });
  }

  // 1. The gold type follows a price, and the server has prices.
  await rest.merge(goldPath, {'price_key': 'sjc'});
  await writeSnapshot('8600000', '25400');

  // 2. S24 strip, S53, Apply.
  router.go(AppRoutes.accounts);
  await _pumpUntilFound(tester, find.byKey(priceStripKey));
  await takeScreenshot(binding, tester, '16e-price-strip');
  await _tap(tester, find.byKey(priceStripViewKey));
  await _pumpUntilFound(tester, find.byKey(priceUpdateSheetKey));
  expect(find.byKey(priceUpdateRowKey('USD')), findsOneWidget);
  expect(find.byKey(priceUpdateRowKey(gold.currency)), findsOneWidget);
  await takeScreenshot(binding, tester, '16f-price-update-sheet');
  await _tap(tester, find.byKey(priceUpdateApplyKey));
  await _pumpUntilFound(tester, find.text(l10n.priceApplied(2)));
  final applied = await _readFieldsWhere(
    goldPath,
    (fields) => fields['rate_source']?['stringValue'] == 'market',
  );
  expect(applied?['fx_to_main']?['stringValue'], '8600000');
  expect(applied?['rate_source_at'], isNotNull);
  final usd = await _readFieldsWhere(
    '$householdsCollection/$householdId/$currenciesCollection/USD',
    (fields) => fields['rate_source']?['stringValue'] == 'market',
  );
  expect(usd?['fx_to_main']?['stringValue'], '25400');

  // 3. S52 values 10 chỉ at 8.600.000.
  router.go(AppRoutes.accountDetail(AppDestination.accounts, gold.id));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('gold-detail-value')),
  );
  expect(find.textContaining('86.000.000'), findsWidgets);
  await takeScreenshot(binding, tester, '16g-gold-detail-market');

  // 4. Auto-apply on; a newer snapshot moves the value, not the document.
  router.go(AppRoutes.householdSettings);
  await _pumpUntilFound(tester, find.byType(HouseholdSettingsBody));
  await _tap(
    tester,
    find.byKey(const ValueKey('household-settings-prices-update')),
  );
  await _pumpUntilFound(tester, find.byKey(priceUpdateAutoApplyKey));
  await _tap(tester, find.byKey(priceUpdateAutoApplyKey));
  await _pumpUntil(
    tester,
    () => container.read(autoApplyMarketPricesProvider).value ?? false,
  );
  // Close S53 and wait until it is gone before the next route change.
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await _pumpUntil(
    tester,
    () => find.byKey(priceUpdateSheetKey).evaluate().isEmpty,
  );
  await tester.pumpAndSettle();
  await Future<void>.delayed(const Duration(seconds: 1));
  await writeSnapshot('8700000', '25500');
  router.go(AppRoutes.accountDetail(AppDestination.accounts, gold.id));
  await _pumpUntil(
    tester,
    () => find.textContaining('87.000.000').evaluate().isNotEmpty,
  );
  await takeScreenshot(binding, tester, '16h-gold-detail-auto-apply');
  final kept = await rest.get(goldPath);
  expect(kept?['fx_to_main'], '8600000');
  await tester.pumpAndSettle();

  // Back to the hub, then auto-apply off again: the rate change does not
  // rebuild a detail page that is leaving.
  router.go(AppRoutes.household);
  await tester.pump();
  await _pumpUntilFound(tester, find.byType(HouseholdHub));
  await container
      .read(currencyRatesRepositoryProvider)
      .setAutoApply(householdId, false);
  await tester.pumpAndSettle();
}

/// Story 4.12: the day heading records on its day, and S26 fills the
/// account.
///
/// 1. Sổ › Ngày: the heading of today is a button; a tap opens S11 on the
///    expense tab with that day in the route; ✕ closes it with no question
///    and the focus goes back to the heading.
/// 2. S26 of "Ví E2E": the + button opens S11 with that account; closed
///    again, a tap on a day heading opens S11 with the day and the account.
///
/// Nothing is saved. It ends on the hub.
Future<void> _dayHeadingRecord(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final today = CalendarDay.localDateOf(DateTime.now());
  final wallet = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .accounts
      .singleWhere(
        (account) => account.name == 'Ví E2E' && account.deletedAt == null,
      );
  Uri location() => router.state.uri;
  Finder field(String key) => find.byKey(ValueKey(key));

  // 1. Sổ › Ngày.
  await _openTab(tester, l10n, AppDestination.book);
  await _pumpUntilFound(tester, find.byType(DayGroupHeader));
  await takeScreenshot(binding, tester, '31a-book-day-heading');
  await _tap(tester, find.byType(DayGroupHeader).first);
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  expect(location().path, '/transaction/new/expense');
  expect(location().queryParameters['date'], today.iso);
  expect(
    tester
        .widget<SegmentedControl<TransactionKind>>(field('record-form-kind'))
        .selected,
    TransactionKind.expense,
  );
  await takeScreenshot(binding, tester, '31b-record-from-day-heading');
  await _tap(tester, find.byType(CloseButton));
  expect(find.text(l10n.recordDiscardTitle), findsNothing);
  expect(find.byType(RecordFormScreen), findsNothing);
  expect(find.byType(BookBody), findsOneWidget);

  // 2. S26: [+] fills the account, the heading fills the day too.
  router.go(AppRoutes.accountDetail(AppDestination.accounts, wallet.id));
  await _pumpUntilFound(tester, find.byType(AccountDetailBody));
  await _pumpUntilFound(tester, find.byType(DayGroupHeader));
  await _tap(tester, field('fab-record'));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  expect(location().queryParameters['account'], wallet.id);
  expect(
    tester.widget<RecordPickerField>(field('record-form-account')).value,
    wallet.name,
  );
  await _tap(tester, find.byType(CloseButton));
  expect(find.byType(RecordFormScreen), findsNothing);

  await _tap(tester, find.byType(DayGroupHeader).first);
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  expect(location().queryParameters['date'], today.iso);
  expect(location().queryParameters['account'], wallet.id);
  await _tap(tester, find.byType(CloseButton));
  expect(find.byType(RecordFormScreen), findsNothing);

  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HouseholdHub));
}

/// Story 4.2: the book tab, "Lịch" (the period from day [_periodStartDay]
/// as a calendar, today's cell with its totals), then today's cell, which
/// opens "Ngày" at today's group; ‹ goes to the period before;
/// "Khoảng báo cáo" › "Năm" shows the year of that period, then "Tháng
/// (Kỳ)" the period of today again (or the first period of that year when
/// it does not hold today). From the default again, "Tuần" shows the week
/// of today and › the week after; "Tuỳ chọn" opens the date range picker,
/// closing it keeps the week, "Lưu" makes those days a custom range, and ›
/// moves it by its length. Ends on the hub.
Future<void> _bookRangeAndCalendar(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final language = container.read(appLanguageProvider);
  final today = CalendarDay.localDateOf(container.read(appClockProvider)());
  String day(CalendarDay day) =>
      formatDay(day.year, day.month, day.day, language);
  String rangeOf(DayRange range) =>
      l10n.homePeriodRange(day(range.first), day(range.last));
  final rangeText = find.byKey(const ValueKey('book-period-range'));
  String shown() => tester.widget<Text>(rangeText).data!;
  final period = periodRangeOf(today, startDay: _periodStartDay);
  final calendar = find.byKey(const ValueKey('book-calendar'));
  final todayCell = find.byKey(ValueKey('book-calendar-${today.iso}'));
  final todayGroup = find.byKey(ValueKey('book-day-${today.iso}'));

  // 1. The book, back at its top (the steps before scrolled it), then
  // "Lịch": the period of today, today's cell with its totals.
  router.go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byKey(const ValueKey('book-list')));
  for (var i = 0; i < 10 && rangeText.evaluate().isEmpty; i++) {
    await tester.drag(
      find.byKey(const ValueKey('book-list')),
      const Offset(0, 3000),
    );
    await tester.pumpAndSettle();
  }
  await _pumpUntilFound(tester, rangeText);
  expect(shown(), rangeOf(period));
  expect(find.byKey(const ValueKey('book-view-switcher')), findsOneWidget);
  await _tap(tester, find.byKey(const ValueKey('book-view-calendar')));
  await _pumpUntilFound(tester, calendar);
  await tester.scrollUntilVisible(
    todayCell,
    200,
    scrollable: find
        .descendant(of: calendar, matching: find.byType(Scrollable))
        .first,
  );
  await tester.pumpAndSettle();
  final snapshot = container.read(ledgerStoreProvider)!.current.snapshot;
  final todayTotals = bookDays(
    snapshot,
    from: today,
    to: today,
    mainCurrency: 'VND',
  ).single;
  if (todayTotals.expense > 0) {
    expect(
      find.descendant(
        of: todayCell,
        matching: find.text(
          '$minusSign'
          '${formatMoneyNumber(Money(todayTotals.expense, 'VND'), language)}',
        ),
      ),
      findsOneWidget,
    );
  }
  await takeScreenshot(binding, tester, '30a-book-calendar');

  // 2. Today's cell: "Ngày", today's group at the top, the same period.
  await _tap(tester, todayCell);
  await _pumpUntilFound(tester, todayGroup);
  expect(calendar, findsNothing);
  expect(find.byKey(const ValueKey('book-list')), findsOneWidget);

  // 3. Back to the top, then ‹: the period before.
  await tester.drag(
    find.byKey(const ValueKey('book-list')),
    const Offset(0, 3000),
  );
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('book-period-previous')));
  final previous = shiftPeriod(period, -1, startDay: _periodStartDay);
  expect(shown(), rangeOf(previous));

  // 4. "Khoảng báo cáo": the period checked; "Năm", the year of that
  // period.
  await _tap(tester, find.byKey(const ValueKey('book-period-label')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('book-range-year')));
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('book-range-period')),
      matching: find.byIcon(Symbols.check_rounded),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '30b-book-range-sheet');
  await _tap(tester, find.byKey(const ValueKey('book-range-year')));
  final year = yearRange(
    yearOf(previous.first, startDay: _periodStartDay),
    startDay: _periodStartDay,
  );
  expect(shown(), rangeOf(year));

  // 5. "Tháng (Kỳ)": the period of today when the year holds it.
  await _tap(tester, find.byKey(const ValueKey('book-period-label')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('book-range-period')),
  );
  await _tap(tester, find.byKey(const ValueKey('book-range-period')));
  expect(
    shown(),
    rangeOf(
      year.contains(today)
          ? period
          : periodRangeOf(year.first, startDay: _periodStartDay),
    ),
  );
  // Back to the default: the period of today.
  container.invalidate(bookSelectionProvider);
  await tester.pumpAndSettle();
  expect(shown(), rangeOf(period));
  // Since Story 4.13 there is no line under the range.
  void expectNoCaption() =>
      expect(find.byKey(const ValueKey('book-period-caption')), findsNothing);

  // 6. "Tuần": the week of today, from Monday; › the week after.
  await _tap(tester, find.byKey(const ValueKey('book-period-label')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('book-range-week')));
  await _tap(tester, find.byKey(const ValueKey('book-range-week')));
  final week = reportRangeOf(
    ReportRangeKind.week,
    today,
    startDay: _periodStartDay,
    weekStartDay: DateTime.monday,
  );
  expect(week.dayCount, DateTime.daysPerWeek);
  expect(shown(), rangeOf(week));
  expectNoCaption();
  await _tap(tester, find.byKey(const ValueKey('book-period-next')));
  final nextWeek = DayRange(week.first.addDays(7), week.last.addDays(7));
  expect(shown(), rangeOf(nextWeek));

  // 7. "Tuỳ chọn": the date range picker opens on the range shown; closing
  // it keeps the week; "Lưu" shows the same days as a custom range, and ›
  // moves by as many days.
  final picker = find.byType(DateRangePickerDialog);
  Future<void> openPicker() async {
    await _tap(tester, find.byKey(const ValueKey('book-period-label')));
    await _pumpUntilFound(
      tester,
      find.byKey(const ValueKey('book-range-custom')),
    );
    await _tap(tester, find.byKey(const ValueKey('book-range-custom')));
    await _pumpUntilFound(tester, picker);
  }

  await openPicker();
  await takeScreenshot(binding, tester, '30b2-book-custom-range-picker');
  await _tap(
    tester,
    find.descendant(of: picker, matching: find.byType(CloseButton)),
  );
  expect(picker, findsNothing);
  await _pumpUntilFound(tester, rangeText);
  expect(shown(), rangeOf(nextWeek));
  expectNoCaption();
  await openPicker();
  await _tap(
    tester,
    find.descendant(
      of: picker,
      matching: find.text(
        MaterialLocalizations.of(tester.element(picker)).saveButtonLabel,
      ),
    ),
  );
  expect(picker, findsNothing);
  await _pumpUntilFound(tester, rangeText);
  expect(shown(), rangeOf(nextWeek));
  expectNoCaption();
  expect(container.read(bookSelectionProvider).kind, ReportRangeKind.custom);
  await _tap(tester, find.byKey(const ValueKey('book-period-next')));
  expect(
    shown(),
    rangeOf(DayRange(nextWeek.first.addDays(7), nextWeek.last.addDays(7))),
  );
  await takeScreenshot(binding, tester, '30b3-book-custom-range');

  // The steps after see the book as it opens by default.
  container.invalidate(bookSelectionProvider);
  await tester.pumpAndSettle();
  expect(shown(), rangeOf(period));

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HouseholdHub));
}

/// Story 4.3: the book tab, "Tuần" (the weeks of the period of today from
/// Monday, newest first): the row of today's week has the income and
/// expense of its days ([bookDays]); a tap opens "Ngày" on exactly that
/// week. Then "Tháng": the year of today ("Năm yyyy"), a row per period;
/// ‹ goes to the year before. Ends on the hub, the book back to its
/// default.
Future<void> _bookWeeksAndMonths(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final language = container.read(appLanguageProvider);
  final today = CalendarDay.localDateOf(container.read(appClockProvider)());
  String day(CalendarDay day) =>
      formatDay(day.year, day.month, day.day, language);
  String rangeOf(DayRange range) =>
      l10n.homePeriodRange(day(range.first), day(range.last));
  final rangeText = find.byKey(const ValueKey('book-period-range'));
  String shown() => tester.widget<Text>(rangeText).data!;
  final period = periodRangeOf(today, startDay: _periodStartDay);
  final week = weeksIn(
    period,
    weekStartDay: DateTime.monday,
  ).singleWhere((week) => week.contains(today));
  final weeks = find.byKey(const ValueKey('book-week-rows'));
  final months = find.byKey(const ValueKey('book-month-rows'));
  final weekRow = find.byKey(ValueKey('book-period-row-${week.first.iso}'));

  // 1. The book at its top, on "Ngày" (the steps before reset it), then
  // "Tuần": the period of today, today's week with its totals.
  router.go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  for (var i = 0; i < 10 && rangeText.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pumpAndSettle();
  }
  await _pumpUntilFound(tester, rangeText);
  expect(shown(), rangeOf(period));
  await _tap(tester, find.byKey(const ValueKey('book-view-week')));
  await _pumpUntilFound(tester, weeks);
  expect(shown(), rangeOf(period));
  await tester.scrollUntilVisible(
    weekRow,
    200,
    scrollable: find
        .descendant(of: weeks, matching: find.byType(Scrollable))
        .first,
  );
  await tester.pumpAndSettle();
  final snapshot = container.read(ledgerStoreProvider)!.current.snapshot;
  final days = bookDays(
    snapshot,
    from: week.first,
    to: week.last,
    mainCurrency: 'VND',
  );
  final income = days.fold(0, (total, day) => total + day.income);
  final expense = days.fold(0, (total, day) => total + day.expense);
  for (final (minor, tone) in [
    (income, AmountTone.income),
    (expense, AmountTone.expense),
    (income - expense, AmountTone.neutral),
  ]) {
    final figure = formatSignedMoney(Money(minor, 'VND'), tone, language);
    // The whole figure of a column, or of a stacked line ("Thu +…") on
    // large text: never a figure that only ends the same way.
    expect(
      find.descendant(
        of: weekRow,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              (widget.data == figure ||
                  (widget.textSpan?.toPlainText().endsWith(' $figure') ??
                      false)),
        ),
      ),
      findsWidgets,
      reason: '$tone',
    );
  }
  expect(
    find.descendant(of: weekRow, matching: find.text(rangeOf(week))),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '30c-book-weeks');

  // 2. The row: "Ngày" on exactly that week.
  await _tap(tester, weekRow);
  await _pumpUntilFound(tester, rangeText);
  expect(weeks, findsNothing);
  expect(shown(), rangeOf(week));
  expect(container.read(bookSelectionProvider).mode, BookViewMode.day);

  // 3. "Tháng": the year of today, a row per period up to today's.
  await _tap(tester, find.byKey(const ValueKey('book-view-month')));
  await _pumpUntilFound(tester, months);
  final year = yearOf(today, startDay: _periodStartDay);
  expect(shown(), rangeOf(yearRange(year, startDay: _periodStartDay)));
  expect(find.byKey(const ValueKey('book-period-caption')), findsNothing);
  expect(
    find.byKey(ValueKey('book-period-row-${period.first.iso}')),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '30d-book-months');

  // 4. ‹: the year before.
  await _tap(tester, find.byKey(const ValueKey('book-period-previous')));
  expect(shown(), rangeOf(yearRange(year - 1, startDay: _periodStartDay)));

  // The steps after see the book as it opens by default.
  container.invalidate(bookSelectionProvider);
  await tester.pumpAndSettle();
  expect(shown(), rangeOf(period));

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HouseholdHub));
}

/// Story 4.4: the book tab, "Tổng kết" of the period of today: the Period
/// card says "Không gồm Chuyển khoản nội bộ" and "Không gồm Tài khoản riêng của
/// người khác"; under it "Chi theo Tài khoản tiền" has a line per account
/// of [expenseByAccount], its whole amount, and "Tổng Chi" equals the
/// expense of the card. Ends on the hub, the book back to its default.
Future<void> _bookSummary(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final language = container.read(appLanguageProvider);
  final today = CalendarDay.localDateOf(container.read(appClockProvider)());
  String day(CalendarDay day) =>
      formatDay(day.year, day.month, day.day, language);
  String rangeOf(DayRange range) =>
      l10n.homePeriodRange(day(range.first), day(range.last));
  final rangeText = find.byKey(const ValueKey('book-period-range'));
  String shown() => tester.widget<Text>(rangeText).data!;
  final period = periodRangeOf(today, startDay: _periodStartDay);
  final summary = find.byKey(const ValueKey('book-summary'));
  final total = find.byKey(const ValueKey('book-summary-expense-total'));
  Finder scrollable() =>
      find.descendant(of: summary, matching: find.byType(Scrollable)).first;
  String figure(int minor) =>
      formatSignedMoney(Money(minor, 'VND'), AmountTone.expense, language);

  // 1. The book at its top, on "Ngày" (the steps before reset it), then
  // "Tổng kết": the period of today, the card with its scope lines.
  router.go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  for (var i = 0; i < 10 && rangeText.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pumpAndSettle();
  }
  await _pumpUntilFound(tester, rangeText);
  expect(shown(), rangeOf(period));
  await _tap(tester, find.byKey(const ValueKey('book-view-summary')));
  await _pumpUntilFound(tester, summary);
  expect(shown(), rangeOf(period));
  expect(find.text(l10n.scopeNoteLine), findsOneWidget);
  final cardExpense = tester
      .widget<SummaryStrip>(find.byType(SummaryStrip))
      .expense;

  // 2. A line per account with an expense, its whole amount; they add up
  // to "Tổng Chi", the expense of the card.
  final snapshot = container.read(ledgerStoreProvider)!.current.snapshot;
  final rows = expenseByAccount(
    snapshot,
    from: period.first,
    to: period.last,
    mainCurrency: 'VND',
  );
  expect(rows, isNotEmpty);
  expect(rows.fold(0, (added, row) => added + row.expense), cardExpense);
  await takeScreenshot(binding, tester, '30e-book-summary');
  for (final row in rows) {
    final line = find.byKey(bookSummaryAccountKey(row.account));
    await tester.scrollUntilVisible(line, 200, scrollable: scrollable());
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: line, matching: find.text(figure(row.expense))),
      findsOneWidget,
      reason: '${row.account}',
    );
  }
  await tester.scrollUntilVisible(total, 200, scrollable: scrollable());
  await tester.pumpAndSettle();
  expect(
    find.descendant(of: total, matching: find.text(figure(cardExpense))),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: total,
      matching: find.text(l10n.bookSummaryExpenseTotal),
    ),
    findsOneWidget,
  );

  // The steps after see the book as it opens by default.
  container.invalidate(bookSelectionProvider);
  await tester.pumpAndSettle();
  await _pumpUntilFound(tester, rangeText);
  expect(shown(), rangeOf(period));

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HouseholdHub));
}

/// Stories 4.5 and 4.14: the book tab, "Ngày" of the period of today. 🔍
/// opens "Tìm theo ghi chú"; a word of a note of the period typed in it
/// leaves the rows that match, under "N Giao dịch khớp" (N as [bookDays]
/// counts them with the same [BookFilter]); Back closes the search and drops
/// the word. "Bộ lọc" › "Loại" › "Chi" › "Xong" narrows the rows to the
/// expenses: the chip "Loại: Chi" and the badge "1" show. ✕ on both gives
/// the whole book; a word no note holds shows "Không có Giao dịch khớp." and
/// "Xoá bộ lọc" clears it; the filters are gone after Home and back from
/// the bottom bar. Then an expanded window (S14) filtered on the account of
/// an expense of the period through the popover "Bộ lọc (n)": the account
/// card closes at [accountBalanceAt] the end of the period. Ends on the hub,
/// the book back to its default and the window to its size.
Future<void> _bookFilter(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final language = container.read(appLanguageProvider);
  final today = CalendarDay.localDateOf(container.read(appClockProvider)());
  final period = periodRangeOf(today, startDay: _periodStartDay);
  final rangeText = find.byKey(const ValueKey('book-period-range'));
  final search = find.byKey(const ValueKey('book-search'));
  final searchButton = find.byKey(const ValueKey('book-search-button'));
  final filterButton = find.byKey(const ValueKey('book-filter-button'));
  final results = find.byKey(const ValueKey('book-results'));
  LedgerSnapshot snapshot() =>
      container.read(ledgerStoreProvider)!.current.snapshot;
  int matches(BookFilter filter) {
    final ledger = snapshot();
    final range = filter.effectiveRange(period);
    return bookDays(
      ledger,
      from: range.first,
      to: range.last,
      mainCurrency: 'VND',
      where: filter.matcher(ledger),
    ).fold(0, (rows, day) => rows + day.entries.length);
  }

  // 1. The book at its top, on "Ngày" (the steps before reset it).
  router.go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  // The header is pinned: the range, 🔍 and "Bộ lọc" are always there.
  await _pumpUntilFound(tester, rangeText);
  await _pumpUntilFound(tester, searchButton);
  expect(search, findsNothing);
  // 🔍 opens the field, focused.
  await _tap(tester, searchButton);
  await _pumpUntilFound(tester, search);
  final days = bookDays(
    snapshot(),
    from: period.first,
    to: period.last,
    mainCurrency: 'VND',
  );
  final entries = [for (final day in days) ...day.entries];
  // A word of a note of the period, of at least three letters.
  final word =
      [
        for (final entry in entries)
          ...entry.transaction.note.split(RegExp(r'\s+')),
      ].firstWhere(
        (word) => word.runes.length >= 3,
        orElse: () => fail(
          'The e2e household has no transaction in the period of today with '
          'a note word of at least three letters.',
        ),
      );

  // 2. The word: the strip turns into "Tổng của kết quả" with "N Giao dịch
  // khớp" (Story 4.13).
  await _enterText(tester, search, word);
  final byWord = matches(BookFilter(query: word));
  expect(byWord, greaterThan(0));
  await _pumpUntilFound(tester, results);
  expect(
    find.descendant(of: results, matching: find.text(l10n.bookResultsTitle)),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: results,
      matching: find.text(l10n.bookFilterMatchCount(byWord)),
    ),
    findsOneWidget,
  );

  // 2b. Back closes the search and drops the word; 🔍 opens it again.
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
  expect(search, findsNothing);
  expect(container.read(bookFilterProvider).query, isEmpty);
  expect(results, findsNothing);
  await _tap(tester, searchButton);
  await _pumpUntilFound(tester, search);
  await _enterText(tester, search, word);
  await _pumpUntilFound(tester, results);

  // 3. "Bộ lọc" › "Loại" › "Chi" › "Xong" › "Xong": the expenses that match
  // the word, the chip "Loại: Chi" and the badge "1".
  await _tap(tester, filterButton);
  await _tap(tester, find.byKey(const ValueKey('book-filter-row-kinds')));
  await _tap(
    tester,
    find.byKey(const ValueKey('book-filter-option-kind-expense')),
  );
  await _tap(tester, find.byKey(const ValueKey('book-filter-done')));
  await _tap(tester, find.byKey(const ValueKey('book-filter-sheet-done')));
  await _pumpUntilFound(
    tester,
    find.descendant(
      of: find.byKey(const ValueKey('book-filter-kinds')),
      matching: find.text(
        '${l10n.bookFilterFieldKinds}: ${l10n.bookKindExpense}',
      ),
    ),
  );
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('book-filter-badge')),
      matching: find.text('1'),
    ),
    findsOneWidget,
  );
  final byWordAndKind = matches(
    BookFilter(query: word, kinds: const {TransactionKind.expense}),
  );
  final noMatch = find.byKey(const ValueKey('book-no-match'));
  if (byWordAndKind == 0) {
    expect(noMatch, findsOneWidget);
  } else {
    expect(
      find.descendant(
        of: results,
        matching: find.text(l10n.bookFilterMatchCount(byWordAndKind)),
      ),
      findsOneWidget,
    );
  }
  await takeScreenshot(binding, tester, '30f-book-filter');

  // 4. ✕ on the chip and on the search: the whole book again.
  await _tap(tester, find.byKey(const ValueKey('book-filter-kinds-clear')));
  await _tap(tester, find.byKey(const ValueKey('book-search-clear')));
  expect(results, findsNothing);
  expect(container.read(bookFilterProvider).isActive, isFalse);

  // 5. A word no note holds: "Không có Giao dịch khớp."; "Xoá bộ lọc" gives
  // the whole book back.
  const nothing = 'qxzvw';
  expect(matches(BookFilter(query: nothing)), 0);
  await _enterText(tester, search, nothing);
  // It may sit below the header on a small screen: scrolled to, as the
  // user would.
  final builtNoMatch = find.byKey(
    const ValueKey('book-no-match'),
    skipOffstage: false,
  );
  await _pumpUntilFound(tester, builtNoMatch);
  await Scrollable.ensureVisible(tester.element(builtNoMatch));
  await tester.pumpAndSettle();
  expect(noMatch, findsOneWidget);
  expect(
    find.descendant(of: noMatch, matching: find.text(l10n.bookNoMatchTitle)),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '30f2-book-no-match');
  await _tap(tester, find.byKey(const ValueKey('book-filter-clear-all')));
  expect(builtNoMatch, findsNothing);
  expect(container.read(bookFilterProvider).isActive, isFalse);
  expect(tester.widget<TextField>(search).controller!.text, isEmpty);

  // 6. Back at the top, searched again, then Home and back to Sổ from the
  // bottom bar: the search is gone.
  await tester.drag(
    find.byKey(const ValueKey('book-list')),
    const Offset(0, 3000),
  );
  await tester.pumpAndSettle();
  await _enterText(tester, search, word);
  await _pumpUntilFound(tester, results);
  // The hub has no bottom bar: a tab opens by its address there.
  Future<void> goTab(AppDestination destination) =>
      _openTab(tester, l10n, destination);

  await goTab(AppDestination.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  expect(container.read(bookFilterProvider).isActive, isFalse);
  await goTab(AppDestination.book);
  await _pumpUntilFound(tester, filterButton);
  expect(results, findsNothing);
  expect(container.read(bookFilterProvider).query, isEmpty);

  // 7. S14 filtered on the account of an expense of the period.
  final accountId = entries
      .map((entry) => entry.transaction)
      .whereType<Expense>()
      .map((expense) => expense.account)
      .whereType<Owned>()
      .map((side) => side.accountId)
      .firstWhere(
        (id) {
          final account = snapshot().account(id);
          return account != null &&
              account.deletedAt == null &&
              account.type != AccountType.debitCard;
        },
        orElse: () => fail(
          'The e2e household has no expense in the period of today on a '
          'live account that is not a debit card.',
        ),
      );
  final account = snapshot().account(accountId)!;
  final ratio = tester.view.devicePixelRatio;
  tester.view.physicalSize = const Size(1280, 800) * ratio;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpAndSettle();
  await _pumpUntilFound(tester, find.byType(BookTable));
  // "Bộ lọc" opens a popover with a row for each field.
  await _tap(tester, filterButton);
  await takeScreenshot(binding, tester, '30g0-book-filter-popover');
  await _tap(tester, find.byKey(const ValueKey('book-filter-row-accounts')));
  await _tap(tester, find.byKey(ValueKey('book-filter-option-$accountId')));
  await _tap(tester, find.byKey(const ValueKey('book-filter-done')));
  await _pumpUntilFound(tester, find.text(l10n.bookFilterButtonCount(1)));
  final card = find.byKey(const ValueKey('book-account-card'));
  await _pumpUntilFound(tester, card);
  final closing = accountBalanceAt(snapshot(), account, day: period.last)!;
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('book-account-closing')),
      matching: find.text(
        formatSignedMoney(
          Money(closing, account.currency),
          AmountTone.neutral,
          language,
        ),
      ),
    ),
    findsOneWidget,
  );
  // The card stands in for the strip: the rows of the account are the
  // table's.
  expect(matches(BookFilter(accountIds: {accountId})), greaterThan(0));
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '30g-book-filter-account');

  // The steps after see the book as it opens by default, on a compact
  // window.
  container.read(bookFilterProvider.notifier).clearAll();
  container.invalidate(bookSelectionProvider);
  tester.view.resetPhysicalSize();
  await tester.pumpAndSettle();

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HouseholdHub));
}

/// Story 4.6: the reports tab, Báo cáo of the period of today: the card
/// says "Không gồm Chuyển khoản nội bộ" and "Không gồm Tài khoản riêng của
/// người khác", its Thu and Chi are those of [incomeExpenseTotals]; on Danh mục
/// · Chi a row per row of [categoryBreakdown], its whole amount, and a row
/// with subcategories opens; Thu shows the income rows; "Xem dạng bảng"
/// shows the table. Story 4.7: Tài khoản tiền · Chi has a row per row of
/// [accountBreakdown] with its amount; Quỹ a row per [fundFlows] with its
/// four cells; Người tạo a row for the user; "Loại Giao dịch điều chỉnh
/// khỏi Thu/Chi" makes the card [incomeExpenseTotals] without adjustments,
/// with its note. Danh mục · Thu without adjustments on the period before
/// is kept after Home and Sổ (which still shows the period of today), and
/// "Năm" then shows the year of that period. Ends on the hub, the reports
/// back to their default.
Future<void> _reports(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final language = container.read(appLanguageProvider);
  final household = container.read(currentHouseholdProvider).value!;
  final today = CalendarDay.localDateOf(container.read(appClockProvider)());
  String day(CalendarDay day) =>
      formatDay(day.year, day.month, day.day, language);
  final period = periodRangeOf(today, startDay: _periodStartDay);
  final rangeText = find.byKey(const ValueKey('reports-period-range'));
  final summary = find.byKey(const ValueKey('reports-summary'));
  Finder row(String id) => find.byKey(ValueKey('reports-category-$id'));
  String figure(int minor, CategoryKind kind) => formatSignedMoney(
    Money(minor, 'VND'),
    kind == CategoryKind.income ? AmountTone.income : AmountTone.expense,
    language,
  );
  final snapshot = container.read(ledgerStoreProvider)!.current.snapshot;
  CategoryBreakdown breakdown(CategoryKind kind) => categoryBreakdown(
    snapshot,
    from: period.first,
    to: period.last,
    mainCurrency: 'VND',
    kind: kind,
    subcategories: household.subcategoriesEnabled,
  );
  Future<void> expectRows(CategoryBreakdown breakdown) async {
    for (final share in breakdown.rows) {
      await _pumpUntilFound(tester, row(share.categoryId));
      await Scrollable.ensureVisible(
        tester.element(row(share.categoryId)),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: row(share.categoryId),
          matching: find.text(figure(share.amount, breakdown.kind)),
        ),
        findsOneWidget,
        reason: share.categoryId,
      );
    }
  }

  // 1. The reports tab: the period of today, the card with its scope lines
  // and the totals of the domain.
  // The hub has no bottom bar: Reports opens by its address.
  await _openTab(tester, l10n, AppDestination.reports);
  await _pumpUntilFound(tester, summary);
  expect(find.byType(ReportsBody), findsOneWidget);
  expect(
    tester.widget<Text>(rangeText).data,
    l10n.homePeriodRange(day(period.first), day(period.last)),
  );
  expect(find.text(l10n.scopeNoteLine), findsOneWidget);
  final totals = incomeExpenseTotals(
    snapshot,
    from: period.first,
    to: period.last,
    mainCurrency: 'VND',
  );
  final card = tester.widget<SummaryStrip>(summary);
  expect(card.income, totals.income);
  expect(card.expense, totals.expense);

  // 2. Danh mục · Chi: a row per category, its whole amount; they add up
  // to the expense of the card.
  final expense = breakdown(CategoryKind.expense);
  expect(expense.rows, isNotEmpty);
  expect(expense.total, totals.expense);
  await takeScreenshot(binding, tester, '31a-reports-category');
  await takeScreenshot(binding, tester, 'calm_reports');
  await expectRows(expense);
  final parent = expense.rows
      .where((share) => share.children.isNotEmpty)
      .firstOrNull;
  if (parent != null) {
    await _tap(tester, row(parent.categoryId));
    final line = parent.children.first;
    expect(
      find.byKey(
        ValueKey(
          'reports-subcategory-${parent.categoryId}-'
          '${line.parentOwn ? 'own' : line.categoryId}',
        ),
      ),
      findsOneWidget,
    );
  }

  // 3. Thu: the income rows.
  await _tap(tester, find.byKey(const ValueKey('reports-kind-income')));
  final income = breakdown(CategoryKind.income);
  expect(income.total, totals.income);
  await expectRows(income);
  await takeScreenshot(binding, tester, '31b-reports-income');

  // 4. "Xem dạng bảng": the table of the rows.
  if (income.largest != null) {
    await _tap(tester, find.byKey(const ValueKey('reports-chart-toggle')));
    expect(find.byKey(const ValueKey('reports-chart-table')), findsOneWidget);
    expect(find.byKey(const ValueKey('reports-chart-donut')), findsNothing);
    // "Xem dạng biểu đồ": the donut again, as the reports open by default.
    await _tap(tester, find.byKey(const ValueKey('reports-chart-toggle')));
    expect(find.byKey(const ValueKey('reports-chart-donut')), findsOneWidget);
  }

  // 5. Tài khoản tiền · Chi: a row per account, its whole amount; they add
  // up to the expense of the card.
  // Chi · Thu are the cells of the strip on Danh mục only: choose Chi there.
  await _tap(tester, find.byKey(const ValueKey('reports-kind-expense')));
  await _tap(tester, find.byKey(const ValueKey('reports-breakdown-account')));
  final byAccount = accountBreakdown(
    snapshot,
    from: period.first,
    to: period.last,
    mainCurrency: 'VND',
    kind: CategoryKind.expense,
  );
  expect(byAccount.total, totals.expense);
  Future<void> expectShare(String key, ReportShare share) async {
    final found = find.byKey(ValueKey(key));
    await _pumpUntilFound(tester, found);
    await Scrollable.ensureVisible(tester.element(found), alignment: 0.5);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: found,
        matching: find.text(figure(share.amount, CategoryKind.expense)),
      ),
      findsOneWidget,
      reason: key,
    );
  }

  for (final share in byAccount.rows) {
    await expectShare('reports-account-${share.id}', share);
  }
  await tester.drag(
    find.byKey(const ValueKey('reports-body')),
    const Offset(0, 5000),
  );
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '31c-reports-account');

  // 6. Quỹ: a row per fund, its four cells.
  await _tap(tester, find.byKey(const ValueKey('reports-breakdown-fund')));
  final funds = fundFlows(
    snapshot,
    from: period.first,
    to: period.last,
    mainCurrency: 'VND',
  );
  if (funds.isEmpty) {
    expect(find.byKey(const ValueKey('reports-fund-empty')), findsOneWidget);
  }
  for (final fund in funds) {
    final found = find.byKey(ValueKey('reports-fund-${fund.accountId}'));
    await _pumpUntilFound(tester, found);
    await Scrollable.ensureVisible(tester.element(found), alignment: 0.5);
    await tester.pumpAndSettle();
    for (final (cell, text) in [
      ('income', figure(fund.income, CategoryKind.income)),
      ('expense', figure(fund.expense, CategoryKind.expense)),
      ('deposit', formatMoney(Money(fund.deposit, 'VND'), language)),
      ('withdrawal', formatMoney(Money(fund.withdrawal, 'VND'), language)),
    ]) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey('reports-fund-${fund.accountId}-$cell')),
          matching: find.text(text),
        ),
        findsOneWidget,
        reason: '${fund.accountId} $cell',
      );
    }
  }
  await takeScreenshot(binding, tester, '31d-reports-fund');

  // 7. Người tạo · Chi: a row for the user, with their expense.
  await _tap(tester, find.byKey(const ValueKey('reports-breakdown-creator')));
  final uid = FirebaseAuth.instance.currentUser!.uid;
  final byCreator = creatorBreakdown(
    snapshot,
    from: period.first,
    to: period.last,
    mainCurrency: 'VND',
    kind: CategoryKind.expense,
  );
  expect(byCreator.total, totals.expense);
  final mine = byCreator.rows.where((share) => share.id == uid).firstOrNull;
  if (mine != null) await expectShare('reports-creator-$uid', mine);
  await takeScreenshot(binding, tester, '31e-reports-creator');

  // 8. "Loại Giao dịch điều chỉnh khỏi Thu/Chi": the card without balance
  // adjustments, and its note; then counted again.
  // It is a checked item of the ⋮ menu of the top bar (Story 4.16).
  Future<void> toggleAdjustments() async {
    await _tap(tester, find.byKey(const ValueKey('reports-more')));
    await _tap(tester, find.byKey(const ValueKey('reports-adjustments')));
  }

  await toggleAdjustments();
  final withoutAdjustments = incomeExpenseTotals(
    snapshot,
    from: period.first,
    to: period.last,
    mainCurrency: 'VND',
    excludeAdjustments: true,
  );
  final excluded = tester.widget<SummaryStrip>(summary);
  expect(excluded.income, withoutAdjustments.income);
  expect(excluded.expense, withoutAdjustments.expense);
  expect(find.text(l10n.reportsAdjustmentsExcluded), findsOneWidget);
  await Scrollable.ensureVisible(tester.element(summary));
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '31f-reports-no-adjustments');
  await toggleAdjustments();
  expect(tester.widget<SummaryStrip>(summary).income, totals.income);
  expect(find.text(l10n.reportsAdjustmentsExcluded), findsNothing);

  // 9. Danh mục · Thu, adjustments left out, ‹ the period before; Home,
  // then Sổ (still the period of today), then back to Báo cáo: the same
  // choice.
  await _tap(tester, find.byKey(const ValueKey('reports-breakdown-category')));
  await _tap(tester, find.byKey(const ValueKey('reports-kind-income')));
  await toggleAdjustments();
  await Scrollable.ensureVisible(tester.element(rangeText));
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('reports-period-previous')));
  final previous = shiftPeriod(period, -1, startDay: _periodStartDay);
  String rangeOf(DayRange range) =>
      l10n.homePeriodRange(day(range.first), day(range.last));
  expect(tester.widget<Text>(rangeText).data, rangeOf(previous));
  // The hub has no bottom bar: a tab opens by its address there.
  Future<void> goTab(AppDestination destination) =>
      _openTab(tester, l10n, destination);

  await goTab(AppDestination.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await goTab(AppDestination.book);
  final bookRange = find.byKey(const ValueKey('book-period-range'));
  await _pumpUntilFound(tester, find.byType(BookBody));
  for (var i = 0; i < 10 && bookRange.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pumpAndSettle();
  }
  await _pumpUntilFound(tester, bookRange);
  expect(tester.widget<Text>(bookRange).data, rangeOf(period));
  await goTab(AppDestination.reports);
  await _pumpUntilFound(tester, summary);
  expect(tester.widget<Text>(rangeText).data, rangeOf(previous));
  expect(find.text(l10n.reportsAdjustmentsExcluded), findsOneWidget);
  final kept = container.read(reportsSelectionProvider);
  expect(kept.tab, ReportsTab.category);
  expect(kept.categoryKind, CategoryKind.income);
  expect(kept.excludeAdjustments, isTrue);
  final keptTotals = incomeExpenseTotals(
    snapshot,
    from: previous.first,
    to: previous.last,
    mainCurrency: 'VND',
    excludeAdjustments: true,
  );
  expect(tester.widget<SummaryStrip>(summary).income, keptTotals.income);
  expect(tester.widget<SummaryStrip>(summary).expense, keptTotals.expense);
  await Scrollable.ensureVisible(tester.element(rangeText));
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '31g-reports-kept');

  // 10. "Khoảng báo cáo" › "Năm": the year of the period before.
  await _tap(tester, find.byKey(const ValueKey('reports-period-label')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('reports-range-year')),
  );
  await _tap(tester, find.byKey(const ValueKey('reports-range-year')));
  expect(
    tester.widget<Text>(rangeText).data,
    rangeOf(
      yearRange(
        yearOf(previous.first, startDay: _periodStartDay),
        startDay: _periodStartDay,
      ),
    ),
  );

  // The steps after see the reports as they open by default.
  container.invalidate(reportsSelectionProvider);
  await tester.pumpAndSettle();

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HouseholdHub));
}

/// Story 9.1: Cài đặt › Nhập từ file with the template, a preview, the import
/// and the same file again.
Future<void> _importFromTemplate(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
  _KeptFiles kept,
  _KeptPicker picker,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  Finder key(String name) => find.byKey(ValueKey(name));
  List<Transaction> imported() => [
    for (final transaction
        in container.read(ledgerStoreProvider)!.current.snapshot.transactions)
      if (transaction.origin == TransactionOrigin.import) transaction,
  ];

  // 1. Cài đặt › Nhập từ file › Tải file mẫu.
  router.go(AppDestination.settings.path);
  await _pumpUntilFound(tester, key('settings-import'));
  await _tap(tester, key('settings-import'));
  await _pumpUntilFound(tester, find.byType(ImportScreen));
  final sharesBefore = kept.shares.length;
  await _tap(tester, key('import-download-template'));
  await _pumpUntil(tester, () => kept.shares.length > sharesBefore);
  expect(kept.shares.last.single.name, importTemplateFileName);
  await takeScreenshot(binding, tester, '40-import-start');

  // 2. A filled file: two good rows and one with a kind that is not one.
  final headers = [
    for (final column in importTemplateColumns) exportColumnName(l10n, column),
  ];
  List<ExportCell> row(int day, String kind, int amount) => [
    ExportDate(CalendarDay(2026, 11, day)),
    const ExportText('08:30'),
    ExportText(kind),
    ExportNumber(amount, 0),
    const ExportEmpty(),
    const ExportText('Ví nhập thử'),
    const ExportEmpty(),
    const ExportEmpty(),
    const ExportEmpty(),
    const ExportEmpty(),
    const ExportText('Danh mục nhập thử'),
    const ExportEmpty(),
    const ExportText('nhập từ file'),
    const ExportEmpty(),
  ];
  picker.file = PickedFile(
    name: 'import.xlsx',
    bytes: encodeXlsx([
      ExportTable(
        key: 'transactions',
        title: l10n.exportSheetTransactions,
        headers: headers,
        rows: [
          row(1, l10n.bookKindExpense, 45000),
          row(2, l10n.bookKindExpense, 90000),
          row(3, 'Vay', 1000),
        ],
      ),
    ]),
  );
  final before = imported().length;
  final earlier = {for (final transaction in imported()) transaction.id};
  await _tap(tester, key('import-pick'));
  await _pumpUntilFound(tester, key('import-run'));
  expect(find.text(l10n.importPreviewRows('2')), findsOneWidget);
  expect(find.text(l10n.importPreviewErrors('1')), findsOneWidget);
  expect(find.text(l10n.importNewAccountsHeading), findsOneWidget);
  expect(imported().length, before, reason: 'nothing is written yet');
  await takeScreenshot(binding, tester, '41-import-preview');

  // 3. Nhập: the rows are in the ledger with one batch.
  await _tap(tester, key('import-run'));
  await _pumpUntilFound(tester, key('import-done'));
  expect(find.text(l10n.importDone('2')), findsOneWidget);
  expect(imported().length, before + 2);
  // Only this file's rows: the event import (Story 15.6) has its own batch.
  expect({
    for (final transaction in imported())
      if (!earlier.contains(transaction.id)) transaction.importBatchId,
  }, hasLength(1));
  await takeScreenshot(binding, tester, '42-import-done');

  // 4. The same file again: duplicates, nothing to import.
  await _tap(tester, key('import-finish'));
  await _tap(tester, key('import-pick'));
  await _pumpUntilFound(tester, key('import-run'));
  expect(find.text(l10n.importPreviewDuplicates('2')), findsOneWidget);
  expect(tester.widget<FilledButton>(key('import-run')).onPressed, isNull);
  expect(imported().length, before + 2);

  // Back to the hub for the steps after this one.
  router.go(AppRoutes.household);
  await tester.pumpAndSettle();
}

/// Story 9.2: Cài đặt › Nhập từ file with a Money Manager export (one
/// account, an income, an expense and a "Modified Bal." row).
Future<void> _importFromMoneyManager(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
  _KeptPicker picker,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  Finder key(String name) => find.byKey(ValueKey(name));
  List<Transaction> imported() => [
    for (final transaction
        in container.read(ledgerStoreProvider)!.current.snapshot.transactions)
      if (transaction.importBatchId != null &&
          transaction.deletedAt == null &&
          transaction.origin != TransactionOrigin.fee)
        transaction,
  ];
  const account = 'Ví Money Manager';
  List<ExportCell> row(int day, String category, String kind, int amount) => [
    ExportText('2026-10-0$day 08:30'),
    const ExportText(account),
    ExportText(category),
    const ExportText(''),
    const ExportText('từ Money Manager'),
    ExportNumber(amount, 0),
    ExportText(kind),
    const ExportText(''),
    const ExportText(''),
    ExportText('$amount.0'),
    const ExportText('VND'),
    ExportNumber(amount, 0),
  ];
  picker.file = PickedFile(
    name: 'money-manager.xlsx',
    bytes: encodeXlsx([
      ExportTable(
        key: 'money-manager',
        title: 'Money Manager',
        headers: const [
          'Date',
          'Account',
          'Category',
          'Subcategory',
          'Note',
          'VND',
          'Income/Expense',
          'Tag',
          'Description',
          'Amount',
          'Currency',
          'Account',
        ],
        rows: [
          row(1, 'Lương MM', 'Income', 5000000),
          row(2, 'Ăn MM', 'Expense', 120000),
          row(3, 'Modified Bal.', 'Expense', 30000),
        ],
      ),
    ]),
  );
  final before = imported().length;

  router.go(AppDestination.settings.path);
  await _pumpUntilFound(tester, key('settings-import'));
  await _tap(tester, key('settings-import'));
  await _pumpUntilFound(tester, find.byType(ImportScreen));
  await _tap(
    tester,
    find.descendant(
      of: key('import-source-choice'),
      matching: find.text(l10n.importSourceMoneyManager),
    ),
  );
  await _tap(tester, key('import-pick'));
  await _pumpUntilFound(tester, key('import-run'));
  expect(find.text(l10n.importPreviewRows('3')), findsOneWidget);
  expect(imported().length, before, reason: 'nothing is written yet');
  await takeScreenshot(binding, tester, '43-import-money-manager');

  await _tap(tester, key('import-run'));
  await _pumpUntilFound(tester, key('import-done'));
  expect(find.text(l10n.importDone('3')), findsOneWidget);
  final added = imported().sublist(before);
  expect(added, hasLength(3));
  expect(
    added.where((t) => t.origin == TransactionOrigin.adjustment),
    hasLength(1),
  );

  // Story 9.3: what a Money Manager import could not bring, ticked off.
  await _pumpUntilFound(tester, key('import-redo'));
  expect(find.text(l10n.importRedoTitle), findsOneWidget);
  final recurring = key('import-redo-${RedoItem.recurring.name}');
  expect(tester.widget<CheckboxListTile>(recurring).value, isFalse);
  await tester.ensureVisible(recurring);
  await _tap(tester, recurring);
  expect(tester.widget<CheckboxListTile>(recurring).value, isTrue);
  await takeScreenshot(binding, tester, '44-import-redo');

  await _tap(tester, key('import-finish'));
  await _tap(
    tester,
    find.descendant(
      of: key('import-source-choice'),
      matching: find.text(l10n.importSourceMoneyManager),
    ),
  );
  await _tap(tester, key('import-pick'));
  await _pumpUntilFound(tester, key('import-run'));
  expect(find.text(l10n.importPreviewDuplicates('3')), findsOneWidget);
  expect(imported().length, before + 3);

  // Story 9.4: undo that import from the history; its rows go, and the same
  // file brings them back.
  final batchId = imported().last.importBatchId!;
  router.go(AppDestination.settings.path);
  await _pumpUntilFound(tester, key('settings-import'));
  await _tap(tester, key('settings-import'));
  await _pumpUntilFound(tester, key('import-undo-$batchId'));
  await takeScreenshot(binding, tester, '45-import-history');
  await _tap(tester, key('import-undo-$batchId'));
  await _pumpUntilFound(tester, key('import-undo-confirm'));
  expect(
    find.byKey(const ValueKey('import-undo-confirm-body')),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '46-import-undo-confirm');
  await _tap(tester, key('import-undo-confirm'));
  await _pumpUntil(
    tester,
    () =>
        key('import-leftovers').evaluate().isNotEmpty ||
        key('import-undone').evaluate().isNotEmpty,
  );
  await takeScreenshot(binding, tester, '47-import-undone');
  if (key('import-leftovers').evaluate().isNotEmpty) {
    await _tap(tester, key('import-leftovers-keep'));
  }
  await _pumpUntil(tester, () => imported().length == before);
  expect(imported().length, before);

  await _tap(
    tester,
    find.descendant(
      of: key('import-source-choice'),
      matching: find.text(l10n.importSourceMoneyManager),
    ),
  );
  await _tap(tester, key('import-pick'));
  await _pumpUntilFound(tester, key('import-run'));
  expect(find.text(l10n.importPreviewRows('3')), findsOneWidget);
  expect(find.text(l10n.importPreviewDuplicates('3')), findsNothing);

  // Story 9.5: the backup source reads by content. A file that is not a
  // Money Manager backup is refused, with the way to make one. (The full
  // backup run needs the SQLite fixture on the device: epic QA.)
  final backupSegment = find.descendant(
    of: key('import-source-choice'),
    matching: find.text(l10n.importSourceMoneyManagerBackup),
  );
  await tester.ensureVisible(backupSegment);
  await _tap(tester, backupSegment);
  picker.file = PickedFile(
    name: 'not-a-backup.mmbak',
    bytes: Uint8List.fromList(List.filled(64, 7)),
  );
  await _tap(tester, key('import-pick'));
  await _pumpUntilFound(tester, key('import-backup-howto'));
  expect(
    find.text(l10n.importWrongFormat(l10n.importSourceMoneyManager)),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '48-import-backup-refused');

  // A real backup (built in memory: two accounts' worth of the tables the
  // import reads) is previewed, imported and undone.
  picker.file = PickedFile(
    name: 'money-manager.mmbak',
    bytes: await _moneyManagerBackupBytes(),
  );
  await _tap(tester, key('import-pick'));
  await _pumpUntilFound(tester, key('import-run'));
  expect(find.text(l10n.importPreviewRows('2')), findsOneWidget);
  expect(imported().length, before, reason: 'nothing is written yet');
  await takeScreenshot(binding, tester, '49-import-backup-preview');
  await _tap(tester, key('import-run'));
  await _pumpUntilFound(tester, key('import-done'));
  expect(find.text(l10n.importDone('2')), findsOneWidget);
  expect(imported().length, before + 2);
  await takeScreenshot(binding, tester, '50-import-backup-done');
  final backupBatch = imported().last.importBatchId!;
  await _tap(tester, key('import-finish'));
  await _tap(tester, key('import-undo-$backupBatch'));
  await _pumpUntilFound(tester, key('import-undo-confirm'));
  await _tap(tester, key('import-undo-confirm'));
  await _pumpUntil(
    tester,
    () =>
        key('import-leftovers').evaluate().isNotEmpty ||
        key('import-undone').evaluate().isNotEmpty,
  );
  if (key('import-leftovers').evaluate().isNotEmpty) {
    await _tap(tester, key('import-leftovers-keep'));
  }
  await _pumpUntil(tester, () => imported().length == before);

  router.go(AppRoutes.household);
  await tester.pumpAndSettle();
}

/// A small Money Manager backup (`.mmbak`, Story 9.5), written as a SQLite
/// file in memory: one account, an income and an expense.
Future<Uint8List> _moneyManagerBackupBytes() async {
  final sqlite = await loadSqlite();
  final vfs = InMemoryFileSystem(name: 'e2e-backup');
  sqlite.registerVirtualFileSystem(vfs);
  const path = '/e2e.mmbak';
  try {
    sqlite.open(path, vfs: vfs.name)
      ..execute('CREATE TABLE ASSETGROUP (uid TEXT, TYPE INTEGER)')
      ..execute(
        'CREATE TABLE ASSETS (uid TEXT, NIC_NAME VARCHAR, groupUid TEXT, '
        'currencyUid TEXT)',
      )
      ..execute(
        'CREATE TABLE ZCATEGORY (uid TEXT, NAME VARCHAR, TYPE INTEGER, '
        'STATUS INTEGER, pUid TEXT, C_IS_DEL INTEGER)',
      )
      ..execute(
        'CREATE TABLE CURRENCY (uid VARCHAR, ISO VARCHAR, MAIN_ISO VARCHAR, '
        'RATE REAL, IS_MAIN_CURRENCY INTEGER)',
      )
      ..execute(
        'CREATE TABLE INOUTCOME (AID INTEGER, uid TEXT, assetUid TEXT, '
        'ctgUid TEXT, toAssetUid TEXT, ZCONTENT VARCHAR, ZDATE VARCHAR, '
        'WDATE VARCHAR, DO_TYPE VARCHAR, ZMONEY VARCHAR, txUidTrans TEXT, '
        'ZDATA VARCHAR, IN_ZMONEY VARCHAR, txUidFee TEXT, IS_DEL INTEGER)',
      )
      ..execute("INSERT INTO ASSETGROUP VALUES ('1', 1)")
      ..execute(
        "INSERT INTO ASSETS VALUES ('a1', 'Ví sao lưu', '1', 'VND_VND')",
      )
      ..execute(
        "INSERT INTO ZCATEGORY VALUES ('c1', 'Lương sao lưu', 0, 0, NULL, 0), "
        "('c2', 'Ăn sao lưu', 1, 0, NULL, 0)",
      )
      ..execute("INSERT INTO CURRENCY VALUES ('VND_VND', 'VND', 'VND', 1, 1.0)")
      ..execute(
        'INSERT INTO INOUTCOME VALUES '
        "(1, 'tx1', 'a1', 'c1', '', 'từ sao lưu', '1790818200000', "
        "'2026-10-01', '0', '5000000.0', '', '', '5000000.0', NULL, 0), "
        "(2, 'tx2', 'a1', 'c2', '', '', '1790904600000', "
        "'2026-10-02', '1', '120000.0', '', '', '120000.0', NULL, 0)",
      )
      ..execute('PRAGMA user_version = 19')
      ..close();
    return Uint8List.fromList(vfs.fileData[path]!);
  } finally {
    sqlite.unregisterVirtualFileSystem(vfs);
  }
}

/// Stories 5.1 and 5.2, the export sheet (S19) from its three ways in;
/// JSON from Settings only, read back. Ends on the hub.
Future<void> _export(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
  _KeptFiles kept,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final sheet = find.byType(ExportSheet);
  final run = find.byKey(const ValueKey('export-run'));
  // The hub has no bottom bar: a tab opens by its address there.
  Future<void> goTab(AppDestination destination) =>
      _openTab(tester, l10n, destination);
  Future<List<ExportFile>> exported(int before) async {
    await _pumpUntil(tester, () => kept.shares.length > before);
    await _pumpUntil(tester, () => sheet.evaluate().isEmpty);
    await tester.pumpAndSettle();
    return kept.shares.last;
  }

  // 1. Sổ › ⋮ › Xuất: Excel and the period of the book by default.
  await goTab(AppDestination.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  final range = container.read(bookViewProvider)!.range;
  await _tap(tester, find.byKey(const ValueKey('book-more')));
  await _tap(tester, find.byKey(const ValueKey('book-export')));
  await _pumpUntilFound(tester, sheet);
  expect(find.text(l10n.exportTitle), findsOneWidget);
  await takeScreenshot(binding, tester, '32a-export-sheet');

  // 2. CSV, then the main button: three files of that range.
  await _tap(tester, find.byKey(const ValueKey('export-format-csv')));
  await takeScreenshot(binding, tester, '32b-export-csv');
  var before = kept.shares.length;
  await _tap(tester, run);
  final csv = await exported(before);
  final name = 'ourmoney-${range.first.iso}_${range.last.iso}';
  expect(
    [for (final file in csv) file.name],
    ['$name-transactions.csv', '$name-accounts.csv', '$name-categories.csv'],
  );
  expect({for (final file in csv) file.mimeType}, {csvMimeType});
  final lines = utf8.decode(csv.first.bytes.sublist(3)).split('\r\n')
    ..removeLast();
  expect(
    lines.first,
    startsWith(
      '${l10n.exportColumnDate},${l10n.exportColumnTime},'
      '${l10n.exportColumnKind},${l10n.exportColumnAmount}',
    ),
  );
  // The ID is the second to last column: the event (Story 15.3) follows it.
  // One row per transaction the book shows in the range, but for the fee
  // of a transfer that is a row too (it is on that row).
  final snapshot = container.read(ledgerStoreProvider)!.current.snapshot;
  final shown = [
    for (final transaction in snapshot.transactions)
      if (ledgerVisibility(transaction, snapshot).isShown &&
          range.contains(transaction.occurredOn))
        transaction,
  ];
  final transferIds = {
    for (final transaction in shown)
      if (transaction is Transfer) transaction.id,
  };
  final fees = shownFeesOf(snapshot);
  final rows = [
    for (final transaction in shown)
      if (!(transaction is Expense &&
          transferIds.contains(transaction.feeOf) &&
          fees[transaction.feeOf]?.id == transaction.id))
        transaction.id,
  ];
  expect(rows, isNotEmpty);
  expect(lines, hasLength(rows.length + 1));
  for (final id in rows) {
    expect(lines.where((line) => line.contains(',$id,')), hasLength(1));
  }
  // Story 6.4: the transfer to Lan's private funds (Story 6.3) is "Quỹ
  // riêng" in the file, never with a name or her membership ID.
  final toMemberFunds = [
    for (final transaction in shown)
      if (transaction case final Transfer transfer
          when transfer.to is PrivateFundOf)
        transfer,
  ];
  expect(toMemberFunds, isNotEmpty);
  final csvText = [for (final file in csv) utf8.decode(file.bytes)].join('\n');
  for (final transfer in toMemberFunds) {
    final line = lines.singleWhere((line) => line.contains(',${transfer.id},'));
    expect(line, contains(',${l10n.exportPrivateFund},'));
    final membershipId = (transfer.to as PrivateFundOf).membershipId;
    expect(csvText, isNot(contains(membershipId)));
  }
  expect(csvText, isNot(contains(l10n.bookPrivateFundOf(_lanName))));
  expect(csvText, isNot(contains(l10n.bookPrivateFundOf('').trim())));

  // 3. Báo cáo › Xuất, Excel: one workbook of four sheets.
  await goTab(AppDestination.reports);
  await _pumpUntilFound(tester, find.byKey(const ValueKey('reports-summary')));
  await _tap(tester, find.byKey(const ValueKey('reports-more')));
  await _tap(tester, find.byKey(const ValueKey('reports-export')));
  await _pumpUntilFound(tester, sheet);
  await takeScreenshot(binding, tester, '32c-export-reports');
  before = kept.shares.length;
  await _tap(tester, run);
  final xlsx = (await exported(before)).single;
  expect(xlsx.name, endsWith('.xlsx'));
  expect(xlsx.mimeType, xlsxMimeType);
  final workbook = ZipDecoder().decodeBytes(xlsx.bytes);
  final sheets = utf8.decode(workbook.findFile('xl/workbook.xml')!.content);
  for (final title in [
    l10n.exportSheetTransactions,
    l10n.exportSheetAccounts,
    l10n.exportSheetCategories,
    l10n.exportSheetInfo,
  ]) {
    expect(sheets, contains('name="$title"'));
  }
  expect(workbook.findFile('xl/worksheets/sheet4.xml'), isNotNull);

  // 4. Cài đặt › Dữ liệu › "Xuất Excel, CSV, JSON" opens the sheet; "Đóng".
  router.go(AppDestination.settings.path);
  await _pumpUntilFound(tester, find.byKey(const ValueKey('settings-export')));
  await _tap(tester, find.byKey(const ValueKey('settings-export')));
  await _pumpUntilFound(tester, sheet);
  await takeScreenshot(binding, tester, '32d-export-settings');
  await _tap(
    tester,
    find.descendant(of: sheet, matching: find.text(l10n.commonClose)),
  );
  expect(sheet, findsNothing);

  // 5. Story 5.2: again, JSON: "Khoảng" hides, and the main button makes
  // one .json file that reads back with every entity of the ledger and
  // the same balances.
  await _tap(tester, find.byKey(const ValueKey('settings-export')));
  await _pumpUntilFound(tester, sheet);
  await _tap(tester, find.byKey(const ValueKey('export-format-json')));
  expect(find.text(l10n.exportRangeHeading), findsNothing);
  expect(find.text(l10n.exportRunJson(l10n.exportRangeAll)), findsOneWidget);
  await takeScreenshot(binding, tester, '32e-export-json');
  before = kept.shares.length;
  await _tap(tester, run);
  final json = (await exported(before)).single;
  expect(json.name, endsWith('.json'));
  expect(json.name, startsWith('ourmoney-all-'));
  expect(json.mimeType, jsonMimeType);
  final read = switch (decodeLedgerJson(
    utf8.decode(json.bytes),
    membershipId: 'e2e-reader',
  )) {
    Ok(:final value) => value.snapshot,
    Err(:final error) => fail('the JSON file does not read back: $error'),
  };
  final ledger = container.read(ledgerStoreProvider)!.current.snapshot;
  expect(read.accountGroups.length, ledger.accountGroups.length);
  expect(read.accounts.length, ledger.accounts.length);
  expect(read.categories.length, ledger.categories.length);
  expect(read.transactions.length, ledger.transactions.length);
  expect(read.templates.length, ledger.templates.length);
  expect(read.history.length, ledger.history.length);
  expect(
    {for (final transaction in read.transactions) transaction.id},
    {for (final transaction in ledger.transactions) transaction.id},
  );
  expect(accountBalances(read), accountBalances(ledger));
  // Story 6.4: the transfer to Lan's private funds is `pf:<n>`, never her
  // membership ID or name; the exporter's own private fund (Story 6.1,
  // deleted since) is in the file, in the private zone.
  final jsonText = utf8.decode(json.bytes);
  final document = jsonDecode(jsonText) as Map<String, Object?>;
  Iterable<Map<String, Object?>> entities(String key) =>
      (document[key]! as List<Object?>).cast<Map<String, Object?>>();
  for (final transfer in toMemberFunds) {
    final stored = entities('transactions')
        .singleWhere((item) => item['id'] == transfer.id);
    expect(stored['to_account_id'], startsWith(privateFundAliasPrefix));
    final membershipId = (transfer.to as PrivateFundOf).membershipId;
    expect(jsonText, isNot(contains(membershipId)));
  }
  expect(jsonText, isNot(contains(l10n.bookPrivateFundOf(_lanName))));
  expect(jsonText, isNot(contains(l10n.bookPrivateFundOf('').trim())));
  final ownFunds = entities('accounts')
      .where((item) => item['name'] == _privateFundName);
  expect(ownFunds, isNotEmpty);
  expect(ownFunds.map((item) => item['zone']), everyElement('private'));
  // Its only private fund is deleted, so it has no default receiving fund.
  expect(document.containsKey('default_receiving_fund_id'), isTrue);
  expect(document['default_receiving_fund_id'], isNull);

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HouseholdHub));
}

/// The name of the test household [_deleteTestHousehold] makes and deletes.
const String _deletedHouseholdName = 'Nhà E2E xoá';

/// The name of the test household [_deleteTestHousehold] sees deleted as
/// another member would.
const String _deletedHouseholdName2 = 'Nhà E2E xoá 2';

/// Story 5.3 on the Emulator, for the owner signed in with [password] on
/// the hub of "Nhà E2E": S9 › "Tạo Hộ mới" makes "Nhà E2E xoá"; its S21
/// ends with "Xoá Hộ", whose step 1 names the household and the member
/// count and whose step 2 asks for the password when the last sign-in is
/// too old. "Xoá Hộ" deletes it: the device is cleared without the "đã bị
/// xoá" notice and the app starts again on "Nhà E2E"; the server has no
/// `households/<hid>` any more. Then "Nhà E2E xoá 2" is deleted as seen
/// from another member's device: the "đã bị xoá" notice, "Đã hiểu", and
/// the app starts again on "Nhà E2E". Ends on the hub.
///
/// Android only: the restart reloads the page on web, which the test
/// cannot follow (as in [_removeAndLeave]).
Future<void> _deleteTestHousehold(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String password,
}) async {
  ProviderContainer container() =>
      ProviderScope.containerOf(tester.element(find.byType(OurMoneyApp)));
  final sheet = find.byType(HouseholdSwitcherSheet);
  Finder inSheet(Finder matching) =>
      find.descendant(of: sheet, matching: matching);
  Finder chip(String role) =>
      find.descendant(of: find.byType(RoleChip), matching: find.text(role));
  Finder switcherWith(String name) => find.descendant(
    of: find.byType(HouseholdSwitcher),
    matching: find.text(name),
  );
  final step1 = find.byKey(const ValueKey('delete-household-step-1'));
  final step2 = find.byKey(const ValueKey('delete-household-step-2'));

  // Makes the household [name] through S9 › "Tạo Hộ mới" and opens it, as
  // its owner; returns its ID. S9 opens from the switcher on Home's top bar:
  // the hub has none since the compact layout (Stories 4.13-4.19).
  Future<String> create(String name) async {
    container().read(routerProvider).go(AppRoutes.home);
    await _pumpUntilFound(tester, find.byType(HouseholdSwitcher));
    await _tap(tester, find.byType(HouseholdSwitcher));
    await _pumpUntilFound(
      tester,
      inSheet(find.text(l10n.householdSwitcherCreate)),
    );
    await _tap(tester, inSheet(find.text(l10n.householdSwitcherCreate)));
    await _pumpUntilFound(tester, find.byType(CreateHouseholdScreen));
    await tester.enterText(find.byType(TextFormField), name);
    await tester.pumpAndSettle();
    await _tap(tester, find.text(l10n.createHouseholdSubmit).last);
    await _pumpUntilFound(
      tester,
      switcherWith(name),
      timeout: const Duration(seconds: 60),
    );
    await _pumpUntilFound(tester, chip(l10n.roleOwner));
    return container().read(currentHouseholdIdProvider).value!;
  }

  // A household to delete, as its owner.
  final householdId = await create(_deletedHouseholdName);
  final rest = FirestoreRest(_emulator.emulatorHost!);
  expect(await rest.get('$householdsCollection/$householdId'), isNotNull);

  // S21 › "Xoá Hộ": step 1, then step 2.
  container().read(routerProvider).go(AppRoutes.householdMembers);
  await _pumpUntilFound(tester, find.byType(MembersScreenBody));
  final delete = find.byKey(const ValueKey('delete-household'));
  await _pumpUntilFound(tester, delete);
  await tester.ensureVisible(delete);
  await tester.pumpAndSettle();
  await _tap(tester, delete);
  await _pumpUntilFound(tester, step1);
  expect(
    find.descendant(
      of: step1,
      matching: find.text(l10n.deleteHouseholdTitle(_deletedHouseholdName)),
    ),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: step1,
      matching: find.textContaining(l10n.deleteHouseholdMembersBody(1)),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '33a-delete-household-step-1');
  await _tap(tester, find.byKey(const ValueKey('delete-household-continue')));
  await _pumpUntilFound(tester, step2);
  final confirm = find.byKey(const ValueKey('delete-household-confirm'));
  await _pumpUntil(
    tester,
    () => tester.widget<TextButton>(confirm).onPressed != null,
  );
  final passwordField = find.byKey(const ValueKey('delete-household-password'));
  if (passwordField.evaluate().isNotEmpty) {
    await tester.enterText(
      find.descendant(of: passwordField, matching: find.byType(TextField)),
      password,
    );
    await tester.pumpAndSettle();
  }
  await takeScreenshot(binding, tester, '33b-delete-household-step-2');
  await _tap(tester, confirm);

  // The device is cleared, then the app starts again on "Nhà E2E". When the
  // Firestore Emulator fails the Command's answer (see below) and also
  // breaks the device's listen stream, the tombstone arrives only after
  // S21 took the failure: then it brings "Hộ Nhà E2E xoá đã bị xoá", as
  // when the answer is lost, and "Đã hiểu" goes on the same way.
  final ownNotice = find.text(
    l10n.householdDeletedTitle(_deletedHouseholdName),
  );
  await _pumpUntil(
    tester,
    () =>
        switcherWith(_householdName).evaluate().isNotEmpty ||
        ownNotice.evaluate().isNotEmpty,
    timeout: const Duration(seconds: 90),
  );
  if (ownNotice.evaluate().isNotEmpty) {
    debugPrint('deleteHousehold answered with an error: the notice showed');
    await _tap(tester, find.text(l10n.householdExitConfirm));
  }
  await _pumpUntilFound(
    tester,
    switcherWith(_householdName),
    timeout: const Duration(seconds: 90),
  );
  await _pumpUntilFound(tester, chip(l10n.roleOwner));
  expect(
    find.text(l10n.householdDeletedTitle(_deletedHouseholdName)),
    findsNothing,
  );
  // The job ends `done` on the server. The Firestore Emulator (not
  // Firestore) can fail a commit after writing it while the device closes
  // a listen stream that watches the written documents ("Stream is already
  // completed" in firestore-debug.log): then the Command answers `internal`
  // and the app's retries, sent while the device is being cleared, can stop
  // before the last delete, with this member document gone and nothing left
  // for the app to resume from. The test then sends `deleteHousehold` again
  // as the owner, as those retries do, which continues the job.
  final job = '$_jobsCollection/delete_household:$householdId';
  Future<bool> jobDone(Duration timeout) async {
    final deadline = DateTime.now().add(timeout);
    while ((await rest.get(job))?['status'] != 'done') {
      if (DateTime.now().isAfter(deadline)) return false;
      await tester.pump(const Duration(milliseconds: 500));
    }
    return true;
  }

  // The Emulator applies the deletes of each call but can answer them with
  // an error again, so every call gets further: it is sent every 15
  // seconds, for up to 5 minutes.
  final resendUntil = DateTime.now().add(const Duration(minutes: 5));
  while (!await jobDone(const Duration(seconds: 15))) {
    if (DateTime.now().isAfter(resendUntil)) {
      fail('$job is still running after the retries');
    }
    final again = await container().read(deleteHouseholdProvider)(householdId);
    debugPrint('$job still running: sent it again, $again');
  }
  expect(await rest.get('$householdsCollection/$householdId'), isNull);
  expect(
    await rest.listIds('$householdsCollection/$householdId/$membersCollection'),
    isEmpty,
  );

  // As on the device of another member: a household deleted while it is
  // open. "Nhà E2E xoá 2" gets the tombstone `deleteHousehold` writes on
  // this member document before its hard delete (`household_deleted_at`):
  // "Hộ Nhà E2E xoá 2 đã bị xoá" over the app, without "Xuất ra file" as
  // nothing waits; "Đã hiểu" clears the device and the app starts again on
  // "Nhà E2E".
  final otherId = await create(_deletedHouseholdName2);
  final uid = FirebaseAuth.instance.currentUser!.uid;
  final deletedAt = DateTime.now().toUtc();
  await _mergeOnEmulator(
    rest,
    '$householdsCollection/$otherId/$membersCollection/$uid',
    {'household_deleted_at': deletedAt},
  );
  final deletedTitle = find.text(
    l10n.householdDeletedTitle(_deletedHouseholdName2),
  );
  await _pumpUntilFound(tester, deletedTitle);
  expect(find.text(l10n.householdDeletedBody), findsOneWidget);
  expect(find.byKey(const ValueKey('household-exit-export')), findsNothing);
  expect(find.byType(AppShell), findsNothing);
  await takeScreenshot(binding, tester, '33c-household-deleted-elsewhere');
  await _tap(tester, find.text(l10n.householdExitConfirm));
  await _pumpUntilFound(
    tester,
    switcherWith(_householdName),
    timeout: const Duration(seconds: 90),
  );
  await _pumpUntilFound(tester, chip(l10n.roleOwner));
  expect(deletedTitle, findsNothing);
  // The household's own tombstone, now that nothing on the device reads
  // it: `deleteAccount` (Story 5.4) then leaves this household to its job.
  await _mergeOnEmulator(rest, '$householdsCollection/$otherId', {
    'deleted_at': deletedAt,
  });

  // Back to the hub.
  container().read(routerProvider).go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HouseholdHub));
}

/// The server jobs of `deleteHousehold` and `deleteAccount`.
const String _jobsCollection = 'jobs';

/// Sets the moment fields [moments] on the document at [path] (with the
/// Emulator's `Bearer owner`, as the Command would). The Firestore Emulator
/// can answer the commit with an error after writing it, when a listen
/// stream of the device loses targets to the Rules ("Stream is already
/// completed" in firestore-debug.log): the fields on the server are checked
/// instead of the answer.
Future<void> _mergeOnEmulator(
  FirestoreRest rest,
  String path,
  Map<String, DateTime> moments,
) async {
  final mask = moments.keys.map((key) => 'updateMask.fieldPaths=$key');
  final response = await http.patch(
    Uri.parse('$_firestoreRest/$path?${mask.join('&')}'),
    headers: _ownerHeaders,
    body: jsonEncode({
      'fields': {
        for (final MapEntry(:key, :value) in moments.entries)
          key: {'timestampValue': value.toUtc().toIso8601String()},
      },
    }),
  );
  if (response.statusCode != 200) {
    debugPrint('merge $path: ${response.statusCode} ${response.body}');
  }
  final written = await rest.get(path);
  for (final key in moments.keys) {
    expect(written?[key], isNotNull, reason: '$key on $path');
  }
}

/// Story 5.4: S34 › "Withdraw consent" (screenshot): error reports off
/// records `error_reports: false` and stops [reporter] (screenshot), on
/// again records `true` and starts it; closed. Then "Delete account":
/// step 1 (screenshot), step 2 (signing in again with [password] when
/// asked; screenshot), and the app is on S1, signed out, with
/// `users/{uid}` holding `deleted_at` on the server and the job
/// `delete_account:{uid}` done.
Future<void> _deleteAccount(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String uid,
  required String email,
  required String password,
  required ConsentGatedErrorReporter reporter,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  container.read(routerProvider).go(AppRoutes.settings);
  await _pumpUntilFound(tester, find.byType(SettingsScreen));

  // Withdraw consent: the sheet, then closed without a change.
  final withdrawRow = find.byKey(const ValueKey('settings-withdraw-consent'));
  await _pumpUntilFound(tester, withdrawRow);
  await _tap(tester, withdrawRow);
  final sheet = find.byKey(const ValueKey('withdraw-consent-sheet'));
  await _pumpUntilFound(tester, sheet);
  expect(
    find.descendant(
      of: sheet,
      matching: find.text(l10n.withdrawConsentCoreTitle),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '34a-withdraw-consent');

  // Error reports (on since S2) off, then on again: one new record each,
  // and the collection follows.
  final errorReports = find.byKey(
    const ValueKey('withdraw-consent-error-reports'),
  );
  Future<List<bool>> errorReportChoices() async {
    final records = await FirebaseFirestore.instance
        .collection(consentsCollection)
        .where('uid', isEqualTo: uid)
        .where('purpose', isEqualTo: 'error_reports')
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 20));
    return [for (final doc in records.docs) doc.get('accepted') as bool];
  }

  bool switchOn() => tester
      .widget<SwitchListTile>(
        find.descendant(
          of: errorReports,
          matching: find.byType(SwitchListTile),
        ),
      )
      .value;
  int refusals(List<bool> choices) =>
      choices.where((accepted) => !accepted).length;
  expect(switchOn(), isTrue);
  expect(reporter.isCollectionEnabled, isTrue);
  final recordsBefore = await errorReportChoices();
  await _tap(tester, errorReports);
  await _pumpUntil(tester, () => !reporter.isCollectionEnabled);
  await _pumpUntil(tester, () => !switchOn());
  expect(find.byKey(const ValueKey('withdraw-consent-error')), findsNothing);
  final recordsOff = await errorReportChoices();
  expect(recordsOff, hasLength(recordsBefore.length + 1));
  expect(refusals(recordsOff), refusals(recordsBefore) + 1);
  await takeScreenshot(binding, tester, '34a2-withdraw-error-reports-off');
  await _tap(tester, errorReports);
  await _pumpUntil(tester, () => reporter.isCollectionEnabled);
  await _pumpUntil(tester, switchOn);
  expect(await errorReportChoices(), hasLength(recordsBefore.length + 2));

  await _tap(
    tester,
    find.descendant(of: sheet, matching: find.text(l10n.commonClose)),
  );
  await _pumpUntil(tester, () => sheet.evaluate().isEmpty);

  // Delete account: step 1, then step 2.
  final step1 = find.byKey(const ValueKey('delete-account-step-1'));
  final step2 = find.byKey(const ValueKey('delete-account-step-2'));
  await _tap(tester, find.byKey(const ValueKey('settings-delete-account')));
  await _pumpUntilFound(tester, step1);
  final goOn = find.byKey(const ValueKey('delete-account-continue'));
  await _pumpUntil(
    tester,
    () => tester.widget<TextButton>(goOn).onPressed != null,
  );
  expect(
    find.descendant(
      of: step1,
      matching: find.textContaining(l10n.deleteUserAccountDeletedBody),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '34b-delete-account-step-1');
  await _tap(tester, goOn);
  await _pumpUntilFound(tester, step2);
  final confirm = find.byKey(const ValueKey('delete-account-confirm'));
  await _pumpUntil(
    tester,
    () => tester.widget<TextButton>(confirm).onPressed != null,
  );
  final passwordField = find.byKey(const ValueKey('delete-account-password'));
  if (passwordField.evaluate().isNotEmpty) {
    await tester.enterText(
      find.descendant(of: passwordField, matching: find.byType(TextField)),
      password,
    );
    await tester.pumpAndSettle();
  }
  await takeScreenshot(binding, tester, '34c-delete-account-step-2');
  await _tap(tester, confirm);

  final rest = FirestoreRest(_emulator.emulatorHost!);

  // The job ends `done`, the Auth account gone with it. As for "Xoá Hộ"
  // (see [_deleteTestHousehold]), the Firestore Emulator can fail the
  // Command's commit after writing it while the device closes a listen
  // stream, and the app's retries while the device is cleared; the test
  // then sends `deleteAccount` again as the user, as those retries do (no
  // recent sign-in needed to continue the job), every 15 seconds for up
  // to 5 minutes: each call gets further, as the Emulator applies the
  // deletes it answers with an error.
  final job = '$_jobsCollection/delete_account:$uid';
  Future<bool> jobDone(Duration timeout) async {
    final deadline = DateTime.now().add(timeout);
    while ((await rest.get(job))?['status'] != 'done') {
      if (DateTime.now().isAfter(deadline)) return false;
      await tester.pump(const Duration(milliseconds: 500));
    }
    return true;
  }

  final resendUntil = DateTime.now().add(const Duration(minutes: 5));
  while (!await jobDone(const Duration(seconds: 15))) {
    if (DateTime.now().isAfter(resendUntil)) {
      fail('$job is still running after the retries');
    }
    final answer = await _callAsOnEmulator(
      deleteAccountCommand,
      email: email,
      password: password,
      data: const {'new_owners': <String, Object?>{}},
    );
    debugPrint('$job still running: sent it again, $answer');
  }

  // The device is cleared and the app is on S1.
  await _pumpUntilFound(
    tester,
    find.byType(SignInScreen),
    timeout: const Duration(seconds: 90),
  );
  expect(FirebaseAuth.instance.currentUser, isNull);
  await takeScreenshot(binding, tester, '34d-account-deleted');
  final user = await rest.get('$usersCollection/$uid');
  expect(user?['deleted_at'], isNotNull);
}

/// Calls the Command [name] with [data] on the Functions Emulator as the
/// email account [email] (an ID token from the Auth Emulator), without
/// signing in on the device; returns the status code and body.
Future<String> _callAsOnEmulator(
  String name, {
  required String email,
  required String password,
  required Map<String, Object?> data,
}) async {
  final host = _emulator.emulatorHost!;
  final signIn = await http.post(
    Uri.parse(
      'http://$host:${EmulatorPorts.auth}/identitytoolkit.googleapis.com/'
      'v1/accounts:signInWithPassword?key=fake-api-key',
    ),
    headers: const {'Content-Type': 'application/json'},
    body: jsonEncode({
      'email': email,
      'password': password,
      'returnSecureToken': true,
    }),
  );
  expect(signIn.statusCode, 200, reason: signIn.body);
  final idToken =
      (jsonDecode(signIn.body) as Map<String, Object?>)['idToken']! as String;
  final response = await http.post(
    Uri.parse(
      'http://$host:${EmulatorPorts.functions}/$emulatorProjectId/'
      '$functionsRegion/$name',
    ),
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $idToken',
    },
    body: jsonEncode({'data': data}),
  );
  return '${response.statusCode} ${response.body}';
}

/// Story 5.5: opens S8 (`/delete-account`) with the app's router, outside
/// the navigation shell (screenshot). Signed out with an account that was
/// deleted on the server (Android, after [_deleteAccount]), signing in with
/// [email] and [password] says "wrong email or password" (screenshot);
/// signed out otherwise (web, where Firestore waits for a page reload), it
/// does not sign in. Signed in, it shows "Delete account" (screenshot),
/// which is not tapped.
///
/// With [canDelete] (the Command `deleteAccount` is loaded), a fresh email
/// account made on the Auth Emulator then signs in on S8 and is deleted
/// there: "Delete account", step 1, step 2 (the password when asked), and
/// S8 says the account is deleted (screenshots at each step).
Future<void> _publicDeletePage(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding, {
  required String email,
  required String password,
  bool canDelete = false,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final page = find.byKey(const ValueKey('public-delete-account'));
  final start = find.byKey(const ValueKey('public-delete-account-start'));
  final signIn = find.byKey(const ValueKey('public-delete-account-sign-in'));
  container.read(routerProvider).go(AppRoutes.deleteAccount);
  await _pumpUntilFound(tester, page);
  await _pumpUntil(
    tester,
    () => start.evaluate().isNotEmpty || signIn.evaluate().isNotEmpty,
  );
  expect(find.byType(AppShell), findsNothing);
  expect(
    container.read(routerProvider).state.uri.path,
    AppRoutes.deleteAccount,
  );
  await takeScreenshot(binding, tester, '35a-public-delete-account');

  if (start.evaluate().isNotEmpty) {
    expect(FirebaseAuth.instance.currentUser, isNotNull);
    await takeScreenshot(
      binding,
      tester,
      '35b-public-delete-account-signed-in',
    );
    return;
  }
  if (kIsWeb) return;

  // The account deleted by Story 5.4 cannot sign in any more.
  final fields = find.descendant(of: page, matching: find.byType(TextField));
  await tester.enterText(fields.at(0), email);
  await tester.enterText(fields.at(1), password);
  await _tap(tester, signIn);
  await _pumpUntilFound(tester, find.byType(AuthErrorBanner));
  final l10n = AppLocalizations.of(tester.element(page));
  expect(find.text(l10n.authWrongCredentials), findsOneWidget);
  expect(FirebaseAuth.instance.currentUser, isNull);
  expect(start, findsNothing);
  await takeScreenshot(binding, tester, '35b-public-delete-account-wrong');
  if (!canDelete) return;

  // A fresh account signs in on S8 and deletes itself there.
  final freshEmail =
      's8-${DateTime.now().microsecondsSinceEpoch}@ourmoney.test';
  const freshPassword = 'S8-secret-1';
  final freshUid = await _signUpOnAuthEmulator(freshEmail, freshPassword);
  await tester.enterText(fields.at(0), freshEmail);
  await tester.enterText(fields.at(1), freshPassword);
  // A snackbar of the steps before (a failed `deleteAccount` answer of the
  // Emulator, retried) covers the button until it goes.
  await _pumpUntil(tester, () => find.byType(SnackBar).evaluate().isEmpty);
  await _tap(tester, signIn);
  await _pumpUntilFound(tester, start);
  expect(FirebaseAuth.instance.currentUser?.uid, freshUid);
  await takeScreenshot(binding, tester, '35c-public-delete-account-signed-in');

  final step1 = find.byKey(const ValueKey('delete-account-step-1'));
  final step2 = find.byKey(const ValueKey('delete-account-step-2'));
  await _tap(tester, start);
  await _pumpUntilFound(tester, step1);
  final goOn = find.byKey(const ValueKey('delete-account-continue'));
  await _pumpUntil(
    tester,
    () => tester.widget<TextButton>(goOn).onPressed != null,
  );
  await takeScreenshot(binding, tester, '35d-public-delete-account-step-1');
  await _tap(tester, goOn);
  await _pumpUntilFound(tester, step2);
  final confirm = find.byKey(const ValueKey('delete-account-confirm'));
  await _pumpUntil(
    tester,
    () => tester.widget<TextButton>(confirm).onPressed != null,
  );
  final passwordField = find.byKey(const ValueKey('delete-account-password'));
  if (passwordField.evaluate().isNotEmpty) {
    await tester.enterText(
      find.descendant(of: passwordField, matching: find.byType(TextField)),
      freshPassword,
    );
    await tester.pumpAndSettle();
  }
  await takeScreenshot(binding, tester, '35e-public-delete-account-step-2');
  await _tap(tester, confirm);

  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('public-delete-account-done')),
    timeout: const Duration(seconds: 90),
  );
  expect(FirebaseAuth.instance.currentUser, isNull);
  expect(
    container.read(routerProvider).state.uri.path,
    AppRoutes.deleteAccount,
  );
  await takeScreenshot(binding, tester, '35f-public-delete-account-done');
  final user = await FirestoreRest(_emulator.emulatorHost!)
      .get('$usersCollection/$freshUid');
  expect(user?['deleted_at'], isNotNull);
}

/// Creates the email account [email] with [password] on the Auth Emulator
/// (its REST `accounts:signUp`, no sign-in on the device); returns its uid.
Future<String> _signUpOnAuthEmulator(String email, String password) async {
  final response = await http.post(
    Uri.parse(
      'http://${_emulator.emulatorHost}:${EmulatorPorts.auth}/'
      'identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-api-key',
    ),
    headers: const {'Content-Type': 'application/json'},
    body: jsonEncode({
      'email': email,
      'password': password,
      'returnSecureToken': true,
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
  return (jsonDecode(response.body) as Map<String, Object?>)['localId']!
      as String;
}

/// Story 3.18 on the Emulator, from the hub of [householdId] (expenses made
/// by the steps before): S30 › the menu of a category with expenses › the
/// delete screen, "Chuyển sang" another category, "Chuyển và xoá"; the
/// expense total does not change, the server has the category with
/// `replaced_by` and the expenses as they were written; "Hoàn tác" restores
/// it. Then an empty category: the menu › the dialog › "Xoá".
Future<void> _deleteCategory(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final store = container.read(ledgerStoreProvider)!;
  LedgerSnapshot snapshot() => store.current.snapshot;
  int expenseTotal() => snapshot().transactions
      .whereType<Expense>()
      .where((expense) => ledgerVisibility(expense, snapshot()).isShown)
      .fold(0, (total, expense) => total + expense.amount.minor);
  final used = snapshot().categories.firstWhere(
    (category) =>
        category.deletedAt == null &&
        category.kind == CategoryKind.expense &&
        categoryDeletionImpact(snapshot(), category.id).transactionCount > 0,
  );
  final receiver = replacementChoices(snapshot(), used.id).first;
  final transaction = snapshot().transactions.whereType<Expense>().firstWhere(
    (expense) =>
        effectiveCategoryId(expense.categoryId, {
          for (final category in snapshot().categories) category.id: category,
        }) ==
        used.id,
  );
  final total = expenseTotal();
  String categoryPath(String id) =>
      '$householdsCollection/$householdId/categories/$id';

  Future<Map<String, Map<String, Object?>>> serverCategoryWhere(
    String id,
    bool Function(Map<String, Map<String, Object?>> fields) test,
  ) async {
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (true) {
      final fields = await _readDocument(categoryPath(id));
      if (test(fields) || DateTime.now().isAfter(deadline)) return fields;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  // 1. S30 from the hub, the menu of the category with expenses › "Xoá":
  // the delete screen with the count.
  await _tap(
    tester,
    find.descendant(
      of: find.byType(HubLinkRow),
      matching: find.text(l10n.navCategories),
    ),
  );
  await _pumpUntilFound(tester, find.byType(CategoriesBody));
  final menu = find.byKey(ValueKey('category-menu-${used.id}'));
  await _pumpUntilFound(tester, menu);
  await _tap(tester, menu);
  await _tap(tester, find.byKey(ValueKey('category-menu-delete-${used.id}')));
  await _pumpUntilFound(tester, find.byType(DeleteCategoryScreen));
  expect(router.state.uri.path, AppRoutes.deleteCategory(used.id));
  final count = categoryDeletionImpact(snapshot(), used.id).transactionCount;
  expect(find.text(l10n.categoryDeleteTransactions(count)), findsOneWidget);
  final submit = find.byKey(const ValueKey('category-delete-submit'));
  expect(tester.widget<FilledButton>(submit).onPressed, isNull);
  await takeScreenshot(binding, tester, '19e-category-delete');

  // 2. "Chuyển sang" › the receiver › "Chuyển và xoá": back on S30 with the
  // snackbar, the total is the same, the server has `replaced_by`.
  await _tap(tester, find.byKey(const ValueKey('category-delete-target')));
  await _pumpUntilFound(
    tester,
    find.byKey(ValueKey('category-delete-choice-${receiver.id}')),
  );
  await _tap(
    tester,
    find.byKey(ValueKey('category-delete-choice-${receiver.id}')),
  );
  await _pumpUntil(
    tester,
    () => tester.widget<FilledButton>(submit).onPressed != null,
  );
  await takeScreenshot(binding, tester, '19f-category-delete-target');
  await _tap(tester, submit);
  await _pumpUntilFound(tester, find.byType(CategoriesBody));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('category-deleted-snackbar')),
  );
  expect(find.byKey(ValueKey('category-row-${used.id}')), findsNothing);
  expect(expenseTotal(), total);
  expect(
    (snapshot().transaction(transaction.id)! as Expense).categoryId,
    receiver.id,
  );
  await takeScreenshot(binding, tester, '19g-category-deleted');
  final stored = await serverCategoryWhere(
    used.id,
    (fields) => fields['replaced_by']?.containsKey('stringValue') ?? false,
  );
  expect(stored['replaced_by']?['stringValue'], receiver.id);
  expect(stored['deleted_at']?.containsKey('timestampValue'), isTrue);
  expect(stored['write_op']?['stringValue'], 'delete');
  final expensePath =
      '$householdsCollection/$householdId/transactions/${transaction.id}';
  final storedExpense = await _readDocument(expensePath);
  expect(storedExpense['category_id']?['stringValue'], isNot(receiver.id));

  // 3. "Hoàn tác": the category and its expenses are back.
  await _tap(tester, find.byKey(const ValueKey('category-delete-undo')));
  await _pumpUntilFound(
    tester,
    find.byKey(ValueKey('category-row-${used.id}')),
  );
  expect(expenseTotal(), total);
  expect(
    (snapshot().transaction(transaction.id)! as Expense).categoryId,
    isNot(receiver.id),
  );
  final restored = await serverCategoryWhere(
    used.id,
    (fields) => fields['deleted_at']?.containsKey('nullValue') ?? false,
  );
  expect(restored['replaced_by']?.containsKey('nullValue'), isTrue);
  expect(restored['write_op']?['stringValue'], 'restore');

  // 4. A category with no expense: the dialog, "Xoá", the server has it
  // deleted with no receiver.
  final empty = snapshot().categories.firstWhere(
    (category) =>
        category.deletedAt == null &&
        category.kind == CategoryKind.expense &&
        !category.hidden &&
        category.id != used.id &&
        categoryDeletionImpact(snapshot(), category.id).transactionCount == 0 &&
        liveChildrenOf(snapshot(), category.id).isEmpty,
  );
  final emptyMenu = find.byKey(ValueKey('category-menu-${empty.id}'));
  await tester.scrollUntilVisible(
    emptyMenu,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await _tap(tester, emptyMenu);
  await _tap(tester, find.byKey(ValueKey('category-menu-delete-${empty.id}')));
  await _pumpUntilFound(
    tester,
    find.text(l10n.categoryDeleteTitle(empty.name)),
  );
  await takeScreenshot(binding, tester, '19h-category-delete-confirm');
  await _tap(tester, find.byKey(const ValueKey('category-delete-confirm')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('category-deleted-snackbar')),
  );
  expect(find.byKey(ValueKey('category-row-${empty.id}')), findsNothing);
  final emptyStored = await serverCategoryWhere(
    empty.id,
    (fields) => fields['deleted_at']?.containsKey('timestampValue') ?? false,
  );
  expect(emptyStored['deleted_at']?.containsKey('timestampValue'), isTrue);
  expect(emptyStored['replaced_by']?.containsKey('nullValue'), isTrue);

  // The snackbar of the last delete would sit over the next screen's bottom
  // bar; the user lets it go, the test dismisses it.
  ScaffoldMessenger.of(tester.element(find.byType(CategoriesBody)))
      .hideCurrentSnackBar();
  await tester.pumpAndSettle();

  // Back to the hub.
  await _tap(tester, find.byType(BackButton));
}

/// Story 3.16: hub › Tài khoản tiền › "Ví E2E" (S26) › "Sửa" (S25) ›
/// "Xoá Tài khoản tiền": the dialog says how many transactions and names
/// Techcombank (the transfer of Story 3.9); "Xoá" goes to S24, where the
/// account is gone and "Tài khoản tiền đã xoá (N)" ends the screen, and the
/// server has `deleted_at`. That row opens S28; "Khôi phục" brings the
/// account back to S24 and clears `deleted_at` on the server. Then
/// Techcombank, deleted with its debit card "Thẻ TCB": on S28 the card waits
/// for the bank, and restoring the bank restores both. Ends on the hub.
Future<void> _deleteAndRestoreAccount(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final store = container.read(ledgerStoreProvider)!;
  final wallet = store.current.snapshot.accounts.singleWhere(
    (account) => account.name == 'Ví E2E' && account.deletedAt == null,
  );
  final impact = accountDeletionImpact(store.current.snapshot, wallet.id);
  expect(impact.transactionCount, greaterThan(0));
  final accountPath =
      '$householdsCollection/$householdId/accounts/${wallet.id}';
  final card = find.byKey(ValueKey('account-card-${wallet.id}'));
  final entry = find.byKey(const ValueKey('deleted-accounts-entry'));

  Future<Map<String, Map<String, Object?>>> serverAccountWhere(
    bool Function(Map<String, Map<String, Object?>> fields) test,
  ) async {
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (true) {
      final fields = await _readDocument(accountPath);
      if (test(fields) || DateTime.now().isAfter(deadline)) return fields;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  // 1. S24 › "Ví E2E" (S26) › "Sửa": S25 with "Xoá Tài khoản tiền".
  await _openAccounts(tester);
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  await _pumpUntilFound(tester, card);
  await _tap(tester, card);
  await _pumpUntilFound(tester, find.byType(AccountDetailBody));
  await _tap(tester, find.byKey(const ValueKey('account-detail-edit')));
  await _pumpUntilFound(tester, find.byType(AccountFormScreen));
  final delete = find.byKey(const ValueKey('account-form-delete'));
  await tester.ensureVisible(delete);
  await tester.pumpAndSettle();

  // 2. The dialog: the count and Techcombank, the other side of the
  // transfer.
  await _tap(tester, delete);
  await _pumpUntilFound(tester, find.text(l10n.accountDeleteTitle('Ví E2E')));
  expect(
    find.text(l10n.accountDeleteBody(impact.transactionCount)),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('account-delete-impact')),
      matching: find.text('Techcombank'),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '28a-account-delete-confirm');

  // 3. "Xoá": S24 without it, the entry to S28 at the end, the server has
  // deleted_at.
  await _tap(tester, find.byKey(const ValueKey('account-delete-confirm')));
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  expect(router.state.uri.path, AppRoutes.accounts);
  expect(card, findsNothing);
  final deleted = deletedAccounts(store.current.snapshot);
  expect(deleted.map((account) => account.id), contains(wallet.id));
  await tester.scrollUntilVisible(
    entry,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  expect(find.text(l10n.deletedAccountsEntry(deleted.length)), findsOneWidget);
  await takeScreenshot(binding, tester, '28b-account-deleted');
  final stored = await serverAccountWhere(
    (fields) => fields['deleted_at']?.containsKey('timestampValue') ?? false,
  );
  expect(stored['deleted_at']?.containsKey('timestampValue'), isTrue);
  expect(stored['write_op']?['stringValue'], 'delete');

  // 4. S28 › "Khôi phục": back on S24, deleted_at cleared on the server.
  await _tap(tester, entry);
  await _pumpUntilFound(tester, find.byType(DeletedAccountsScreen));
  expect(router.state.uri.path, AppRoutes.deletedMoneyAccounts);
  final restore = find.byKey(ValueKey('deleted-account-restore-${wallet.id}'));
  await _pumpUntilFound(tester, restore);
  await takeScreenshot(binding, tester, '28c-deleted-accounts');
  await _tap(tester, restore);
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('account-restored-snackbar')),
  );
  expect(find.byKey(ValueKey('deleted-account-${wallet.id}')), findsNothing);
  await _tap(tester, find.byType(CloseButton));
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  await _pumpUntilFound(tester, card);
  await takeScreenshot(binding, tester, '28d-account-restored');
  final restored = await serverAccountWhere(
    (fields) => fields['deleted_at']?.containsKey('nullValue') ?? false,
  );
  expect(restored['deleted_at']?.containsKey('nullValue'), isTrue);
  expect(restored['write_op']?['stringValue'], 'restore');

  // 5. Techcombank, which "Thẻ TCB" draws on: the dialog says the card is
  // deleted with it. On S28 the card asks for the bank first; restoring
  // Techcombank brings the card back too.
  Account live(String name) => store.current.snapshot.accounts.singleWhere(
    (account) => account.name == name && account.deletedAt == null,
  );
  final bank = live('Techcombank');
  final debitCard = live('Thẻ TCB');
  final bankTile = find.byKey(ValueKey('account-card-${bank.id}'));
  final cardTile = find.byKey(ValueKey('account-card-${debitCard.id}'));
  await _pumpUntilFound(tester, bankTile);
  await _tap(tester, bankTile);
  await _pumpUntilFound(tester, find.byType(AccountDetailBody));
  await _tap(tester, find.byKey(const ValueKey('account-detail-edit')));
  await _pumpUntilFound(tester, find.byType(AccountFormScreen));
  await tester.ensureVisible(delete);
  await tester.pumpAndSettle();
  await _tap(tester, delete);
  await _pumpUntilFound(
    tester,
    find.text(l10n.accountDeleteTitle('Techcombank')),
  );
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('account-delete-impact')),
      matching: find.text(l10n.accountDeleteLinkedCards('Thẻ TCB')),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '28e-bank-delete-confirm');
  await _tap(tester, find.byKey(const ValueKey('account-delete-confirm')));
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  expect(bankTile, findsNothing);
  expect(cardTile, findsNothing);
  await tester.scrollUntilVisible(
    entry,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await _tap(tester, entry);
  await _pumpUntilFound(tester, find.byType(DeletedAccountsScreen));
  final blocked = find.byKey(
    ValueKey('deleted-account-blocked-${debitCard.id}'),
  );
  await _pumpUntilFound(tester, blocked);
  expect(
    tester.widget<Text>(blocked).data,
    l10n.deletedAccountsRestoreFirst('Techcombank'),
  );
  expect(
    find.byKey(ValueKey('deleted-account-restore-${debitCard.id}')),
    findsNothing,
  );
  await takeScreenshot(binding, tester, '28f-card-waits-for-bank');
  await _tap(
    tester,
    find.byKey(ValueKey('deleted-account-restore-${bank.id}')),
  );
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('account-restored-snackbar')),
  );
  await _pumpUntil(
    tester,
    () => find
        .byKey(ValueKey('deleted-account-${debitCard.id}'))
        .evaluate()
        .isEmpty,
  );
  await _tap(tester, find.byType(CloseButton));
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  await _pumpUntilFound(tester, bankTile);
  await _pumpUntilFound(tester, cardTile);
  for (final id in [bank.id, debitCard.id]) {
    final path = '$householdsCollection/$householdId/accounts/$id';
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    var fields = await _readDocument(path);
    while (fields['write_op']?['stringValue'] != 'restore' &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      fields = await _readDocument(path);
    }
    expect(fields['write_op']?['stringValue'], 'restore', reason: id);
    expect(fields['deleted_at']?.containsKey('nullValue'), isTrue, reason: id);
  }

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 7.1, from the hub: S24 › "Tạo Tài khoản tiền" › Thẻ tín dụng
/// "Visa E2E" paid from "Ví E2E" (statement day 20, due day 5; `27a`); the
/// server has the three fields. An expense of 300.000 written on the server
/// shows on S26 as Dư nợ 300.000, unsigned, above the Thẻ block (`27b`),
/// and on S24 as −300.000. The card is deleted from S25 so later steps are
/// unchanged. Ends on the hub.
Future<void> _creditCard(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final language = AppLanguage.fromCode(l10n.localeName) ?? AppLanguage.vi;
  String plain(int minor) => formatMoney(Money(minor, 'VND'), language);
  final store = container.read(ledgerStoreProvider)!;
  final wallet = store.current.snapshot.accounts.singleWhere(
    (account) => account.name == 'Ví E2E' && account.deletedAt == null,
  );

  // 1. Create the card on S25.
  await _openAccounts(tester);
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  await _tap(tester, find.byKey(const ValueKey('money-accounts-create')));
  await _pumpUntilFound(tester, find.byType(AccountFormScreen));
  await _tap(tester, find.byKey(const ValueKey('account-form-type')));
  await tester.tap(find.text(l10n.accountTypeCreditCard).last);
  await tester.pumpAndSettle();
  await _enterText(
    tester,
    find.byKey(const ValueKey('account-form-name')),
    'Visa E2E',
  );
  await _tap(tester, find.byKey(const ValueKey('account-form-paying')));
  await tester.tap(find.text('Ví E2E').last);
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('account-form-statement-day')));
  await tester.tap(find.text('2').last);
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('account-form-due-day')));
  await tester.tap(find.text('5').last);
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '27a-credit-card-form');
  await _tap(tester, find.byKey(const ValueKey('account-form-save')));
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  final visa = await (() async {
    await _pumpUntil(
      tester,
      () => container
          .read(ledgerStoreProvider)!
          .current
          .snapshot
          .accounts
          .any((account) => account.name == 'Visa E2E'),
    );
    return container
        .read(ledgerStoreProvider)!
        .current
        .snapshot
        .accounts
        .singleWhere((account) => account.name == 'Visa E2E');
  })();
  expect(visa.type, AccountType.creditCard);
  expect(visa.payingAccountId, wallet.id);
  expect(visa.statementDay, 2);
  expect(visa.dueDay, 5);
  final fields = await _readDocument(
    '$householdsCollection/$householdId/accounts/${visa.id}',
  );
  expect(fields['type']?['stringValue'], 'credit_card');
  expect(fields['paying_account_id']?['stringValue'], wallet.id);
  expect(fields['statement_day']?['integerValue'], '2');
  expect(fields['due_day']?['integerValue'], '5');

  // 2. An expense of 300.000 on the card: Dư nợ on S26, −300.000 on S24.
  final category = store.current.snapshot.categories.firstWhere(
    (category) =>
        category.kind == CategoryKind.expense && category.deletedAt == null,
  );
  await _writeTransactionOnServer(
    householdId,
    id: newId(),
    accountId: visa.id,
    categoryId: category.id,
    amount: 300000,
    day: CalendarDay.localDateOf(DateTime.now()),
  );
  final tile = find.byKey(ValueKey('account-card-${visa.id}'));
  await _pumpUntilFound(tester, tile);
  await _pumpUntilFound(
    tester,
    find.descendant(
      of: tile,
      matching: find.text('$minusSign${plain(300000)}'),
    ),
  );
  await _tap(tester, tile);
  await _pumpUntilFound(tester, find.byType(AccountDetailBody));
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('account-detail-debt')),
      matching: find.text(plain(300000)),
    ),
    findsOneWidget,
  );
  expect(find.text(l10n.creditCardDebtExplain), findsOneWidget);
  expect(
    find.byKey(const ValueKey('account-detail-card-block')),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '27b-credit-card-detail');

  // 2b. Story 7.2: spend on the last closing date is Số phải trả; the button
  // opens S11 as a transfer Ví E2E -> card with the amount.
  final now = CalendarDay.localDateOf(DateTime.now());
  var closing = CalendarDay(
    now.year,
    now.month,
    statementDateIn(now.year, now.month, 2),
  );
  if (!closing.isBefore(now)) {
    closing = CalendarDay(
      now.year,
      now.month - 1,
      statementDateIn(now.year, now.month - 1, 2),
    );
  }
  await _writeTransactionOnServer(
    householdId,
    id: newId(),
    accountId: visa.id,
    categoryId: category.id,
    amount: 700000,
    day: closing,
  );
  final pay = find.byKey(const ValueKey('account-detail-pay'));
  await _pumpUntilFound(tester, pay);
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('account-detail-due')),
      matching: find.text(plain(700000)),
    ),
    findsWidgets,
  );
  await takeScreenshot(binding, tester, '27c-credit-card-due');
  await _tap(tester, pay);
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  await takeScreenshot(binding, tester, '27d-credit-card-pay');
  await _tap(tester, find.byIcon(Symbols.close_rounded));
  await _pumpUntilFound(tester, find.byType(AccountDetailBody));

  // 2c. Story 7.3: an expense of 12.000.000 on the card paid in 6 months from
  // S11: the Trả góp field is collapsed, opens, previews "6 × 2.000.000 ₫";
  // saving writes the expense and one plan, and S26 lists the running plan.
  await _tap(tester, find.byKey(const ValueKey('fab-record')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  for (final key in [
    AmountKey.ofDigit(1),
    AmountKey.ofDigit(2),
    AmountKey.tripleZero,
    AmountKey.tripleZero,
  ]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-${key.name}')));
  }
  await _tap(tester, find.byKey(const ValueKey('record-form-category')));
  await _pumpUntilFound(
    tester,
    find.byKey(ValueKey('category-picker-${category.id}')),
  );
  await _tap(tester, find.byKey(ValueKey('category-picker-${category.id}')));
  final only = find.byKey(const ValueKey('category-picker-only'));
  if (only.evaluate().isNotEmpty) await _tap(tester, only);
  await _tap(tester, find.byKey(const ValueKey('record-form-account')));
  await _pumpUntilFound(tester, find.byType(AccountPickerSheet));
  await _tap(tester, find.byKey(ValueKey('account-picker-${visa.id}')));
  final installment = find.byKey(const ValueKey('record-form-installment'));
  await _pumpUntilFound(tester, installment);
  expect(
    find.byKey(const ValueKey('record-form-installment-months')),
    findsNothing,
  );
  await _tap(tester, installment);
  await _enterText(
    tester,
    find.byKey(const ValueKey('record-form-installment-months')),
    '6',
  );
  expect(
    find.text(l10n.recordInstallmentPreview(6, plain(2000000))),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '27e-installment-form');
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await _pumpUntilFound(tester, find.byType(AccountDetailBody));
  await _pumpUntil(
    tester,
    () => container
        .read(ledgerStoreProvider)!
        .current
        .snapshot
        .installmentPlans
        .isNotEmpty,
  );
  final plan = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .installmentPlans
      .single;
  expect(plan.cardAccountId, visa.id);
  expect(plan.n, 6);
  expect(plan.partAmount, const Money(2000000, 'VND'));
  final planFields = await _readDocument(
    '$householdsCollection/$householdId/installment_plans/${plan.id}',
  );
  expect(planFields['n']?['integerValue'], '6');
  expect(planFields['part_amount']?['integerValue'], '2000000');
  expect(planFields['card_account_id']?['stringValue'], visa.id);
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('account-detail-installments')),
  );
  await takeScreenshot(binding, tester, '27f-installment-running');

  // 2d. Story 7.4: "Sửa" changes the plan to 12 months, then "Tất toán sớm"
  // moves what is left into the next statement cycle; the expense stays.
  await _tap(tester, find.byKey(ValueKey('installment-edit-${plan.id}')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('installment-dialog-months')),
  );
  await _enterText(
    tester,
    find.byKey(const ValueKey('installment-dialog-months')),
    '12',
  );
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '27g-installment-edit');
  await _tap(tester, find.byKey(const ValueKey('installment-dialog-confirm')));
  await _pumpUntil(
    tester,
    () =>
        container
            .read(ledgerStoreProvider)!
            .current
            .snapshot
            .installmentPlans
            .single
            .n ==
        12,
  );
  await _tap(tester, find.byKey(ValueKey('installment-settle-${plan.id}')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('installment-settle-confirm')),
  );
  await takeScreenshot(binding, tester, '27h-installment-settle');
  await _tap(tester, find.byKey(const ValueKey('installment-settle-confirm')));
  await _pumpUntil(
    tester,
    () =>
        container
            .read(ledgerStoreProvider)!
            .current
            .snapshot
            .installmentPlans
            .single
            .settleCycle !=
        null,
  );
  // The store shows the write at once; the server gets it a little later.
  final settledFields = await _readFieldsWhere(
    '$householdsCollection/$householdId/installment_plans/${plan.id}',
    (fields) => fields['settle_cycle']?['stringValue'] != null,
  );
  expect(settledFields?['n']?['integerValue'], '12');
  expect(settledFields?['settle_cycle']?['stringValue'], isNotNull);
  await takeScreenshot(binding, tester, '27i-installment-settled');

  // 3. Delete the card from S25 so later steps are unchanged.
  await _tap(tester, find.byKey(const ValueKey('account-detail-edit')));
  await _pumpUntilFound(tester, find.byType(AccountFormScreen));
  await _tap(tester, find.byKey(const ValueKey('account-form-delete')));
  await _tap(tester, find.byKey(const ValueKey('account-delete-confirm')));
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  await _pumpUntil(tester, () => tile.evaluate().isEmpty);

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// The REST fields of the first note suggestion of user [uid] on the
/// Emulator that [test] accepts, read past the rules; fails after 30
/// seconds: the background task writes a few seconds after the ledger
/// changes.
Future<Map<String, Map<String, Object?>>> _readNoteSuggestionWhere(
  String uid,
  bool Function(Map<String, Map<String, Object?>> fields) test,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (true) {
    final response = await http.get(
      Uri.parse('$_firestoreRest/users/$uid/note_suggestions'),
      headers: _ownerHeaders,
    );
    expect(response.statusCode, 200, reason: response.body);
    final body = jsonDecode(response.body) as Map<String, Object?>;
    final documents = (body['documents'] as List<Object?>?) ?? const [];
    for (final document in documents.cast<Map<String, Object?>>()) {
      final fields = (document['fields']! as Map<String, Object?>).map(
        (key, value) => MapEntry(key, value! as Map<String, Object?>),
      );
      if (test(fields)) return fields;
    }
    if (DateTime.now().isAfter(deadline)) {
      fail('No such note suggestion of $uid');
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
}

/// Story 3.14, from the hub: Hộ › Mẫu giao dịch is empty (`26a`); "Tạo Mẫu"
/// makes "Đi chợ E2E", an expense in the first expense category on "Ví
/// E2E" with a note and no amount (`26b`); S31 lists it and the server has
/// the `templates` document. Home shows its chip (`26c`); the chip, the
/// amount typed on the keypad and "Lưu" (3 actions, counted) record the
/// expense, which the server has with the template's category, account and
/// note (`26d`). Then the template edited to 50.000 (its chip opens S11
/// with that amount) and deleted. Ends on the hub.
Future<void> _templates(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final store = container.read(ledgerStoreProvider)!;
  final language = AppLanguage.fromCode(l10n.localeName) ?? AppLanguage.vi;
  String money(int minor) => formatMoney(Money(minor, 'VND'), language);
  final uid = FirebaseAuth.instance.currentUser!.uid;
  final today = CalendarDay.localDateOf(DateTime.now()).iso;
  final walletId = store.current.snapshot.accounts
      .singleWhere(
        (account) => account.name == 'Ví E2E' && account.deletedAt == null,
      )
      .id;
  final categoryId = store.current.snapshot.categories
      .singleWhere(
        (category) =>
            category.name == _viExpenseCategories[0] &&
            category.kind == CategoryKind.expense &&
            category.deletedAt == null,
      )
      .id;
  final categories = find.byType(CategoryPickerSheet);
  final accounts = find.byType(AccountPickerSheet);
  Future<void> choose(Finder sheet, String name) =>
      _tap(tester, find.descendant(of: sheet, matching: find.text(name)));
  const name = 'Đi chợ E2E';
  const note = 'Mẫu E2E';

  // 1. Hộ › Mẫu giao dịch: no template yet.
  await _tap(
    tester,
    find.descendant(
      of: find.byType(HubLinkRow),
      matching: find.text(l10n.navTemplates),
    ),
  );
  await _pumpUntilFound(tester, find.byType(TemplatesBody));
  expect(router.state.uri.path, AppRoutes.templates);
  expect(find.text(l10n.templatesEmptyBody), findsOneWidget);
  await takeScreenshot(binding, tester, '26a-templates-empty');

  // 2. "Tạo Mẫu": a name, the category, the account and a note, no amount.
  await _tap(tester, find.byKey(const ValueKey('templates-create')));
  await _pumpUntilFound(tester, find.byType(TemplateFormScreen));
  expect(find.text(l10n.templateFormNewTitle), findsOneWidget);
  await tester.enterText(
    find.byKey(const ValueKey('template-form-name')),
    name,
  );
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('template-form-category')));
  await _pumpUntilFound(tester, categories);
  await choose(categories, _viExpenseCategories[0]);
  await _tap(tester, find.byKey(const ValueKey('template-form-account')));
  await _pumpUntilFound(tester, accounts);
  await choose(accounts, 'Ví E2E');
  await tester.enterText(
    find.byKey(const ValueKey('template-form-note')),
    note,
  );
  await tester.pumpAndSettle();
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '26b-template-form');
  await _tap(tester, find.byKey(const ValueKey('template-form-save')));
  await _pumpUntilFound(tester, find.byType(TemplatesBody));
  final template = store.current.snapshot.templates.singleWhere(
    (template) => template.name == name,
  );
  final row = find.byKey(ValueKey('template-row-${template.id}'));
  await _pumpUntilFound(tester, row);

  // The server has the template, in the shared book, without an amount.
  final templates = await _readLedgerDocs(householdId, 'templates', 1);
  final stored = templates.singleWhere(
    (doc) => doc['id']?['stringValue'] == template.id,
  );
  expect(stored['kind']?['stringValue'], 'expense');
  expect(stored['account_id']?['stringValue'], walletId);
  expect(stored['category_id']?['stringValue'], categoryId);
  expect(stored['note']?['stringValue'], note);
  expect(stored['amount']?.containsKey('nullValue'), isTrue);
  expect(stored['created_by']?['stringValue'], uid);
  expect(stored['write_op']?['stringValue'], 'create');

  // 3. Home: the chip of the template.
  router.go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  final chip = find.byKey(ValueKey('template-chip-${template.id}'));
  await _pumpUntilFound(tester, chip);
  // Home as it opens (earlier steps left the Home tab scrolled): at the
  // top, the chip is on screen and takes a tap, with no scroll to count.
  tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(HomeBody),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position
      .jumpTo(0);
  await tester.pumpAndSettle();
  expect(chip.hitTestable(), findsOneWidget);
  await takeScreenshot(binding, tester, '26c-home-templates');
  bool amountFocused() {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    var found = context.widget.key == const ValueKey('record-form-amount');
    context.visitAncestorElements((element) {
      if (element.widget.key == const ValueKey('record-form-amount')) {
        found = true;
      }
      return !found;
    });
    return found;
  }

  final save = find.byKey(const ValueKey('record-form-save'));

  // UJ-2 (Story 12.1): the app lock is on. Coming back to the app shows S6
  // over everything; the PIN opens it where it was, and the chip then works
  // as it did.
  final appLock = container.read(appLockControllerProvider.notifier);
  expect(
    await appLock.enable('4821', timeout: AppLockTimeout.immediately),
    isTrue,
  );
  _leaveAndReturn(binding);
  final lockScreen = find.byKey(const ValueKey('lock-screen'));
  await _pumpUntilFound(tester, lockScreen);
  expect(chip, findsNothing);
  await takeScreenshot(binding, tester, '26c2-app-lock-before-template');
  for (final digit in '4821'.split('')) {
    await _tap(tester, find.byKey(ValueKey('pin-key-$digit')));
  }
  await _tap(tester, find.byKey(const ValueKey('pin-pad-confirm')));
  await _pumpUntil(tester, () => lockScreen.evaluate().isEmpty);
  expect(chip.hitTestable(), findsOneWidget);

  // 4. The chip, the amount, "Lưu": every action counted.
  var actions = 0;
  actions++;
  await tester.tap(chip);
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  expect(find.text(l10n.recordFromTemplateTitle(name)), findsOneWidget);
  // No amount in the template: the amount field has the focus, with the
  // keypad open.
  expect(amountFocused(), isTrue);
  expect(find.byType(AmountKeypad), findsOneWidget);
  actions++;
  for (final key in [
    AmountKey.ofDigit(1),
    AmountKey.ofDigit(2),
    AmountKey.ofDigit(7),
    AmountKey.tripleZero,
  ]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-${key.name}')));
  }
  expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
  actions++;
  await _tap(tester, save);
  await _pumpUntilFound(
    tester,
    find.text(l10n.recordSaved(l10n.categoryKindExpense, money(127000))),
  );
  expect(actions, lessThanOrEqualTo(3));
  expect(find.byType(RecordFormScreen), findsNothing);
  await takeScreenshot(binding, tester, '26d-recorded-from-template');
  // The lock off again for the rest of the run.
  expect(await appLock.disable('4821'), PinCheck.correct);

  // The server has the expense with the template's values.
  final recorded = await _readTransactionWhere(
    householdId,
    (doc) => doc['note']?['stringValue'] == note,
  );
  expect(recorded['kind']?['stringValue'], 'expense');
  expect(recorded['amount']?['integerValue'], '127000');
  expect(recorded['category_id']?['stringValue'], categoryId);
  expect(recorded['account_id']?['stringValue'], walletId);
  expect(recorded['origin']?['stringValue'], 'normal');
  expect(recorded['occurred_on']?['stringValue'], today);
  expect(recorded['created_by']?['stringValue'], uid);

  Future<Map<String, Map<String, Object?>>> serverTemplateWhere(
    bool Function(Map<String, Map<String, Object?>> fields) test,
  ) async {
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (true) {
      final docs = await _readLedgerDocs(householdId, 'templates', 1);
      final found = docs.where(
        (doc) => doc['id']?['stringValue'] == template.id && test(doc),
      );
      if (found.isNotEmpty) return found.first;
      if (DateTime.now().isAfter(deadline)) {
        fail('The template ${template.id} never matched on the server');
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  // 5. S31 › the template: "Sửa Mẫu" gets 50.000; its chip then opens S11
  // with that amount, ready to save in one tap (closed here).
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  router.go(AppRoutes.templates);
  await _pumpUntilFound(tester, find.byType(TemplatesBody));
  await _tap(tester, row);
  await _pumpUntilFound(tester, find.byType(TemplateFormScreen));
  expect(find.text(l10n.templateFormEditTitle), findsOneWidget);
  expect(
    tester
        .widget<TextField>(find.byKey(const ValueKey('template-form-name')))
        .controller!
        .text,
    name,
  );
  await _tap(tester, find.byKey(const ValueKey('template-form-amount')));
  for (final key in [
    AmountKey.ofDigit(5),
    AmountKey.ofDigit(0),
    AmountKey.tripleZero,
  ]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-${key.name}')));
  }
  await takeScreenshot(binding, tester, '26e-template-edit');
  await _tap(tester, find.byKey(const ValueKey('template-form-save')));
  await _pumpUntilFound(tester, find.byType(TemplatesBody));
  final edited = await serverTemplateWhere(
    (doc) => doc['amount']?['integerValue'] == '50000',
  );
  expect(edited['write_op']?['stringValue'], 'update');
  expect(edited['note']?['stringValue'], note);

  router.go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _pumpUntilFound(tester, chip);
  await _tap(tester, chip);
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  expect(find.text(l10n.recordFromTemplateTitle(name)), findsOneWidget);
  expect(find.text(l10n.recordSaveAmount(money(50000))), findsOneWidget);
  expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
  await _tap(tester, find.byType(CloseButton));
  if (find.text(l10n.recordDiscardTitle).evaluate().isNotEmpty) {
    await _tap(tester, find.text(l10n.discardChangesDiscard));
  }
  await _pumpUntilFound(tester, find.byType(HomeBody));
  expect(find.byType(RecordFormScreen), findsNothing);

  // 6. "Xoá Mẫu" asks first; confirmed, S31 is empty again, the chip
  // leaves Home and the server has `deleted_at`.
  router.go(AppRoutes.templates);
  await _pumpUntilFound(tester, find.byType(TemplatesBody));
  await _tap(tester, row);
  await _pumpUntilFound(tester, find.byType(TemplateFormScreen));
  await _tap(tester, find.byKey(const ValueKey('template-form-delete')));
  await _pumpUntilFound(tester, find.text(l10n.templateDeleteTitle));
  expect(find.text(l10n.templateDeleteBody), findsOneWidget);
  await takeScreenshot(binding, tester, '26f-template-delete');
  await _tap(tester, find.byKey(const ValueKey('template-delete-confirm')));
  await _pumpUntilFound(tester, find.byType(TemplatesBody));
  await _pumpUntil(tester, () => row.evaluate().isEmpty);
  expect(find.text(l10n.templatesEmptyBody), findsOneWidget);
  final deleted = await serverTemplateWhere(
    (doc) => doc['deleted_at']?.containsKey('timestampValue') ?? false,
  );
  expect(deleted['write_op']?['stringValue'], 'delete');
  router.go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  expect(chip, findsNothing);

  // Back to the hub.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 8.1, from the hub: Hộ › Giao dịch định kỳ is empty (`27a`); "Tạo
/// giao dịch định kỳ" makes a monthly expense of 2.000.000 in the first
/// expense category on "Ví E2E" (`27b`); S32 lists it with its schedule
/// (`27c`) and the server has the `recurring_rules` document with version 1
/// and `effective_from` = the start day. Its schedule edited to every week
/// (`27d`) takes version 2 and `effective_from` = today; "Xoá" asks first
/// (`27e`) and S32 is empty again, the server has `deleted_at`. Ends on the
/// hub.
Future<void> _recurring(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final store = container.read(ledgerStoreProvider)!;
  final uid = FirebaseAuth.instance.currentUser!.uid;
  final today = CalendarDay.localDateOf(DateTime.now()).iso;
  final walletId = store.current.snapshot.accounts
      .singleWhere(
        (account) => account.name == 'Ví E2E' && account.deletedAt == null,
      )
      .id;
  final categoryId = store.current.snapshot.categories
      .singleWhere(
        (category) =>
            category.name == _viExpenseCategories[0] &&
            category.kind == CategoryKind.expense &&
            category.deletedAt == null,
      )
      .id;
  final categories = find.byType(CategoryPickerSheet);
  final accounts = find.byType(AccountPickerSheet);
  Future<void> choose(Finder sheet, String name) =>
      _tap(tester, find.descendant(of: sheet, matching: find.text(name)));

  // 1. Hộ › Giao dịch định kỳ: no rule yet.
  await _tap(
    tester,
    find.descendant(
      of: find.byType(HubLinkRow),
      matching: find.text(l10n.navRecurring),
    ),
  );
  await _pumpUntilFound(tester, find.byType(RecurringBody));
  expect(router.state.uri.path, AppRoutes.recurring);
  expect(find.text(l10n.recurringEmptyBody), findsOneWidget);
  await takeScreenshot(binding, tester, '27a-recurring-empty');

  // 2. "Tạo giao dịch định kỳ": the amount, the category and the account;
  // every month, on the day, from today.
  await _tap(tester, find.byKey(const ValueKey('recurring-create')));
  await _pumpUntilFound(tester, find.byType(RecurringFormScreen));
  expect(find.text(l10n.recurringFormNewTitle), findsOneWidget);
  await _tap(tester, find.byKey(const ValueKey('recurring-form-amount')));
  for (final key in [
    AmountKey.ofDigit(2),
    AmountKey.tripleZero,
    AmountKey.tripleZero,
  ]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-${key.name}')));
  }
  await _tap(tester, find.byKey(const ValueKey('recurring-form-category')));
  await _pumpUntilFound(tester, categories);
  await choose(categories, _viExpenseCategories[0]);
  await _tap(tester, find.byKey(const ValueKey('recurring-form-account')));
  await _pumpUntilFound(tester, accounts);
  await choose(accounts, 'Ví E2E');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '27b-recurring-form');
  await _tap(tester, find.byKey(const ValueKey('recurring-form-save')));
  await _pumpUntilFound(tester, find.byType(RecurringBody));
  final rule = store.current.snapshot.recurringRules.singleWhere(
    (rule) => rule.deletedAt == null,
  );
  final row = find.byKey(ValueKey('recurring-row-${rule.id}'));
  await _pumpUntilFound(tester, row);
  await takeScreenshot(binding, tester, '27c-recurring-list');

  // Story 8.3: the coming occurrences show under the rules; one is skipped
  // and a snackbar says so.
  expect(find.text(l10n.recurringUpcomingTitle), findsOneWidget);
  final skipButton = find.byWidgetPredicate((widget) {
    final key = widget.key;
    return key is ValueKey<String> && key.value.startsWith('recurring-skip-');
  });
  expect(skipButton, findsWidgets);
  await _tap(tester, skipButton.first);
  await _pumpUntilFound(tester, find.text(l10n.recurringOccurrenceSkipped));
  await takeScreenshot(binding, tester, '27f-recurring-skipped');

  // Story 8.3: "Sửa lần này" on the next one saves its own note; the rule
  // stays as it was. The made transaction is taken out again afterwards.
  final editButton = find.byWidgetPredicate((widget) {
    final key = widget.key;
    return key is ValueKey<String> &&
        key.value.startsWith('recurring-edit-occurrence-');
  });
  expect(editButton, findsWidgets);
  await _tap(tester, editButton.first);
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('recurring-occurrence-note')),
  );
  await _enterText(
    tester,
    find.byKey(const ValueKey('recurring-occurrence-note')),
    'E2E one time',
  );
  await takeScreenshot(binding, tester, '27g-recurring-edit-occurrence');
  await _tap(tester, find.byKey(const ValueKey('recurring-occurrence-save')));
  List<Transaction> oneTime() => [
    for (final transaction in store.current.snapshot.transactions)
      if (transaction.ruleId == rule.id &&
          transaction.note == 'E2E one time' &&
          transaction.deletedAt == null)
        transaction,
  ];
  await _pumpUntil(
    tester,
    () =>
        oneTime().isNotEmpty ||
        find.text(l10n.recurringOccurrenceError).evaluate().isNotEmpty,
  );
  expect(find.text(l10n.recurringOccurrenceError), findsNothing);
  final occurrenceWriter = container.read(ledgerWriterProvider)!;
  for (final transaction in oneTime()) {
    final result = await occurrenceWriter.write([
      LedgerOperation(TransactionChange.delete(transaction)),
    ]);
    expect(result.isOk, isTrue);
  }
  await _pumpUntil(tester, () => oneTime().isEmpty);

  Future<Map<String, Map<String, Object?>>> serverRuleWhere(
    bool Function(Map<String, Map<String, Object?>> fields) test,
  ) async {
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (true) {
      final docs = await _readLedgerDocs(householdId, 'recurring_rules', 1);
      final found = docs.where(
        (doc) => doc['id']?['stringValue'] == rule.id && test(doc),
      );
      if (found.isNotEmpty) return found.first;
      if (DateTime.now().isAfter(deadline)) {
        fail('The rule ${rule.id} never matched on the server');
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  // The server has the rule in the shared book.
  final stored = await serverRuleWhere((_) => true);
  expect(stored['kind']?['stringValue'], 'expense');
  expect(stored['amount']?['integerValue'], '2000000');
  expect(stored['currency']?['stringValue'], 'VND');
  expect(stored['account_id']?['stringValue'], walletId);
  expect(stored['category_id']?['stringValue'], categoryId);
  expect(stored['interval']?['integerValue'], '1');
  expect(stored['unit']?['stringValue'], 'month');
  expect(stored['show_mode']?['stringValue'], 'on_day');
  expect(stored['start_on']?['stringValue'], today);
  expect(stored['effective_from']?['stringValue'], today);
  expect(stored['version']?['integerValue'], '1');
  expect(stored['created_by']?['stringValue'], uid);
  expect(stored['write_op']?['stringValue'], 'create');

  // 3. The schedule edited to every week: version 2, effective today.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await _tap(tester, row);
  await _pumpUntilFound(tester, find.byType(RecurringFormScreen));
  expect(find.text(l10n.recurringFormEditTitle), findsOneWidget);
  await _tap(tester, find.byKey(const ValueKey('recurring-form-unit-week')));
  await takeScreenshot(binding, tester, '27d-recurring-edit');
  await _tap(tester, find.byKey(const ValueKey('recurring-form-save')));
  await _pumpUntilFound(tester, find.byType(RecurringBody));
  final edited = await serverRuleWhere(
    (doc) => doc['version']?['integerValue'] == '2',
  );
  expect(edited['unit']?['stringValue'], 'week');
  expect(edited['effective_from']?['stringValue'], today);
  expect(edited['start_on']?['stringValue'], today);
  expect(edited['write_op']?['stringValue'], 'update');

  // 4. "Xoá" asks first; confirmed, S32 is empty again and the server has
  // `deleted_at`.
  await _tap(tester, row);
  await _pumpUntilFound(tester, find.byType(RecurringFormScreen));
  await _tap(tester, find.byKey(const ValueKey('recurring-form-delete')));
  await _pumpUntilFound(tester, find.text(l10n.recurringDeleteTitle));
  expect(find.text(l10n.recurringDeleteBody), findsOneWidget);
  await takeScreenshot(binding, tester, '27e-recurring-delete');
  await _tap(tester, find.byKey(const ValueKey('recurring-delete-confirm')));
  await _pumpUntilFound(tester, find.byType(RecurringBody));
  await _pumpUntil(tester, () => row.evaluate().isEmpty);
  expect(find.text(l10n.recurringEmptyBody), findsOneWidget);
  final deleted = await serverRuleWhere(
    (doc) => doc['deleted_at']?.containsKey('timestampValue') ?? false,
  );
  expect(deleted['write_op']?['stringValue'], 'delete');

  // The background task may have made today's occurrence before the rule
  // went; it leaves the balances the later steps read.
  final madeByRule = [
    for (final transaction in store.current.snapshot.transactions)
      if (transaction.ruleId == rule.id && transaction.deletedAt == null)
        transaction,
  ];
  final ruleWriter = container.read(ledgerWriterProvider)!;
  for (final transaction in madeByRule) {
    final result = await ruleWriter.write([
      LedgerOperation(TransactionChange.delete(transaction)),
    ]);
    expect(result.isOk, isTrue);
  }

  // Back to the hub.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 8.2: a monthly rule on "Ví E2E" that started two months and a bit
/// ago is saved; with no step by the user, the background task makes its
/// transactions (`origin: recurring`, one per due day, each with its own
/// `occurred_on`, `rule_id`, `rule_version` 1 and the user as `generated_by`
/// and `created_by`) and the server has them (`27f`). The rule is deleted
/// and the transactions soft-deleted afterwards, so the balances the later
/// steps read stay as they were. Ends on the hub.
Future<void> _recurringGeneration(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final store = container.read(ledgerStoreProvider)!;
  final uid = FirebaseAuth.instance.currentUser!.uid;
  final today = CalendarDay.localDateOf(DateTime.now());
  final walletId = store.current.snapshot.accounts
      .singleWhere(
        (account) => account.name == 'Ví E2E' && account.deletedAt == null,
      )
      .id;
  final categoryId = store.current.snapshot.categories
      .singleWhere(
        (category) =>
            category.name == _viExpenseCategories[0] &&
            category.kind == CategoryKind.expense &&
            category.deletedAt == null,
      )
      .id;
  // Day 1 of the month two months back: at least two occurrences are due.
  final startOn = CalendarDay(today.year, today.month - 2, 1);
  final saved = await container
      .read(recurringRuleUseCasesProvider)!
      .save(
        snapshot: store.current.snapshot,
        draft: RecurringRuleDraft(
          kind: TransactionKind.expense,
          amount: const Money(1000, 'VND'),
          accountId: walletId,
          categoryId: categoryId,
          interval: 1,
          unit: RecurrenceUnit.month,
          startOn: startOn,
        ),
      );
  expect(saved.isOk, isTrue);
  final rule = store.current.snapshot.recurringRules.singleWhere(
    (rule) => rule.deletedAt == null,
  );

  // The user does nothing: the background task generates after its delay.
  List<Transaction> generated() => [
    for (final transaction in store.current.snapshot.transactions)
      if (transaction.origin == TransactionOrigin.recurring &&
          transaction.deletedAt == null)
        transaction,
  ];
  await _pumpUntil(tester, () => generated().length >= 3);
  await takeScreenshot(binding, tester, '27f-recurring-generated');
  final days = {for (final t in generated()) t.occurredOn.iso};
  expect(days.contains(startOn.iso), isTrue);
  expect(days.every((day) => day.endsWith('-01')), isTrue);
  for (final transaction in generated()) {
    expect(transaction.createdBy, uid);
  }

  // The server has them with the rule fields.
  final docs = await _readLedgerDocs(householdId, 'transactions', 1);
  final fromRule = docs.where(
    (doc) => doc['rule_id']?['stringValue'] == rule.id,
  );
  expect(fromRule.length, greaterThanOrEqualTo(3));
  for (final doc in fromRule) {
    expect(doc['origin']?['stringValue'], 'recurring');
    expect(doc['rule_version']?['integerValue'], '1');
    expect(doc['generated_by']?['stringValue'], uid);
    expect(doc['created_by']?['stringValue'], uid);
  }

  // Clean up: no more occurrences, and the made ones out of the balances.
  final removed = await container
      .read(recurringRuleUseCasesProvider)!
      .delete(snapshot: store.current.snapshot, ruleId: rule.id);
  expect(removed.isOk, isTrue);
  final writer = container.read(ledgerWriterProvider)!;
  for (final transaction in generated()) {
    final result = await writer.write([
      LedgerOperation(TransactionChange.delete(transaction)),
    ]);
    expect(result.isOk, isTrue);
  }
  await _pumpUntil(tester, () => generated().isEmpty);

  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 8.4, from the hub: S23's "Chuyển số dư sang Kỳ sau" is off; turning
/// it on asks first (`29a`), "Đổi" saves it to `settings/display` on the
/// server, and the book shows no error (`29b`); turning it off asks again
/// and the server has `false`. Ends on the hub.
Future<void> _carryOver(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  await _tap(
    tester,
    find.descendant(
      of: find.byType(HubLinkRow),
      matching: find.text(l10n.navHouseholdSettings),
    ),
  );
  await _pumpUntilFound(tester, find.byType(HouseholdSettingsBody));
  final carry = find.byKey(const ValueKey('household-settings-carry-over'));
  expect(_rowSwitchOn(tester, carry), isFalse);

  Future<void> change({required bool enabled}) async {
    await _tap(tester, carry);
    await _pumpUntilFound(
      tester,
      find.byKey(householdSettingsCarryOverConfirmKey),
    );
    if (enabled) {
      await takeScreenshot(binding, tester, '29a-carry-over-confirm');
    }
    await _tap(tester, find.text(l10n.householdSettingsChange));
    await _pumpUntil(tester, () => _rowSwitchOn(tester, carry) == enabled);
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (true) {
      final docs = await _readLedgerDocs(householdId, 'settings', 1);
      final landed = docs.any(
        (doc) => doc['carry_over_enabled']?['booleanValue'] == enabled,
      );
      if (landed) break;
      expect(DateTime.now().isBefore(deadline), isTrue);
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  await change(enabled: true);
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  container.read(routerProvider).go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  await takeScreenshot(binding, tester, '29b-carry-over-book');
  container.read(routerProvider).go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
  await _tap(
    tester,
    find.descendant(
      of: find.byType(HubLinkRow),
      matching: find.text(l10n.navHouseholdSettings),
    ),
  );
  await _pumpUntilFound(tester, find.byType(HouseholdSettingsBody));
  await change(enabled: false);

  container.read(routerProvider).go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 3.13, from the hub: Hộ › Tài khoản tiền › "Ví E2E" opens S26
/// (Ngày `25a`, Tháng `25b`, Năm); "Điều chỉnh số dư" with a new balance
/// shows the difference (`25c`); "Lưu" goes back to S26 with the row tagged
/// "Điều chỉnh" and the balance entered (`25d`); the server has the
/// transaction with `origin: adjustment` and the hidden adjustment
/// category. Then Home's "Số dư" opens S26 below Home. Ends on the hub.
Future<void> _accountDetailAndAdjust(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final language = AppLanguage.fromCode(l10n.localeName) ?? AppLanguage.vi;
  String plain(int minor) => formatMoney(Money(minor, 'VND'), language);
  final store = container.read(ledgerStoreProvider)!;
  final wallet = store.current.snapshot.accounts.singleWhere(
    (account) => account.name == 'Ví E2E' && account.deletedAt == null,
  );
  final balanceKey = find.byKey(const ValueKey('summary-strip-closing'));
  Finder mode(String name) => find.byKey(ValueKey('account-detail-mode-$name'));
  final startDay = container
      .read(currentHouseholdProvider)
      .value!
      .periodStartDay;
  final year = yearOf(
    CalendarDay.localDateOf(DateTime.now()),
    startDay: startDay,
  );

  // 1. S24 › "Ví E2E": S26 by day, with the balance of S24.
  await _openAccounts(tester);
  await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
  final card = find.byKey(ValueKey('account-card-${wallet.id}'));
  await _pumpUntilFound(tester, card);
  await _tap(tester, card);
  await _pumpUntilFound(tester, find.byType(AccountDetailBody));
  expect(
    router.state.uri.path,
    AppRoutes.accountDetail(AppDestination.accounts, wallet.id),
  );
  final before = accountBalance(wallet, store.current.snapshot);
  expect(
    find.descendant(of: balanceKey, matching: find.text(plain(before.minor))),
    findsOneWidget,
  );
  expect(find.byType(SummaryStrip), findsOneWidget);
  await takeScreenshot(binding, tester, '25a-account-days');

  // 2. Tháng, then Năm.
  await _tap(tester, mode('month'));
  expect(
    tester
        .widget<Text>(find.byKey(const ValueKey('account-detail-period-range')))
        .data,
    ledgerRangeName(l10n, language, yearRange(year, startDay: startDay)),
  );
  await takeScreenshot(binding, tester, '25b-account-months');
  await _tap(tester, mode('year'));
  expect(
    find.byKey(
      ValueKey(
        'account-detail-row-${yearRange(year, startDay: startDay).first.iso}',
      ),
    ),
    findsOneWidget,
  );
  await _tap(tester, mode('day'));

  // 3. "Điều chỉnh số dư" to 5.000.000: the difference, then "Lưu".
  const target = 5000000;
  final difference = target - before.minor;
  expect(difference, isNot(0));
  await _tapAdjustBalance(tester);
  await _pumpUntilFound(tester, find.byType(BalanceAdjustmentScreen));
  expect(find.byType(AppBottomNav), findsNothing);
  for (final name in [
    AmountKey.ofDigit(5).name,
    AmountKey.tripleZero.name,
    AmountKey.tripleZero.name,
  ]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-$name')));
  }
  final signed = formatSignedMoney(
    Money(difference, 'VND'),
    AmountTone.income,
    language,
  );
  expect(find.text(l10n.balanceAdjustmentDifference(signed)), findsOneWidget);
  await takeScreenshot(binding, tester, '25c-balance-adjustment');
  await _tap(tester, find.byKey(const ValueKey('balance-adjustment-save')));
  await _pumpUntilFound(tester, find.byType(AccountDetailBody));
  await _pumpUntilFound(
    tester,
    find.descendant(of: balanceKey, matching: find.text(plain(target))),
  );
  await _pumpUntilFound(tester, find.text(l10n.bookAdjustmentTag));
  await takeScreenshot(binding, tester, '25d-account-adjusted');

  // 4. The server has the adjustment and its hidden category.
  final kind = difference > 0 ? CategoryKind.income : CategoryKind.expense;
  final adjustment = await _readTransactionWhere(
    householdId,
    (fields) => fields['origin']?['stringValue'] == 'adjustment',
  );
  expect(adjustment['kind']?['stringValue'], kind.wireName);
  expect(adjustment['account_id']?['stringValue'], wallet.id);
  expect(
    int.parse('${adjustment['amount']?['integerValue']}'),
    difference.abs(),
  );
  final categoryId = adjustmentCategoryId(householdId, kind);
  expect(adjustment['category_id']?['stringValue'], categoryId);
  final categories = await _readLedgerDocs(householdId, 'categories', 0);
  final category = categories.singleWhere(
    (doc) => doc['id']?['stringValue'] == categoryId,
  );
  expect(category['hidden']?['booleanValue'], isTrue);

  // 5. Home › "Số dư": the card opens S26 below Home.
  router.go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  final homeCard = find.byKey(ValueKey('account-card-${wallet.id}'));
  // Home's groups start collapsed: open the wallet's group.
  final snapshot = container.read(ledgerStoreProvider)!.current.snapshot;
  final walletGroup = find.byKey(
    ValueKey('account-group-header-${groupKeyOf(wallet, snapshot)}'),
  );
  await _pumpUntilFound(tester, walletGroup);
  await tester.ensureVisible(walletGroup);
  await tester.pumpAndSettle();
  await _tap(tester, walletGroup);
  await _pumpUntilFound(tester, homeCard);
  await _tap(tester, homeCard);
  await _pumpUntilFound(tester, find.byType(AccountDetailBody));
  expect(
    router.state.uri.path,
    AppRoutes.accountDetail(AppDestination.home, wallet.id),
  );

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Edits the note of transaction [id] of the shared book of [householdId]
/// on the Emulator past the rules, as another device of [_syncMemberUid]
/// would: an `update` at [editedAt].
Future<void> _editTransactionOnServer(
  String householdId,
  String id, {
  required String note,
  required DateTime editedAt,
}) async {
  Map<String, Object?> text(String value) => {'stringValue': value};
  Map<String, Object?> time(String value) => {'timestampValue': value};
  final name =
      'projects/$emulatorProjectId/databases/(default)/documents/'
      '$householdsCollection/$householdId/transactions/$id';
  final fields = {
    'note': text(note),
    'write_op': text('update'),
    'write_id': text(newId()),
    'edited_at': time(editedAt.toUtc().toIso8601String()),
    'updated_by': text(_syncMemberUid),
  };
  final response = await http.post(
    Uri.parse('$_firestoreRest:commit'),
    headers: _ownerHeaders,
    body: jsonEncode({
      'writes': [
        {
          'update': {'name': name, 'fields': fields},
          'updateMask': {'fieldPaths': fields.keys.toList()},
          'updateTransforms': [
            {
              'fieldPath': 'server_updated_at',
              'setToServerValue': 'REQUEST_TIME',
            },
          ],
        },
      ],
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
}

/// Soft-deletes transaction [id] of the shared book of [householdId] on the
/// Emulator past the rules, as another device of [_syncMemberUid] would:
/// `deleted_at` and the protocol fields of a `delete`.
Future<void> _softDeleteTransactionOnServer(
  String householdId,
  String id,
) async {
  final now = DateTime.now().toUtc().toIso8601String();
  Map<String, Object?> text(String value) => {'stringValue': value};
  Map<String, Object?> time(String value) => {'timestampValue': value};
  final name =
      'projects/$emulatorProjectId/databases/(default)/documents/'
      '$householdsCollection/$householdId/transactions/$id';
  final fields = {
    'deleted_at': time(now),
    'write_op': text('delete'),
    'write_id': text(newId()),
    'edited_at': time(now),
    'updated_by': text(_syncMemberUid),
  };
  final response = await http.post(
    Uri.parse('$_firestoreRest:commit'),
    headers: _ownerHeaders,
    body: jsonEncode({
      'writes': [
        {
          'update': {'name': name, 'fields': fields},
          'updateMask': {'fieldPaths': fields.keys.toList()},
          'updateTransforms': [
            {
              'fieldPath': 'server_updated_at',
              'setToServerValue': 'REQUEST_TIME',
            },
          ],
        },
      ],
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
}

/// Writes an expense [id] of [amount] ₫ on [accountId] in [categoryId] on
/// [day], created by [_syncMemberUid] (who left the household in Story
/// 2.8), to the shared book of [householdId] on the Emulator past the
/// rules, as another device would; `server_updated_at` is the server's
/// time, as for a real write.
Future<void> _writeTransactionOnServer(
  String householdId, {
  required String id,
  required String accountId,
  required String categoryId,
  required int amount,
  required CalendarDay day,
}) async {
  final now = DateTime.now().toUtc().toIso8601String();
  Map<String, Object?> text(String value) => {'stringValue': value};
  Map<String, Object?> time(String value) => {'timestampValue': value};
  final name =
      'projects/$emulatorProjectId/databases/(default)/documents/'
      '$householdsCollection/$householdId/transactions/$id';
  final response = await http.post(
    Uri.parse('$_firestoreRest:commit'),
    headers: _ownerHeaders,
    body: jsonEncode({
      'writes': [
        {
          'update': {
            'name': name,
            'fields': {
              'id': text(id),
              'kind': text('expense'),
              'amount': {'integerValue': '$amount'},
              'currency': text('VND'),
              'occurred_on': text(day.iso),
              'occurred_at': time(now),
              'account_id': text(accountId),
              'category_id': text(categoryId),
              'note': text(''),
              'tags': {'arrayValue': <String, Object?>{}},
              'origin': text('normal'),
              'created_by': text(_syncMemberUid),
              'created_at': time(now),
              'write_op': text('create'),
              'write_id': text(newId()),
              'edited_at': time(now),
              'updated_by': text(_syncMemberUid),
              'schema_version': {'integerValue': '1'},
            },
          },
          'updateTransforms': [
            {
              'fieldPath': 'server_updated_at',
              'setToServerValue': 'REQUEST_TIME',
            },
          ],
        },
      ],
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
}

/// The REST fields of the first transaction of the shared book of
/// [householdId] on the Emulator that [test] accepts, read past the rules;
/// fails after 20 seconds: a write the app just made may still be on its
/// way.
Future<Map<String, Map<String, Object?>>> _readTransactionWhere(
  String householdId,
  bool Function(Map<String, Map<String, Object?>> fields) test,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  while (true) {
    final documents = await _readLedgerDocs(householdId, 'transactions', 0);
    for (final document in documents) {
      if (test(document)) return document;
    }
    if (DateTime.now().isAfter(deadline)) {
      fail('No such transaction in $householdId');
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
}

/// The REST fields of every document of [collection] in the shared book of
/// [householdId] on the Emulator, read past the rules, once there are at
/// least [count] (or after 20 seconds): a write the app just made may still
/// be on its way.
Future<List<Map<String, Map<String, Object?>>>> _readLedgerDocs(
  String householdId,
  String collection,
  int count,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  while (true) {
    final response = await http.get(
      Uri.parse(
        '$_firestoreRest/$householdsCollection/$householdId/$collection',
      ),
      headers: _ownerHeaders,
    );
    expect(response.statusCode, 200, reason: response.body);
    final body = jsonDecode(response.body) as Map<String, Object?>;
    final documents = (body['documents'] as List<Object?>?) ?? const [];
    if (documents.length >= count || DateTime.now().isAfter(deadline)) {
      return [
        for (final document in documents.cast<Map<String, Object?>>())
          (document['fields']! as Map<String, Object?>).map(
            (key, value) => MapEntry(key, value! as Map<String, Object?>),
          ),
      ];
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
}

/// Writes the shared fund "Quỹ chi tiêu nhà" (500.000) as the funds section
/// would, for a CI shard that does not run that section.
Future<void> _seedSharedFund(WidgetTester tester) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final written = await container.read(ledgerWriterProvider)!.write([
    LedgerOperation(
      AccountChange.create(
        Account(
          id: newId(),
          name: _fundName,
          type: AccountType.fund,
          initialBalance: const Money(500000, 'VND'),
          visibility: const AccountVisibility.shared(),
        ),
      ),
    ),
  ]);
  expect(written.isOk, isTrue);
  await tester.pumpAndSettle();
}

/// Writes a money account and an income on it through [writer], as two
/// batches, without waiting for the server (Story 3.3b).
Future<void> _writeOffline(LedgerWriter writer) async {
  final now = DateTime.now().toUtc();
  final accountId = newId();
  final account = await writer.write([
    LedgerOperation(
      AccountChange.create(
        Account(
          id: accountId,
          name: 'Ví E2E',
          type: AccountType.cash,
          initialBalance: const Money(0, 'VND'),
          visibility: const AccountVisibility.shared(),
        ),
      ),
    ),
  ]);
  expect(account.isOk, isTrue);
  final income = await writer.write([
    LedgerOperation(
      TransactionChange.create(
        Transaction.income(
          id: newId(),
          amount: const Money(250000, 'VND'),
          occurredOn: CalendarDay.localDateOf(now),
          occurredAt: now,
          account: AccountRef.owned(accountId),
          categoryId: 'e2e-salary',
          createdBy: '',
          createdAt: now,
          updatedBy: '',
          editedAt: now,
        ),
      ),
    ),
  ]);
  expect(income.isOk, isTrue);
}

/// Pumps until [finder] finds something, failing after [_liveSyncLimit] or
/// when a snackbar shows: a change made elsewhere shows without any
/// message. Prints how long it took ([what]).
Future<void> _expectWithinLiveSync(
  WidgetTester tester,
  Finder finder,
  String what,
) async {
  final watch = Stopwatch()..start();
  while (finder.evaluate().isEmpty) {
    if (watch.elapsed > _liveSyncLimit) {
      fail('Story 2.8: "$what" did not show within $_liveSyncLimit');
    }
    await tester.pump();
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  watch.stop();
  debugPrint('Story 2.8: "$what" showed in ${watch.elapsedMilliseconds} ms');
  await tester.pumpAndSettle();
  expect(find.byType(SnackBar), findsNothing);
}

/// The member Story 6.3 adds to send a transfer to their private funds.
const String _lanUid = 'e2e-lan';

/// The display name of [_lanUid].
const String _lanName = 'Lan E2E';

/// The name of the private fund of [_lanUid] (Story 6.4).
const String _lanPrivateFundName = 'Quỹ bí mật của Lan E2E';

/// The note of the expense in [_lanPrivateFundName] (Story 6.4).
const String _lanPrivateNote = 'Chi riêng của Lan E2E';

/// Writes the private fund [fundId] ([_lanPrivateFundName]) of membership
/// [membershipId] ([_lanUid]) and an expense [expenseId] of 77.000 ₫ in it
/// today, in [categoryId], with the note [_lanPrivateNote], to that
/// member's private zone of household [householdId] on the Emulator: the
/// documents her device would write, skipping the rules as a Command or a
/// seed does (Story 6.4).
Future<void> _writeLanPrivateExpense(
  String householdId,
  String membershipId, {
  required String fundId,
  required String expenseId,
  required String categoryId,
}) async {
  final now = DateTime.now().toUtc().toIso8601String();
  final today = DateTime.now();
  final day = CalendarDay(today.year, today.month, today.day);
  Map<String, Object?> text(String value) => {'stringValue': value};
  Map<String, Object?> time(String value) => {'timestampValue': value};
  Map<String, Object?> stamp() => {
    'write_op': text('create'),
    'write_id': text(newId()),
    'edited_at': time(now),
    'updated_by': text(_lanUid),
    'schema_version': {'integerValue': '1'},
    'created_by': text(_lanUid),
    'created_at': time(now),
  };
  final zone =
      'projects/$emulatorProjectId/databases/(default)/documents/'
      '$householdsCollection/$householdId/private/$membershipId';
  final serverTime = [
    {'fieldPath': 'server_updated_at', 'setToServerValue': 'REQUEST_TIME'},
  ];
  final response = await http.post(
    Uri.parse('$_firestoreRest:commit'),
    headers: _ownerHeaders,
    body: jsonEncode({
      'writes': [
        {
          'update': {
            'name': '$zone/accounts/$fundId',
            'fields': {
              'id': text(fundId),
              'name': text(_lanPrivateFundName),
              'type': text('fund'),
              'initial_balance': {'integerValue': '500000'},
              'currency': text('VND'),
              'group_id': {'nullValue': null},
              'linked_account_id': {'nullValue': null},
              'include_in_total': {'booleanValue': true},
              'hidden': {'booleanValue': false},
              'sort_order': {'integerValue': '0'},
              'deleted_at': {'nullValue': null},
              ...stamp(),
            },
          },
          'updateTransforms': serverTime,
        },
        {
          'update': {
            'name': '$zone/transactions/$expenseId',
            'fields': {
              'id': text(expenseId),
              'kind': text('expense'),
              'amount': {'integerValue': '77000'},
              'currency': text('VND'),
              'occurred_on': text(day.iso),
              'occurred_at': time(now),
              'account_id': text(fundId),
              'category_id': text(categoryId),
              'note': text(_lanPrivateNote),
              'tags': {'arrayValue': <String, Object?>{}},
              'origin': text('normal'),
              ...stamp(),
            },
          },
          'updateTransforms': serverTime,
        },
      ],
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
}

/// Writes transfer [id] to the shared book of [householdId] on the Emulator
/// past the rules, as Lan's device would (Story 6.3): the fields of [base]
/// (a transfer read over REST) with Lan as its creator, [toAccountId] and
/// [amount]. With [deleted], the stored transfer [id] is deleted instead,
/// as her "Xoá" would.
Future<void> _writeTransferFromLan(
  String householdId,
  Map<String, Map<String, Object?>> base, {
  required String id,
  required String toAccountId,
  required int amount,
  bool deleted = false,
}) async {
  final now = DateTime.now().toUtc().toIso8601String();
  Map<String, Object?> text(String value) => {'stringValue': value};
  Map<String, Object?> time(String value) => {'timestampValue': value};
  final path = '$householdsCollection/$householdId/transactions/$id';
  final stored = deleted ? await _readDocument(path) : base;
  final fields = <String, Object?>{
    ...stored,
    'id': text(id),
    'to_account_id': text(toAccountId),
    'amount': {'integerValue': '$amount'},
    'updated_by': text(_lanUid),
    'write_id': text(newId()),
    'write_op': text(deleted ? 'delete' : 'create'),
    'edited_at': time(now),
    'deleted_at': deleted ? time(now) : {'nullValue': null},
    if (!deleted) ...{
      'created_by': text(_lanUid),
      'created_at': time(now),
      'occurred_at': time(now),
    },
  }..remove('server_updated_at');
  final response = await http.post(
    Uri.parse('$_firestoreRest:commit'),
    headers: _ownerHeaders,
    body: jsonEncode({
      'writes': [
        {
          'update': {
            'name':
                'projects/$emulatorProjectId/databases/(default)/documents/'
                '$path',
            'fields': fields,
          },
          'updateTransforms': [
            {
              'fieldPath': 'server_updated_at',
              'setToServerValue': 'REQUEST_TIME',
            },
          ],
        },
      ],
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
}

/// Adds [uid] (by default [_syncMemberUid], named [name]) to household
/// [householdId] as an active editor, with a new membership, on the
/// Emulator past the rules, as `redeemInvite` would
/// (`functions/test/support/members.ts`); with [acceptsPrivateTransfers],
/// the member takes transfers into their private funds in
/// [privateReceivingCurrency] (Story 6.3), as their app would publish it.
/// Returns the ID of the membership.
Future<String> _addSyncMember(
  String householdId, {
  String uid = _syncMemberUid,
  String name = _syncMemberName,
  bool acceptsPrivateTransfers = false,
  String? privateReceivingCurrency,
}) async {
  final membershipId = newId();
  final now = DateTime.now().toUtc().toIso8601String();
  final household = '$householdsCollection/$householdId';
  final membership = await http.post(
    Uri.parse(
      '$_firestoreRest/$household/memberships?documentId=$membershipId',
    ),
    headers: _ownerHeaders,
    body: jsonEncode({
      'fields': {
        'id': {'stringValue': membershipId},
        'uid': {'stringValue': uid},
        'status': {'stringValue': 'active'},
        'created_at': {'timestampValue': now},
      },
    }),
  );
  expect(membership.statusCode, 200, reason: membership.body);
  final member = await http.post(
    Uri.parse(
      '$_firestoreRest/$household/$membersCollection'
      '?documentId=$uid',
    ),
    headers: _ownerHeaders,
    body: jsonEncode({
      'fields': {
        'uid': {'stringValue': uid},
        'role': {'stringValue': 'editor'},
        'status': {'stringValue': 'active'},
        'membership_id': {'stringValue': membershipId},
        'write_locked': {'booleanValue': false},
        'is_child': {'booleanValue': false},
        'display_name': {'stringValue': name},
        'joined_at': {'timestampValue': now},
        if (acceptsPrivateTransfers)
          'accepts_private_transfers': {'booleanValue': true},
        'private_receiving_currency': ?switch (privateReceivingCurrency) {
          final currency? => {'stringValue': currency},
          null => null,
        },
      },
    }),
  );
  expect(member.statusCode, 200, reason: member.body);
  return membershipId;
}

/// Sets the `status` of membership [membershipId] in household
/// [householdId] on the Emulator, skipping the rules as a Command does.
Future<void> _setMembershipStatus(
  String householdId,
  String membershipId,
  String status,
) async {
  final response = await http.patch(
    Uri.parse(
      '$_firestoreRest/$householdsCollection/$householdId/memberships/'
      '$membershipId?updateMask.fieldPaths=status',
    ),
    headers: _ownerHeaders,
    body: jsonEncode({
      'fields': {
        'status': {'stringValue': status},
      },
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
}

/// Adds a viewer invite to household [householdId] on the Emulator past the
/// rules, as the owner's other device would; returns its ID.
Future<String> _addSyncInvite(String householdId) async {
  final inviteId = newId();
  final now = DateTime.now().toUtc().toIso8601String();
  final response = await http.post(
    Uri.parse(
      '$_firestoreRest/$householdsCollection/$householdId/$invitesCollection'
      '?documentId=$inviteId',
    ),
    headers: _ownerHeaders,
    body: jsonEncode({
      'fields': {
        'id': {'stringValue': inviteId},
        'code': {'stringValue': 'SYNC000000000000000000000000'},
        'role': {'stringValue': 'viewer'},
        'created_by': {'stringValue': 'e2e-other-device'},
        'created_at': {'timestampValue': now},
        'server_updated_at': {'timestampValue': now},
      },
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
  return inviteId;
}

/// Revokes invite [inviteId] of household [householdId] on the Emulator
/// past the rules.
Future<void> _revokeOnServer(String householdId, String inviteId) async {
  final now = DateTime.now().toUtc().toIso8601String();
  final response = await http.patch(
    Uri.parse(
      '$_firestoreRest/$householdsCollection/$householdId/$invitesCollection/'
      '$inviteId?updateMask.fieldPaths=revoked_at'
      '&updateMask.fieldPaths=server_updated_at',
    ),
    headers: _ownerHeaders,
    body: jsonEncode({
      'fields': {
        'revoked_at': {'timestampValue': now},
        'server_updated_at': {'timestampValue': now},
      },
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
}

/// Stories 7.5, 7.7 and 7.9, from the hub: S25 makes the loan "Vay E2E"
/// (`28a`) and the savings account "Tiết kiệm E2E"; its "Chuyển khoản tính
/// như Chi" first answered "Huỷ" (still off), then "Áp dụng" (`28b`); the
/// server has `transfer_as_expense`. A transfer of 400.000 into it counts as
/// an expense for the domain (`28c`). The USD account "Ví USD E2E" takes a
/// transfer of 500.000 from "Ví E2E": S11 shows the rate and the received
/// amount, which is typed as 20 USD (`28d`); the server has `to_amount` and
/// `to_fx_to_main` (`28e`). Ends on the hub.
Future<void> _accountKinds(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  Future<void> openNewAccount(String typeLabel, String name) async {
    // Story 4.19: the money accounts are the Tài khoản tab, not a hub row.
    await _openTab(tester, l10n, AppDestination.accounts);
    await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
    await _tap(tester, find.byKey(const ValueKey('money-accounts-create')));
    await _pumpUntilFound(tester, find.byType(AccountFormScreen));
    await _tap(tester, find.byKey(const ValueKey('account-form-type')));
    await tester.tap(find.text(typeLabel).last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('account-form-name')),
      name,
    );
    await tester.pumpAndSettle();
  }

  Future<Account> saved(String name) async {
    await _pumpUntilFound(tester, find.byType(MoneyAccountsBody));
    await _pumpUntil(
      tester,
      () => container
          .read(ledgerStoreProvider)!
          .current
          .snapshot
          .accounts
          .any((account) => account.name == name),
    );
    return container
        .read(ledgerStoreProvider)!
        .current
        .snapshot
        .accounts
        .singleWhere((account) => account.name == name);
  }

  // 1. A loan, owed 2.000.000.
  await openNewAccount(l10n.accountTypeLoan, 'Vay E2E');
  await _enterText(
    tester,
    find.byKey(const ValueKey('account-form-balance')),
    '-2000000',
  );
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '28a-loan-form');
  await _tap(tester, find.byKey(const ValueKey('account-form-save')));
  final loan = await saved('Vay E2E');
  expect(loan.type, AccountType.loan);
  expect(
    (await _readDocument(
      '$householdsCollection/$householdId/accounts/${loan.id}',
    ))['type']?['stringValue'],
    'loan',
  );
  await _pumpUntilFound(tester, find.text('Vay E2E'));

  // 2. Savings: "Huỷ" keeps the switch off, "Áp dụng" turns it on.
  await _tap(tester, find.byKey(const ValueKey('money-accounts-create')));
  await _pumpUntilFound(tester, find.byType(AccountFormScreen));
  await _tap(tester, find.byKey(const ValueKey('account-form-type')));
  await tester.tap(find.text(l10n.accountTypeSavings).last);
  await tester.pumpAndSettle();
  await _enterText(
    tester,
    find.byKey(const ValueKey('account-form-name')),
    'Tiết kiệm E2E',
  );
  await _enterText(
    tester,
    find.byKey(const ValueKey('account-form-balance')),
    '3000000',
  );
  await tester.pumpAndSettle();
  final switchFinder = find.byKey(
    const ValueKey('account-form-transfer-as-expense'),
  );
  await Scrollable.ensureVisible(tester.element(switchFinder), alignment: 0.5);
  await tester.pumpAndSettle();
  await _tap(tester, switchFinder);
  await _tap(
    tester,
    find.byKey(const ValueKey('account-form-transfer-as-expense-cancel')),
  );
  expect(tester.widget<SwitchListTile>(switchFinder).value, isFalse);
  await _tap(tester, switchFinder);
  await takeScreenshot(binding, tester, '28b-transfer-as-expense-confirm');
  await _tap(
    tester,
    find.byKey(const ValueKey('account-form-transfer-as-expense-apply')),
  );
  expect(tester.widget<SwitchListTile>(switchFinder).value, isTrue);
  await _tap(tester, find.byKey(const ValueKey('account-form-save')));
  final savings = await saved('Tiết kiệm E2E');
  expect(savings.type, AccountType.savings);
  expect(savings.transferAsExpense, isTrue);
  expect(
    (await _readDocument(
      '$householdsCollection/$householdId/accounts/${savings.id}',
    ))['transfer_as_expense']?['booleanValue'],
    true,
  );
  await takeScreenshot(binding, tester, '28c-savings-listed');

  // 3. A transfer of 400.000 into the savings account.
  final wallet = container
      .read(ledgerStoreProvider)!
      .current
      .snapshot
      .accounts
      .singleWhere(
        (account) => account.name == 'Ví E2E' && account.deletedAt == null,
      );
  Finder pickerRow(String id) => find.byKey(ValueKey('account-picker-$id'));
  String fieldValue(String key) {
    final field = tester.widget<RecordPickerField>(find.byKey(ValueKey(key)));
    return field.value ?? field.placeholder;
  }

  Future<void> openTransfer(String toId, String digits) async {
    container.read(routerProvider).go(AppRoutes.home);
    await _pumpUntilFound(tester, find.byType(HomeBody));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const ValueKey('quick-record-transfer')));
    await _pumpUntilFound(tester, find.byType(RecordFormScreen));
    for (final key in digits.split('')) {
      final name = key == 'k'
          ? AmountKey.tripleZero.name
          : AmountKey.ofDigit(int.parse(key)).name;
      await _tap(tester, find.byKey(ValueKey('keypad-key-$name')));
    }
    await _tap(tester, find.byKey(const ValueKey('record-form-from')));
    await _pumpUntilFound(tester, find.byType(AccountPickerSheet));
    await _tap(tester, pickerRow(wallet.id));
    await _tap(tester, find.byKey(const ValueKey('record-form-to')));
    await _pumpUntilFound(tester, find.byType(AccountPickerSheet));
    await _tap(tester, pickerRow(toId));
  }

  await openTransfer(savings.id, '400k');
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await _pumpUntil(
    tester,
    () => find.byType(RecordFormScreen).evaluate().isEmpty,
  );
  final intoSavings = await _readTransactionWhere(
    householdId,
    (doc) =>
        doc['kind']?['stringValue'] == 'transfer' &&
        doc['to_account_id']?['stringValue'] == savings.id,
  );
  expect(intoSavings['amount']!['integerValue'], '400000');
  final liveSnapshot = container.read(ledgerStoreProvider)!.current.snapshot;
  final transfer = liveSnapshot.transactions.whereType<Transfer>().singleWhere(
    (tx) => tx.id == intoSavings['id']!['stringValue'],
  );
  expect(transferCountsAsExpense(transfer, liveSnapshot), isTrue);
  await takeScreenshot(binding, tester, '28d-transfer-into-savings');

  // 4. A USD account, then 500.000 from "Ví E2E" into it as 20 USD.
  container.read(routerProvider).go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
  await openNewAccount(l10n.accountTypeCash, 'Ví USD E2E');
  await _tap(tester, find.byKey(const ValueKey('account-form-currency')));
  await tester.tap(find.text(l10n.currencyNameUsd).last);
  await tester.pumpAndSettle();
  await _enterText(
    tester,
    find.byKey(const ValueKey('account-form-balance')),
    '100',
  );
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('account-form-save')));
  final usd = await saved('Ví USD E2E');
  expect(usd.currency, 'USD');

  await openTransfer(usd.id, '500k');
  await _tap(tester, find.byKey(const ValueKey('record-form-hide-keypad')));
  final toAmount = find.byKey(const ValueKey('record-form-cross-to-amount'));
  await _pumpUntilFound(tester, toAmount);
  await Scrollable.ensureVisible(tester.element(toAmount), alignment: 0.5);
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('record-form-cross-rate')), findsOneWidget);
  await _enterText(tester, toAmount, '20');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  expect(fieldValue('record-form-to'), 'Ví USD E2E');
  expect(
    find.byKey(const ValueKey('record-form-cross-rate-recalculated')),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '28e-cross-currency-transfer');
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await _pumpUntil(
    tester,
    () => find.byType(RecordFormScreen).evaluate().isEmpty,
  );
  final cross = await _readTransactionWhere(
    householdId,
    (doc) =>
        doc['kind']?['stringValue'] == 'transfer' &&
        doc['to_account_id']?['stringValue'] == usd.id,
  );
  expect(cross['amount']!['integerValue'], '500000');
  expect(cross['to_amount']!['integerValue'], '2000');
  expect(cross['to_fx_to_main']!['stringValue'], '25000');

  container.read(routerProvider).go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 11.3: the owner opens the book's "Notes" view, taps "Tạo", writes a
/// note on S15 with a colour and saves; the card shows in the list and the
/// server has the document in the shared book. The book goes back to "Ngày".
Future<void> _dayNotes(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final router = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  ).read(routerProvider);
  const text = 'Sinh nhật mẹ, chi nhiều';

  // 1. Sổ › Notes: nothing yet, and "Tạo" for the owner.
  router.go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  await _tap(tester, find.byKey(const ValueKey('book-view-notes')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('book-notes')));
  expect(find.byKey(const ValueKey('book-notes-empty')), findsOneWidget);
  await takeScreenshot(binding, tester, '29a-notes-empty');

  // 2. "Tạo": S15 with the colours; a text and "Tím".
  await _tap(tester, find.byKey(const ValueKey('book-notes-create')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('day-note-text')));
  await _enterText(tester, find.byKey(const ValueKey('day-note-text')), text);
  await _tap(tester, find.byKey(const ValueKey('day-note-color-chart-1')));
  await takeScreenshot(binding, tester, '29b-day-note-form');

  // 3. "Lưu": back in the list, with the card.
  await _tap(tester, find.byKey(const ValueKey('day-note-save')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('book-notes')));
  await _pumpUntilFound(tester, find.text(text));
  await takeScreenshot(binding, tester, '29c-day-note-card');

  // 4. The server has the note in the shared book.
  final docs = await _readLedgerDocs(householdId, 'day_notes', 1);
  final stored = docs.single;
  expect(stored['text']?['stringValue'], text);
  expect(stored['color']?['stringValue'], 'chart-1');
  expect(stored['write_op']?['stringValue'], 'create');

  // 5. A search for the words (no accents) lists the note; other words none.
  await _tap(tester, find.byKey(const ValueKey('book-search-button')));
  await _enterText(
    tester,
    find.byKey(const ValueKey('book-search')),
    'sinh nhat',
  );
  expect(find.text(text), findsOneWidget);
  await _enterText(tester, find.byKey(const ValueKey('book-search')), 'zzz');
  expect(find.byKey(const ValueKey('book-notes-no-match')), findsOneWidget);
  await _tap(tester, find.byKey(const ValueKey('book-search-close')));

  // The book shows "Ngày" again for the steps that follow.
  await _tap(tester, find.byKey(const ValueKey('book-view-day')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('book-list')));

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 14.1, S41: the owner turns "Cho phép kết nối AI" on, agrees to the
/// consent when it is asked, names a connection code and sees it once; the
/// list shows it, and "Thu hồi" removes it. The Commands run on the
/// Functions Emulator (`createMcpToken`, `revokeMcpToken`).
Future<void> _aiConnections(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  const label = 'Claude E2E';

  // 1. S41 with the switch off: the explanation, no create button.
  router.go(AppRoutes.aiConnections);
  await _pumpUntilFound(tester, find.byKey(aiConnectionsSwitchKey));
  expect(find.text(l10n.aiConnectionsOffMessage), findsOneWidget);
  expect(find.byKey(aiConnectionsCreateKey), findsNothing);
  await takeScreenshot(binding, tester, '29a-ai-connections-off');

  // 2. The owner turns it on: the create button shows.
  await _tap(tester, find.byKey(aiConnectionsSwitchKey));
  await _pumpUntilFound(tester, find.byKey(aiConnectionsCreateKey));
  expect(find.text(l10n.aiConnectionsOffMessage), findsNothing);
  await takeScreenshot(binding, tester, '29b-ai-connections-on');

  // The claude.ai group shows the run.app address of the dev project.
  await tester.ensureVisible(find.byKey(aiConnectionsServerUrlKey));
  expect(
    find.text('https://mcp-1082539481188.asia-southeast1.run.app'),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, 'ai_connections_claude_ai');

  // CI web does not build functions/ (and the Functions Emulator has no
  // Secret Manager there), so `recordConsent` and `createMcpToken` are not
  // loaded: the rest runs where they are (Android, a local web run).
  if (!await _commandIsLoaded(createMcpTokenCommand)) {
    router.go(AppRoutes.household);
    await _pumpUntilFound(tester, find.byType(HubLinkRow));
    return;
  }

  // 3. Consent (once), then the name, then the code shown once.
  final consentAccept = find.byKey(aiConnectionsConsentAcceptKey);
  await _pumpUntil(
    tester,
    () =>
        tester.widget<FilledButton>(find.byKey(aiConnectionsCreateKey)).enabled,
  );
  await _tap(tester, find.byKey(aiConnectionsCreateKey));
  await tester.pump(const Duration(seconds: 1));
  if (consentAccept.evaluate().isNotEmpty) {
    await takeScreenshot(binding, tester, '29c-ai-connections-consent');
    await _tap(tester, consentAccept);
  }
  final nameField = find.byKey(aiConnectionsNameFieldKey);
  await _pumpUntilFound(tester, nameField);
  await tester.enterText(nameField, label);
  await tester.pump();
  await takeScreenshot(binding, tester, '29d-ai-connections-name');
  await _tap(tester, find.byKey(aiConnectionsCreateConfirmKey));
  await _pumpUntilFound(tester, find.byKey(tokenRevealKey));
  expect(find.byKey(tokenRevealTokenKey), findsOneWidget);
  expect(find.text(l10n.aiConnectionsRevealWarning), findsOneWidget);
  await takeScreenshot(binding, tester, '29e-ai-connections-code');
  await _tap(tester, find.byKey(tokenRevealDoneKey));

  // 4. The list has the connection; the code is gone.
  await _pumpUntilFound(tester, find.text(label));
  expect(find.byKey(tokenRevealKey), findsNothing);
  await takeScreenshot(binding, tester, '29f-ai-connections-list');

  // 5. Thu hồi: the connection leaves the list.
  final revoke = find.descendant(
    of: find.widgetWithText(ListTile, label),
    matching: find.text(l10n.aiConnectionsRevoke),
  );
  await _tap(tester, revoke);
  await _tap(tester, find.byKey(aiConnectionRevokeConfirmKey));
  await _pumpUntil(tester, () => find.text(label).evaluate().isEmpty);
  expect(find.text(l10n.aiConnectionsEmpty), findsOneWidget);
  await takeScreenshot(binding, tester, '29g-ai-connections-revoked');

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 21.3: Ăn uống. The hub has "Ăn uống" for the owner while it is off;
/// S70's switch opens the consent screen; "Đồng ý và bật" records the
/// `nutrition` consent (the `recordConsent` Command) and writes
/// `settings/nutrition`, and the module opens on an empty Hôm nay. A second
/// device reads the same document, so what it must show (the hub row for
/// every member) follows from it; the widget tests cover the roles.
Future<void> _mealsEnable(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);

  // 1. The hub has "Ăn uống" for the owner; S70 shows the switch.
  // ignore: cascade_invocations
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
  expect(find.text(l10n.navMeals), findsOneWidget);
  await _tap(tester, find.text(l10n.navMeals));
  await _pumpUntilFound(tester, find.byKey(mealsSwitchKey));

  // CI web does not build functions/, so `recordConsent` is not loaded
  // there: the rest runs where it is (Android, a local web run).
  if (!await _commandIsLoaded(recordConsentCommand)) {
    router.go(AppRoutes.household);
    await _pumpUntilFound(tester, find.byType(HubLinkRow));
    return;
  }

  // 2. The switch opens the consent screen; "Đồng ý và bật" turns it on.
  await _tap(tester, find.byKey(mealsSwitchKey));
  await _pumpUntilFound(tester, find.byKey(mealsConsentAcceptKey));
  expect(find.text(l10n.mealsConsentTitle), findsOneWidget);
  await _pumpUntil(
    tester,
    () =>
        tester.widget<FilledButton>(find.byKey(mealsConsentAcceptKey)).enabled,
  );
  await takeScreenshot(binding, tester, 'meals_consent');
  await _tap(tester, find.byKey(mealsConsentAcceptKey));

  // 3. The module opens on Hôm nay, empty.
  await _pumpUntilFound(tester, find.byKey(mealsEmptyKey));
  expect(find.text(l10n.mealsEmptyTitle), findsOneWidget);
  await takeScreenshot(binding, tester, 'meals_empty');

  // 4. What every device reads: the switch and the consent that proves it.
  final settings = await FirestoreRest(_emulator.emulatorHost!)
      .get('$householdsCollection/$householdId/settings/nutrition');
  expect(settings?['enabled'], isTrue);
  expect(settings?['consent_id'], isA<String>());

  // 5. Turning it off hides the module, and nothing else changes.
  router.go(AppRoutes.mealsSettings);
  await _pumpUntilFound(tester, find.byKey(mealsSwitchKey));
  await _tap(tester, find.byKey(mealsSwitchKey));
  final rest = FirestoreRest(_emulator.emulatorHost!);
  final settingsPath = '$householdsCollection/$householdId/settings/nutrition';
  var stillOn = true;
  for (var i = 0; i < 50 && stillOn; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    stillOn = (await rest.get(settingsPath))?['enabled'] != false;
  }
  expect(stillOn, isFalse);
  // Turning off keeps the consent.
  expect((await rest.get(settingsPath))?['consent_id'], isA<String>());
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 21.4: S66. The module is turned on again (the consent is kept, so
/// no consent screen); "Thêm người" opens the form, which fills in a made-up
/// person, ticks the consent and saves. The `recordConsent` Command records
/// the `nutrition_profile` consent first; the profile on the server carries
/// its `consent_id`, and Cá nhân shows the ★ target.
Future<void> _mealsProfile(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);

  // CI web does not build functions/, so `recordConsent` is not loaded
  // there: the rest runs where it is (Android, a local web run).
  if (!await _commandIsLoaded(recordConsentCommand)) return;

  // 1. Turn the module on again; the kept consent is reused.
  router.go(AppRoutes.mealsSettings);
  await _pumpUntilFound(tester, find.byKey(mealsSwitchKey));
  await _tap(tester, find.byKey(mealsSwitchKey));
  await _pumpUntil(
    tester,
    () => container.read(nutritionEnabledProvider),
    timeout: const Duration(seconds: 30),
  );

  // 2. The form, filled with made-up numbers.
  router.go(AppRoutes.mealsNewPerson);
  await _pumpUntilFound(tester, find.byKey(mealsProfileFieldKey('name')));
  await _enterText(tester, find.byKey(mealsProfileFieldKey('name')), 'Người A');
  await _tap(tester, find.byKey(mealsProfileSexKey('female')));
  await _enterText(tester, find.byKey(mealsProfileFieldKey('age')), '30');
  await _enterText(tester, find.byKey(mealsProfileFieldKey('height')), '160');
  await _enterText(
    tester,
    find.byKey(mealsProfileFieldKey('start-weight')),
    '65',
  );
  await _enterText(
    tester,
    find.byKey(mealsProfileFieldKey('goal-weight')),
    '60',
  );
  await _tap(tester, find.byKey(mealsProfileConsentKey));
  await takeScreenshot(binding, tester, 'meals_profile_form');
  await _pumpUntil(
    tester,
    () => tester.widget<FilledButton>(find.byKey(mealsProfileSaveKey)).enabled,
  );
  await _tap(tester, find.byKey(mealsProfileSaveKey));

  // 3. Cá nhân shows the ★ target.
  await _pumpUntilFound(tester, find.byKey(mealsTargetsDailyKey));
  await takeScreenshot(binding, tester, 'meals_targets');

  // 4. The server holds the profile with the consent that proves it.
  final profiles = container.read(liveProfilesProvider);
  expect(profiles, hasLength(1));
  final rest = FirestoreRest(_emulator.emulatorHost!);
  final path =
      '$householdsCollection/$householdId/nutrition_profiles/${profiles.single.id}';
  Map<String, Object?>? doc;
  for (var i = 0; i < 50 && doc?['consent_id'] == null; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    doc = await rest.get(path);
  }
  expect(doc?['consent_id'], isA<String>());
  expect(doc?['membership_id'], isNull);

  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 21.5: S64 and the Food form. The module is turned on (it is off when
/// the profile step could not run); a Food is added with made-up numbers, the
/// list shows its summary line and finds it as "ca phe" without diacritics,
/// and the server holds the Food.
Future<void> _mealsFoods(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);

  // CI web does not build functions/, so `recordConsent` is not loaded
  // there and the module stays off: the rest runs where it is.
  if (!await _commandIsLoaded(recordConsentCommand)) return;

  if (!container.read(nutritionEnabledProvider)) {
    router.go(AppRoutes.mealsSettings);
    await _pumpUntilFound(tester, find.byKey(mealsSwitchKey));
    await _tap(tester, find.byKey(mealsSwitchKey));
    await _pumpUntil(
      tester,
      () => container.read(nutritionEnabledProvider),
      timeout: const Duration(seconds: 30),
    );
  }

  // 1. The form, filled with made-up numbers.
  router.go(AppRoutes.mealsNewFood);
  await _pumpUntilFound(tester, find.byKey(mealsFoodFieldKey('name')));
  await _enterText(tester, find.byKey(mealsFoodFieldKey('name')), 'Cà phê sữa');
  await _enterText(tester, find.byKey(mealsFoodFieldKey('unit')), 'ly');
  await _enterText(tester, find.byKey(mealsFoodFieldKey('grams')), '200');
  await _enterText(tester, find.byKey(mealsFoodFieldKey('kcal')), '60');
  await _enterText(tester, find.byKey(mealsFoodFieldKey('protein')), '2');
  await _enterText(tester, find.byKey(mealsFoodFieldKey('carb')), '9');
  await _enterText(tester, find.byKey(mealsFoodFieldKey('fat')), '2');
  await _enterText(tester, find.byKey(mealsFoodFieldKey('group')), 'Đồ uống');
  await takeScreenshot(binding, tester, 'meals_food_form');
  await _tap(tester, find.byKey(mealsFoodSaveKey));

  // 2. S64 shows it; a search without diacritics finds it.
  router.go(AppRoutes.mealsFoods);
  await _pumpUntilFound(tester, find.byType(NutritionFoodsBody));
  await _enterText(tester, find.byKey(mealsFoodsSearchKey), 'ca phe');
  await _pumpUntil(
    tester,
    () => container.read(liveFoodsProvider).length == 1,
    timeout: const Duration(seconds: 30),
  );
  final foods = container.read(liveFoodsProvider);
  await _pumpUntilFound(tester, find.byKey(mealsFoodRowKey(foods.single.id)));
  await takeScreenshot(binding, tester, 'meals_foods');

  // 3. The server holds the Food.
  final rest = FirestoreRest(_emulator.emulatorHost!);
  final path =
      '$householdsCollection/$householdId/nutrition_foods/${foods.single.id}';
  Map<String, Object?>? doc;
  for (var i = 0; i < 50 && doc?['name'] == null; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    doc = await rest.get(path);
  }
  expect(doc?['name'], 'Cà phê sữa');

  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 21.7: S61 and the Home card. Items for today and tomorrow are
/// written for the first profile and the first Food of the earlier steps; the
/// Home card opens the Today tab on Cả nhà, "next day" shows the plan (the
/// "Kế hoạch" tag), and a person is picked when the household has several.
Future<void> _mealsToday(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  // The earlier steps make a profile and a Food where `recordConsent` is
  // loaded; the store may still be reading after the last step.
  if (!await _commandIsLoaded(recordConsentCommand)) return;
  // The hub listens to nothing from the store, so a one-off read would
  // start it again each time: keep it open while the step waits and runs.
  final keepStore = container.listen(nutritionStateProvider, (_, _) {});
  await _pumpUntil(
    tester,
    () =>
        container.read(liveProfilesProvider).isNotEmpty &&
        container.read(liveFoodsProvider).isNotEmpty,
    timeout: const Duration(seconds: 30),
  );
  final profile = container.read(liveProfilesProvider).first;
  final food = container.read(liveFoodsProvider).first;

  final today = container.read(appTodayProvider);
  MealPlanItem item(CalendarDay day, {ItemStatus status = ItemStatus.open}) =>
      MealPlanItem(
        id: newId(),
        profileId: profile.id,
        occurredOn: day,
        meal: MealType.lunch,
        foodId: food.id,
        quantity: 1,
        editedAt: DateTime.now().toUtc(),
        status: status,
      );
  final written = await container.read(nutritionWriterProvider)!.write([
    PlanItemChange.create(item(today, status: ItemStatus.eaten)),
    PlanItemChange.create(item(today.addDays(1))),
  ]);
  expect(written, isA<Ok<List<NutritionBatch>, Failure>>());

  router.go('/home');
  await _pumpUntilFound(tester, find.byKey(mealsTodayCardKey));
  await takeScreenshot(binding, tester, 'meals_home_card');

  await _tap(tester, find.byKey(mealsTodayCardKey));
  await _pumpUntilFound(tester, find.byKey(mealsIntakeKey(profile.id)));
  await takeScreenshot(binding, tester, 'meals_today_family');

  await _tap(tester, find.byKey(mealsDayNextKey));
  await _pumpUntilFound(tester, find.text(l10n.mealsIntakePlanned).first);

  final person = find.byKey(ValueKey('meals-view-${profile.id}'));
  if (person.evaluate().isNotEmpty) await _tap(tester, person);
  await takeScreenshot(binding, tester, 'meals_today_person');

  keepStore.close();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 21.8: S61 marks an open dish eaten with its status icon, S62 raises
/// the quantity by one step and saves it when the sheet closes, and S63 adds
/// an unplanned dish (always eaten). Each change shows in the store at once.
Future<void> _mealsMark(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  // CI web does not build functions/, so the earlier steps made nothing
  // there; where they ran, a missing profile or Food must fail the step.
  if (!await _commandIsLoaded(recordConsentCommand)) return;
  // The hub listens to nothing from the store, so a one-off read would
  // start it again each time: keep it open while the step waits and runs.
  final keepStore = container.listen(nutritionStateProvider, (_, _) {});
  await _pumpUntil(
    tester,
    () =>
        container.read(liveProfilesProvider).isNotEmpty &&
        container.read(liveFoodsProvider).isNotEmpty,
    timeout: const Duration(seconds: 30),
  );
  final profile = container.read(liveProfilesProvider).first;
  final food = container.read(liveFoodsProvider).first;

  final today = container.read(appTodayProvider);
  final item = MealPlanItem(
    id: newId(),
    profileId: profile.id,
    occurredOn: today,
    meal: MealType.dinner,
    foodId: food.id,
    quantity: 1,
    editedAt: DateTime.now().toUtc(),
  );
  final written = await container.read(nutritionWriterProvider)!.write([
    PlanItemChange.create(item),
  ]);
  expect(written, isA<Ok<List<NutritionBatch>, Failure>>());

  router.go(AppRoutes.meals);
  await _pumpUntilFound(tester, find.byKey(mealsIntakeKey(profile.id)));
  final person = find.byKey(ValueKey('meals-view-${profile.id}'));
  if (person.evaluate().isNotEmpty) await _tap(tester, person);

  ItemStatus? statusOf() => container.read(mealItemProvider(item.id))?.status;
  await _pumpUntilFound(tester, find.byKey(mealsStatusKey(item.id)));
  await _tap(tester, find.byKey(mealsStatusKey(item.id)));
  await _pumpUntil(tester, () => statusOf() == ItemStatus.eaten);
  await takeScreenshot(binding, tester, 'meals_mark_eaten');

  await _tap(tester, find.byKey(mealsRowKey(item.id)));
  await _pumpUntilFound(tester, find.byKey(mealsItemSheetKey));
  await _tap(tester, find.byKey(const ValueKey('meals-item-quantity-more')));
  await takeScreenshot(binding, tester, 'meals_item_sheet');
  await _tap(tester, find.byTooltip(l10n.mealsItemSheetClose).last);
  await _pumpUntil(
    tester,
    () => container.read(mealItemProvider(item.id))?.quantity == 1.5,
  );

  final before = container.read(nutritionStateProvider).value?.items.length;
  await _tap(tester, find.byKey(mealsAddButtonKey));
  await _tap(tester, find.byKey(mealsAddFoodKey));
  await _pumpUntilFound(tester, find.byKey(mealsPickerFoodKey(food.id)).first);
  await _tap(tester, find.byKey(mealsPickerFoodKey(food.id)).first);
  await _tap(tester, find.byKey(mealsAddSubmitKey));
  await _pumpUntil(tester, () {
    final items = container.read(nutritionStateProvider).value?.items;
    return items != null &&
        items.length == (before ?? 0) + 1 &&
        items.values.any(
          (stored) => stored.unplanned && stored.status == ItemStatus.eaten,
        );
  });
  await takeScreenshot(binding, tester, 'meals_unplanned');

  keepStore.close();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 22.1: S67. The Đi chợ tab lists the food of the dinner the earlier
/// step planned for today, in the default range; the weekend chip moves the
/// range line to Saturday and Sunday.
Future<void> _mealsShopping(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  if (!await _commandIsLoaded(recordConsentCommand)) return;
  final keepStore = container.listen(nutritionStateProvider, (_, _) {});
  await _pumpUntil(
    tester,
    () => container.read(liveProfilesProvider).isNotEmpty,
    timeout: const Duration(seconds: 30),
  );
  router.go(AppRoutes.mealsShopping);
  await _pumpUntilFound(tester, find.byKey(mealsShoppingRangeKey));
  expect(find.text(l10n.mealsShoppingPresetTonightAndTomorrow), findsOneWidget);
  await _pumpUntil(
    tester,
    () => container.read(shoppingListForProvider)?.isEmpty == false,
  );
  await takeScreenshot(binding, tester, 'meals_shopping');

  await _tap(
    tester,
    find.byKey(mealsShoppingPresetKey(MealRangePreset.weekend)),
  );
  await _pumpUntil(
    tester,
    () =>
        container.read(shoppingRangeChoiceProvider).preset ==
        MealRangePreset.weekend,
  );

  // Story 22.2 (UJ-8 steps 4 and 5): tick two rows, see them in the shared
  // state, send the list, then clear every mark.
  await _tap(
    tester,
    find.byKey(mealsShoppingPresetKey(MealRangePreset.tonightAndTomorrow)),
  );
  await _pumpUntil(
    tester,
    () => container.read(shoppingListForProvider)?.isEmpty == false,
  );
  final rows = container
      .read(shoppingListForProvider)!
      .sections
      .expand((section) => section.rows)
      .take(2)
      .map((row) => row.foodId)
      .toList();
  for (final foodId in rows) {
    await _tap(
      tester,
      find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith(
              'meals-shopping-box-',
            ) &&
            (widget.key! as ValueKey<String>).value.endsWith(foodId),
      ),
    );
  }
  await _pumpUntil(
    tester,
    () => container.read(shoppingBoughtIdsProvider).length == rows.length,
  );
  await takeScreenshot(binding, tester, 'meals_shopping_ticked');
  await _tap(tester, find.byKey(mealsShoppingShareKey));
  await tester.pump(const Duration(milliseconds: 500));
  await _tap(tester, find.byKey(mealsMoreKey));
  await _tap(tester, find.byKey(mealsMenuKey('clear-ticks')));
  await _tap(tester, find.byKey(mealsShoppingClearConfirmKey));
  await _pumpUntil(
    tester,
    () => container.read(shoppingBoughtIdsProvider).isEmpty,
  );

  keepStore.close();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 22.3: the Cân nặng card of the Cá nhân tab. "Ghi cân nặng" saves one
/// weigh-in of the shown profile (offline-capable, through the writer), and the
/// weight chart shows with it.
Future<void> _mealsWeight(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  if (!await _commandIsLoaded(recordConsentCommand)) return;
  final keepStore = container.listen(nutritionStateProvider, (_, _) {});
  await _pumpUntil(
    tester,
    () => container.read(liveProfilesProvider).isNotEmpty,
    timeout: const Duration(seconds: 30),
  );
  router.go(AppRoutes.mealsMe);
  await _pumpUntilFound(tester, find.byKey(mealsWeightCardKey));
  final shown = container.read(shownProfileProvider)!;
  await _tap(tester, find.byKey(mealsWeightAddKey));
  await _enterText(tester, find.byKey(mealsWeightKgKey), '64.3');
  await _tap(tester, find.byKey(mealsWeightSaveKey));
  await _pumpUntilFound(tester, find.byKey(mealsWeightChartKey));
  expect(container.read(weightLogOfProvider(shown.id)), hasLength(1));
  await takeScreenshot(binding, tester, 'meals_weight_chart');

  keepStore.close();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 22.4: the Thâm hụt card and the Bảng 7 tuần card of the Cá nhân tab.
/// The earlier weight step left a weigh-in; the weekly table has the weeks of
/// the plan and the row "Cả kế hoạch".
Future<void> _mealsDeficit(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  if (!await _commandIsLoaded(recordConsentCommand)) return;
  final keepStore = container.listen(nutritionStateProvider, (_, _) {});
  await _pumpUntil(
    tester,
    () => container.read(liveProfilesProvider).isNotEmpty,
    timeout: const Duration(seconds: 30),
  );
  router.go(AppRoutes.mealsMe);
  await _pumpUntilFound(tester, find.byKey(mealsDeficitCardKey));
  await takeScreenshot(binding, tester, 'meals_deficit');
  await tester.ensureVisible(find.byKey(mealsWeekTableKey));
  await tester.pumpAndSettle();
  expect(find.byKey(mealsWeekKey(1)), findsOneWidget);
  expect(find.byKey(mealsWeeksTotalKey), findsOneWidget);
  await takeScreenshot(binding, tester, 'meals_week_table');

  keepStore.close();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Runs [body] and fails with the first line of every Flutter error it raised,
/// so a layout or build error in a step names itself.
Future<void> _expectNoFlutterErrors(
  Future<void> Function(void Function(String) stage) body,
) async {
  final previous = FlutterError.onError;
  final errors = <String>{};
  var current = 'start';
  FlutterError.onError = (details) {
    final message = details.exceptionAsString().replaceAll('\n', ' ');
    errors.add(
      '$current: ${message.length > 700 ? message.substring(0, 700) : message}',
    );
  };
  try {
    await body((name) => current = name);
  } finally {
    FlutterError.onError = previous;
  }
  expect(errors, isEmpty);
}

/// Story 23.4: the owner opens the profile made by the earlier steps (the
/// import's "Người B" is undone by then), deletes it for good with the typed
/// name, and the store no longer holds it. Skipped where
/// `purgeNutritionProfile` is not loaded (CI web does not build functions/).
Future<void> _mealsPurge(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
  void Function(String) stage,
) async {
  if (!await _commandIsLoaded(purgeNutritionProfileCommand)) return;
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final keepStore = container.listen(nutritionStateProvider, (_, _) {});
  await _pumpUntil(
    tester,
    () => container.read(liveProfilesProvider).isNotEmpty,
    timeout: const Duration(seconds: 30),
  );
  final target = container.read(liveProfilesProvider).firstOrNull;
  if (target == null) {
    keepStore.close();
    fail('The nutrition store holds no profile to delete.');
  }
  final before = container.read(liveProfilesProvider).length;

  stage('open the profile');
  router.go(mealsPersonRoute(target.id));
  await _pumpUntilFound(tester, find.byKey(mealsProfilePurgeKey));
  await tester.ensureVisible(find.byKey(mealsProfilePurgeKey));
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(mealsProfilePurgeKey));
  await _pumpUntilFound(tester, find.byKey(mealsProfilePurgeNameKey));
  await _enterText(
    tester,
    find.byKey(mealsProfilePurgeNameKey),
    target.displayName,
  );
  await takeScreenshot(binding, tester, 'meals_purge');
  stage('purge');
  await _tap(tester, find.byKey(mealsProfilePurgeConfirmKey));
  await _pumpUntil(
    tester,
    () => container
        .read(liveProfilesProvider)
        .every((profile) => profile.id != target.id),
    timeout: const Duration(seconds: 30),
  );
  expect(container.read(liveProfilesProvider), hasLength(before - 1));

  keepStore.close();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 23.5: the same module in a 1280 x 800 window, the size of the web
/// run in CI: Hôm nay, Đi chợ and Cá nhân with the sidebar, so the GIF shows
/// the expanded layout.
Future<void> _mealsDesktop(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  void Function(String) stage,
) async {
  // CI web does not build functions/, so `recordConsent` is not loaded
  // there and the module stays off with no profile: the rest runs where it
  // is (Android, a local web run).
  if (!await _commandIsLoaded(recordConsentCommand)) return;
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final keepStore = container.listen(nutritionStateProvider, (_, _) {});
  await _pumpUntil(
    tester,
    () => container.read(liveProfilesProvider).isNotEmpty,
    timeout: const Duration(seconds: 30),
  );
  final ratio = tester.view.devicePixelRatio;
  tester.view.physicalSize = const Size(1280, 800) * ratio;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpAndSettle();
  expect(
    WindowClass.fromWidth(
      MediaQuery.sizeOf(tester.element(find.byType(Scaffold).first)).width,
    ),
    WindowClass.expanded,
  );

  stage('today');
  router.go(AppRoutes.meals);
  await _pumpUntilFound(tester, find.byKey(mealsDayNextKey));
  expect(tester.takeException(), isNull);
  await takeScreenshot(binding, tester, 'meals_desktop_today');

  stage('shopping');
  router.go(AppRoutes.mealsShopping);
  await _pumpUntilFound(tester, find.byKey(mealsShoppingRangeKey));
  expect(tester.takeException(), isNull);
  await takeScreenshot(binding, tester, 'meals_desktop_shopping');

  stage('personal');
  router.go(AppRoutes.mealsMe);
  await _pumpUntilFound(tester, find.byKey(mealsWeightCardKey));
  expect(tester.takeException(), isNull);
  await takeScreenshot(binding, tester, 'meals_desktop_personal');

  // The window returns to the phone size on Home, a tab of the shell: the
  // pages outside the shell move between the sidebar and the bottom bar, and
  // the web semantics tree rejects that update.
  stage('leave the module at the desktop size');
  keepStore.close();
  router.go(AppRoutes.home);
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('home-right-column')),
  );
  stage('back to the phone size');
  // As the expanded frame step does: the web semantics tree needs a handle
  // while the window changes size.
  final semantics = tester.ensureSemantics();
  tester.view.resetPhysicalSize();
  await tester.pumpAndSettle();
  await _pumpUntilFound(tester, find.byType(AppBottomNav));
  semantics.dispose();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 23.3: S61 shows the banner of a meal plan proposal written as the
/// `mcp` function would, S68 previews its day, and Áp dụng puts the item in the
/// plan (`origin: ai`) and marks the proposal `confirmed`.
Future<void> _mealsAiProposal(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  if (!await _commandIsLoaded(recordConsentCommand)) return;
  final keepStore = container.listen(nutritionStateProvider, (_, _) {});
  await _pumpUntil(
    tester,
    () =>
        container.read(liveProfilesProvider).isNotEmpty &&
        container.read(liveFoodsProvider).isNotEmpty,
    timeout: const Duration(seconds: 30),
  );
  final scope = container.read(ledgerScopeProvider)!;
  final profile = container.read(liveProfilesProvider).first;
  final food = container.read(liveFoodsProvider).first;
  final proposalId = newId();
  final tomorrow = DateTime.now().add(const Duration(days: 1));
  final day = CalendarDay(tomorrow.year, tomorrow.month, tomorrow.day);
  final now = DateTime.now().toUtc();
  final proposalPath =
      '$householdsCollection/$householdId/private/${scope.membershipId}'
      '/proposals/$proposalId';
  final rest = FirestoreRest(_emulator.emulatorHost!);
  await rest.set(proposalPath, {
    'id': proposalId,
    'action': 'meal_plan',
    'target_id': profile.id,
    'target_zone': null,
    'base_edited_at': null,
    'payload': {
      'mode': 'add',
      'items': [
        {
          'occurred_on': day.iso,
          'meal': 'dinner',
          'food_id': food.id,
          'quantity': 1,
        },
      ],
      'note': 'Bữa tối nhẹ',
    },
    'client_name': 'Claude Code',
    'token_id': 'e2e-token',
    'created_at': now,
    'expires_at': now.add(const Duration(days: 7)),
    'status': 'pending',
    'resolved_at': null,
  });

  router.go(AppRoutes.meals);
  final banner = find.byKey(mealPlanBannerKey);
  await _pumpUntilFound(tester, banner);
  await _tap(tester, banner);
  await _pumpUntilFound(tester, find.byKey(mealPlanApplyKey));
  await takeScreenshot(binding, tester, 'meals_ai_preview');
  await _tap(tester, find.byKey(mealPlanApplyKey));
  await _pumpUntilFound(tester, find.text(l10n.mealPlanApplied(1)));
  await takeScreenshot(binding, tester, 'meals_ai_applied');

  final deadline = DateTime.now().add(const Duration(seconds: 20));
  Map<String, Object?>? proposal;
  while (true) {
    proposal = await rest.get(proposalPath);
    if (proposal?['status'] == 'confirmed' ||
        DateTime.now().isAfter(deadline)) {
      break;
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  expect(proposal?['status'], 'confirmed');
  expect(
    container
        .read(nutritionStateProvider)
        .value!
        .items
        .values
        .where((item) => item.proposalId == proposalId),
    hasLength(1),
  );

  keepStore.close();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 21.6: S69. A made-up workbook (built in memory) is imported. The
/// errors file shows its bad rows on the preview. The file without errors maps
/// "Người A" to the profile the earlier step made and "Người B" to a new
/// profile with no member (its consent is recorded by `recordConsent`);
/// importing writes the records with one `import_batch_id`. Importing the
/// same file again plans nothing, and "Hoàn tác lần nhập" soft-deletes the
/// records on the server.
Future<void> _mealsImport(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
  _KeptPicker picker, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);

  // CI web does not build functions/, so `recordConsent` is not loaded
  // there: the rest runs where it is (Android, a local web run).
  if (!await _commandIsLoaded(recordConsentCommand)) return;

  if (!container.read(nutritionEnabledProvider)) {
    router.go(AppRoutes.mealsSettings);
    await _pumpUntilFound(tester, find.byKey(mealsSwitchKey));
    await _tap(tester, find.byKey(mealsSwitchKey));
    await _pumpUntil(
      tester,
      () => container.read(nutritionEnabledProvider),
      timeout: const Duration(seconds: 30),
    );
  }
  final own = container.read(liveProfilesProvider).firstOrNull;

  Future<void> choose(String personKey, String label) async {
    await _tap(tester, find.byKey(mealsImportPersonKey(personKey)));
    await _pumpUntilFound(tester, find.text(label).last);
    await _tap(tester, find.text(label).last);
  }

  Future<void> pickFile({required bool withErrors}) async {
    router.go(AppRoutes.mealsImport);
    await _pumpUntilFound(tester, find.byKey(mealsImportPickKey));
    picker.file = PickedFile(
      name: 'nutrition.xlsx',
      bytes: nutritionWorkbookBytes(withErrors: withErrors),
    );
    await _tap(tester, find.byKey(mealsImportPickKey));
    await _pumpUntilFound(tester, find.byKey(mealsImportNextKey));
  }

  Future<void> mapPeople() async {
    if (own != null) {
      await choose('nguoi a', l10n.mealsImportPersonExisting(own.displayName));
    }
    await choose('nguoi b', l10n.mealsImportPersonNew);
    await _tap(tester, find.byKey(mealsImportConsentKey('nguoi b')));
  }

  // 1. The errors file: the preview lists each bad row.
  await pickFile(withErrors: true);
  await mapPeople();
  await takeScreenshot(binding, tester, 'meals_import_mapping');
  await _pumpUntil(
    tester,
    () => tester.widget<FilledButton>(find.byKey(mealsImportNextKey)).enabled,
  );
  await _tap(tester, find.byKey(mealsImportNextKey));
  await _pumpUntilFound(tester, find.byKey(mealsImportIssueKey(0)));
  expect(find.textContaining(l10n.mealsImportReasonUnknownMeal), findsWidgets);
  expect(find.textContaining(l10n.mealsImportReasonUnknownDish), findsWidgets);
  await takeScreenshot(binding, tester, 'meals_import_preview');

  // 2. The file without errors, imported. The screen is still on the
  // preview: two steps back reach the file picker again.
  await _tap(tester, find.byKey(mealsImportBackKey));
  await _tap(tester, find.byKey(mealsImportBackKey));
  await pickFile(withErrors: false);
  await mapPeople();
  await _pumpUntil(
    tester,
    () => tester.widget<FilledButton>(find.byKey(mealsImportNextKey)).enabled,
  );
  await _tap(tester, find.byKey(mealsImportNextKey));
  await _pumpUntilFound(tester, find.byKey(mealsImportRunKey));
  await _tap(tester, find.byKey(mealsImportRunKey));
  await _pumpUntilFound(
    tester,
    find.byKey(mealsImportDoneKey),
    timeout: const Duration(seconds: 90),
  );
  await takeScreenshot(binding, tester, 'meals_import_done');
  await _pumpUntil(
    tester,
    () => container.read(nutritionImportsProvider).length == 1,
    timeout: const Duration(seconds: 30),
  );
  final batch = container.read(nutritionImportsProvider).single;
  final nutrition = container.read(nutritionStateProvider).value!;
  final itemId = nutrition.items.values
      .firstWhere((item) => item.importBatchId == batch.batchId)
      .id;
  final rest = FirestoreRest(_emulator.emulatorHost!);
  final itemPath =
      '$householdsCollection/$householdId/nutrition_plan_items/$itemId';
  Map<String, Object?>? doc;
  for (var i = 0; i < 50 && doc?['import_batch_id'] == null; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    doc = await rest.get(itemPath);
  }
  expect(doc?['import_batch_id'], batch.batchId);
  expect(doc?['origin'], 'import');
  final itemsBefore = nutrition.items.length;

  // 3. The same file again writes nothing.
  await _tap(tester, find.byKey(mealsImportFinishKey));
  await pickFile(withErrors: false);
  await _tap(tester, find.byKey(mealsImportNextKey));
  await _pumpUntilFound(tester, find.byKey(mealsImportExistingKey));
  expect(
    tester.widget<FilledButton>(find.byKey(mealsImportRunKey)).enabled,
    isFalse,
  );
  expect(
    container.read(nutritionStateProvider).value!.items.length,
    itemsBefore,
  );

  // 4. Undo from the list of imports: the records are soft-deleted.
  await _tap(tester, find.byKey(mealsImportBackKey));
  await _tap(tester, find.byKey(mealsImportBackKey));
  await _pumpUntilFound(
    tester,
    find.byKey(mealsImportBatchUndoKey(batch.batchId)),
  );
  await _tap(tester, find.byKey(mealsImportBatchUndoKey(batch.batchId)));
  await _pumpUntilFound(tester, find.byKey(mealsImportUndoConfirmKey));
  await _tap(tester, find.byKey(mealsImportUndoConfirmKey));
  await _pumpUntil(
    tester,
    () => container.read(nutritionImportsProvider).isEmpty,
    timeout: const Duration(seconds: 60),
  );
  for (var i = 0; i < 50 && doc?['deleted_at'] == null; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    doc = await rest.get(itemPath);
  }
  expect(doc?['deleted_at'], isNotNull);

  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 14.4: the box "Đề xuất từ AI". A `pending` proposal is written to
/// the member's private zone on the Emulator with `Bearer owner`, as the
/// `mcp` function does with the Admin SDK (the function itself is tested in
/// `functions/test/`). Home shows the banner, S42 the card; Xác nhận writes
/// the transaction with `origin: ai` and the proposal ID, and the proposal
/// is `confirmed` on the server.
Future<void> _aiProposals(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final scope = container.read(ledgerScopeProvider)!;
  final snapshot = container.read(ledgerStoreProvider)!.current.snapshot;
  final account = snapshot.accounts.firstWhere(
    (item) => item.deletedAt == null && !item.hidden,
  );
  final category = snapshot.categories.firstWhere(
    (item) =>
        item.deletedAt == null &&
        !item.hidden &&
        item.parentId == null &&
        item.kind == CategoryKind.expense,
  );
  final proposalId = newId();
  const note = 'Cà phê từ AI';
  final now = DateTime.now().toUtc();
  final today = DateTime.now();
  final proposalPath =
      '$householdsCollection/$householdId/private/${scope.membershipId}'
      '/proposals/$proposalId';
  final rest = FirestoreRest(_emulator.emulatorHost!);
  await rest.set(proposalPath, {
    'id': proposalId,
    'action': 'create',
    'target_id': null,
    'target_zone': null,
    'base_edited_at': null,
    'payload': {
      'kind': 'expense',
      'amount': 45000,
      'account_id': account.id,
      'to_account_id': null,
      'category_id': category.id,
      'occurred_on': CalendarDay(today.year, today.month, today.day).iso,
      'occurred_time': '08:15',
      'note': note,
      'currency': account.currency,
    },
    'client_name': 'Claude Code',
    'token_id': 'e2e-token',
    'created_at': now,
    'expires_at': now.add(const Duration(days: 7)),
    'status': 'pending',
    'resolved_at': null,
  });

  // 1. Home: the banner below the Period card.
  router.go(AppRoutes.home);
  final banner = find.byKey(const ValueKey('proposal-banner'));
  await _pumpUntilFound(tester, banner);
  expect(find.text(l10n.proposalBannerCount(1)), findsOneWidget);
  await takeScreenshot(binding, tester, '30a-proposal-banner');

  // 2. S42: the card with the action, the AI app and the values.
  await _tap(tester, banner);
  final card = find.byKey(ValueKey('proposal-card-$proposalId'));
  await _pumpUntilFound(tester, card);
  expect(find.text(l10n.proposalActionCreate), findsOneWidget);
  expect(find.textContaining(note), findsOneWidget);
  await takeScreenshot(binding, tester, '30b-proposal-card');

  // 3. Xác nhận: "Đã lưu", the card goes.
  await _tap(
    tester,
    find.descendant(
      of: card,
      matching: find.byKey(const ValueKey('proposal-confirm')),
    ),
  );
  await _pumpUntilFound(tester, find.text(l10n.proposalSaved));
  expect(card, findsNothing);
  await takeScreenshot(binding, tester, '30c-proposal-confirmed');

  // 4. The server: a transaction with `origin: ai` and the proposal ID, made
  // by the member who confirmed, and the proposal `confirmed`.
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  Map<String, Object?>? proposal;
  while (true) {
    proposal = await rest.get(proposalPath);
    if (proposal?['status'] == 'confirmed' ||
        DateTime.now().isAfter(deadline)) {
      break;
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  expect(proposal?['status'], 'confirmed');
  expect(proposal?['resolved_at'], isNotNull);
  final stored = snapshotTransactionsOf(container)
      .singleWhere((item) => item.proposalId == proposalId);
  expect(stored.origin, TransactionOrigin.ai);
  expect(stored.createdBy, scope.uid);
  expect(stored.note, note);

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 14.5, S43: an OAuth request as the `mcp` function's `/authorize`
/// writes it, with the household's AI connections on. The member opens
/// `/connect-ai?request=<id>`, sees the AI app name and the redirect domain,
/// taps "Cho phép" (agreeing to the consent first when it is asked), and the
/// server marks the request used and holds a one-time code.
Future<void> _mcpOauthConsent(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
  required List<Uri> openedLinks,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final rest = FirestoreRest(_emulator.emulatorHost!);
  final requestId = newId();
  final now = DateTime.now().toUtc();
  await rest.set('$householdsCollection/$householdId/settings/integrations', {
    'mcp_enabled': true,
    'server_updated_at': now,
  });
  await rest.set('mcp_oauth_requests/$requestId', {
    'id': requestId,
    'client_id': 'e2e-client',
    'client_name': 'Claude',
    'redirect_uri': 'http://localhost:9/callback',
    'code_challenge': 'e2e-challenge',
    'state': 'e2e-state',
    'scopes': ['ledger:read', 'ledger:propose'],
    'status': 'pending',
    'created_at': now,
    'expires_at': now.add(const Duration(minutes: 10)),
    'used_at': null,
  });

  // S43 reads the request through `describeMcpAuthorization`, and Cho phép
  // calls Commands: where they are not loaded (CI web, see `_aiConnections`)
  // there is nothing to show.
  if (!await _commandIsLoaded(describeMcpAuthorizationCallable)) return;

  // 1. S43: who asks, where the browser goes back to, the permissions.
  router.go(AppRoutes.mcpAuthorizeWith(requestId));
  await _pumpUntilFound(tester, find.byKey(mcpAuthorizeAllowKey));
  expect(find.text(l10n.mcpAuthorizeIntro('Claude')), findsOneWidget);
  expect(find.text(l10n.mcpAuthorizeRedirect('localhost:9')), findsOneWidget);
  expect(find.text(l10n.mcpAuthorizeScopeRead), findsOneWidget);
  expect(find.text(l10n.mcpAuthorizeScopePropose), findsOneWidget);
  await takeScreenshot(binding, tester, '31a-mcp-authorize');

  // 2. Cho phép: the consent first when the member has not given it.
  await _tap(tester, find.byKey(mcpAuthorizeAllowKey));
  final accept = find.byKey(aiConnectionsConsentAcceptKey);
  await tester.pump(const Duration(seconds: 1));
  if (accept.evaluate().isNotEmpty) await _tap(tester, accept);
  await _pumpUntilFound(tester, find.byKey(mcpAuthorizeDoneKey));
  expect(find.text(l10n.mcpAuthorizeDoneAllowed), findsOneWidget);
  await takeScreenshot(binding, tester, '31b-mcp-authorized');

  // 3. The server: the request is used.
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  Map<String, Object?>? request;
  while (true) {
    request = await rest.get('mcp_oauth_requests/$requestId');
    if (request?['used_at'] != null || DateTime.now().isAfter(deadline)) break;
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  expect(request?['used_at'], isNotNull);

  // 4. The browser goes back to the AI app with the one-time code and the
  // state it sent.
  expect(openedLinks, hasLength(1));
  expect(openedLinks.single.host, 'localhost');
  expect(openedLinks.single.queryParameters['state'], 'e2e-state');
  expect(openedLinks.single.queryParameters['code'], isNotEmpty);

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// The transactions of the ledger the app shows now.
Iterable<Transaction> snapshotTransactionsOf(ProviderContainer container) =>
    container.read(ledgerStoreProvider)!.current.snapshot.transactions;

/// Story 10.1: the budget tab of the reports. The owner taps "Sửa Ngân
/// sách", picks an expense category, types a limit and saves; the tab shows
/// it, and the server has `budgets/{budgetId(category, period label)}`; then
/// the trend tab (Story 10.3).
Future<void> _budgets(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final store = container.read(ledgerStoreProvider)!;
  final language = container.read(appLanguageProvider);
  final today = CalendarDay.localDateOf(container.read(appClockProvider)());
  final label = periodLabelOf(periodOf(today, startDay: _periodStartDay));
  final categoryId = store.current.snapshot.categories
      .singleWhere(
        (category) =>
            category.name == _viExpenseCategories[0] &&
            category.kind == CategoryKind.expense &&
            category.deletedAt == null,
      )
      .id;
  final id = budgetId(categoryId, label);

  // 1. Báo cáo › Ngân sách: no limit yet, and "Sửa Ngân sách" for the owner.
  // The hub has no bottom bar: Reports opens by its address.
  await _openTab(tester, l10n, AppDestination.reports);
  await _pumpUntilFound(tester, find.byType(ReportsBody));
  await _tap(tester, find.byKey(const ValueKey('reports-tab-budget')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('budget-tab')));
  final row = find.byKey(ValueKey('budget-row-$categoryId'));
  await _pumpUntilFound(tester, row);
  expect(
    find.descendant(of: row, matching: find.text(l10n.budgetNotSet)),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '28a-budget-tab');

  // 2. "Sửa Ngân sách": the category, then the form with the period.
  await _tap(tester, find.byKey(const ValueKey('budget-edit')));
  final categories = find.byType(CategoryPickerSheet);
  await _pumpUntilFound(tester, categories);
  await _tap(
    tester,
    find.descendant(
      of: categories,
      matching: find.text(_viExpenseCategories[0]),
    ),
  );
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('budget-form-amount')),
  );
  expect(router.state.uri.path, AppRoutes.editBudget(categoryId, label));
  expect(
    find.text(l10n.budgetFormTitle(_viExpenseCategories[0])),
    findsOneWidget,
  );

  // 3. A limit of 5.000.000, then "Lưu · 5.000.000 ₫".
  await _tap(tester, find.byKey(const ValueKey('budget-form-amount')));
  for (final key in [
    AmountKey.ofDigit(5),
    AmountKey.tripleZero,
    AmountKey.tripleZero,
  ]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-${key.name}')));
  }
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '28b-budget-form');
  await _tap(tester, find.byKey(const ValueKey('budget-form-save')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('budget-tab')));
  // The limit shows as the end of "spent / limit" in the row's bar.
  final limitText = formatMoney(const Money(5000000, 'VND'), language);
  await _pumpUntilFound(
    tester,
    find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.key == ValueKey('budget-bar-$categoryId-amounts') &&
          (widget.data ?? '').endsWith(limitText),
    ),
  );
  await takeScreenshot(binding, tester, '28c-budget-saved');

  // 4. The server has the budget in the shared book under the ID of the pair.
  final docs = await _readLedgerDocs(householdId, 'budgets', 1);
  final stored = docs.singleWhere((doc) => doc['id']?['stringValue'] == id);
  expect(stored['category_id']?['stringValue'], categoryId);
  expect(stored['period_label']?['stringValue'], label);
  expect(stored['amount']?['integerValue'], '5000000');
  expect(stored['currency']?['stringValue'], 'VND');
  expect(stored['write_op']?['stringValue'], 'create');

  // 5. Story 10.2: the limit has a bar against the real spend, with its
  // "Còn X" or "Vượt X" text.
  final bar = find.byKey(ValueKey('budget-bar-$categoryId'));
  await _pumpUntilFound(tester, bar);
  expect(find.byKey(ValueKey('budget-bar-$categoryId-status')), findsOneWidget);
  expect(find.byKey(const ValueKey('budget-summary')), findsOneWidget);
  await takeScreenshot(binding, tester, '28d-budget-bar');

  // 6. Story 10.3: "Xu hướng" shows Thu, Chi and Còn lại over 6 periods; the
  // table has a row per period.
  await _tap(tester, find.byKey(const ValueKey('reports-tab-trend')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('trend-tab')));
  expect(find.byKey(const ValueKey('trend-bars')), findsOneWidget);
  expect(find.byKey(const ValueKey('trend-summary')), findsOneWidget);
  await takeScreenshot(binding, tester, '28e-trend-tab');
  await _tap(tester, find.byKey(const ValueKey('trend-toggle')));
  expect(find.byKey(const ValueKey('trend-table')), findsOneWidget);
  expect(find.byKey(ValueKey('trend-row-$label')), findsOneWidget);
  await _tap(tester, find.byKey(const ValueKey('trend-toggle')));

  // The reports open on "Báo cáo" again for the steps that follow.
  await _tap(tester, find.byKey(const ValueKey('reports-tab-report')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('reports-summary')));

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 11.4: the owner records an expense on S11 with two receipt photos
/// from the (fake) gallery: the row shows both "Chờ tải"; "Lưu" writes the
/// expense and two `attachments` documents in the same batch; the upload
/// task puts the files in the Storage Emulator and marks them `uploaded`;
/// S12 shows the thumbnails and the full-screen viewer opens at "Ảnh 1 trên
/// 2", goes to the next and closes.
Future<void> _receiptPhotos(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final language = AppLanguage.fromCode(l10n.localeName) ?? AppLanguage.vi;
  String money(int minor) => formatMoney(Money(minor, 'VND'), language);

  // 1. S11: an expense of 7.000 in the first category, on the last account.
  router.go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _tap(tester, find.byKey(const ValueKey('fab-record')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  await _tap(
    tester,
    find.byKey(ValueKey('keypad-key-${AmountKey.ofDigit(7).name}')),
  );
  await _tap(
    tester,
    find.byKey(ValueKey('keypad-key-${AmountKey.tripleZero.name}')),
  );
  final categoryPicker = find.byType(CategoryPickerSheet);
  await _tap(tester, find.byKey(const ValueKey('record-form-category')));
  await _pumpUntilFound(tester, categoryPicker);
  await _tap(
    tester,
    find.descendant(
      of: categoryPicker,
      matching: find.text(_viExpenseCategories[0]),
    ),
  );

  // 2. "Ảnh" › the gallery: two thumbnails, each "Chờ tải".
  await _tap(tester, find.byKey(const ValueKey('record-form-photos')));
  await _tap(tester, find.byKey(const ValueKey('photo-source-gallery')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('record-form-photo-row')),
  );
  expect(find.text(l10n.recordPhotosCount(2)), findsOneWidget);
  expect(find.text(l10n.photoPending), findsNWidgets(2));
  await takeScreenshot(binding, tester, '29d-receipt-photos-form');

  // 3. "Lưu": the expense and the two photo documents, together.
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await _pumpUntilFound(
    tester,
    find.text(l10n.recordSaved(l10n.categoryKindExpense, money(7000))),
  );
  final docs = await _readLedgerDocs(householdId, 'attachments', 2);
  expect(docs, hasLength(2));
  final transactionId = docs.first['transaction_id']!['stringValue']! as String;
  for (final doc in docs) {
    expect(doc['transaction_id']!['stringValue'], transactionId);
    expect(doc['path']!['stringValue'], startsWith('households/$householdId/'));
    expect(doc['write_op']!['stringValue'], anyOf('create', 'update'));
  }

  // 4. The upload task marks both uploaded; the transaction is not touched
  // by it (its `write_id` is the one of the save).
  final deadline = DateTime.now().add(const Duration(seconds: 60));
  var uploaded = false;
  while (!uploaded && DateTime.now().isBefore(deadline)) {
    final now = await _readLedgerDocs(householdId, 'attachments', 2);
    uploaded = now.every((doc) => doc['status']!['stringValue'] == 'uploaded');
    if (!uploaded) {
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }
  expect(uploaded, isTrue);

  // 5. S12: two thumbnails; a tap opens the viewer on "Ảnh 1 trên 2".
  router.go(AppRoutes.transactionDetail(AppDestination.book, transactionId));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('transaction-detail-photos')),
  );
  await takeScreenshot(binding, tester, '29e-receipt-photos-detail');
  final first = find.descendant(
    of: find.byKey(const ValueKey('transaction-detail-photos')),
    matching: find.byType(Image),
  );
  await _tap(tester, first.first);
  await _pumpUntilFound(tester, find.byKey(const ValueKey('photo-viewer')));
  expect(find.text(l10n.photoViewerPosition(1, 2)), findsOneWidget);
  await _tap(tester, find.byKey(const ValueKey('photo-viewer-next')));
  expect(find.text(l10n.photoViewerPosition(2, 2)), findsOneWidget);
  await takeScreenshot(binding, tester, '29f-receipt-photo-viewer');
  await _tap(tester, find.byKey(const ValueKey('photo-viewer-close')));
  expect(find.byKey(const ValueKey('photo-viewer')), findsNothing);

  // Back to the hub.
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 11.5: on an expanded window the first Tab on the book is the skip
/// link "Bỏ qua tới bảng Giao dịch" and Enter moves into the table; `N` opens
/// S11 and Esc closes it; `/` moves to the search field.
Future<void> _desktopKeyboard(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final router = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  ).read(routerProvider);
  final ratio = tester.view.devicePixelRatio;
  tester.view.physicalSize = const Size(1280, 800) * ratio;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpAndSettle();
  router.go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byType(BookTable));
  final tableFocus = Focus.of(
    tester.element(find.byKey(const ValueKey('book-table'))),
  );

  // 1. The first Tab is the skip link; Enter goes into the table.
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pumpAndSettle();
  expect(find.text(l10n.skipToTable), findsOneWidget);
  await takeScreenshot(binding, tester, '29g-keyboard-skip-link');
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
  expect(tableFocus.hasPrimaryFocus, isTrue);

  // 2. `N` opens a new transaction; Esc closes the empty form.
  await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
  await _pumpUntilFound(tester, find.byType(RecordFormPanel));
  await takeScreenshot(binding, tester, '29h-keyboard-new-transaction');
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
  expect(find.byType(RecordFormPanel), findsNothing);

  // 3. `/` moves to the search field.
  await tester.sendKeyEvent(LogicalKeyboardKey.slash);
  await tester.pumpAndSettle();
  expect(
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<EditableText>(),
    isNotNull,
  );

  tester.view.resetPhysicalSize();
  await tester.pumpAndSettle();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 15.2: Hộ và Cài đặt › Đám tiệc: S48 is empty, the owner creates an
/// event on S50 (the document `events/{id}` is on the server and the row is
/// in "Sắp tới"), opens S49, edits the name, deletes the event (a soft delete
/// on the server) and restores it from "Đám tiệc đã xoá". The event is
/// deleted again at the end, so later steps see the book as it was. Ends on
/// the hub.
Future<void> _events(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final store = container.read(ledgerStoreProvider)!;
  final uid = FirebaseAuth.instance.currentUser!.uid;
  Future<Map<String, Map<String, Object?>>> serverEventWhere(
    bool Function(Map<String, Map<String, Object?>> fields) test,
  ) async {
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (true) {
      final docs = await _readLedgerDocs(householdId, 'events', 1);
      final found = docs.where(test);
      if (found.isNotEmpty) return found.first;
      if (DateTime.now().isAfter(deadline)) {
        fail('The event never matched on the server');
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  String stringOf(Map<String, Map<String, Object?>> doc, String field) =>
      '${doc[field]?['stringValue']}';

  // 1. Hộ › Đám tiệc: no event yet.
  await _tap(
    tester,
    find.descendant(
      of: find.byType(HubLinkRow),
      matching: find.text(l10n.navEvents),
    ),
  );
  await _pumpUntilFound(tester, find.byType(EventsBody));
  expect(router.state.uri.path, AppRoutes.events);
  expect(find.text(l10n.eventsEmptyTitle), findsOneWidget);
  await takeScreenshot(binding, tester, '48a-events-empty');

  // 2. "Tạo Đám tiệc": the name, then Lưu; the row is in "Sắp tới".
  await _tap(tester, find.byKey(const ValueKey('events-create')));
  await _pumpUntilFound(tester, find.byType(EventFormScreen));
  expect(find.text(l10n.eventsFormNewTitle), findsOneWidget);
  await _enterText(
    tester,
    find.byKey(const ValueKey('event-form-name')),
    'Đám cưới E2E',
  );
  await _enterText(
    tester,
    find.byKey(const ValueKey('event-form-venue')),
    'Nhà hàng E2E',
  );
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await takeScreenshot(binding, tester, '48b-event-form');
  await _tap(tester, find.byKey(const ValueKey('event-form-save')));
  await _pumpUntilFound(tester, find.byType(EventsBody));
  final created = store.current.snapshot.events.singleWhere(
    (event) => event.deletedAt == null,
  );
  final row = find.byKey(ValueKey('events-row-${created.id}'));
  await _pumpUntilFound(tester, row);
  expect(find.text(l10n.eventsGroupUpcoming), findsWidgets);
  final stored = await serverEventWhere(
    (doc) => stringOf(doc, 'id') == created.id,
  );
  expect(stringOf(stored, 'name'), 'Đám cưới E2E');
  expect(stringOf(stored, 'venue'), 'Nhà hàng E2E');
  expect(stringOf(stored, 'status'), 'planned');
  expect(stringOf(stored, 'write_op'), 'create');
  expect(stringOf(stored, 'created_by'), uid);

  // 3. A tap on the row opens S49 with the three tabs.
  await _tap(tester, row);
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  expect(router.state.uri.path, AppRoutes.eventDetail(created.id));
  final eventTabs = find.byType(PrimaryTabs<EventDetailTab>);
  for (final label in [
    l10n.eventsTabOverview,
    l10n.eventsTabCosts,
    l10n.eventsTabGuests,
  ]) {
    expect(
      find.descendant(of: eventTabs, matching: find.text(label)),
      findsOneWidget,
    );
  }
  await takeScreenshot(binding, tester, '48c-event-detail');

  // 4. ⋮ › Sửa: the name changes; the server has the new name.
  await _tap(tester, find.byKey(const ValueKey('event-detail-more')));
  await _tap(tester, find.byKey(const ValueKey('event-detail-edit')));
  await _pumpUntilFound(tester, find.byType(EventFormScreen));
  expect(find.text(l10n.eventsFormEditTitle), findsOneWidget);
  await _enterText(
    tester,
    find.byKey(const ValueKey('event-form-name')),
    'Đám cưới E2E (sửa)',
  );
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('event-form-save')));
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  final edited = await serverEventWhere(
    (doc) =>
        stringOf(doc, 'id') == created.id &&
        stringOf(doc, 'name') == 'Đám cưới E2E (sửa)',
  );
  expect(stringOf(edited, 'write_op'), 'update');

  // 5. S50 › "Xoá Đám tiệc" asks first; confirmed, S48 is empty and the
  // server has `deleted_at`.
  await _tap(tester, find.byKey(const ValueKey('event-detail-more')));
  await _tap(tester, find.byKey(const ValueKey('event-detail-edit')));
  await _pumpUntilFound(tester, find.byType(EventFormScreen));
  await _tap(tester, find.byKey(const ValueKey('event-form-delete')));
  await _pumpUntilFound(tester, find.text(l10n.eventsDeleteTitle));
  await takeScreenshot(binding, tester, '48d-event-delete');
  await _tap(tester, find.byKey(const ValueKey('event-delete-confirm')));
  await _pumpUntilFound(tester, find.byType(EventsBody));
  await _pumpUntil(tester, () => row.evaluate().isEmpty);
  expect(find.text(l10n.eventsEmptyTitle), findsOneWidget);
  final deleted = await serverEventWhere(
    (doc) =>
        stringOf(doc, 'id') == created.id &&
        (doc['deleted_at']?.containsKey('timestampValue') ?? false),
  );
  expect(stringOf(deleted, 'write_op'), 'delete');

  // 6. ⋮ › "Đám tiệc đã xoá" › Khôi phục: the row is back on S48.
  await _tap(tester, find.byKey(const ValueKey('events-more')));
  await _tap(tester, find.byKey(const ValueKey('events-menu-deleted')));
  await _pumpUntilFound(tester, find.byType(DeletedEventsScreen));
  final restore = find.byKey(ValueKey('deleted-event-restore-${created.id}'));
  await _pumpUntilFound(tester, restore);
  await takeScreenshot(binding, tester, '48e-events-deleted');
  await _tap(tester, restore);
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('event-restored-snackbar')),
  );
  final restored = await serverEventWhere(
    (doc) =>
        stringOf(doc, 'id') == created.id &&
        stringOf(doc, 'write_op') == 'restore',
  );
  expect(restored['deleted_at']?.containsKey('timestampValue'), isNot(true));
  router.go(AppRoutes.events);
  await _pumpUntilFound(tester, row);

  // The event goes again, so the later steps see the book as it was.
  final writer = container.read(ledgerWriterProvider)!;
  final live = store.current.snapshot.event(created.id)!;
  final result = await writer.write([
    LedgerOperation(EventChange.delete(live)),
  ]);
  expect(result.isOk, isTrue);
  await _pumpUntil(tester, () => row.evaluate().isEmpty);

  // Back to the hub.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 15.4: the guest list of an event, from S49 "Khách mời" to S48's
/// guest lookup.
Future<void> _eventGuests(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final store = container.read(ledgerStoreProvider)!;

  // The event "Cưới Khách" in ten days, as S50 would write it.
  final today = CalendarDay.localDateOf(DateTime.now());
  final made = await container
      .read(eventUseCasesProvider)!
      .create(
        EventDraft(
          eventType: EventType.wedding,
          name: 'Cưới Khách',
          startsOn: today.addDays(10),
        ),
      );
  expect(made.isOk, isTrue);
  final event = (made as Ok<Event, Failure>).value;

  // 1. S49 › Khách mời is empty.
  router.go(AppRoutes.eventDetail(event.id));
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  await _tap(tester, find.byKey(const ValueKey('event-tab-guests')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('event-guests-empty')),
  );

  // 2. S51 in quick-add mode: two "Lưu và thêm tiếp", then "Lưu".
  await _tap(tester, find.byKey(const ValueKey('event-guests-add')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('guest-sheet')));
  await _tap(
    tester,
    find.byKey(ValueKey('guest-relation-${l10n.eventsRelationFriend}')),
  );
  for (final (name, gift, key) in [
    ('Lê Hoa', '500000', 'guest-save-next'),
    ('Phạm Nam', '200000', 'guest-save-next'),
    ('Võ Lan', '1000000', 'guest-save'),
  ]) {
    await _enterText(tester, find.byKey(const ValueKey('guest-name')), name);
    await _enterText(tester, find.byKey(const ValueKey('guest-gift')), gift);
    if (name == 'Phạm Nam') {
      await takeScreenshot(binding, tester, '50a-guest-sheet');
    }
    await _tap(tester, find.byKey(ValueKey(key)));
  }
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('event-guests-summary')),
  );
  expect(
    store.current.snapshot.eventGuests.where((g) => g.eventId == event.id),
    hasLength(3),
  );
  await takeScreenshot(binding, tester, '50b-guest-list');

  // 3. Search, then sort by gift money.
  await _enterText(
    tester,
    find.byKey(const ValueKey('event-guests-search')),
    'pham',
  );
  expect(find.text('Phạm Nam'), findsOneWidget);
  expect(find.text('Lê Hoa'), findsNothing);
  await _enterText(
    tester,
    find.byKey(const ValueKey('event-guests-search')),
    '',
  );
  await _tap(tester, find.byKey(const ValueKey('event-guests-sort')));
  await _tap(tester, find.text(l10n.eventsGuestsSortGift).last);

  // 4. Change the attendance of one guest on S51. On Android the open keyboard
  // covers the rows, so it closes first.
  FocusManager.instance.primaryFocus?.unfocus();
  final hoa = store.current.snapshot.eventGuests.singleWhere(
    (g) => g.name == 'Lê Hoa',
  );
  await _pumpUntilFound(tester, find.byKey(ValueKey('event-guest-${hoa.id}')));
  await _tap(tester, find.byKey(ValueKey('event-guest-${hoa.id}')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('guest-sheet')));
  await _tap(tester, find.byKey(const ValueKey('guest-attendance-yes')));
  await _tap(tester, find.byKey(const ValueKey('guest-save')));
  await _pumpUntil(
    tester,
    () =>
        store.current.snapshot.eventGuests
            .singleWhere((g) => g.id == hoa.id)
            .attendance ==
        GuestAttendance.yes,
  );

  // 5. Delete one with a long press, then Hoàn tác.
  await tester.longPress(find.byKey(ValueKey('event-guest-${hoa.id}')));
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('event-guest-menu-delete')));
  await _pumpUntilFound(tester, find.text(l10n.eventsGuestUndo));
  await _tap(tester, find.text(l10n.eventsGuestUndo));
  await _pumpUntil(
    tester,
    () =>
        store.current.snapshot.eventGuests
            .singleWhere((g) => g.id == hoa.id)
            .deletedAt ==
        null,
  );

  // 6. S48 › Tra cứu Khách mời finds a guest without diacritics.
  router.go(AppRoutes.events);
  await _pumpUntilFound(tester, find.byType(EventsBody));
  await _enterText(
    tester,
    find.byKey(const ValueKey('events-lookup')),
    'vo lan',
  );
  await _pumpUntilFound(tester, find.textContaining('Võ Lan'));
  await takeScreenshot(binding, tester, '50c-guest-lookup');

  // Clean up: the guests and the event go, so the book is as it was.
  final snapshot = store.current.snapshot;
  final guestUseCases = container.read(eventGuestUseCasesProvider)!;
  for (final guest in snapshot.eventGuests.where(
    (g) => g.eventId == event.id && g.deletedAt == null,
  )) {
    expect(
      (await guestUseCases.delete(snapshot: snapshot, id: guest.id)).isOk,
      isTrue,
    );
  }
  final writer = container.read(ledgerWriterProvider)!;
  final deletedEvent = await writer.write([
    LedgerOperation(EventChange.delete(snapshot.event(event.id)!)),
  ]);
  expect(deletedEvent.isOk, isTrue);

  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 15.5: the Overview of an event. A guest gave 300.000 ₫ and nothing is
/// in the book: the strip says "Chênh 300.000 ₫", "Ghi phần chênh vào sổ"
/// opens S11 Thu with the amount and the event, Lưu records it and the strip
/// then matches; the summary shows Thu and Tổng, S48's card shows Tổng. The
/// income, the guest and the event are deleted at the end. Ends on the hub.
Future<void> _eventSummary(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final store = container.read(ledgerStoreProvider)!;
  final language = container.read(appLanguageProvider);
  String money(int minor) => formatMoney(Money(minor, 'VND'), language);

  final today = CalendarDay.localDateOf(DateTime.now());
  final made = await container
      .read(eventUseCasesProvider)!
      .create(
        EventDraft(
          eventType: EventType.wedding,
          name: 'Cưới Tổng kết',
          startsOn: today.addDays(10),
        ),
      );
  expect(made.isOk, isTrue);
  final event = (made as Ok<Event, Failure>).value;
  final guest = await container
      .read(eventGuestUseCasesProvider)!
      .create(
        snapshot: store.current.snapshot,
        eventId: event.id,
        draft: const GuestDraft(
          name: 'Khách Tổng kết',
          gift: Money(300000, 'VND'),
          relation: 'Bạn bè',
        ),
      );
  expect(guest.isOk, isTrue);

  // 1. The strip: the list has 300.000 ₫, the book nothing.
  router.go(AppRoutes.eventDetail(event.id));
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  final record = find.byKey(const ValueKey('event-reconcile-record'));
  await _pumpUntilFound(tester, record);
  expect(
    find.text(l10n.eventsReconcileDifference(money(300000))),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '51a-event-reconcile');

  // 2. S11 Thu opens with the amount and the event; pick a category, Lưu.
  await _tap(tester, record);
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('record-form-event')),
      matching: find.text(l10n.recordEventNamed('Cưới Tổng kết')),
    ),
    findsOneWidget,
  );
  final categoryPicker = find.byType(CategoryPickerSheet);
  await _tap(tester, find.byKey(const ValueKey('record-form-category')));
  await _pumpUntilFound(tester, categoryPicker);
  await _tap(
    tester,
    find.descendant(
      of: categoryPicker,
      matching: find.text(_viIncomeCategories[0]),
    ),
  );
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await _pumpUntilFound(
    tester,
    find.text(l10n.recordSaved(l10n.categoryKindIncome, money(300000))),
  );

  // 3. Back on S49: the strip matches, the summary has Thu and Tổng.
  router.go(AppRoutes.eventDetail(event.id));
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  await _pumpUntilFound(tester, find.text(l10n.eventsReconcileMatch));
  expect(find.text('+${money(300000)}'), findsWidgets);
  await takeScreenshot(binding, tester, '51b-event-summary');

  // 4. S48: the event card has Tổng.
  router.go(AppRoutes.events);
  await _pumpUntilFound(tester, find.byType(EventsBody));
  expect(
    find.descendant(
      of: find.byKey(ValueKey('events-row-${event.id}')),
      matching: find.text('+${money(300000)}'),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '51c-event-card-total');

  // Clean up: the income, the guest and the event go.
  final snapshot = store.current.snapshot;
  for (final transaction in snapshot.transactions.where(
    (t) => eventIdOf(t) == event.id && t.deletedAt == null,
  )) {
    expect(
      (await container
              .read(transactionUseCasesProvider)!
              .delete(snapshot: snapshot, transaction: transaction))
          .isOk,
      isTrue,
    );
  }
  final guestId = (guest as Ok<EventGuest, Failure>).value.id;
  expect(
    (await container
            .read(eventGuestUseCasesProvider)!
            .delete(snapshot: store.current.snapshot, id: guestId))
        .isOk,
    isTrue,
  );
  final writer = container.read(ledgerWriterProvider)!;
  final deletedEvent = await writer.write([
    LedgerOperation(
      EventChange.delete(store.current.snapshot.event(event.id)!),
    ),
  ]);
  expect(deletedEvent.isOk, isTrue);

  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 16.5: the gift gold of an event goes into a gold account. The gold
/// type "SJC miếng" and the account "Vàng nhà" come from the gold flow.
///
/// 1. S49 › Khách mời › S51: a guest with 2 chỉ of SJC miếng; the row and
///    the strip show it.
/// 2. S49 › Tổng quan: "Chênh 2 chỉ"; "Ghi phần vàng chênh vào sổ" opens S11
///    Thu with the gold account, the event and 2 chỉ; a category, Lưu.
/// 3. S49: the gold matches, Thu and Tổng include the gold at its stored
///    price; S52 lists the income with the event chip.
///
/// The income, the guest and the event are deleted at the end. It ends on
/// the hub.
Future<void> _eventGoldFlow(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final store = container.read(ledgerStoreProvider)!;
  final language = container.read(appLanguageProvider);
  String money(int minor) => formatMoney(Money(minor, 'VND'), language);
  final goldTypes = await container.read(householdGoldTypesProvider.future);
  final sjc = goldTypes.singleWhere((type) => type.label == 'SJC miếng');
  final gold = store.current.snapshot.accounts.singleWhere(
    (account) =>
        account.type == AccountType.gold && account.currency == sjc.code,
  );
  final twoChi = Money(200, sjc.code);

  final today = CalendarDay.localDateOf(DateTime.now());
  final made = await container
      .read(eventUseCasesProvider)!
      .create(
        EventDraft(
          eventType: EventType.wedding,
          name: 'Cưới Vàng',
          startsOn: today.addDays(10),
        ),
      );
  expect(made.isOk, isTrue);
  final event = (made as Ok<Event, Failure>).value;

  // 1. S51: the guest with 2 chỉ.
  router.go(AppRoutes.eventDetail(event.id));
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  await _tap(tester, find.byKey(const ValueKey('event-tab-guests')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('event-guests-empty')),
  );
  await _tap(tester, find.byKey(const ValueKey('event-guests-add')));
  await _pumpUntilFound(tester, find.byKey(const ValueKey('guest-sheet')));
  await _enterText(
    tester,
    find.byKey(const ValueKey('guest-name')),
    'Khách Vàng',
  );
  await _tap(tester, find.byKey(ValueKey('guest-gold-type-${sjc.code}')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('guest-gold-quantity')),
  );
  await _enterText(
    tester,
    find.descendant(
      of: find.byKey(const ValueKey('guest-gold-quantity')),
      matching: find.byType(TextFormField),
    ),
    '2',
  );
  await takeScreenshot(binding, tester, '16e-guest-gold');
  await _tap(tester, find.byKey(const ValueKey('guest-save')));
  await _pumpUntilFound(
    tester,
    find.text(
      l10n.eventsGuestsSummaryGold(
        l10n.eventsGuestGoldLine(goldQuantityLine(twoChi, language), sjc.label),
      ),
    ),
  );

  // 2. S49 › Tổng quan: the difference, then S11 Thu.
  await _tap(tester, find.byKey(const ValueKey('event-tab-overview')));
  final record = find.byKey(
    ValueKey('event-reconcile-gold-record-${sjc.code}'),
  );
  await _pumpUntilFound(tester, record);
  expect(
    find.text(
      l10n.eventsReconcileGoldDifference(goldQuantityLine(twoChi, language)),
    ),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '16f-event-gold-before');
  await _tap(tester, record);
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('record-form-event')),
      matching: find.text(l10n.recordEventNamed('Cưới Vàng')),
    ),
    findsOneWidget,
  );
  final categoryPicker = find.byType(CategoryPickerSheet);
  await _tap(tester, find.byKey(const ValueKey('record-form-category')));
  await _pumpUntilFound(tester, categoryPicker);
  await _tap(
    tester,
    find.descendant(
      of: categoryPicker,
      matching: find.text(_viIncomeCategories[0]),
    ),
  );
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await tester.pumpAndSettle();

  // 3. The gold matches; Thu and Tổng include it at the stored price.
  router.go(AppRoutes.eventDetail(event.id));
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  await _pumpUntilFound(tester, find.text(l10n.eventsReconcileGoldMatch));
  final totals = eventTotals(
    event,
    store.current.snapshot,
    mainCurrency: 'VND',
  );
  expect(totals.income.minor, greaterThan(0));
  expect(totals.gold.single.difference.minor, 0);
  expect(find.text('+${money(totals.income.minor)}'), findsWidgets);
  await takeScreenshot(binding, tester, '16g-event-gold-after');

  // S52: the income with the event chip.
  router.go(AppRoutes.accountDetail(AppDestination.accounts, gold.id));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('gold-detail-value')),
  );
  await _pumpUntilFound(tester, find.byKey(ValueKey('event-chip-${event.id}')));
  await takeScreenshot(binding, tester, '16h-gold-detail-event');

  // Clean up: the income, the guest and the event go.
  final snapshot = store.current.snapshot;
  for (final transaction in snapshot.transactions.where(
    (t) => eventIdOf(t) == event.id && t.deletedAt == null,
  )) {
    expect(
      (await container
              .read(transactionUseCasesProvider)!
              .delete(snapshot: snapshot, transaction: transaction))
          .isOk,
      isTrue,
    );
  }
  for (final guest in store.current.snapshot.eventGuests.where(
    (g) => g.eventId == event.id && g.deletedAt == null,
  )) {
    expect(
      (await container
              .read(eventGuestUseCasesProvider)!
              .delete(snapshot: store.current.snapshot, id: guest.id))
          .isOk,
      isTrue,
    );
  }
  final writer = container.read(ledgerWriterProvider)!;
  final deletedEvent = await writer.write([
    LedgerOperation(
      EventChange.delete(store.current.snapshot.event(event.id)!),
    ),
  ]);
  expect(deletedEvent.isOk, isTrue);

  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 15.6: the Excel file of an event. S49 ⋮ "Tải file mẫu" shares the
/// template; a filled file (two guests, one cost) is previewed on the import
/// screen (nothing is written), imported (guests and cost carry the batch),
/// the Overview shows the cost, "Hoàn tác lần nhập này" deletes both, and S49
/// ⋮ "Xuất Excel" shares the event with its three sheets. The event is deleted
/// at the end. Ends on the hub.
Future<void> _eventExcel(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n,
  _KeptFiles kept,
  _KeptPicker picker,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final store = container.read(ledgerStoreProvider)!;
  Finder key(String name) => find.byKey(ValueKey(name));

  final today = CalendarDay.localDateOf(DateTime.now());
  final made = await container
      .read(eventUseCasesProvider)!
      .create(
        EventDraft(
          eventType: EventType.wedding,
          name: 'Cưới Excel',
          startsOn: today.addDays(10),
        ),
      );
  expect(made.isOk, isTrue);
  final event = (made as Ok<Event, Failure>).value;

  // 1. S49 ⋮ "Tải file mẫu": the template, built on the device.
  router.go(AppRoutes.eventDetail(event.id));
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  await _tap(tester, key('event-detail-more'));
  await _tap(tester, key('event-detail-template'));
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  expect(kept.shares.last.single.name, eventTemplateFileName);

  // 2. The filled file, with an account and a category of the household.
  final lists = eventTemplateListsOf(store.current.snapshot);
  final labels = eventExcelLabelsOf(l10n);
  const empty = ExportEmpty();
  picker.file = PickedFile(
    name: 'event.xlsx',
    bytes: encodeXlsx([
      ExportTable(
        key: 'guests',
        title: labels.guestsSheet,
        headers: [
          for (final c in EventGuestColumn.values) labels.guestColumn(c),
        ],
        rows: const [
          [
            ExportText('Khách Excel Một'),
            ExportText('Bạn bè'),
            ExportNumber(300000, 0),
            empty,
            empty,
            empty,
            empty,
            empty,
          ],
          [
            ExportText('Khách Excel Hai'),
            empty,
            empty,
            empty,
            empty,
            empty,
            empty,
            empty,
          ],
        ],
      ),
      ExportTable(
        key: 'costs',
        title: labels.costsSheet,
        headers: [for (final c in EventCostColumn.values) labels.costColumn(c)],
        rows: [
          [
            ExportDate(today),
            const ExportText('Đặt cọc nhà hàng'),
            ExportText(lists.categories.first),
            empty,
            const ExportNumber(2000000, 0),
            ExportText(lists.accounts.first),
            empty,
          ],
        ],
      ),
    ]),
  );

  // 3. The preview: nothing is written yet.
  router.go(AppRoutes.eventImport(event.id));
  await _pumpUntilFound(tester, key('event-import-pick'));
  await _tap(tester, key('event-import-pick'));
  await _pumpUntilFound(tester, key('event-import-run'));
  expect(find.text(l10n.eventsExcelRun('3')), findsOneWidget);
  expect(
    store.current.snapshot.eventGuests.where((g) => g.eventId == event.id),
    isEmpty,
  );
  await takeScreenshot(binding, tester, '52a-event-import-preview');

  // 4. Nhập: the guests and the cost are in the ledger with one batch.
  await _tap(tester, key('event-import-run'));
  await _pumpUntilFound(tester, key('event-import-done'));
  expect(find.text(l10n.eventsExcelDone('2', '1')), findsOneWidget);
  final batches = {
    for (final guest in store.current.snapshot.eventGuests)
      if (guest.eventId == event.id) guest.importBatchId,
  };
  expect(batches, hasLength(1));
  expect(batches.single, isNotNull);

  // 5. The Overview shows the cost.
  router.go(AppRoutes.eventDetail(event.id));
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  await _pumpUntilFound(tester, key('event-summary'));
  await takeScreenshot(binding, tester, '52b-event-import-overview');

  // 6. Hoàn tác lần nhập này: asks with the counts, deletes both.
  router.go(AppRoutes.eventImport(event.id));
  await _pumpUntilFound(tester, key('event-import-pick'));
  final undo = find.byWidgetPredicate(
    (widget) =>
        widget is TextButton &&
        widget.key is ValueKey<String> &&
        (widget.key! as ValueKey<String>).value.startsWith(
          'event-import-undo-',
        ),
  );
  await _pumpUntilFound(tester, undo);
  await _tap(tester, undo);
  await _pumpUntilFound(tester, key('event-import-undo-confirm'));
  expect(find.text(l10n.eventsExcelUndoConfirmBody('2', '1')), findsOneWidget);
  await _tap(tester, key('event-import-undo-confirm'));
  await _pumpUntilFound(tester, key('event-import-pick'));
  await tester.pumpAndSettle();
  expect(
    store.current.snapshot.eventGuests.where(
      (g) => g.eventId == event.id && g.deletedAt == null,
    ),
    isEmpty,
  );
  await takeScreenshot(binding, tester, '52c-event-import-undone');

  // 7. S49 ⋮ "Xuất Excel": the event with its three sheets.
  router.go(AppRoutes.eventDetail(event.id));
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  await _tap(tester, key('event-detail-more'));
  await _tap(tester, key('event-detail-export'));
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  expect(kept.shares.last.single.name, 'Cưới Excel.xlsx');

  // Clean up: the event goes.
  final writer = container.read(ledgerWriterProvider)!;
  final deleted = await writer.write([
    LedgerOperation(
      EventChange.delete(store.current.snapshot.event(event.id)!),
    ),
  ]);
  expect(deleted.isOk, isTrue);
  await tester.pumpAndSettle();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}

/// Story 15.3: an expense linked to an event. The event is made (as the form
/// S50 would), S11 picks it in the "Đám tiệc" chip and saves 50.000 ₫ (the
/// document has `event_id`), the book row shows the `event-chip`, S49 "Chi
/// phí" lists the row, and the reports leave it out with "Không tính Đám
/// tiệc" and say how many. The expense and the event are deleted at the end,
/// so later steps see the book as it was. Ends on the hub.
Future<void> _eventLinks(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  AppLocalizations l10n, {
  required String householdId,
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OurMoneyApp)),
  );
  final router = container.read(routerProvider);
  final store = container.read(ledgerStoreProvider)!;
  final language = container.read(appLanguageProvider);
  String money(int minor) => formatMoney(Money(minor, 'VND'), language);

  // The event "Cưới E2E" in ten days, as S50 would write it.
  final today = CalendarDay.localDateOf(DateTime.now());
  final made = await container
      .read(eventUseCasesProvider)!
      .create(
        EventDraft(
          eventType: EventType.wedding,
          name: 'Cưới E2E',
          startsOn: today.addDays(10),
        ),
      );
  expect(made.isOk, isTrue);
  final event = (made as Ok<Event, Failure>).value;

  // 1. S11: 50.000 ₫, a category, the "Đám tiệc" chip, then Lưu.
  router.go(AppRoutes.home);
  await _pumpUntilFound(tester, find.byType(HomeBody));
  await _tap(tester, find.byKey(const ValueKey('fab-record')));
  await _pumpUntilFound(tester, find.byType(RecordFormScreen));
  for (final key in [AmountKey.ofDigit(5), AmountKey.ofDigit(0)]) {
    await _tap(tester, find.byKey(ValueKey('keypad-key-${key.name}')));
  }
  await _tap(
    tester,
    find.byKey(ValueKey('keypad-key-${AmountKey.tripleZero.name}')),
  );
  final categoryPicker = find.byType(CategoryPickerSheet);
  await _tap(tester, find.byKey(const ValueKey('record-form-category')));
  await _pumpUntilFound(tester, categoryPicker);
  await _tap(
    tester,
    find.descendant(
      of: categoryPicker,
      matching: find.text(_viExpenseCategories[0]),
    ),
  );
  await _tap(tester, find.byKey(const ValueKey('record-form-event')));
  await _pumpUntilFound(
    tester,
    find.byKey(ValueKey('record-event-${event.id}')),
  );
  await takeScreenshot(binding, tester, '49a-event-picker');
  await _tap(tester, find.byKey(ValueKey('record-event-${event.id}')));
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('record-form-event')),
      matching: find.text(l10n.recordEventNamed('Cưới E2E')),
    ),
    findsOneWidget,
  );
  await _tap(tester, find.byKey(const ValueKey('record-form-save')));
  await _pumpUntilFound(
    tester,
    find.text(l10n.recordSaved(l10n.categoryKindExpense, money(50000))),
  );

  // The server: the transaction carries the event.
  final linked = (await _readLedgerDocs(
    householdId,
    'transactions',
    1,
  )).where((doc) => doc['event_id']?['stringValue'] == event.id).single;
  expect(linked['kind']!['stringValue'], 'expense');
  expect(linked['amount']!['integerValue'], '50000');
  final transactionId = linked['id']!['stringValue']! as String;

  // 2. The book: the row has the event chip.
  router.go(AppRoutes.book);
  await _pumpUntilFound(tester, find.byType(BookBody));
  final chip = find.byKey(ValueKey('event-chip-${event.id}'));
  await _pumpUntilFound(tester, chip);
  expect(
    find.descendant(of: chip, matching: find.text('Cưới E2E')),
    findsOneWidget,
  );
  await takeScreenshot(binding, tester, '49b-book-event-chip');

  // 3. S49 › Chi phí: the row, Thu and Chi.
  router.go(AppRoutes.eventDetail(event.id));
  await _pumpUntilFound(tester, find.byType(EventDetailBody));
  await _tap(tester, find.byKey(const ValueKey('event-tab-costs')));
  final costRow = find.byKey(ValueKey('event-costs-row-$transactionId'));
  await _pumpUntilFound(tester, costRow);
  expect(find.byKey(const ValueKey('event-costs-add')), findsOneWidget);
  await takeScreenshot(binding, tester, '49c-event-costs');

  // 4. Báo cáo › Đám tiệc › "Không tính Đám tiệc": the note says 1.
  router.go(AppRoutes.reports);
  await _pumpUntilFound(tester, find.byType(ReportsBody));
  await _tap(tester, find.byKey(const ValueKey('reports-more')));
  await _tap(tester, find.byKey(const ValueKey('reports-events')));
  await _tap(tester, find.byKey(const ValueKey('reports-event-excluded')));
  await _pumpUntilFound(
    tester,
    find.byKey(const ValueKey('reports-event-note')),
  );
  expect(find.text(l10n.reportsEventsLeftOutNote(1)), findsOneWidget);
  await takeScreenshot(binding, tester, '49d-reports-without-events');
  container
      .read(reportsSelectionProvider.notifier)
      .setEventScope(EventScope.all);
  await tester.pumpAndSettle();

  // Clean up: the expense and the event go, so the book is as it was.
  final snapshot = store.current.snapshot;
  final deletedTransaction = await container
      .read(transactionUseCasesProvider)!
      .delete(
        snapshot: snapshot,
        transaction: snapshot.transaction(transactionId)!,
      );
  expect(deletedTransaction.isOk, isTrue);
  final writer = container.read(ledgerWriterProvider)!;
  final deletedEvent = await writer.write([
    LedgerOperation(EventChange.delete(snapshot.event(event.id)!)),
  ]);
  expect(deletedEvent.isOk, isTrue);

  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  router.go(AppRoutes.household);
  await _pumpUntilFound(tester, find.byType(HubLinkRow));
}
