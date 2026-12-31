import 'dart:async' show scheduleMicrotask;

import 'package:flutter/foundation.dart' show Listenable, ValueNotifier;
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:go_router/go_router.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/admin/admin_gate.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/categories/category.dart' show CategoryKind;
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/household/invite.dart' show inviteLinkSegment;
import 'package:our_money/domain/household/permissions.dart'
    show HouseholdPermission;
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart'
    show TransactionKind;
import 'package:our_money/presentation/accounts/account_detail_screen.dart';
import 'package:our_money/presentation/accounts/account_form_screen.dart';
import 'package:our_money/presentation/accounts/accounts_segments.dart';
import 'package:our_money/presentation/accounts/balance_adjustment_screen.dart';
import 'package:our_money/presentation/accounts/deleted_accounts_screen.dart';
import 'package:our_money/presentation/accounts/funds_screen.dart';
import 'package:our_money/presentation/accounts/money_accounts_screen.dart';
import 'package:our_money/presentation/admin/admin_pages.dart';
import 'package:our_money/presentation/admin/admin_shell.dart';
import 'package:our_money/presentation/ai_connections/mcp_authorize_screen.dart';
import 'package:our_money/presentation/auth/create_account_screen.dart';
import 'package:our_money/presentation/auth/email_sign_in_screen.dart';
import 'package:our_money/presentation/auth/public_delete_account_screen.dart';
import 'package:our_money/presentation/auth/reset_password_screen.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_toolbar.dart';
import 'package:our_money/presentation/book/transaction_detail.dart';
import 'package:our_money/presentation/budgets/budget_form_screen.dart';
import 'package:our_money/presentation/categories/categories_screen.dart';
import 'package:our_money/presentation/categories/category_form_screen.dart';
import 'package:our_money/presentation/categories/delete_category_screen.dart';
import 'package:our_money/presentation/consent/consent_screen.dart';
import 'package:our_money/presentation/day_notes/day_note_form_screen.dart';
import 'package:our_money/presentation/events/deleted_events_screen.dart';
import 'package:our_money/presentation/events/event_detail_screen.dart';
import 'package:our_money/presentation/events/event_form_screen.dart';
import 'package:our_money/presentation/events/event_import_screen.dart';
import 'package:our_money/presentation/events/events_screen.dart';
import 'package:our_money/presentation/gold/gold_type_editor_screen.dart';
import 'package:our_money/presentation/home/home_body.dart';
import 'package:our_money/presentation/home_screen_hint/home_screen_hint_gate.dart';
import 'package:our_money/presentation/household/create_household_screen.dart';
import 'package:our_money/presentation/household/household_hub.dart';
import 'package:our_money/presentation/household/household_settings_screen.dart';
import 'package:our_money/presentation/household/join_household_screen.dart';
import 'package:our_money/presentation/household/member_detail_screen.dart';
import 'package:our_money/presentation/household/members_screen.dart';
import 'package:our_money/presentation/import_export/import_screen.dart';
import 'package:our_money/presentation/nutrition/meal_plan_proposal_screen.dart';
import 'package:our_money/presentation/nutrition/meals_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_consent_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_food_form_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_foods_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_import_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_profile_form_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/nutrition/nutrition_settings_screen.dart';
import 'package:our_money/presentation/plan/plan_screen.dart';
import 'package:our_money/presentation/proposals/proposals_screen.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/recurring/recurring_form_screen.dart';
import 'package:our_money/presentation/recurring/recurring_screen.dart';
import 'package:our_money/presentation/reports/reports_screen.dart';
import 'package:our_money/presentation/settings/ai_connections_screen.dart';
import 'package:our_money/presentation/settings/color_theme_screen.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';
import 'package:our_money/presentation/sync/sync_review_screen.dart';
import 'package:our_money/presentation/templates/template_form_screen.dart';
import 'package:our_money/presentation/templates/templates_screen.dart';
import 'package:our_money/presentation/trash/trash_screen.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'router.g.dart';

/// Route paths of the app.
abstract final class AppRoutes {
  /// The splash screen, shown while the sign-in state loads. Its `from`
  /// query parameter keeps the location that was asked for.
  static const String splash = '/';

  /// Query parameter of [splash] holding the location to open once the
  /// sign-in state is known.
  static const String fromParameter = 'from';

  /// S1: sign in with Google or email, or create an account.
  static const String signIn = '/sign-in';

  /// Sign in with email and password.
  static const String signInEmail = '$signIn/$signInEmailSegment';

  /// Create an account with email and password.
  static const String signInCreate = '$signIn/$signInCreateSegment';

  /// Send a password reset link.
  static const String signInReset = '$signIn/$signInResetSegment';

  /// S2: consent to the processing of personal data, after sign-in and
  /// whenever the terms change.
  static const String consent = '/consent';

  /// S3: create a household: the first one, after consent when the user
  /// belongs to no household, or another one from S9.
  static const String createHousehold = '/create-household';

  /// S4: join a household with an invite, by code (`/join`) or by the
  /// invite link `/join/<code>`.
  static const String join = '/$inviteLinkSegment';

  /// Path parameter of the invite code under [join].
  static const String joinCodeParameter = 'code';

  /// The location of S4 for the invite [code]: `/join/<code>`.
  static String joinWith(String code) => '$join/${Uri.encodeComponent(code)}';

  /// S43: the page that asks to allow an AI app (OAuth), opened from
  /// claude.ai with `?request=<id>`.
  static const String mcpAuthorize = '/connect-ai';

  /// Query parameter of [mcpAuthorize] holding the OAuth request ID.
  static const String mcpRequestParameter = 'request';

  /// The location of S43 for the OAuth request [requestId].
  static String mcpAuthorizeWith(String requestId) => Uri(
    path: mcpAuthorize,
    queryParameters: {mcpRequestParameter: requestId},
  ).toString();

  /// S8, the public account deletion page (Story 5.5): a root route,
  /// outside the shell, open whatever the sign-in, consent and household
  /// states, so a user without the app can delete their account on the web.
  static const String deleteAccount = '/delete-account';

  /// S8 after the account was deleted: the page reload that ends the
  /// deletion on web opens it, and it says the account is deleted while
  /// nobody is signed in.
  static const String deleteAccountDone = '$deleteAccount/done';

  /// Path segment of [signInEmail] under [signIn].
  static const String signInEmailSegment = 'email';

  /// Path segment of [signInCreate] under [signIn].
  static const String signInCreateSegment = 'create';

  /// Path segment of [signInReset] under [signIn].
  static const String signInResetSegment = 'reset';

  /// The color theme screen (Story 1.11), a child of S34.
  static final String colorTheme =
      '${AppDestination.settings.path}/$colorThemeSegment';

  /// Path segment of [colorTheme] under S34.
  static const String colorThemeSegment = 'color-theme';

  /// The AI connections screen (S41, Story 14.1), a child of S34.
  static final String aiConnections =
      '${AppDestination.settings.path}/$aiConnectionsSegment';

  /// Path segment of [aiConnections] under S34.
  static const String aiConnectionsSegment = 'ai-connections';

  /// S55, "Gói" (Story 18.1), a child of S34.
  static final String plan = '${AppDestination.settings.path}/$planSegment';

  /// Path segment of [plan] under S34.
  static const String planSegment = 'plan';

  /// The admin console (Story 18.3, AD-34): web only, outside the household
  /// shell, for a user with the `admin` claim. "Tổng quan".
  static const String admin = '/admin';

  /// The admin console, "Người dùng" (Story 18.5).
  static const String adminUsers = '$admin/users';

  /// S58, one user of the admin console (Story 18.5): `/admin/users/:uid`.
  static const String adminUser = '$adminUsers/:uid';

  /// The path of S58 for the user [uid].
  static String adminUserPath(String uid) =>
      '$adminUsers/${Uri.encodeComponent(uid)}';

  /// The admin console, "Mã ưu đãi" (Story 18.6).
  static const String adminPromo = '$admin/promo';

  /// The admin console, "Dấu hiệu gian lận" (Story 18.7).
  static const String adminFraud = '$admin/fraud';

  /// S42, "Đề xuất từ AI" (Story 14.4), under S34.
  static final String proposals =
      '${AppDestination.settings.path}/$proposalsSegment';

  /// Path segment of [proposals] under S34.
  static const String proposalsSegment = 'proposals';

  /// The import screen (S35, Story 9.1), a child of S34.
  static final String importFile =
      '${AppDestination.settings.path}/$importFileSegment';

  /// Path segment of [importFile] under S34.
  static const String importFileSegment = 'import';

  /// Home, where the app opens.
  static final String home = AppDestination.home.path;

  /// The book.
  static final String book = AppDestination.book.path;

  /// Reports.
  static final String reports = AppDestination.reports.path;

  /// The household and settings hub (S20): a full-screen route outside the
  /// tab branches, opened from the ⚙ button.
  static final String household = AppDestination.householdHub.path;

  /// Accounts, the money accounts (S24) segment of the Accounts tab.
  static final String accounts = AppDestination.accounts.path;

  /// The old path of the money accounts, which redirects to [accounts].
  static const String legacyMoneyAccounts = '/household/accounts';

  /// The old path of S26 below the money accounts
  /// (`/household/accounts/<id>`), which redirects to [accountDetail].
  static const String legacyMoneyAccountDetailPath =
      '$legacyMoneyAccounts/:$moneyAccountIdParameter';

  /// The old path of the funds, which redirects to [funds].
  static const String legacyFunds = '/household/funds';

  /// S25 for a new money account: a root route, outside the shell.
  static const String newMoneyAccount = '/money-account/new';

  /// S25 for a new shared fund (type chosen: fund): a root route, outside
  /// the shell. A fund is edited at [editMoneyAccount].
  static const String newFund = '/fund/new';

  /// S28, the deleted money accounts (Story 3.16): a root route, outside
  /// the shell, next to S25.
  static const String deletedMoneyAccounts = '/money-account/deleted';

  /// Path parameter of the account ID of S25 under [editMoneyAccountPath].
  static const String moneyAccountIdParameter = 'accountId';

  /// The route of S25 for an existing money account.
  static const String editMoneyAccountPath =
      '/money-account/edit/:$moneyAccountIdParameter';

  /// The location of S25 for account [id]: `/money-account/edit/<id>`.
  static String editMoneyAccount(String id) =>
      '/money-account/edit/${Uri.encodeComponent(id)}';

  /// S54, the gold type editor (Story 16.2), for a new gold type: a root
  /// route, outside the shell. With the query `private=1` it is the private
  /// variant. It pops with the code of the saved gold type.
  static const String newGoldType = '/gold-type/new';

  /// The query parameter of [newGoldType] for a private gold type.
  static const String goldTypePrivateParameter = 'private';

  /// Path parameter of the gold type code under [editGoldTypePath].
  static const String goldTypeCodeParameter = 'goldTypeCode';

  /// The route of S54 for an existing gold type.
  static const String editGoldTypePath =
      '/gold-type/edit/:$goldTypeCodeParameter';

  /// The location of S54 for a new gold type; [private] for the variant of
  /// the signed-in member.
  static String newGoldTypeLocation({bool private = false}) =>
      private ? '$newGoldType?$goldTypePrivateParameter=1' : newGoldType;

  /// The location of S54 for the gold type [code].
  static String editGoldType(String code) =>
      '/gold-type/edit/${Uri.encodeComponent(code)}';

  /// The route of the balance adjustment of a money account (Story 3.13):
  /// a root route, outside the shell, next to [editMoneyAccountPath].
  static const String balanceAdjustmentPath =
      '/money-account/adjust/:$moneyAccountIdParameter';

  /// The location of the balance adjustment of account [id]:
  /// `/money-account/adjust/<id>`.
  static String balanceAdjustment(String id) =>
      '/money-account/adjust/${Uri.encodeComponent(id)}';

  /// The route of S26 (money account details) relative to Home.
  static const String homeAccountDetailSegment =
      'account/:$moneyAccountIdParameter';

  /// The location of S26 for account [id] below [tab]: under the Accounts
  /// tab (`/accounts/<id>`) or Home (`/home/account/<id>`), so the bottom
  /// bar and the sidebar keep the tab it opened from.
  static String accountDetail(AppDestination tab, String id) {
    final encoded = Uri.encodeComponent(id);
    return tab == AppDestination.home
        ? '${tab.path}/account/$encoded'
        : '${AppDestination.accounts.path}/$encoded';
  }

  /// Whether [path] is S26 ([accountDetail]) itself, not a route below it.
  static bool isAccountDetailPath(String path) {
    for (final prefix in [
      '${AppDestination.accounts.path}/',
      '${AppDestination.home.path}/account/',
    ]) {
      if (path.startsWith(prefix)) {
        final rest = path.substring(prefix.length);
        // `/accounts/funds` is the funds segment, not an account.
        return rest.isNotEmpty &&
            !rest.contains('/') &&
            path != AppDestination.funds.path;
      }
    }
    return false;
  }

  /// Funds (S29), the second segment of the Accounts tab.
  static final String funds = AppDestination.funds.path;

  /// Categories, under the household.
  static final String categories = AppDestination.categories.path;

  /// Query parameter of the segment S30 opens on (`expense` or `income`).
  static const String categoriesKindParameter = 'kind';

  /// The location of S30 on the segment of [kind]:
  /// `<categories>?kind=expense|income`.
  static String categoriesOf(CategoryKind kind) => Uri(
    path: categories,
    queryParameters: {categoriesKindParameter: kind.wireName},
  ).toString();

  /// Path parameter of the kind of a new category (`expense` or `income`)
  /// under [newCategoryPath].
  static const String categoryKindParameter = 'kind';

  /// Query parameter of the parent of a new subcategory.
  static const String categoryParentParameter = 'parent';

  /// The route of the category form for a new category: a root route,
  /// outside the shell.
  static const String newCategoryPath = '/category/new/:$categoryKindParameter';

  /// The location of the category form for a new category of [kind], under
  /// [parentId] when given: `/category/new/<kind>[?parent=<id>]`.
  static String newCategory(CategoryKind kind, {String? parentId}) => Uri(
    path: '/category/new/${kind.wireName}',
    queryParameters: parentId == null
        ? null
        : {categoryParentParameter: parentId},
  ).toString();

  /// Path parameter of the category ID under [editCategoryPath].
  static const String categoryIdParameter = 'categoryId';

  /// The route of the category form for an existing category.
  static const String editCategoryPath = '/category/edit/:$categoryIdParameter';

  /// The location of the category form for category [id]:
  /// `/category/edit/<id>`.
  static String editCategory(String id) =>
      '/category/edit/${Uri.encodeComponent(id)}';

  /// The route of the screen that moves the transactions of a category and
  /// deletes it (Story 3.18): a root route, outside the shell.
  static const String deleteCategoryPath =
      '/category/delete/:$categoryIdParameter';

  /// The location of the delete screen of category [id]:
  /// `/category/delete/<id>`.
  static String deleteCategory(String id) =>
      '/category/delete/${Uri.encodeComponent(id)}';

  /// Path parameter of the kind of a new transaction (`expense`, `income`
  /// or `transfer`) under [newTransactionPath].
  static const String transactionKindParameter = 'kind';

  /// Query parameter that names the outside surface a quick record came
  /// from (reminder, widget, shortcut, ...; AD-28).
  static const String transactionSourceParameter = 'source';

  /// The route of S11, the record form of a new transaction: a root route,
  /// outside the shell.
  static const String newTransactionPath =
      '/transaction/new/:$transactionKindParameter';

  /// Query parameter of the template S11 starts from (Story 3.14).
  static const String transactionTemplateParameter = 'template';

  /// The location of S11 for a new transaction of [kind], filled from
  /// template [templateId] when given:
  /// `/transaction/new/<kind>[?template=<id>]`.
  ///
  /// With [fromAccountId], [toAccountId] and [amountMinor] (Story 7.2, paying
  /// a credit card) the transfer starts with those sides and that amount in
  /// minor units: `?from=<id>&to=<id>&amount=<minor>`.
  ///
  /// With [date] (a day heading, Story 4.12) the form starts on that day,
  /// `?date=YYYY-MM-DD`; with [accountId] (money account details) it starts
  /// with that account, `?account=<id>`. Both are in-app only.
  ///
  /// With [copyOfId] (Story 11.1) the form starts as a copy of that
  /// transaction, `?copy=<id>`, on the day and time of the original with
  /// [keepDate] (`&keepDate=1`), otherwise on now.
  static String newTransaction(
    TransactionKind kind, {
    String? templateId,
    String? fromAccountId,
    String? toAccountId,
    int? amountMinor,
    CalendarDay? date,
    String? accountId,
    String? copyOfId,
    bool keepDate = false,
    String? eventId,
    String? eventCategoryId,
    String? eventNote,
    int? eventAmountMinor,
    String? eventAccountId,
  }) {
    final query = <String, String>{
      transactionTemplateParameter: ?templateId,
      transactionFromParameter: ?fromAccountId,
      transactionToParameter: ?toAccountId,
      if (amountMinor != null) transactionAmountParameter: '$amountMinor',
      if (date != null) transactionDateParameter: date.iso,
      transactionAccountParameter: ?accountId,
      transactionCopyParameter: ?copyOfId,
      if (copyOfId != null && keepDate) transactionKeepDateParameter: '1',
      transactionEventParameter: ?eventId,
      if (eventId != null) ...{
        transactionEventCategoryParameter: ?eventCategoryId,
        transactionEventNoteParameter: ?eventNote,
        if (eventAmountMinor != null)
          transactionEventAmountParameter: '$eventAmountMinor',
        transactionEventAccountParameter: ?eventAccountId,
      },
    };
    return Uri(
      path: '/transaction/new/${kind.wireName}',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  /// Query parameter of the event a new transaction starts linked to (Story
  /// 15.3, opened from S49).
  static const String transactionEventParameter = 'event';

  /// Query parameter of the category of the planned cost S49 "Ghi vào sổ"
  /// opens S11 with.
  static const String transactionEventCategoryParameter = 'eventCategory';

  /// Query parameter of the note (the planned cost's name) S11 starts with.
  static const String transactionEventNoteParameter = 'eventNote';

  /// Query parameter of the amount in minor units S11 starts with.
  static const String transactionEventAmountParameter = 'eventAmount';

  /// Query parameter of the account S11 starts with when it opens from the
  /// gold difference of S49 (Story 16.5).
  static const String transactionEventAccountParameter = 'eventAccount';

  /// Query parameter of the transaction S11 starts as a copy of (Story 11.1).
  static const String transactionCopyParameter = 'copy';

  /// Query parameter: a copy keeps the day and time of the original.
  static const String transactionKeepDateParameter = 'keepDate';

  /// Query parameter of the day S11 starts on (Story 4.12).
  static const String transactionDateParameter = 'date';

  /// Query parameter of the account S11 starts with (Story 4.12).
  static const String transactionAccountParameter = 'account';

  /// Query parameter of the source account S11 starts a transfer with.
  static const String transactionFromParameter = 'from';

  /// Query parameter of the destination account S11 starts a transfer with.
  static const String transactionToParameter = 'to';

  /// Query parameter of the amount (minor units) S11 starts a transfer with.
  static const String transactionAmountParameter = 'amount';

  /// The kind of S11 for the path parameter [value]: the kind it names
  /// (`income`, `transfer`), otherwise expense.
  static TransactionKind transactionKindOf(String? value) =>
      TransactionKind.fromWire(value) ?? TransactionKind.expense;

  /// Path parameter of the transaction ID of S12 under Home and the book,
  /// and of S11 editing a transaction ([editTransactionPath]).
  static const String transactionIdParameter = 'transactionId';

  /// The route of S11 editing a saved transaction: a root route, outside
  /// the shell, next to [newTransactionPath].
  static const String editTransactionPath =
      '/transaction/edit/:$transactionIdParameter';

  /// The location of S11 editing transaction [id]:
  /// `/transaction/edit/<id>`.
  static String editTransaction(String id) =>
      '/transaction/edit/${Uri.encodeComponent(id)}';

  /// The transaction templates (S31, Story 3.14), under the household.
  static final String templates = AppDestination.templates.path;

  /// The route of the template form for a new template: a root route,
  /// outside the shell.
  static const String newTemplate = '/template/new';

  /// Path parameter of the template ID under [editTemplatePath].
  static const String templateIdParameter = 'templateId';

  /// The route of the template form for an existing template.
  static const String editTemplatePath = '/template/edit/:$templateIdParameter';

  /// The location of the template form for template [id]:
  /// `/template/edit/<id>`.
  static String editTemplate(String id) =>
      '/template/edit/${Uri.encodeComponent(id)}';

  /// The recurring transactions (S32, Story 8.1), under the household.
  static final String recurring = AppDestination.recurring.path;

  /// The route of the recurring rule form for a new rule: a root route,
  /// outside the shell.
  static const String newRecurring = '/recurring/new';

  /// Path parameter of the rule ID under [editRecurringPath].
  static const String recurringIdParameter = 'ruleId';

  /// The route of the recurring rule form for an existing rule.
  static const String editRecurringPath =
      '/recurring/edit/:$recurringIdParameter';

  /// The location of the recurring rule form for rule [id]:
  /// `/recurring/edit/<id>`.
  static String editRecurring(String id) =>
      '/recurring/edit/${Uri.encodeComponent(id)}';

  /// Path parameter of the category ID under [editBudgetPath].
  static const String budgetCategoryParameter = 'categoryId';

  /// Path parameter of the period label under [editBudgetPath].
  static const String budgetPeriodParameter = 'periodLabel';

  /// The route of the budget form (Story 10.1): a root route, outside the
  /// shell.
  static const String editBudgetPath =
      '/budgets/edit/:$budgetCategoryParameter/:$budgetPeriodParameter';

  /// The location of the budget form of category [categoryId] for the period
  /// labelled [periodLabel]: `/budgets/edit/<category>/<label>`.
  static String editBudget(String categoryId, String periodLabel) =>
      '/budgets/edit/${Uri.encodeComponent(categoryId)}'
      '/${Uri.encodeComponent(periodLabel)}';

  /// The route of the day note form (S15, Story 11.3) for a new note: a root
  /// route, outside the shell. Its query holds the day it starts on
  /// ([transactionDateParameter]).
  static const String newDayNotePath = '/day-notes/new';

  /// The location of S15 for a new note on [day] (today when `null`).
  static String newDayNote([CalendarDay? day]) => Uri(
    path: newDayNotePath,
    queryParameters: day == null ? null : {transactionDateParameter: day.iso},
  ).toString();

  /// Path parameter of the note ID under [editDayNotePath].
  static const String dayNoteIdParameter = 'dayNoteId';

  /// The route of S15 for an existing note.
  static const String editDayNotePath = '/day-notes/edit/:$dayNoteIdParameter';

  /// The location of S15 for note [id]: `/day-notes/edit/<id>`.
  static String editDayNote(String id) =>
      '/day-notes/edit/${Uri.encodeComponent(id)}';

  /// The trash (S33), under the household.
  static final String trash = AppDestination.trash.path;

  /// The events (S48, Story 15.2), under the household.
  static final String events = AppDestination.events.path;

  /// Path parameter of the event ID of S49 under [events].
  static const String eventIdParameter = 'eventId';

  /// Query parameter of the guest name S49 opens its Khách mời tab filtered
  /// by (Story 15.4, the guest lookup of S48).
  static const String eventGuestParameter = 'guest';

  /// The location of S49 (the event detail) for event [id]:
  /// `/household/events/<id>`, with the Khách mời tab filtered by
  /// [guestQuery] when given.
  static String eventDetail(String id, {String? guestQuery}) {
    final path = '$events/${Uri.encodeComponent(id)}';
    return guestQuery == null || guestQuery.isEmpty
        ? path
        : '$path?$eventGuestParameter=${Uri.encodeQueryComponent(guestQuery)}';
  }

  /// The route of the event form (S50) for a new event: a root route,
  /// outside the shell.
  static const String newEvent = '/events/new';

  /// The route of the deleted events: a root route, outside the shell.
  static const String deletedEvents = '/events/deleted';

  /// The route of the event form (S50) for an existing event.
  static const String editEventPath = '/events/edit/:$eventIdParameter';

  /// The location of the event form for event [id]: `/events/edit/<id>`.
  static String editEvent(String id) =>
      '/events/edit/${Uri.encodeComponent(id)}';

  /// The route of the Excel import of an event (Story 15.6): a root route,
  /// outside the shell.
  static const String eventImportPath = '/events/import/:$eventIdParameter';

  /// The location of the Excel import of event [id]: `/events/import/<id>`.
  static String eventImport(String id) =>
      '/events/import/${Uri.encodeComponent(id)}';

  /// Ăn uống (S70, Story 21.3), under the household: the Hôm nay tab.
  static final String meals = AppDestination.meals.path;

  /// The segment below [meals] of the Đi chợ tab.
  static const String mealsShoppingSegment = 'shopping';

  /// The segment below [meals] of the Cá nhân tab.
  static const String mealsMeSegment = 'me';

  /// The segment below [meals] of "Cài đặt Ăn uống" (S70).
  static const String mealsSettingsSegment = 'settings';

  /// The segment below [meals] of "Thực phẩm" (Story 21.5).
  static const String mealsFoodsSegment = 'foods';

  /// The segment below [meals] of "Thêm Thực phẩm" (Story 21.5).
  static const String mealsNewFoodSegment = 'foods/new';

  /// The segment below [meals] before the ID of a food (Story 21.5).
  static const String mealsFoodSegment = 'foods';

  /// The path parameter that holds the ID of a food.
  static const String mealsFoodIdParameter = 'foodId';

  /// The segment below [meals] of "Nhập từ Excel" (Story 21.6).
  static const String mealsImportSegment = 'import';

  /// The segment below [meals] of "Thêm người" (Story 21.4).
  static const String mealsNewPersonSegment = 'people/new';

  /// The segment below [meals] before the ID of a profile (S66, Story 21.4).
  static const String mealsPersonSegment = 'people';

  /// The path parameter that holds the ID of a profile.
  static const String mealsProfileIdParameter = 'profileId';

  /// The Đi chợ tab.
  static final String mealsShopping = '$meals/$mealsShoppingSegment';

  /// The Cá nhân tab.
  static final String mealsMe = '$meals/$mealsMeSegment';

  /// "Cài đặt Ăn uống" (S70).
  static final String mealsSettings = '$meals/$mealsSettingsSegment';

  /// "Thực phẩm".
  static final String mealsFoods = '$meals/$mealsFoodsSegment';

  /// "Thêm Thực phẩm".
  static final String mealsNewFood = '$meals/$mealsNewFoodSegment';

  /// "Nhập từ Excel".
  static final String mealsImport = '$meals/$mealsImportSegment';

  /// The segment below [meals] before the ID of a meal plan proposal (S68).
  static const String mealsProposalSegment = 'proposal';

  /// The path parameter holding the ID of a meal plan proposal.
  static const String mealsProposalIdParameter = 'proposalId';

  /// S68, the preview of the meal plan proposal [id] (Story 23.3).
  static String mealsProposal(String id) =>
      '$meals/$mealsProposalSegment/${Uri.encodeComponent(id)}';

  /// "Thêm người".
  static final String mealsNewPerson = '$meals/$mealsNewPersonSegment';

  /// The consent screen "Dữ liệu sức khoẻ của gia đình" (UX-DR525): a root
  /// route, outside the shell.
  static const String mealsConsent = '/meals/consent';

  /// "Thay đổi cần xem lại" (Story 3.12): the changes the server refused
  /// and the edits it did not keep. A root route, outside the shell: Home
  /// opens it on every window size.
  static const String syncReview = '/sync-review';

  /// The route of S12 relative to its tab (Home or the book).
  static const String transactionDetailSegment =
      'transaction/:$transactionIdParameter';

  /// The location of S12 for transaction [id] below [tab] (Home or the
  /// book): `/home/transaction/<id>` or `/book/transaction/<id>`.
  static String transactionDetail(AppDestination tab, String id) =>
      '${tab.path}/transaction/${Uri.encodeComponent(id)}';

  /// The location of S12 for transaction [id] below the page at [path]
  /// (S26, `<path>/transaction/<id>`).
  static String transactionDetailBelow(String path, String id) =>
      '$path/transaction/${Uri.encodeComponent(id)}';

  /// Household settings (S23), under the household.
  static final String householdSettings = AppDestination.householdSettings.path;

  /// Household and members, under the household.
  static final String householdMembers = AppDestination.householdMembers.path;

  /// Path parameter of the member uid of S22 under [householdMembers].
  static const String memberUidParameter = 'memberUid';

  /// The location of S22 (member details) for member [uid]:
  /// `/household/members/<uid>`.
  static String memberDetail(String uid) =>
      '$householdMembers/${Uri.encodeComponent(uid)}';

  /// Settings, under the household.
  static final String settings = AppDestination.settings.path;
}

/// The app's routes: the splash screen, the sign-in screens, the consent
/// screen, S3 (create a household), S4 (join with an invite, empty at
/// `/join`, with the code of an invite link at `/join/<code>`), and the
/// navigation shell with one
/// branch per bottom-bar tab (Trang chủ, Sổ, Báo cáo, Tài khoản); the funds
/// are a child route of Tài khoản. The household and settings hub (S20) and
/// its screens are full-screen routes outside the shell
/// ([AppRoutes.household], no bottom bar), opened from the ⚙ button; the old
/// paths `/household/accounts[/<id>]` and `/household/funds` redirect to
/// the Accounts tab. Home, the book (S13, S14 on
/// expanded windows), the reports (S16), the hub,
/// Household & members (S21, with S22 at `/household/members/<uid>`) and
/// Settings (S34), Money accounts (S24), Funds (S29), Categories (S30),
/// Household settings (S23), the templates (S31), the recurring
/// transactions (S32) and the trash (S33) have their screens; the budget
/// form (Story 10.1) is a root route at [AppRoutes.editBudget], the day note
/// form (S15, Story 11.3) at [AppRoutes.newDayNote] and
/// [AppRoutes.editDayNote]; any other
/// destination shows its empty state until its feature exists.
/// S25 (the money account form, funds included) is a root route, outside
/// the shell, at
/// [AppRoutes.newMoneyAccount], [AppRoutes.newFund] and
/// [AppRoutes.editMoneyAccount], and so are the balance adjustment, at
/// [AppRoutes.balanceAdjustment], and S28 (the deleted money accounts), at
/// [AppRoutes.deletedMoneyAccounts]; so is the category form, at
/// [AppRoutes.newCategory] and [AppRoutes.editCategory], the template form,
/// at [AppRoutes.newTemplate] and [AppRoutes.editTemplate], the recurring
/// rule form, at [AppRoutes.newRecurring] and [AppRoutes.editRecurring],
/// and S11 (the
/// record form), at [AppRoutes.newTransaction] and, editing a transaction,
/// [AppRoutes.editTransaction], and the review of the changes that could
/// not sync, at [AppRoutes.syncReview], and S8 (the public account
/// deletion page), at [AppRoutes.deleteAccount] and
/// [AppRoutes.deleteAccountDone]. S12 (transaction details)
/// is a child route of Home and of the book
/// ([AppRoutes.transactionDetail]), so the bottom bar keeps the tab it
/// opened from. S26 (money account details) is a child route of the
/// Accounts tab and of Home ([AppRoutes.accountDetail]), each with S12 below
/// it.
/// The shell opens S5 once, in a Safari tab on an iPhone
/// ([HomeScreenHintGate]), and S11 once when a draft was left by an app
/// that was stopped ([RecordDraftResumer]).
///
/// The email screens take an email to fill in as the route's `extra`, never
/// in the URL.
///
/// Builds new routes on every call (each shell route owns global keys), so
/// tests can build their own [GoRouter] with extra routes.
List<RouteBase> appRoutes() => [
  ShellRoute(
    builder: (_, state, child) =>
        AdminShell(location: state.uri.path, child: child),
    routes: [
      GoRoute(
        path: AppRoutes.admin,
        builder: (_, _) => const AdminOverviewPage(),
      ),
      GoRoute(
        path: AppRoutes.adminUsers,
        builder: (_, _) => const AdminUsersPage(),
      ),
      GoRoute(
        path: AppRoutes.adminUser,
        builder: (_, state) =>
            AdminUserPage(uid: state.pathParameters['uid'] ?? ''),
      ),
      GoRoute(
        path: AppRoutes.adminPromo,
        builder: (_, _) => const AdminPromoPage(),
      ),
      GoRoute(
        path: AppRoutes.adminFraud,
        builder: (_, _) => const AdminFraudPage(),
      ),
    ],
  ),
  GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
  GoRoute(
    path: AppRoutes.signIn,
    builder: (_, _) => const SignInScreen(),
    routes: [
      GoRoute(
        path: AppRoutes.signInEmailSegment,
        builder: (_, state) =>
            EmailSignInScreen(initialEmail: _emailExtra(state)),
      ),
      GoRoute(
        path: AppRoutes.signInCreateSegment,
        builder: (_, state) =>
            CreateAccountScreen(initialEmail: _emailExtra(state)),
      ),
      GoRoute(
        path: AppRoutes.signInResetSegment,
        builder: (_, state) =>
            ResetPasswordScreen(initialEmail: _emailExtra(state)),
      ),
    ],
  ),
  GoRoute(path: AppRoutes.consent, builder: (_, _) => const ConsentScreen()),
  GoRoute(
    path: AppRoutes.createHousehold,
    builder: (_, _) => const CreateHouseholdScreen(),
  ),
  GoRoute(
    path: AppRoutes.newMoneyAccount,
    builder: (_, _) => const AccountFormScreen(),
  ),
  GoRoute(
    path: AppRoutes.newFund,
    builder: (_, _) => const AccountFormScreen(initialPrivate: true),
  ),
  GoRoute(
    path: AppRoutes.deletedMoneyAccounts,
    builder: (_, _) => const DeletedAccountsScreen(),
  ),
  GoRoute(
    path: AppRoutes.editMoneyAccountPath,
    builder: (_, state) => AccountFormScreen(
      accountId: state.pathParameters[AppRoutes.moneyAccountIdParameter],
    ),
  ),
  GoRoute(
    path: AppRoutes.newGoldType,
    builder: (_, state) => GoldTypeEditorScreen(
      private:
          state.uri.queryParameters[AppRoutes.goldTypePrivateParameter] == '1',
    ),
  ),
  GoRoute(
    path: AppRoutes.editGoldTypePath,
    builder: (_, state) => GoldTypeEditorScreen(
      code: state.pathParameters[AppRoutes.goldTypeCodeParameter],
    ),
  ),
  GoRoute(
    path: AppRoutes.balanceAdjustmentPath,
    builder: (_, state) => BalanceAdjustmentScreen(
      accountId: state.pathParameters[AppRoutes.moneyAccountIdParameter]!,
    ),
  ),
  GoRoute(
    path: AppRoutes.newCategoryPath,
    builder: (_, state) => CategoryFormScreen(
      initialKind:
          CategoryKind.fromWire(
            state.pathParameters[AppRoutes.categoryKindParameter],
          ) ??
          CategoryKind.expense,
      initialParentId:
          state.uri.queryParameters[AppRoutes.categoryParentParameter],
    ),
  ),
  GoRoute(
    path: AppRoutes.editCategoryPath,
    builder: (_, state) => CategoryFormScreen(
      categoryId: state.pathParameters[AppRoutes.categoryIdParameter],
    ),
  ),
  GoRoute(
    path: AppRoutes.deleteCategoryPath,
    builder: (_, state) => DeleteCategoryScreen(
      categoryId: state.pathParameters[AppRoutes.categoryIdParameter]!,
    ),
  ),
  GoRoute(
    path: AppRoutes.newTemplate,
    builder: (_, _) => const TemplateFormScreen(),
  ),
  GoRoute(
    path: AppRoutes.editTemplatePath,
    builder: (_, state) => TemplateFormScreen(
      templateId: state.pathParameters[AppRoutes.templateIdParameter],
    ),
  ),
  GoRoute(
    path: AppRoutes.newRecurring,
    builder: (_, _) => const RecurringFormScreen(),
  ),
  GoRoute(
    path: AppRoutes.editRecurringPath,
    builder: (_, state) => RecurringFormScreen(
      ruleId: state.pathParameters[AppRoutes.recurringIdParameter],
    ),
  ),
  GoRoute(path: AppRoutes.newEvent, builder: (_, _) => const EventFormScreen()),
  GoRoute(
    path: AppRoutes.mealsConsent,
    builder: (_, _) => const NutritionConsentScreen(),
  ),
  GoRoute(
    path: AppRoutes.deletedEvents,
    builder: (_, _) => const DeletedEventsScreen(),
  ),
  GoRoute(
    path: AppRoutes.eventImportPath,
    builder: (_, state) => EventImportScreen(
      eventId: state.pathParameters[AppRoutes.eventIdParameter]!,
    ),
  ),
  GoRoute(
    path: AppRoutes.editEventPath,
    builder: (_, state) => EventFormScreen(
      eventId: state.pathParameters[AppRoutes.eventIdParameter],
    ),
  ),
  GoRoute(
    path: AppRoutes.newDayNotePath,
    builder: (_, state) => DayNoteFormScreen(
      date: calendarDayOfQuery(
        state.uri.queryParameters[AppRoutes.transactionDateParameter],
      ),
    ),
  ),
  GoRoute(
    path: AppRoutes.editDayNotePath,
    builder: (_, state) => DayNoteFormScreen(
      noteId: state.pathParameters[AppRoutes.dayNoteIdParameter],
    ),
  ),
  GoRoute(
    path: AppRoutes.editBudgetPath,
    builder: (_, state) => BudgetFormScreen(
      categoryId: state.pathParameters[AppRoutes.budgetCategoryParameter]!,
      periodLabel: state.pathParameters[AppRoutes.budgetPeriodParameter]!,
    ),
  ),
  GoRoute(
    path: AppRoutes.newTransactionPath,
    builder: (_, state) => RecordFormScreen(
      kind: AppRoutes.transactionKindOf(
        state.pathParameters[AppRoutes.transactionKindParameter],
      ),
      templateId:
          state.uri.queryParameters[AppRoutes.transactionTemplateParameter],
      transferPrefill: _transferPrefillOf(state.uri.queryParameters),
      date: calendarDayOfQuery(
        state.uri.queryParameters[AppRoutes.transactionDateParameter],
      ),
      accountId:
          state.uri.queryParameters[AppRoutes.transactionAccountParameter],
      copyOfId: state.uri.queryParameters[AppRoutes.transactionCopyParameter],
      copyKeepDate:
          state.uri.queryParameters[AppRoutes.transactionKeepDateParameter] ==
          '1',
      eventId: state.uri.queryParameters[AppRoutes.transactionEventParameter],
      eventPrefill: _eventPrefillOf(state.uri.queryParameters),
      outsideEntry: state.uri.queryParameters.containsKey(
        AppRoutes.transactionSourceParameter,
      ),
    ),
  ),
  GoRoute(
    path: AppRoutes.editTransactionPath,
    builder: (_, state) => RecordFormScreen(
      kind: TransactionKind.expense,
      transactionId: state.pathParameters[AppRoutes.transactionIdParameter],
    ),
  ),
  GoRoute(
    path: AppRoutes.syncReview,
    builder: (_, _) => const SyncReviewScreen(),
  ),
  GoRoute(
    path: AppRoutes.deleteAccount,
    builder: (_, _) => const PublicDeleteAccountScreen(),
  ),
  GoRoute(
    path: AppRoutes.deleteAccountDone,
    builder: (_, _) => const PublicDeleteAccountScreen(doneLink: true),
  ),
  GoRoute(
    path: AppRoutes.mcpAuthorize,
    builder: (_, state) => McpAuthorizeScreen(
      requestId: state.uri.queryParameters[AppRoutes.mcpRequestParameter],
    ),
  ),
  GoRoute(
    path: AppRoutes.join,
    builder: (_, _) => const JoinHouseholdScreen(),
    routes: [
      GoRoute(
        path: ':${AppRoutes.joinCodeParameter}',
        builder: (_, state) => JoinHouseholdScreen(
          initialCode: state.pathParameters[AppRoutes.joinCodeParameter],
        ),
      ),
    ],
  ),
  GoRoute(
    path: AppRoutes.legacyMoneyAccounts,
    redirect: (_, _) => AppRoutes.accounts,
  ),
  GoRoute(
    path: AppRoutes.legacyMoneyAccountDetailPath,
    redirect: (_, state) => AppRoutes.accountDetail(
      AppDestination.accounts,
      state.pathParameters[AppRoutes.moneyAccountIdParameter]!,
    ),
    routes: [
      // An old link to S12 below the account.
      GoRoute(
        path: AppRoutes.transactionDetailSegment,
        redirect: (_, state) => AppRoutes.transactionDetailBelow(
          AppRoutes.accountDetail(
            AppDestination.accounts,
            state.pathParameters[AppRoutes.moneyAccountIdParameter]!,
          ),
          state.pathParameters[AppRoutes.transactionIdParameter]!,
        ),
      ),
    ],
  ),
  GoRoute(path: AppRoutes.legacyFunds, redirect: (_, _) => AppRoutes.funds),
  // The hub and its screens: full-screen, outside the tab branches, so the
  // bottom bar is not there; the sidebar is, on expanded windows.
  ShellRoute(
    builder: (_, _, child) => HubFrame(child: child),
    routes: [
      GoRoute(
        path: AppRoutes.household,
        builder: (_, _) => const DestinationPage(
          destination: AppDestination.householdHub,
          body: householdHubBody,
        ),
        routes: [
          for (final child in AppDestination.values)
            if (child.isInHub && child != AppDestination.householdHub)
              GoRoute(
                path: child.childSegment,
                builder: (_, state) => switch (child) {
                  AppDestination.settings => const SettingsScreen(),
                  AppDestination.householdMembers => DestinationPage(
                    destination: child,
                    body: membersBody,
                    actions: const [MembersActions()],
                  ),
                  AppDestination.categories => DestinationPage(
                    destination: child,
                    body: (context, padding) => CategoriesBody(
                      padding: padding,
                      initialKind:
                          CategoryKind.fromWire(
                            state.uri.queryParameters[AppRoutes
                                .categoriesKindParameter],
                          ) ??
                          CategoryKind.expense,
                    ),
                  ),
                  AppDestination.householdSettings => DestinationPage(
                    destination: child,
                    body: householdSettingsBody,
                  ),
                  AppDestination.templates => DestinationPage(
                    destination: child,
                    body: templatesBody,
                  ),
                  AppDestination.events => DestinationPage(
                    destination: child,
                    body: eventsBody,
                    actions: const [EventsMoreMenu()],
                  ),
                  AppDestination.meals => const MealsScreen(
                    tab: MealsTab.today,
                  ),
                  AppDestination.recurring => DestinationPage(
                    destination: child,
                    body: recurringBody,
                  ),
                  AppDestination.trash => DestinationPage(
                    destination: child,
                    body: trashBody,
                  ),
                  _ => DestinationPage(destination: child),
                },
                routes: [
                  if (child == AppDestination.settings)
                    GoRoute(
                      path: AppRoutes.colorThemeSegment,
                      builder: (_, _) => const ColorThemeScreen(),
                    ),
                  if (child == AppDestination.settings)
                    GoRoute(
                      path: AppRoutes.aiConnectionsSegment,
                      builder: (_, _) => const AiConnectionsScreen(),
                    ),
                  if (child == AppDestination.settings)
                    GoRoute(
                      path: AppRoutes.planSegment,
                      builder: (_, _) => const PlanScreen(),
                    ),
                  if (child == AppDestination.settings)
                    GoRoute(
                      path: AppRoutes.proposalsSegment,
                      builder: (_, _) => const ProposalsScreen(),
                    ),
                  if (child == AppDestination.settings)
                    GoRoute(
                      path: AppRoutes.importFileSegment,
                      builder: (_, _) => const ImportScreen(),
                    ),
                  if (child == AppDestination.events)
                    GoRoute(
                      path: ':${AppRoutes.eventIdParameter}',
                      builder: (_, state) => EventDetailScreen(
                        eventId:
                            state.pathParameters[AppRoutes.eventIdParameter]!,
                        guestQuery: state
                            .uri
                            .queryParameters[AppRoutes.eventGuestParameter],
                      ),
                    ),
                  if (child == AppDestination.meals) ...[
                    GoRoute(
                      path: AppRoutes.mealsShoppingSegment,
                      builder: (_, _) =>
                          const MealsScreen(tab: MealsTab.shopping),
                    ),
                    GoRoute(
                      path: AppRoutes.mealsMeSegment,
                      builder: (_, _) => const MealsScreen(tab: MealsTab.me),
                    ),
                    GoRoute(
                      path: AppRoutes.mealsSettingsSegment,
                      builder: (_, _) => const NutritionSettingsScreen(),
                    ),
                    GoRoute(
                      path: AppRoutes.mealsFoodsSegment,
                      builder: (_, _) => const NutritionFoodsScreen(),
                    ),
                    // `foods/new` comes before `foods/:foodId`.
                    GoRoute(
                      path: AppRoutes.mealsNewFoodSegment,
                      builder: (_, _) => const NutritionFoodFormScreen(),
                    ),
                    GoRoute(
                      path:
                          '${AppRoutes.mealsFoodSegment}/'
                          ':${AppRoutes.mealsFoodIdParameter}',
                      builder: (_, state) => NutritionFoodFormScreen(
                        foodId: state
                            .pathParameters[AppRoutes.mealsFoodIdParameter],
                      ),
                    ),
                    GoRoute(
                      path: AppRoutes.mealsImportSegment,
                      builder: (_, _) => const NutritionImportScreen(),
                    ),
                    GoRoute(
                      path:
                          '${AppRoutes.mealsProposalSegment}/'
                          ':${AppRoutes.mealsProposalIdParameter}',
                      builder: (_, state) => MealPlanProposalScreen(
                        proposalId:
                            state.pathParameters[AppRoutes
                                .mealsProposalIdParameter]!,
                      ),
                    ),
                    GoRoute(
                      path: AppRoutes.mealsNewPersonSegment,
                      builder: (_, _) => const NutritionProfileFormScreen(),
                    ),
                    GoRoute(
                      path:
                          '${AppRoutes.mealsPersonSegment}/'
                          ':${AppRoutes.mealsProfileIdParameter}',
                      builder: (_, state) => NutritionProfileFormScreen(
                        profileId: state
                            .pathParameters[AppRoutes.mealsProfileIdParameter],
                      ),
                    ),
                  ],
                  if (child == AppDestination.householdMembers)
                    GoRoute(
                      path: ':${AppRoutes.memberUidParameter}',
                      builder: (_, state) => MemberDetailScreen(
                        memberUid:
                            state.pathParameters[AppRoutes.memberUidParameter]!,
                      ),
                    ),
                ],
              ),
        ],
      ),
    ],
  ),
  StatefulShellRoute.indexedStack(
    builder: (_, _, navigationShell) => HomeScreenHintGate(
      child: RecordDraftResumer(
        child: AppShell(navigationShell: navigationShell),
      ),
    ),
    branches: [
      for (final tab in AppDestination.bottomTabs)
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: tab.path,
              builder: (_, _) => DestinationPage(
                destination: tab,
                body: switch (tab) {
                  AppDestination.home => homeBody,
                  AppDestination.book => bookBody,
                  AppDestination.reports => reportsBody,
                  AppDestination.accounts => accountsSegmentBody(
                    AccountsSegment.accounts,
                    moneyAccountsBody,
                  ),
                  _ => null,
                },
                actions: switch (tab) {
                  AppDestination.book => const [
                    LedgerTitleActions(),
                    BookMoreMenu(),
                    BookHeaderActions(),
                  ],
                  AppDestination.reports => const [ReportsMoreMenu()],
                  AppDestination.accounts => const [MoneyAccountsActions()],
                  _ => null,
                },
              ),
              routes: [
                if (tab == AppDestination.home || tab == AppDestination.book)
                  _transactionDetailRoute(tab),
                if (tab == AppDestination.home)
                  _accountDetailRoute(
                    AppDestination.home,
                    AppRoutes.homeAccountDetailSegment,
                  ),
                if (tab == AppDestination.accounts) ...[
                  // Before the account ID, which would match it.
                  GoRoute(
                    path: AppDestination.funds.childSegment,
                    builder: (_, _) => DestinationPage(
                      destination: AppDestination.funds,
                      body: accountsSegmentBody(
                        AccountsSegment.funds,
                        fundsBody,
                      ),
                      actions: const [FundsActions()],
                    ),
                  ),
                  _accountDetailRoute(
                    AppDestination.accounts,
                    ':${AppRoutes.moneyAccountIdParameter}',
                  ),
                ],
              ],
            ),
          ],
        ),
    ],
  ),
];

/// S12 below [tab], at [AppRoutes.transactionDetailSegment] of the route
/// it is put under.
GoRoute _transactionDetailRoute(AppDestination tab) => GoRoute(
  path: AppRoutes.transactionDetailSegment,
  builder: (_, state) => TransactionDetailScreen(
    tab: tab,
    transactionId: state.pathParameters[AppRoutes.transactionIdParameter]!,
  ),
);

/// S26 below [tab] at [path], with S12 below it, so Back from S12 returns
/// to S26.
GoRoute _accountDetailRoute(AppDestination tab, String path) => GoRoute(
  path: path,
  builder: (_, state) => AccountDetailScreen(
    tab: tab,
    accountId: state.pathParameters[AppRoutes.moneyAccountIdParameter]!,
  ),
  routes: [_transactionDetailRoute(tab)],
);

String? _emailExtra(GoRouterState state) => switch (state.extra) {
  final String email => email,
  _ => null,
};

/// Where the router goes for the sign-in state [auth], the consent state
/// [consent] and the current household [household] (its ID, `null` for
/// none) at [location], or `null` to stay.
///
/// - While [signingOut] (sign-out is clearing the device): stay, whatever the
///   states, so nobody reaches S1 and signs in again before the cache is
///   cleared.
/// - On S8 ([isDeleteAccountPath]): stay, whatever the states (loading,
///   signed out, no consent, no household): S8 signs in and deletes on its
///   own page.
/// - Sign-in state loading: the splash screen, keeping [location] in its
///   `from` parameter.
/// - Signed out, or the state failed: S1 (or the sign-in screen already
///   open); the consent screen too goes to S1.
/// - Signed in, consent state loading (or not read yet): the splash screen,
///   keeping [location] in `from`.
/// - Signed in without core consent for the current terms ([requireConsent]
///   fails), or the consent state failed: S2, whatever was asked for.
/// - Signed in with consent, on S4 (`/join`, `/join/<code>`): stay,
///   whatever the households.
/// - Signed in with consent, on S43 (`/connect-ai`): stay, whatever the
///   households.
/// - Signed in with consent elsewhere, with a [pendingMcpRequest] (an S43
///   link opened before sign-in): S43 with that request.
/// - Signed in with consent elsewhere, with a [pendingInviteCode] (an invite
///   link opened before sign-in): S4 with that code; the splash screen
///   whose `from` location is S4 opens it too.
/// - Signed in with consent, households loading or failed to load: the
///   splash screen, keeping [location] in `from`; S3 stays where it is. A
///   read error never leads to S3, where an owner whose households cannot
///   be read would create a second one.
/// - Signed in with consent and no household (the server's empty answer):
///   S3, whatever was asked for.
/// - Signed in with consent and a household: away from the splash screen to
///   its `from` location when it is a path of this app, otherwise Home; away
///   from the sign-in and consent screens to Home. S3 stays where it is: it
///   opens from S9 to create another household, and goes Home by itself
///   once the household it created is shown.
/// - Signed in with a household, at S11 for a new transaction
///   ([isNewTransactionPath]): a viewer or a Recorder whose writes are locked
///   ([canRecord] `false`) goes Home; while the role is not known
///   ([canRecord] `null`) the splash screen waits, keeping [location] in
///   `from` (Story 12.2, AD-28). The default, `true`, applies no role gate.
/// - Signed in with a household, at `/admin` or below ([isAdminPath], Story
///   18.3): [adminGate] decides. Without [adminEnabled] (not the web) or
///   without the claim ([isAdmin] `false`) it goes Home; while the claim is
///   not known ([isAdmin] `null`) the splash screen waits. The defaults
///   (`false`) keep the console closed.
///
/// Idempotent: the location it returns needs no further redirect, so
/// redirects never loop.
String? authRedirect({
  required AsyncValue<AuthUser?> auth,
  required AsyncValue<ConsentState?> consent,
  required AsyncValue<String?> household,
  required Uri location,
  String? pendingInviteCode,
  String? pendingMcpRequest,
  bool signingOut = false,
  bool? canRecord = true,
  bool? isAdmin = false,
  bool adminEnabled = false,
}) {
  if (signingOut) return null;
  final path = location.path;
  if (isDeleteAccountPath(path)) return null;
  final onJoin = isJoinPath(path);
  final onSplash = path == AppRoutes.splash;
  final onSignIn = _isSignInPath(path);
  final onConsent = path == AppRoutes.consent;
  final onCreateHousehold = path == AppRoutes.createHousehold;
  if (!auth.hasValue && !auth.hasError) return _toSplash(location);
  // A failed state stream counts as signed out.
  final user = auth.hasValue ? auth.value : null;
  if (user == null) return onSignIn ? null : AppRoutes.signIn;
  // A failed consent stream counts as no consent.
  if (!consent.hasError &&
      (consent.isLoading || !consent.hasValue || consent.value == null)) {
    return _toSplash(location);
  }
  final state = consent.hasError ? null : consent.value;
  if (requireConsent(state).isErr) return onConsent ? null : AppRoutes.consent;
  if (onJoin || isMcpAuthorizePath(path)) return null;
  if (pendingMcpRequest != null) {
    return AppRoutes.mcpAuthorizeWith(pendingMcpRequest);
  }
  if (pendingInviteCode != null) return AppRoutes.joinWith(pendingInviteCode);
  if (onSplash) {
    // S4 asked for before the states were known (a reload of `/join`).
    final from = _safeFrom(location.queryParameters[AppRoutes.fromParameter]);
    if (from != null && isJoinPath(Uri.parse(from).path)) return from;
  }
  // A failed household stream waits like loading: only the server's empty
  // answer means no household.
  if (household.hasError || household.isLoading || !household.hasValue) {
    return onCreateHousehold ? null : _toSplash(location);
  }
  final householdId = household.value;
  if (householdId == null) {
    return onCreateHousehold ? null : AppRoutes.createHousehold;
  }
  if (onSplash) {
    final from = _safeFrom(location.queryParameters[AppRoutes.fromParameter]);
    // The role is not known yet: wait here; the redirect runs again once it
    // is, and then opens `from`.
    if (from != null &&
        canRecord == null &&
        isNewTransactionPath(Uri.parse(from).path)) {
      return null;
    }
    if (from != null &&
        isAdmin == null &&
        adminEnabled &&
        isAdminPath(Uri.parse(from).path)) {
      return null;
    }
    return from ?? AppRoutes.home;
  }
  if (onSignIn || onConsent) return AppRoutes.home;
  if (isNewTransactionPath(path)) {
    if (canRecord == null) return _toSplash(location);
    if (!canRecord) return AppRoutes.home;
  }
  if (isAdminPath(path)) {
    return switch (adminGate(enabled: adminEnabled, isAdmin: isAdmin)) {
      AdminGate.allow => null,
      AdminGate.wait => _toSplash(location),
      AdminGate.deny => AppRoutes.home,
    };
  }
  return null;
}

/// Whether [path] is the admin console: `/admin` or below.
bool isAdminPath(String path) =>
    path == AppRoutes.admin || path.startsWith('${AppRoutes.admin}/');

/// Whether [path] is S11 for a new transaction: `/transaction/new/<kind>`.
bool isNewTransactionPath(String path) => path.startsWith('/transaction/new/');

/// The splash screen keeping [location] in its `from` parameter, or `null`
/// when [location] is the splash screen already.
String? _toSplash(Uri location) {
  if (location.path == AppRoutes.splash) return null;
  return Uri(
    path: AppRoutes.splash,
    queryParameters: {AppRoutes.fromParameter: location.toString()},
  ).toString();
}

bool _isSignInPath(String path) =>
    path == AppRoutes.signIn || path.startsWith('${AppRoutes.signIn}/');

/// Whether [path] is S8: `/delete-account` or below it.
bool isDeleteAccountPath(String path) =>
    path == AppRoutes.deleteAccount ||
    path.startsWith('${AppRoutes.deleteAccount}/');

/// Whether [path] is S4: `/join` or below it.
bool isJoinPath(String path) =>
    path == AppRoutes.join || path.startsWith('${AppRoutes.join}/');

/// Whether [path] is S43: `/connect-ai`.
bool isMcpAuthorizePath(String path) => path == AppRoutes.mcpAuthorize;

/// Longest OAuth request ID the router keeps from a link.
const int mcpRequestIdMaxLength = 128;

/// The OAuth request ID of an S43 link [location] (`/connect-ai?request=<id>`),
/// or `null` for any other location, a missing ID or one that is too long.
String? mcpRequestOf(Uri location) {
  if (!isMcpAuthorizePath(location.path)) return null;
  final id = location.queryParameters[AppRoutes.mcpRequestParameter];
  if (id == null || id.isEmpty || id.length > mcpRequestIdMaxLength) {
    return null;
  }
  return id;
}

/// Longest invite code segment the router keeps from a link.
const int joinCodeMaxLength = 64;

/// The invite code of an invite link [location] (`/join/<code>`), at most
/// [joinCodeMaxLength] characters, or `null` for any other location.
String? joinCodeOf(Uri location) {
  final segments = location.pathSegments;
  if (segments.length != 2 ||
      segments[0] != inviteLinkSegment ||
      segments[1].isEmpty) {
    return null;
  }
  final code = segments[1];
  return code.length > joinCodeMaxLength
      ? code.substring(0, joinCodeMaxLength)
      : code;
}

/// [from] when it is a path inside the app (one leading `/`, no scheme or
/// host) other than the splash, sign-in, consent or S3 screens; otherwise
/// `null`.
String? _safeFrom(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) {
    return null;
  }
  // Some browsers read `/\host` as `//host`.
  if (from.contains(r'\')) return null;
  final uri = Uri.tryParse(from);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  if (uri.path == AppRoutes.splash ||
      uri.path == AppRoutes.consent ||
      uri.path == AppRoutes.createHousehold ||
      _isSignInPath(uri.path)) {
    return null;
  }
  return from;
}

/// Sends an unknown location (a stale or mistyped web link) to
/// [AppRoutes.home] instead of go_router's untranslated error page.
void goHomeOnUnknownRoute(BuildContext _, GoRouterState _, GoRouter router) =>
    router.go(AppRoutes.home);

/// Counts the times the router sent a viewer, or a Recorder whose writes are
/// locked, from S11 to Home (Story 12.2): the app shows "Vai trò Người xem
/// không ghi được Giao dịch" each time it changes.
@Riverpod(keepAlive: true)
class RecordBlockedNotice extends _$RecordBlockedNotice {
  @override
  int build() => 0;

  /// Counts one more refusal.
  void notify() => state++;
}

/// The app's single [GoRouter]. It opens on [AppRoutes.home] (a deep link,
/// such as `/reports` on the web, opens its own route instead), and
/// [authRedirect] sends it to the splash, sign-in, consent, S3 or S4 screen
/// as the sign-in, consent and household states and the invite code
/// require.
///
/// Every redirect that arrives at an invite link (`/join/<code>`,
/// [joinCodeOf]) keeps its code in [pendingInviteCodeProvider], so the link
/// survives sign-in and consent; a refresh of the same location does not,
/// so a code S4 cleared stays cleared. The router reads that code, never
/// watches it.
///
/// The three states and the sign-out phase are listened to, not watched, so
/// the router is built once and only re-runs its redirect when one of them
/// changes. While sign-out clears the device ([SignOutPhase.signingOut]),
/// the router stays where it is.
@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  final auth = ValueNotifier<AsyncValue<AuthUser?>>(const AsyncLoading());
  final consent = ValueNotifier<AsyncValue<ConsentState?>>(
    const AsyncLoading(),
  );
  final household = ValueNotifier<AsyncValue<String?>>(const AsyncLoading());
  final signingOut = ValueNotifier<bool>(false);
  // Whether the user may record, `null` while the role is not known.
  final canRecord = ValueNotifier<bool?>(null);
  // Bumped when the admin claim changes, so the redirect runs again.
  final adminClaimChanged = ValueNotifier<int>(0);
  // The admin claim, `null` while it is read. Read at redirect time, so a
  // sign-in that just changed the user never leaves a stale answer.
  bool? isAdminNow() {
    final claim = ref.read(adminClaimProvider);
    return claim.isLoading ? null : (claim.value ?? false);
  }

  // The location of the last redirect.
  Uri? lastLocation;
  ref
    ..listen(
      authStateProvider,
      (_, next) => auth.value = next,
      fireImmediately: true,
    )
    ..listen(
      consentStateProvider,
      (_, next) => consent.value = next,
      fireImmediately: true,
    )
    ..listen(
      currentHouseholdIdProvider,
      (_, next) => household.value = next,
      fireImmediately: true,
    )
    ..listen(
      currentHouseholdProvider,
      (_, next) => canRecord.value = next.value?.can(
        HouseholdPermission.recordTransactions,
      ),
      fireImmediately: true,
    )
    ..listen(adminClaimProvider, (_, _) => adminClaimChanged.value++)
    ..listen(
      signOutControllerProvider,
      (_, next) => signingOut.value = next == SignOutPhase.signingOut,
      fireImmediately: true,
    );
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: appRoutes(),
    onException: goHomeOnUnknownRoute,
    refreshListenable: Listenable.merge([
      auth,
      consent,
      household,
      signingOut,
      canRecord,
      adminClaimChanged,
    ]),
    redirect: (_, state) {
      final location = state.uri;
      final pending = ref.read(pendingInviteCodeProvider);
      final code = joinCodeOf(location);
      // Only a redirect to a new location keeps the code: a refresh on S4
      // after S4 cleared it must not bring it back.
      final arrived = location != lastLocation;
      lastLocation = location;
      if (code != null && arrived && code != pending) {
        // Kept after this redirect: the first one can run while the widget
        // tree builds, where no provider may change.
        scheduleMicrotask(() {
          if (ref.mounted) {
            ref.read(pendingInviteCodeProvider.notifier).set(code);
          }
        });
      }
      final pendingMcp = ref.read(pendingMcpRequestProvider);
      final mcpRequest = mcpRequestOf(location);
      // Like the invite code: only a new location keeps it, so a request
      // S43 already took does not come back on a refresh.
      if (mcpRequest != null && arrived && mcpRequest != pendingMcp) {
        scheduleMicrotask(() {
          if (ref.mounted) {
            ref.read(pendingMcpRequestProvider.notifier).set(mcpRequest);
          }
        });
      }
      final target = authRedirect(
        auth: auth.value,
        consent: consent.value,
        household: household.value,
        location: location,
        pendingInviteCode: code ?? pending,
        pendingMcpRequest: mcpRequest ?? pendingMcp,
        signingOut: signingOut.value,
        canRecord: canRecord.value,
        isAdmin: isAdminNow(),
        adminEnabled: ref.read(adminEnabledProvider),
      );
      if (arrived &&
          target == AppRoutes.home &&
          canRecord.value == false &&
          isNewTransactionPath(location.path)) {
        scheduleMicrotask(() {
          if (ref.mounted) {
            ref.read(recordBlockedNoticeProvider.notifier).notify();
          }
        });
      }
      return target;
    },
  );
  ref.onDispose(() {
    router.dispose();
    auth.dispose();
    consent.dispose();
    household.dispose();
    signingOut.dispose();
    canRecord.dispose();
    adminClaimChanged.dispose();
  });
  return router;
}

/// The day of the `date` query of S11 (Story 4.12): `YYYY-MM-DD` of a real
/// day, otherwise `null` (the form then opens as usual).
CalendarDay? calendarDayOfQuery(String? value) =>
    value == null ? null : CalendarDay.tryParse(value);

/// The planned-cost prefill of the query of S11 (Story 15.3), or `null` when
/// the query carries no event or no prefill value.
EventCostPrefill? _eventPrefillOf(Map<String, String> query) {
  if (query[AppRoutes.transactionEventParameter] == null) return null;
  final category = query[AppRoutes.transactionEventCategoryParameter];
  final note = query[AppRoutes.transactionEventNoteParameter];
  final amount = int.tryParse(
    query[AppRoutes.transactionEventAmountParameter] ?? '',
  );
  final account = query[AppRoutes.transactionEventAccountParameter];
  if (category == null && note == null && amount == null && account == null) {
    return null;
  }
  return EventCostPrefill(
    note: note ?? '',
    categoryId: category,
    amountMinor: amount,
    accountId: account,
  );
}

/// The transfer prefill of the query of S11 (Story 7.2), or `null` when it
/// names no account and no amount.
TransferPrefill? _transferPrefillOf(Map<String, String> query) {
  final from = query[AppRoutes.transactionFromParameter];
  final to = query[AppRoutes.transactionToParameter];
  final amount = int.tryParse(
    query[AppRoutes.transactionAmountParameter] ?? '',
  );
  if (from == null && to == null && amount == null) return null;
  return TransferPrefill(
    fromAccountId: from,
    toAccountId: to,
    amountMinor: amount,
  );
}
