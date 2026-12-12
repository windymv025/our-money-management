// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get settingsCategoryIconStyleRow => 'Category icon colours';

  @override
  String get categoryIconStyleByCategory => 'By category';

  @override
  String get categoryIconStyleByCategoryHelper =>
      'Each category has a colour from its icon';

  @override
  String get categoryIconStyleByKind => 'By transaction type';

  @override
  String get categoryIconStyleByKindHelper =>
      'Colours for expense, income and transfer';

  @override
  String get categoryIconStyleMono => 'Single colour';

  @override
  String get categoryIconStyleMonoHelper => 'No colour, high contrast';

  @override
  String get categoryIconStyleDefaultLabel => 'Default';

  @override
  String get appTitle => 'OurMoney';

  @override
  String get splashLoading => 'Opening your books…';

  @override
  String get failureNetworkRequired => 'Needs internet. Connect and try again.';

  @override
  String get failurePermissionDenied =>
      'You don\'t have permission to do this.';

  @override
  String get failureNotFound => 'Not found. It may have been deleted.';

  @override
  String get failureConflict =>
      'This was just changed elsewhere. Review it and try again.';

  @override
  String get failureSyncRejected =>
      'This change couldn\'t be synced. You can review it in the Not synced list.';

  @override
  String get failureInvalidData => 'Some data isn\'t valid. Please check it.';

  @override
  String get failureConsentRequired =>
      'The terms have changed. Accept them again to continue.';

  @override
  String get failureInviteExpired => 'This invite has expired.';

  @override
  String get failureInviteUsed => 'This invite has already been used.';

  @override
  String get failureInviteRevoked => 'The owner revoked this invite.';

  @override
  String get failureTooManyAttempts =>
      'Too many wrong attempts. Try again in a few minutes.';

  @override
  String get navHome => 'Home';

  @override
  String get navBook => 'Book';

  @override
  String get navReports => 'Reports';

  @override
  String get navAccounts => 'Accounts';

  @override
  String get navHouseholdAndSettings => 'Household & settings';

  @override
  String navTabPosition(String label, int index, int count) {
    return '$label, tab $index of $count';
  }

  @override
  String get navMoneyAccounts => 'Money accounts';

  @override
  String get navFunds => 'Funds';

  @override
  String get navCategories => 'Categories';

  @override
  String get navHouseholdMembers => 'Household & members';

  @override
  String get navSettings => 'Settings';

  @override
  String get recordTransaction => 'Record a transaction';

  @override
  String get mainNavigation => 'Main navigation';

  @override
  String pendingSyncCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes pending sync',
      one: '1 change pending sync',
    );
    return '$_temp0';
  }

  @override
  String get emptyHomeTitle => 'No household yet';

  @override
  String get emptyHomeBody =>
      'When you create or join a household, the whole family\'s money picture shows up here.';

  @override
  String get emptyBookTitle => 'The book is empty';

  @override
  String get emptyBookBody =>
      'The household\'s transactions show up here, grouped by day.';

  @override
  String get emptyReportsTitle => 'Nothing to report yet';

  @override
  String get emptyReportsBody =>
      'Once there are transactions, income, expense and budget reports per period show up here.';

  @override
  String get emptyHouseholdTitle => 'No household yet';

  @override
  String get emptyHouseholdBody =>
      'When you create or join a household, its members, money accounts, funds and categories live here.';

  @override
  String get emptyMoneyAccountsTitle => 'No money accounts yet';

  @override
  String get emptyMoneyAccountsBody =>
      'The household\'s cash, bank accounts, e-wallets and cards show up here.';

  @override
  String get emptyFundsTitle => 'No funds yet';

  @override
  String get emptyFundsBody =>
      'The household\'s shared funds and your private funds show up here.';

  @override
  String get emptyCategoriesTitle => 'No categories yet';

  @override
  String get emptyCategoriesBody =>
      'The household\'s income and expense categories show up here.';

  @override
  String get emptyHouseholdMembersTitle => 'No members yet';

  @override
  String get emptyHouseholdMembersBody =>
      'When you create or join a household, its members and their roles show up here.';

  @override
  String get emptySettingsTitle => 'No settings yet';

  @override
  String get emptySettingsBody =>
      'Language, text size, light or dark appearance and other settings live here.';

  @override
  String get authTagline => 'Your family\'s shared money book';

  @override
  String get authContinueWithGoogle => 'Continue with Google';

  @override
  String get authSignInWithEmail => 'Sign in with email';

  @override
  String get authCreateAccountWithEmail => 'Create an account with email';

  @override
  String get authEmailLabel => 'Email';

  @override
  String get authPasswordLabel => 'Password';

  @override
  String get authShowPassword => 'Show password';

  @override
  String get authHidePassword => 'Hide password';

  @override
  String get authForgotPasswordLink => 'Forgot password?';

  @override
  String get authSignIn => 'Sign in';

  @override
  String get authCreateAccount => 'Create account';

  @override
  String get authPasswordHelper => 'At least 8 characters';

  @override
  String get authPasswordTooShort =>
      'Your password needs at least 8 characters';

  @override
  String get authPasswordRequired => 'Enter your password';

  @override
  String get authEmailInvalid => 'This email is not valid';

  @override
  String get authWrongCredentials => 'Email or password is incorrect';

  @override
  String get authTooManyRequests => 'Try again in a few minutes';

  @override
  String get authEmailAlreadyInUse => 'This email already has an account';

  @override
  String get authForgotPasswordTitle => 'Forgot password';

  @override
  String get authSendResetLink => 'Send reset link';

  @override
  String get authResetLinkSent =>
      'If this email has an account, we have sent a reset link';

  @override
  String get authBackToSignIn => 'Back to sign-in';

  @override
  String get authNetworkRequired => 'You need a connection to sign in';

  @override
  String get authTryAgain => 'Try again';

  @override
  String get authUnknownError => 'Could not sign in. Please try again.';

  @override
  String get authWrongAccount => 'Sign in with the account you are using.';

  @override
  String get authSharedDevice => 'Shared computer';

  @override
  String get authSharedDeviceDescription =>
      'Nothing is saved on this computer; reloading or closing the page signs you out.';

  @override
  String get consentTitle => 'Consent to processing your personal data';

  @override
  String get consentSensitiveData =>
      'OurMoney processes your sensitive personal data: your transaction history (amounts, dates, notes, categories) and your account information (money accounts, balances, sign-in email).';

  @override
  String get consentPurposeHeading => 'What it is used for';

  @override
  String get consentPurposeBody =>
      'To record, sync and show your household\'s money book to you and the members you allow, on every device you sign in on.';

  @override
  String get consentStorageHeading => 'Where it is stored';

  @override
  String get consentStorageBody =>
      'Your data is stored on Google Firebase in Singapore, which means it is transferred outside Vietnam. Usage statistics and error reports, if you turn them on, are also stored outside Vietnam.';

  @override
  String get consentPolicyLink => 'Read the privacy policy';

  @override
  String get consentPolicyUnavailable =>
      'The privacy policy could not be opened. Please try again later.';

  @override
  String get consentOptionalHeading => 'Optional';

  @override
  String get consentAnalyticsTitle => 'Send anonymous usage statistics';

  @override
  String get consentAnalyticsBody =>
      'Helps us see which features are used. Never includes amounts, notes, or names of money accounts, categories or funds.';

  @override
  String get consentErrorReportsTitle => 'Send error reports';

  @override
  String get consentErrorReportsBody =>
      'When the app hits an error, sends the error type and where it happened in the code so we can fix it. Never includes your financial data.';

  @override
  String get consentCoreNote =>
      'By tapping “Agree and continue” you consent to OurMoney processing the data above to provide the service. This is required to use OurMoney.';

  @override
  String get consentVietnamesePrevails =>
      'If the Vietnamese and English versions differ, the Vietnamese version prevails.';

  @override
  String get consentAgree => 'Agree and continue';

  @override
  String get consentNetworkRequired =>
      'You need a connection to save your choices.';

  @override
  String get consentSaveFailed =>
      'Your choices could not be saved. Please try again.';

  @override
  String get settingsLanguageHeading => 'Language';

  @override
  String get languageVietnamese => 'Tiếng Việt';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsDisplayHeading => 'Display';

  @override
  String get settingsThemeLabel => 'Appearance';

  @override
  String get settingsThemeSystem => 'Use system setting';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsTextSizeLabel => 'Text size';

  @override
  String get settingsTextSizeSystem => 'Use system text size';

  @override
  String settingsTextSizeValue(int percent) {
    return '$percent%';
  }

  @override
  String get settingsPreviewLabel => 'Preview';

  @override
  String settingsPreviewSample(String amount, String date) {
    return 'Example: $amount on $date';
  }

  @override
  String get settingsSaveFailed =>
      'Your settings could not be saved. Please try again.';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get signOutAction => 'Sign out';

  @override
  String get signOutTitle => 'Sign out on this device?';

  @override
  String get signOutBody =>
      'Your data on this device will be removed. Everything stays on the server and comes back when you sign in.';

  @override
  String signOutPendingTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes are not synced yet',
      one: '1 change is not synced yet',
    );
    return '$_temp0';
  }

  @override
  String get signOutPendingBody =>
      'These changes are not on the server yet. Signing out now would lose them, so the app syncs them first, then signs you out.';

  @override
  String get signOutSyncThenSignOut => 'Sync, then sign out';

  @override
  String signOutSyncing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Syncing, $count changes left. You will be signed out when it is done.',
      one: 'Syncing, 1 change left. You will be signed out when it is done.',
    );
    return '$_temp0';
  }

  @override
  String get signOutInProgress => 'Signing out…';

  @override
  String get signOutFailed => 'Could not sign out. Please try again.';

  @override
  String get settingsAccountHeading => 'Account';

  @override
  String get settingsSignedInEmail => 'Sign-in email';

  @override
  String get accountMenuLabel => 'Account menu';

  @override
  String get commonClose => 'Close';

  @override
  String get homeScreenHintTitle => 'Add OurMoney to your Home Screen';

  @override
  String get homeScreenHintIntro =>
      'Open OurMoney like an app, right from your iPhone Home Screen.';

  @override
  String get homeScreenHintStepShare =>
      'Tap Safari\'s Share button (the square with an arrow pointing up). From iOS 26, it is in the \"•••\" menu.';

  @override
  String get homeScreenHintStepAdd =>
      'Choose \"Add to Home Screen\". If you do not see it, scroll down the list.';

  @override
  String get homeScreenHintStepConfirm =>
      'Tap \"Add\", then open OurMoney from the new icon.';

  @override
  String get homeScreenHintWhyHeading => 'Why add it';

  @override
  String get homeScreenHintWhyData =>
      'If you do not open OurMoney in Safari for 7 days, Safari may delete changes on this phone that are not synced yet. Opened from the Home Screen, it does not have this limit.';

  @override
  String get homeScreenHintWhyReminders =>
      'Reminders to record only work once OurMoney is on your Home Screen.';

  @override
  String get updateRequiredTitle => 'Update OurMoney';

  @override
  String get updateRequiredBody =>
      'This version of OurMoney is out of date and can no longer be used. Update to the new version to continue.';

  @override
  String updateRequiredVersions(String current, String minimum) {
    return 'This version: $current · Required: $minimum';
  }

  @override
  String get updateRequiredActionAndroid => 'Update on Google Play';

  @override
  String get updateRequiredActionWeb => 'Reload to update';

  @override
  String get updateRequiredWebTabsHint =>
      'If OurMoney is open in another tab or window, close it, then reload.';

  @override
  String get updateRequiredOpenFailed =>
      'Could not open Google Play. Open Google Play and search for OurMoney.';

  @override
  String get createHouseholdTitle => 'Create a household';

  @override
  String get createHouseholdIntro =>
      'A household is your family\'s shared money book. You will be its owner and can invite members later.';

  @override
  String get createHouseholdNameLabel => 'Household name';

  @override
  String get createHouseholdNameHelper => 'For example: Minh\'s home';

  @override
  String get createHouseholdNameEmpty => 'Enter a household name';

  @override
  String createHouseholdNameTooLong(int max) {
    return 'A household name can have at most $max characters';
  }

  @override
  String get createHouseholdPeriodLabel => 'Period starts on';

  @override
  String get createHouseholdPeriodHelper =>
      'Each period lasts a month from this day, for example your payday.';

  @override
  String createHouseholdPeriodDay(int day) {
    return 'Day $day';
  }

  @override
  String get createHouseholdCurrencyLabel => 'Main currency';

  @override
  String get currencyNameVnd => 'Vietnamese dong (₫)';

  @override
  String get currencyNameUsd => 'US dollar (US\$)';

  @override
  String get currencyNameEur => 'Euro (€)';

  @override
  String get createHouseholdSubmit => 'Create household';

  @override
  String get createHouseholdNetworkRequired =>
      'You need a connection to create a household';

  @override
  String get createHouseholdFailed =>
      'Could not create the household. Please try again.';

  @override
  String get createHouseholdHaveInvite => 'I have an invite code';

  @override
  String get joinTitle => 'Join a household with an invite';

  @override
  String get joinIntro =>
      'Enter the invite code the owner sent you, or open the invite link.';

  @override
  String get joinCodeHelper => 'You can paste the whole invite link';

  @override
  String get joinContinue => 'Continue';

  @override
  String get joinCodeWrong => 'The code is wrong or has expired';

  @override
  String get joinAskOwner => 'Ask the owner to send a new invite.';

  @override
  String get joinNetworkRequired =>
      'You need a connection to accept the invite';

  @override
  String get joinFailed => 'Could not accept the invite. Please try again.';

  @override
  String joinInvited(String household, String role) {
    return 'You are invited to the household \"$household\" as $role.';
  }

  @override
  String get joinAction => 'Join household';

  @override
  String get joinUseAnotherCode => 'Use another code';

  @override
  String joinAlreadyMember(String household) {
    return 'You are already in the household \"$household\".';
  }

  @override
  String get joinOpenHousehold => 'Open household';

  @override
  String get joinCreateHousehold => 'Create a new household';

  @override
  String get roleOwner => 'Owner';

  @override
  String get roleEditor => 'Recorder';

  @override
  String get roleViewer => 'Viewer';

  @override
  String householdSwitcherLabel(String name) {
    return 'Household: $name';
  }

  @override
  String get householdSwitcherHint => 'Switch household';

  @override
  String get householdSwitcherTitle => 'Choose a household';

  @override
  String get householdSwitcherCreate => 'Create a new household';

  @override
  String get householdSwitcherJoin => 'Join with a code';

  @override
  String roleChipLabel(String role) {
    return 'Your role: $role';
  }

  @override
  String get homePeriodHeading => 'This Period';

  @override
  String homePeriodRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String homePeriodDay(int day, int count) {
    return 'Day $day of $count';
  }

  @override
  String get homePeriodRemaining => 'Remaining this Period';

  @override
  String get homePeriodIncome => 'Income';

  @override
  String get homePeriodExpense => 'Expense';

  @override
  String get homePeriodScopeTransfers =>
      'Excludes internal transfers, except transfers counted as expense';

  @override
  String get homePeriodScopePrivateFunds => 'Excludes others\' Private funds';

  @override
  String get scopeNoteLine => 'Excludes transfers, others\' private funds';

  @override
  String get scopeNoteLinePrivateFunds => 'Excludes others\' private funds';

  @override
  String get scopeNoteInfoLabel => 'Explain these figures';

  @override
  String get scopeNoteSheetTitle => 'What these figures include';

  @override
  String get scopeNoteFees => 'Transfer fees count as expense.';

  @override
  String get scopeNoteAdjustmentsExcluded =>
      'Adjustment transactions are left out.';

  @override
  String scopeNoteSentence(String transfers, String privateFunds) {
    return '$transfers. $privateFunds.';
  }

  @override
  String summaryStripSpokenPeriod(
    String income,
    String expense,
    String remaining,
  ) {
    return 'Income this period $income, expense this period $expense, remaining $remaining';
  }

  @override
  String summaryStripSpoken(String income, String expense, String remaining) {
    return 'Income $income, expense $expense, remaining $remaining';
  }

  @override
  String summaryStripResultsSpoken(
    int count,
    String income,
    String expense,
    String remaining,
  ) {
    return 'Totals of the results, $count matching transactions. Income $income, expense $expense, remaining $remaining';
  }

  @override
  String homePeriodEyebrow(String range, int day, int count) {
    return 'This Period · $range · Day $day of $count';
  }

  @override
  String get homeBalancesHeading => 'Balances';

  @override
  String get homeCreateMoneyAccount => 'Create a money account';

  @override
  String get homeNoMoneyAccountsOwnerBody =>
      'Add the household\'s cash, bank accounts, e-wallets or cards to start recording.';

  @override
  String get homeNoMoneyAccountsOthersBody =>
      'The owner has not created a money account yet.';

  @override
  String get membersHeading => 'Members';

  @override
  String membersYou(String name) {
    return '$name (You)';
  }

  @override
  String get membersUnnamed => 'Unnamed member';

  @override
  String get membersLoadFailed => 'Could not load the members.';

  @override
  String get inviteCreateAction => 'Create invite';

  @override
  String get inviteRoleTitle => 'Invite with which role?';

  @override
  String get inviteRoleEditorDescription =>
      'Sees the book and records transactions';

  @override
  String get inviteRoleViewerDescription => 'Only sees the book';

  @override
  String get inviteCreating => 'Creating the invite…';

  @override
  String get inviteNetworkRequired =>
      'You need a connection to create an invite';

  @override
  String inviteCreatedTitle(String role) {
    return 'Invite for a $role';
  }

  @override
  String get inviteLinkLabel => 'Link';

  @override
  String get inviteCodeLabel => 'Invite code';

  @override
  String inviteSingleUse(int days) {
    return 'Works once, expires in $days days.';
  }

  @override
  String get inviteShareAction => 'Share';

  @override
  String get inviteCopyAction => 'Copy';

  @override
  String get inviteDoneAction => 'Done';

  @override
  String get inviteShareFailed =>
      'Could not open the share sheet. Tap \"Copy\", then paste it into the app you want to send it with.';

  @override
  String get inviteCopied => 'Invite copied';

  @override
  String inviteShareMessage(
    String household,
    String role,
    String link,
    String code,
    int days,
  ) {
    return 'Join the household \"$household\" on OurMoney as a $role.\nOpen the link: $link\nOr enter the code: $code\nThe invite works once and expires in $days days.';
  }

  @override
  String inviteShareMessageNoLink(
    String household,
    String role,
    String code,
    int days,
  ) {
    return 'Join the household \"$household\" on OurMoney as a $role.\nEnter the code: $code\nThe invite works once and expires in $days days.';
  }

  @override
  String get pendingInvitesHeading => 'Pending invites';

  @override
  String get pendingInvitesLoadFailed => 'Could not load the pending invites.';

  @override
  String get membersAndInvitesTitle => 'Members & invites';

  @override
  String get pendingInvitesEmpty => 'No pending invites.';

  @override
  String inviteRemainingDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
    );
    return '$_temp0';
  }

  @override
  String inviteRemainingHours(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours hours left',
      one: '1 hour left',
    );
    return '$_temp0';
  }

  @override
  String get inviteRevokeAction => 'Revoke';

  @override
  String get inviteRevokeTitle => 'Revoke this invite?';

  @override
  String get inviteRevokeBody =>
      'Its link and code will stop working. Anyone who has not joined yet will need a new invite.';

  @override
  String get inviteRevoked => 'Invite revoked';

  @override
  String get inviteRevokeQueued =>
      'The invite will be revoked once you are online';

  @override
  String get memberDetailTitle => 'Member details';

  @override
  String get memberDetailRoleHeading => 'Role';

  @override
  String get memberDetailGone => 'This member is no longer in the household.';

  @override
  String changeRoleTitle(String role) {
    return 'Change the role to $role?';
  }

  @override
  String changeRoleToViewerBody(String name) {
    return '$name will only see the book and can no longer record or edit transactions.';
  }

  @override
  String changeRoleToEditorBody(String name) {
    return '$name will see the book and can record transactions.';
  }

  @override
  String get changeRoleAction => 'Change role';

  @override
  String roleChanged(String role) {
    return 'Role changed to $role';
  }

  @override
  String get changeRoleNetworkRequired =>
      'You need a connection to change the role';

  @override
  String get transferOwnershipAction => 'Transfer ownership';

  @override
  String transferOwnershipTitle(String name) {
    return 'Make $name the owner?';
  }

  @override
  String transferOwnershipBody(String name, String role) {
    return '$name will become the owner. You will become a $role and no longer manage the members, the invites or the household settings. Only the owner can give this right back to you.';
  }

  @override
  String get transferOwnershipConfirm => 'Transfer';

  @override
  String get transferOwnershipNetworkRequired =>
      'You need a connection to transfer ownership';

  @override
  String yourRoleChanged(String role) {
    return 'Your role is now $role';
  }

  @override
  String get writeAccessLost =>
      'You can no longer write — this cannot be saved';

  @override
  String get memberRemoveAction => 'Remove from household';

  @override
  String memberRemoveTitle(String name) {
    return 'Remove $name from the household?';
  }

  @override
  String memberRemoveBody(String name) {
    return '$name will no longer see or write the household\'s book. The transactions they recorded stay, with their name. Their Private funds in this household are deleted for good, and nobody can restore them.';
  }

  @override
  String memberRemoved(String name) {
    return '$name was removed from the household';
  }

  @override
  String get memberRemoveNetworkRequired =>
      'You need a connection to remove a member';

  @override
  String get leaveHouseholdAction => 'Leave household';

  @override
  String leaveHouseholdTitle(String household) {
    return 'Leave $household?';
  }

  @override
  String get leaveHouseholdBody =>
      'You will no longer see or write this household\'s book. The transactions you recorded stay. Your Private funds in this household are deleted for good: nobody can see or restore them, not even you. To keep them, export to a file before you leave.';

  @override
  String get leaveHouseholdNetworkRequired =>
      'You need a connection to leave the household';

  @override
  String get leaveOwnerTitle => 'Choose a new owner';

  @override
  String get leaveOwnerBody =>
      'You are the owner: hand ownership to another member first, then you can leave the household.';

  @override
  String householdExitTitle(String household) {
    return 'You are no longer in $household';
  }

  @override
  String get householdExitTitleUnnamed => 'You are no longer in a household';

  @override
  String get householdExitBody =>
      'The owner removed you from this household, or you left it on another device. This household\'s data will be removed from this device.';

  @override
  String get householdExitConfirm => 'OK';

  @override
  String get householdExitCleaning =>
      'Removing the household\'s data from this device…';

  @override
  String get offlineBanner => 'Offline · will sync when you\'re back online';

  @override
  String get onlineAgainAnnouncement => 'Back online';

  @override
  String homePendingSyncCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions waiting to sync',
      one: '1 transaction waiting to sync',
    );
    return '$_temp0';
  }

  @override
  String signOutWaitingForNetwork(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Waiting for a connection to sync $count changes. You will be signed out when it is done.',
      one: 'Waiting for a connection to sync 1 change. You will be signed out when it is done.',
    );
    return '$_temp0';
  }

  @override
  String leaveHouseholdPendingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count changes in this household have not synced yet. If you leave now, they are discarded.',
      one: '1 change in this household has not synced yet. If you leave now, it is discarded.',
    );
    return '$_temp0';
  }

  @override
  String get leaveHouseholdDiscardAndLeave => 'Discard changes and leave';

  @override
  String householdExitPendingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count changes in this household did not sync and can no longer reach the server.',
      one: '1 change in this household did not sync and can no longer reach the server.',
    );
    return '$_temp0';
  }

  @override
  String householdExitDiscard(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Discard $count changes',
      one: 'Discard 1 change',
    );
    return '$_temp0';
  }

  @override
  String staleSyncWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count transactions have not synced for over a day. Open OurMoney when you\'re online to sync them.',
      one: '1 transaction has not synced for over a day. Open OurMoney when you\'re online to sync it.',
    );
    return '$_temp0';
  }

  @override
  String get staleSyncWarningInTab =>
      'Safari may delete the data if the app is not opened for 7 days.';

  @override
  String get staleSyncAddToHomeScreen => 'Add to Home Screen';

  @override
  String get commonSave => 'Save';

  @override
  String get commonDelete => 'Delete';

  @override
  String get accountTypeCash => 'Cash';

  @override
  String get accountTypeBank => 'Bank account';

  @override
  String get accountTypeDebitCard => 'Debit card';

  @override
  String get accountTypeEWallet => 'E-wallet';

  @override
  String get accountTypeFund => 'Shared fund';

  @override
  String get accountGroupDefaultCash => 'Cash';

  @override
  String get accountGroupDefaultBank => 'Bank';

  @override
  String get accountGroupDefaultDebitCard => 'Debit card';

  @override
  String get accountGroupDefaultEWallet => 'E-wallet';

  @override
  String get accountGroupDefaultFund => 'Funds';

  @override
  String get moneyAccountsTotal => 'Total';

  @override
  String get accountSectionUngrouped => 'No group';

  @override
  String accountSectionHidden(int count) {
    return 'Hidden ($count)';
  }

  @override
  String get accountSectionExpanded => 'expanded';

  @override
  String get accountSectionCollapsed => 'collapsed';

  @override
  String get accountSectionEmpty => 'This group has no money account yet.';

  @override
  String get accountTagNotInTotal => 'Not in total';

  @override
  String accountDebitCardLine(String account) {
    return 'Debit card · Draws on $account';
  }

  @override
  String get moneyAccountsActions => 'More actions';

  @override
  String get accountGroupCreate => 'New group';

  @override
  String get accountGroupRename => 'Rename group';

  @override
  String get accountGroupDelete => 'Delete group';

  @override
  String accountGroupActions(String group) {
    return 'Actions for group $group';
  }

  @override
  String get accountGroupNameLabel => 'Group name';

  @override
  String get accountGroupNameEmpty => 'Enter a group name.';

  @override
  String accountGroupNameTooLong(int max) {
    return 'A group name has at most $max characters.';
  }

  @override
  String accountGroupDeleteTitle(String group) {
    return 'Delete group $group?';
  }

  @override
  String get accountGroupDeleteBody =>
      'The group has no money account left, so it can be deleted.';

  @override
  String get moneyAccountsReorder => 'Reorder';

  @override
  String get moneyAccountsReorderDone => 'Done';

  @override
  String get reorderMoveUp => 'Up';

  @override
  String get reorderMoveDown => 'Down';

  @override
  String reorderMoveUpLabel(String item) {
    return 'Move $item up';
  }

  @override
  String reorderMoveDownLabel(String item) {
    return 'Move $item down';
  }

  @override
  String reorderDragHandle(String item) {
    return 'Drag to move $item';
  }

  @override
  String get accountMoveToGroup => 'Move to group…';

  @override
  String accountMoveToGroupTitle(String account) {
    return 'Move $account to group';
  }

  @override
  String get accountUnhide => 'Unhide';

  @override
  String accountUnhideLabel(String account) {
    return 'Unhide $account';
  }

  @override
  String get accountFormEditTitle => 'Edit money account';

  @override
  String get accountFormTypeLabel => 'Type';

  @override
  String get accountFormTypeFixed =>
      'The type cannot change once the account exists.';

  @override
  String get accountFormNameLabel => 'Name';

  @override
  String get accountFormNameEmpty => 'Enter a name for the money account.';

  @override
  String accountFormNameTooLong(int max) {
    return 'A name has at most $max characters.';
  }

  @override
  String get accountFormCurrencyLabel => 'Currency';

  @override
  String get accountFormCurrencyMain => 'The household\'s main currency.';

  @override
  String get accountFormCurrencyLinked => 'Same as the linked account.';

  @override
  String get accountFormCurrencyFixed =>
      'The currency cannot change once the account exists.';

  @override
  String get accountFormInitialBalanceLabel => 'Opening balance';

  @override
  String get accountFormInitialBalanceHelper =>
      'Empty means 0. A negative amount is allowed.';

  @override
  String get accountFormAmountInvalid => 'This is not an amount.';

  @override
  String get accountFormAmountTooManyDigits =>
      'Too many digits after the decimal mark.';

  @override
  String get accountFormAmountTooLarge => 'The amount is too large.';

  @override
  String get accountFormGroupLabel => 'Group';

  @override
  String accountFormNewGroup(String group) {
    return 'New group: $group';
  }

  @override
  String get accountFormIncludeInTotal => 'Count in total';

  @override
  String get accountFormIncludeInTotalHelper =>
      'When off, the balance is left out of the totals. Its transactions still show.';

  @override
  String get accountFormTransferAsExpense => 'Count transfers as expense';

  @override
  String get accountFormTransferAsExpenseHelper =>
      'Money transferred into this account counts as an expense, like an insurance payment. Transfers out do not count as income.';

  @override
  String get accountTransferAsExpenseConfirmTitle =>
      'Count transfers as expense';

  @override
  String get accountTransferAsExpenseConfirmBody =>
      'This applies to past transfers too; reports will be recalculated.';

  @override
  String get accountTransferAsExpenseConfirmAction => 'Apply';

  @override
  String get accountFormHidden => 'Hide';

  @override
  String get accountFormHiddenHelper =>
      'Left out of the pickers for new transactions. Past transactions and the balance stay.';

  @override
  String get accountFormLinkedLabel => 'Linked account';

  @override
  String get accountFormLinkedHelper =>
      'Spending with the card is taken from this account.';

  @override
  String get accountFormLinkedEmpty => 'Choose the linked account.';

  @override
  String get accountFormNoBankAccount =>
      'The household has no bank account yet. Create a bank account first, then link the debit card to it.';

  @override
  String get discardChangesTitle => 'Discard changes?';

  @override
  String get discardChangesBody => 'What you typed will not be saved.';

  @override
  String get discardChangesDiscard => 'Discard';

  @override
  String get discardChangesKeepEditing => 'Keep editing';

  @override
  String get accountTypeChoiceFund => 'Fund';

  @override
  String get fundCreate => 'Create a fund';

  @override
  String get fundFormEditTitle => 'Edit fund';

  @override
  String get fundFormScopeLabel => 'Scope';

  @override
  String get fundFormScopeShared => 'Shared';

  @override
  String get fundFormScopeHelper =>
      'Every member sees a shared fund, its balance and its transactions.';

  @override
  String get fundFormArchive => 'Archive';

  @override
  String get fundFormArchiveHelper =>
      'No new transaction can go into, out of or within this fund. Past transactions and the balance stay.';

  @override
  String fundsArchivedSection(int count) {
    return 'Archived ($count)';
  }

  @override
  String get fundUnarchive => 'Unarchive';

  @override
  String fundUnarchiveLabel(String fund) {
    return 'Unarchive $fund';
  }

  @override
  String get fundsAllArchived => 'Every fund is archived.';

  @override
  String get emptyFundsOwnerBody =>
      'Create a shared fund such as \"Household spending\" so everyone sees each fund\'s balance and can spend straight from it.';

  @override
  String get emptyFundsOthersBody =>
      'The owner has not created a shared fund yet.';

  @override
  String get navHouseholdSettings => 'Household settings';

  @override
  String get emptyHouseholdSettingsTitle => 'Household settings';

  @override
  String get emptyHouseholdSettingsBody =>
      'The household\'s shared settings will show here.';

  @override
  String get householdSettingsSubcategories => 'Subcategories';

  @override
  String get householdSettingsSubcategoriesHelper =>
      'When off, only top-level categories can be picked when recording a transaction. Past transactions keep their subcategories.';

  @override
  String get householdSettingsPeriodStart => 'Period starts on';

  @override
  String get householdSettingsWeekStart => 'Week starts on';

  @override
  String get householdSettingsPeriodStartTitle => 'Choose the period start day';

  @override
  String get householdSettingsWeekStartTitle =>
      'Choose the first day of the week';

  @override
  String get householdSettingsPeriodConfirmTitle =>
      'Change the period start day?';

  @override
  String householdSettingsPeriodConfirmBody(int day) {
    return 'Each period will start on day $day. Reports will be worked out again, the current period too. No transaction is changed. You can change it back at any time.';
  }

  @override
  String get householdSettingsWeekConfirmTitle =>
      'Change the first day of the week?';

  @override
  String householdSettingsWeekConfirmBody(String weekday) {
    return 'Each week will start on $weekday. Reports will be worked out again. No transaction is changed. You can change it back at any time.';
  }

  @override
  String get householdSettingsChange => 'Change';

  @override
  String get settingOn => 'On';

  @override
  String get settingOff => 'Off';

  @override
  String get categoryKindExpense => 'Expense';

  @override
  String get categoryKindIncome => 'Income';

  @override
  String get categoriesSubcategoriesOff =>
      'Subcategories are off in Household settings: when recording, only top-level categories can be picked.';

  @override
  String get categoryCreate => 'Create category';

  @override
  String get categoryAddChild => 'Add subcategory';

  @override
  String get emptyCategoriesExpenseTitle => 'No expense categories yet';

  @override
  String get emptyCategoriesIncomeTitle => 'No income categories yet';

  @override
  String get emptyCategoriesExpenseOwnerBody =>
      'Create categories to sort your expenses.';

  @override
  String get emptyCategoriesIncomeOwnerBody =>
      'Create categories to sort your income.';

  @override
  String get emptyCategoriesOthersBody =>
      'The owner has not created any category yet.';

  @override
  String get categoriesAllHiddenExpense => 'Every expense category is hidden.';

  @override
  String get categoriesAllHiddenIncome => 'Every income category is hidden.';

  @override
  String get categoryFormEditTitle => 'Edit category';

  @override
  String get categoryFormNameEmpty => 'Enter a category name.';

  @override
  String get categoryFormParentLabel => 'Parent category';

  @override
  String get categoryFormNoParent => 'None (top level)';

  @override
  String get categoryFormHasChildren =>
      'This category has subcategories, so it stays at the top level.';

  @override
  String get categoryFormHiddenHelper =>
      'Cannot be picked for new transactions. Past transactions keep its name and still count in reports.';

  @override
  String categoryAddChildLabel(String category) {
    return 'Add a subcategory to $category';
  }

  @override
  String categoryUnhideLabel(String category) {
    return 'Unhide $category';
  }

  @override
  String get amountInputLabel => 'Amount';

  @override
  String get amountToneIncome => 'income';

  @override
  String get amountToneExpense => 'expense';

  @override
  String get amountToneTransfer => 'transfer';

  @override
  String amountSpokenIncome(String amount) {
    return 'Income $amount';
  }

  @override
  String amountSpokenIncomeReversal(String amount) {
    return 'Income reversal $amount';
  }

  @override
  String amountSpokenExpense(String amount) {
    return 'Expense $amount';
  }

  @override
  String amountSpokenRefund(String amount) {
    return 'Refund $amount';
  }

  @override
  String amountSpokenTransfer(String amount) {
    return 'Transfer $amount';
  }

  @override
  String amountSpokenNegative(String amount) {
    return 'minus $amount';
  }

  @override
  String moneySpokenVnd(String number) {
    return '$number dong';
  }

  @override
  String moneySpokenUsd(String number) {
    return '$number US dollars';
  }

  @override
  String moneySpokenEur(String number) {
    return '$number euros';
  }

  @override
  String moneySpokenOther(String number, String currency) {
    return '$number $currency';
  }

  @override
  String get amountResultRounded => '(rounded)';

  @override
  String amountResultSpoken(String amount) {
    return 'equals $amount';
  }

  @override
  String get amountRoundedSpoken => 'rounded';

  @override
  String get amountErrorEmpty => 'Enter an amount';

  @override
  String amountErrorIncomplete(String operator) {
    return 'Incomplete — remove the trailing $operator or keep typing';
  }

  @override
  String amountErrorStartsWith(String operator) {
    return 'Can\'t start with $operator';
  }

  @override
  String get amountErrorDivideByZero => 'Can\'t divide by 0';

  @override
  String get amountErrorZero => 'Amount can\'t be 0';

  @override
  String get amountErrorTooLarge => 'Amount too large';

  @override
  String amountErrorTooManyDecimals(String currency, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$currency allows $count decimal places',
      one: '$currency allows 1 decimal place',
      zero: '$currency has no decimal places',
    );
    return '$_temp0';
  }

  @override
  String get amountErrorInvalid => 'Not a valid amount';

  @override
  String get amountClearAll => 'Clear all';

  @override
  String get keypadLabel => 'Numeric keypad';

  @override
  String get keypadPlus => 'plus';

  @override
  String get keypadMinus => 'minus';

  @override
  String get keypadTimes => 'times';

  @override
  String get keypadDivide => 'divide';

  @override
  String get keypadTripleZero => 'triple zero';

  @override
  String get keypadDelete => 'delete';

  @override
  String get keypadDecimal => 'point';

  @override
  String get keypadDeleteLongPressHint => 'clear all';

  @override
  String get recordFormTitle => 'New transaction';

  @override
  String get recordCategoryLabel => 'Category';

  @override
  String get recordAccountLabel => 'Money account';

  @override
  String get recordDateLabel => 'Date and time';

  @override
  String get recordNoteLabel => 'Note';

  @override
  String recordNoteSuggestionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count suggestions',
      one: '1 suggestion',
    );
    return '$_temp0';
  }

  @override
  String get recordPickCategory => 'Choose a category';

  @override
  String get recordPickAccount => 'Choose a money account';

  @override
  String recordFieldSemantics(String label, String value) {
    return '$label, $value';
  }

  @override
  String get recordKeypadDone => 'Done';

  @override
  String get recordCategorySearch => 'Search categories';

  @override
  String get recordCategorySearchEmpty => 'No category matches.';

  @override
  String get recordHideKeypad => 'Hide keypad';

  @override
  String recordSaveAmount(String amount) {
    return 'Save · $amount';
  }

  @override
  String recordSaveSpoken(String amount) {
    return 'Save $amount';
  }

  @override
  String recordSaved(String kind, String amount) {
    return 'Saved: $kind $amount';
  }

  @override
  String recordSavedSpoken(String amount) {
    return 'Saved: $amount';
  }

  @override
  String get recordSavedOffline =>
      'Saved on this device. It will sync when you\'re online.';

  @override
  String recordSavedOfflineSpoken(String amount) {
    return 'Saved $amount on this device, waiting to sync';
  }

  @override
  String get recordDiscardTitle => 'Discard this transaction?';

  @override
  String get recordDraftRestored => 'Unsaved draft restored';

  @override
  String recordDateToday(String time) {
    return 'Today, $time';
  }

  @override
  String recordDateYesterday(String time) {
    return 'Yesterday, $time';
  }

  @override
  String recordDateTomorrow(String time) {
    return 'Tomorrow, $time';
  }

  @override
  String recordDateOther(String day, String time) {
    return '$day, $time';
  }

  @override
  String get recordPreviousDay => 'Previous day';

  @override
  String get recordNextDay => 'Next day';

  @override
  String get recordTags => 'Tags';

  @override
  String recordTagsCount(int count) {
    return 'Tags · $count';
  }

  @override
  String get recordTagInputLabel => 'New tag';

  @override
  String get recordTagAdd => 'Add';

  @override
  String get recordTagsDone => 'Done';

  @override
  String get recordTagsUsed => 'Tags used before';

  @override
  String recordTagRemove(String tag) {
    return 'Remove tag $tag';
  }

  @override
  String recordCategoryOnly(String category) {
    return 'Only $category';
  }

  @override
  String recordCategoryBack(String category) {
    return 'Back, $category';
  }

  @override
  String get recordNoCategoriesExpense => 'No expense categories in use';

  @override
  String get recordNoCategoriesIncome => 'No income categories in use';

  @override
  String get recordNoCategoriesOwnerBody =>
      'Create a category or show a hidden one to record.';

  @override
  String get recordNoCategoriesOthersBody =>
      'Ask the owner to show a category again.';

  @override
  String get recordOpenCategories => 'Open categories';

  @override
  String get recordNoAccountsOthersBody =>
      'The owner hasn\'t created a money account yet. Ask them to create one to start recording.';

  @override
  String get homeQuickRecordHeading => 'Quick add';

  @override
  String get quickRecordExpense => 'Add expense';

  @override
  String get quickRecordIncome => 'Income';

  @override
  String get quickEntryExpenseShort => 'Expense';

  @override
  String get quickEntryTransferShort => 'Transfer';

  @override
  String get quickRecordExpenseSemantics => 'Add expense';

  @override
  String get quickRecordIncomeSemantics => 'Add income';

  @override
  String get quickRecordTransferSemantics => 'Add transfer';

  @override
  String get sidebarRecordTransaction => 'Record transaction';

  @override
  String get bookNewTransaction => 'New transaction';

  @override
  String get recordKindTransfer => 'Transfer';

  @override
  String get recordFromLabel => 'From';

  @override
  String get recordToLabel => 'To';

  @override
  String get recordPickFrom => 'Choose the source';

  @override
  String get recordPickTo => 'Choose the destination';

  @override
  String get recordSwap => 'Swap source and destination';

  @override
  String get recordSwapKeepsZone =>
      'While editing, the private fund side stays, so it can\'t be swapped';

  @override
  String get recordSwapMemberFund =>
      'The destination is another member\'s private fund, so it can\'t be swapped';

  @override
  String get recordToMemberFundLocked =>
      'The destination is another member\'s private fund and can\'t be changed while editing';

  @override
  String get recordMemberFundsSection => 'Other members\' private funds';

  @override
  String get recordMemberFundSubtitle => 'Fund name and balance hidden';

  @override
  String recordMemberFundSpoken(String name) {
    return '$name\'s private fund, the money goes to $name\'s default receiving fund';
  }

  @override
  String get recordToIsFrom => 'Already the source';

  @override
  String get recordToNeedsAnother => 'A transfer needs another money account';

  @override
  String get recordFeeLabel => 'Fee';

  @override
  String get recordFeeNone => 'No fee';

  @override
  String recordFeeSummary(String amount, String category) {
    return 'Fee $amount · $category';
  }

  @override
  String recordFeeSummaryAmount(String amount) {
    return 'Fee $amount';
  }

  @override
  String get recordFeeAmountLabel => 'Fee amount';

  @override
  String get recordFeeCategoryLabel => 'Fee category';

  @override
  String get recordPickFeeCategory => 'Choose a fee category';

  @override
  String recordFeeCaption(String account) {
    return 'Recorded as an expense of $account';
  }

  @override
  String get recordFeeCaptionNoSource => 'Recorded as an expense of the source';

  @override
  String get recordFeeNegative => 'The fee can\'t be negative';

  @override
  String get recordTransferAmountPositive =>
      'A transfer amount must be more than 0';

  @override
  String get recordTransferSameCurrency =>
      'The source and the destination need the same currency';

  @override
  String get recordTransferZonePair =>
      'To move it into your private funds, choose your private funds for both the source and the destination';

  @override
  String get homeRecentHeading => 'Recent transactions';

  @override
  String get homeSeeMoneyAccounts => 'See money accounts';

  @override
  String get homeRecentSeeAll => 'See all in Book';

  @override
  String get homeRecentEmpty => 'No transactions yet.';

  @override
  String bookWeekday(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      '1': 'Monday',
      '2': 'Tuesday',
      '3': 'Wednesday',
      '4': 'Thursday',
      '5': 'Friday',
      '6': 'Saturday',
      '7': 'Sunday',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String bookDayHeading(String weekday, String day) {
    return '$weekday, $day';
  }

  @override
  String bookDayToday(String day) {
    return '$day · Today';
  }

  @override
  String bookDayTotalsSpoken(String income, String expense) {
    return 'Income $income, expense $expense';
  }

  @override
  String get bookDayTodayLabel => 'Today';

  @override
  String bookDaySpokenToday(String day) {
    return '$day, today';
  }

  @override
  String bookDayRecordAction(String date) {
    return 'Record a transaction on $date';
  }

  @override
  String get bookTransferTag => 'Internal transfer';

  @override
  String get bookTransferAsExpenseTag => 'Counted as expense';

  @override
  String get bookTransferAsExpenseSpoken => 'counted as expense';

  @override
  String get bookRefundTag => 'Refund';

  @override
  String get bookIncomeReversalTag => 'Income reversal';

  @override
  String get bookAdjustmentTag => 'Adjustment';

  @override
  String get bookPendingSync => 'Pending sync';

  @override
  String bookRowFee(String amount) {
    return 'Fee $amount';
  }

  @override
  String bookTransferSides(String from, String to) {
    return '$from → $to';
  }

  @override
  String bookTransferSidesSpoken(String from, String to) {
    return '$from to $to';
  }

  @override
  String bookFeeSpoken(String amount) {
    return 'fee $amount';
  }

  @override
  String get bookRefundSpoken => 'refund';

  @override
  String get bookIncomeReversalSpoken => 'income reversal';

  @override
  String get bookAdjustmentSpoken => 'adjustment';

  @override
  String get bookPendingSpoken => 'pending sync';

  @override
  String get bookFormerMember => 'Former member';

  @override
  String get bookOthersPrivateFund => 'Another member\'s private fund';

  @override
  String bookPrivateFundOf(String name) {
    return '$name\'s private fund';
  }

  @override
  String bookPrivateFundOfSpoken(String name) {
    return '$name\'s private fund, fund name and balance hidden';
  }

  @override
  String get bookMissingAccount => 'Money account no longer exists';

  @override
  String get bookMissingCategory => 'Category no longer exists';

  @override
  String get bookLoading => 'Loading the book';

  @override
  String get bookEmptyPeriodTitle => 'No transactions in this period';

  @override
  String get bookEmptyPeriodBody =>
      'Transactions of the period show here, by day.';

  @override
  String get bookRecordTransaction => 'Record a transaction';

  @override
  String get bookKindExpense => 'Expense';

  @override
  String get bookKindIncome => 'Income';

  @override
  String bookTableCaption(String range) {
    return 'Transactions · $range · newest first';
  }

  @override
  String get bookColumnDate => 'Date';

  @override
  String get bookColumnAmount => 'Amount';

  @override
  String get bookNoCategory => 'No category';

  @override
  String get transactionDetailTitle => 'Transaction details';

  @override
  String get transactionDetailInfoTitle => 'Details';

  @override
  String get transactionDetailKind => 'Type';

  @override
  String get transactionDetailCreatedBy => 'Created by';

  @override
  String transactionDetailBy(String name, String moment) {
    return '$name · $moment';
  }

  @override
  String get transactionDetailNoNote => 'No note';

  @override
  String get transactionDetailNoTags => 'No tags';

  @override
  String transactionDetailFee(String amount, String category) {
    return '$amount · $category';
  }

  @override
  String get transactionDetailEdit => 'Edit transaction';

  @override
  String get transactionDetailCopy => 'Copy transaction';

  @override
  String get transactionCopyKeepDate => 'Keep original date';

  @override
  String get transactionCopyToday => 'Use today';

  @override
  String get recordCopyTitle => 'Copy transaction';

  @override
  String get transactionDetailDelete => 'Delete transaction';

  @override
  String transactionDetailPrivateFundReason(String name) {
    return 'This transaction has $name\'s private fund — only $name or the person who recorded it can change it';
  }

  @override
  String get transactionDetailPinPending =>
      'This transfer is going into your private funds and waits to be put in your default receiving fund — you can change it once that is done';

  @override
  String get transactionDetailRepin => 'Change private fund';

  @override
  String get transactionDetailGone =>
      'This transaction is no longer in the book';

  @override
  String get transactionDetailGoneBody =>
      'The transaction was deleted on this or another device, or is not in this household.';

  @override
  String get recordEditTitle => 'Edit transaction';

  @override
  String get recordEditKindLocked => 'The type can\'t be changed when editing.';

  @override
  String get recordEditDiscardTitle => 'Discard changes?';

  @override
  String get transactionDeleted => 'This transaction was deleted';

  @override
  String transactionDeletedBody(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'It can be restored from the trash, $days days left.',
      one: 'It can be restored from the trash, 1 day left.',
    );
    return '$_temp0';
  }

  @override
  String get transactionOpenTrash => 'Open trash';

  @override
  String get transactionDeleteTitle => 'Delete this transaction?';

  @override
  String get transactionDeleteBody =>
      'The transaction goes to the trash and can be restored within 30 days.';

  @override
  String get transactionDeleteBodyWithFee =>
      'The transaction goes to the trash and can be restored within 30 days. Its fee is deleted too.';

  @override
  String get transactionDeletedSnackbar =>
      'Moved the transaction to the trash.';

  @override
  String get navTrash => 'Trash';

  @override
  String get trashIntro =>
      'Deleted transactions stay here for 30 days; until then they can be restored.';

  @override
  String trashDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left to restore',
      one: '1 day left to restore',
    );
    return '$_temp0';
  }

  @override
  String trashRowSpoken(String transaction, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$transaction, $days days left to restore',
      one: '$transaction, 1 day left to restore',
    );
    return '$_temp0';
  }

  @override
  String get trashRestore => 'Restore';

  @override
  String trashRestoreSpoken(String transaction) {
    return 'Restore $transaction';
  }

  @override
  String get trashRestored => 'Transaction restored.';

  @override
  String get trashEmptyTitle => 'The trash is empty';

  @override
  String get trashEmptyBody =>
      'Deleted transactions stay here for 30 days so you can restore one deleted by mistake.';

  @override
  String get editHistoryTitle => 'Edit history';

  @override
  String get editHistoryUpdate => 'Edited';

  @override
  String get editHistoryDelete => 'Deleted';

  @override
  String get editHistoryRestore => 'Restored';

  @override
  String get editHistoryRejected => 'Edit not kept';

  @override
  String get editHistoryMove => 'Moved';

  @override
  String get editHistoryCreate => 'Created';

  @override
  String editHistoryHeading(String action, String name, String moment) {
    return '$action · $name · $moment';
  }

  @override
  String editHistoryHeadingNoName(String action, String moment) {
    return '$action · $moment';
  }

  @override
  String editHistoryFeeEntry(String heading) {
    return 'Fee: $heading';
  }

  @override
  String editHistoryChange(String field, String before, String after) {
    return '$field: $before → $after';
  }

  @override
  String editHistoryValue(String field, String value) {
    return '$field: $value';
  }

  @override
  String get editHistoryEmptyValue => 'Empty';

  @override
  String get editHistoryAmount => 'Amount';

  @override
  String get editHistoryToAmount => 'Amount received';

  @override
  String get editHistoryNotKept => 'Not kept';

  @override
  String get syncLostEdit => 'Your edit was not kept — see Edit history';

  @override
  String get syncReasonLostPermissionTitle =>
      'You can no longer record in this household';

  @override
  String get syncReasonLostPermissionHint =>
      'Ask the owner to give the right back, then record it again.';

  @override
  String get syncReasonOldSchemaTitle => 'This version of the app is too old';

  @override
  String get syncReasonOldSchemaHint => 'Update the app, then record it again.';

  @override
  String get syncReasonDeletedTitle =>
      'The transaction was deleted on another device';

  @override
  String get syncReasonDeletedHint =>
      'Restore it from the trash if needed, then edit it again.';

  @override
  String get syncReasonClockSkewTitle => 'Check the time on this device';

  @override
  String get syncReasonClockSkewHint =>
      'The time on this device is more than 5 minutes ahead. Set it right; the change stays on this device and is sent again by itself.';

  @override
  String get syncReasonOlderEditTitle => 'Your edit was not kept';

  @override
  String get syncReasonOlderEditHint =>
      'There is a later edit. Your version is in the edit history.';

  @override
  String get syncReasonUnknownTitle => 'The server did not take this change';

  @override
  String get syncReasonUnknownHint =>
      'Copy it, then record it again if needed.';

  @override
  String get syncReasonPendingTitle => 'Finding out why';

  @override
  String get syncReasonPendingHint => 'The app checks once it is online.';

  @override
  String syncReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes to review',
      one: '1 change to review',
    );
    return '$_temp0';
  }

  @override
  String get syncReviewTitle => 'Changes to review';

  @override
  String get syncReviewOverwrittenHeading => 'Edits not kept';

  @override
  String get syncReviewRejectedHeading => 'Could not sync';

  @override
  String syncReviewEditedAt(String moment) {
    return 'Edited $moment';
  }

  @override
  String syncReviewTransaction(
    String kind,
    String amount,
    String title,
    String day,
  ) {
    return '$kind $amount · $title · $day';
  }

  @override
  String syncReviewOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'and $count other changes',
      one: 'and 1 other change',
    );
    return '$_temp0';
  }

  @override
  String get syncReviewCopy => 'Copy';

  @override
  String get syncReviewCopied => 'Copied';

  @override
  String get syncReviewOpenHistory => 'See edit history';

  @override
  String get syncReviewDrop => 'Discard';

  @override
  String get syncReviewDropTitle => 'Discard this change?';

  @override
  String get syncReviewDropBody =>
      'This change is only on this device. Once discarded, it cannot be brought back.';

  @override
  String get syncReviewEmptyTitle => 'Nothing to review';

  @override
  String get syncReviewEmptyBody =>
      'Changes that could not sync and edits that were not kept show here.';

  @override
  String get syncReviewOpen => 'See changes to review';

  @override
  String syncIssueRefusedOne(String reason) {
    return '1 change was refused: $reason';
  }

  @override
  String signOutRejectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count changes on this device that could not sync will be discarded when you sign out.',
      one: '1 change on this device that could not sync will be discarded when you sign out.',
    );
    return '$_temp0';
  }

  @override
  String householdExitRejectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes that could not sync will be discarded.',
      one: '1 change that could not sync will be discarded.',
    );
    return '$_temp0';
  }

  @override
  String get accountDetailViewDay => 'Day';

  @override
  String get accountDetailViewMonth => 'Month';

  @override
  String get accountDetailViewYear => 'Year';

  @override
  String get accountDetailViewSwitcher => 'View by';

  @override
  String get accountDetailCurrentBalance => 'Current balance';

  @override
  String get accountDetailInflow => 'Money in';

  @override
  String get accountDetailOutflow => 'Money out';

  @override
  String get accountDetailClosingBalance => 'Closing balance';

  @override
  String accountDetailDayClosing(String amount) {
    return 'End-of-day balance: $amount';
  }

  @override
  String accountDetailRowClosing(String amount) {
    return 'Closing balance: $amount';
  }

  @override
  String accountDetailRowSpoken(
    String label,
    String inflow,
    String outflow,
    String closing,
  ) {
    return '$label. Money in $inflow, money out $outflow, closing balance $closing';
  }

  @override
  String accountDetailRowSpokenNoBalance(
    String label,
    String inflow,
    String outflow,
  ) {
    return '$label. Money in $inflow, money out $outflow';
  }

  @override
  String accountDetailMonthLabel(String month, String year) {
    return 'Month $month/$year';
  }

  @override
  String accountDetailYearLabel(String year) {
    return 'Year $year';
  }

  @override
  String get accountDetailPreviousPeriod => 'Previous period';

  @override
  String get accountDetailNextPeriod => 'Next period';

  @override
  String get accountDetailPreviousYear => 'Previous year';

  @override
  String get accountDetailNextYear => 'Next year';

  @override
  String get accountDetailEmptyRange => 'No transactions in this range';

  @override
  String get accountDetailGoneTitle => 'This money account no longer exists';

  @override
  String get accountDetailGoneBody => 'It may have been deleted.';

  @override
  String get accountDetailEdit => 'Edit';

  @override
  String get accountTagHidden => 'Hidden';

  @override
  String get balanceAdjustmentTitle => 'Adjust balance';

  @override
  String balanceAdjustmentCurrent(String amount) {
    return 'Current balance: $amount';
  }

  @override
  String get balanceAdjustmentActualLabel => 'Actual balance';

  @override
  String balanceAdjustmentDifference(String amount) {
    return 'Difference: $amount';
  }

  @override
  String balanceAdjustmentDifferenceUpSpoken(String amount) {
    return 'Difference: up $amount';
  }

  @override
  String balanceAdjustmentDifferenceDownSpoken(String amount) {
    return 'Difference: down $amount';
  }

  @override
  String get balanceAdjustmentMatches =>
      'The balance already matches; there is nothing to adjust.';

  @override
  String get balanceAdjustmentCategoryName => 'Balance adjustment';

  @override
  String get navTemplates => 'Templates';

  @override
  String get templatesEmptyTitle => 'No templates yet';

  @override
  String get templatesEmptyBody =>
      'A template records a frequent expense, like groceries, in a few taps.';

  @override
  String get templateCreate => 'Create template';

  @override
  String get templateFormNewTitle => 'New template';

  @override
  String get templateFormEditTitle => 'Edit template';

  @override
  String get templateFormNameLabel => 'Template name';

  @override
  String get templateFormNameEmpty => 'Enter a template name';

  @override
  String get templateFormAmountLabel => 'Amount (optional)';

  @override
  String get templateDelete => 'Delete template';

  @override
  String get templateDeleteTitle => 'Delete this template?';

  @override
  String get templateDeleteBody =>
      'Transactions recorded from it stay as they are.';

  @override
  String get templateNotFoundTitle => 'This template is gone';

  @override
  String get templateNotFoundBody =>
      'Someone in the household may have deleted it.';

  @override
  String get templatesEdit => 'Edit';

  @override
  String get templatesPrevious => 'Previous templates';

  @override
  String get templatesNext => 'Next templates';

  @override
  String recordFromTemplateTitle(String name) {
    return 'Template: $name';
  }

  @override
  String templateChipSpoken(String name, String detail) {
    return '$name, $detail';
  }

  @override
  String templateDetailAmountAccount(String amount, String account) {
    return '$amount · $account';
  }

  @override
  String templateDetailTransfer(String from, String to) {
    return '$from → $to';
  }

  @override
  String get accountDelete => 'Delete money account';

  @override
  String accountDeleteTitle(String account) {
    return 'Delete $account?';
  }

  @override
  String accountDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count transactions use this money account. Its income and expenses will be hidden from the book and reports until it is restored; you can restore it at any time from Deleted money accounts.',
      one: '1 transaction uses this money account. Its income and expenses will be hidden from the book and reports until it is restored; you can restore it at any time from Deleted money accounts.',
      zero: 'This money account has no transactions yet. Its income and expenses will be hidden from the book and reports until it is restored; you can restore it at any time from Deleted money accounts.',
    );
    return '$_temp0';
  }

  @override
  String get accountDeleteTransfersIntro =>
      'Transfers with these money accounts still show and still count in their balances:';

  @override
  String accountDeleteLinkedCards(String cards) {
    return 'Linked debit cards are deleted too: $cards';
  }

  @override
  String accountDeleteDebitCardNote(String bank) {
    return 'Expenses with this card will no longer draw on $bank until it is restored.';
  }

  @override
  String accountDeleted(String account) {
    return '$account deleted.';
  }

  @override
  String accountRestored(String account) {
    return '$account restored.';
  }

  @override
  String deletedAccountsEntry(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted money accounts ($count)',
    );
    return '$_temp0';
  }

  @override
  String get deletedAccountsTitle => 'Deleted money accounts';

  @override
  String get deletedAccountsIntro =>
      'Restore a money account to bring it and its income and expenses back to the book and reports. Transfers with money accounts still in use keep showing on that side.';

  @override
  String get deletedAccountsEmptyTitle => 'No deleted money accounts';

  @override
  String get deletedAccountsEmptyBody =>
      'Money accounts you delete stay here so you can restore them.';

  @override
  String deletedAccountsDeletedOn(String date) {
    return 'Deleted $date';
  }

  @override
  String deletedAccountsRestoreFirst(String bank) {
    return 'Restore $bank first';
  }

  @override
  String deletedAccountsRestoreLabel(String account) {
    return 'Restore $account';
  }

  @override
  String get bookViewSwitcherLabel => 'Book view';

  @override
  String get bookViewDay => 'Day';

  @override
  String get bookViewCalendar => 'Calendar';

  @override
  String get bookViewWeek => 'Week';

  @override
  String get bookViewMonth => 'Month';

  @override
  String get bookViewSummary => 'Summary';

  @override
  String get bookRangeSheetTitle => 'Report range';

  @override
  String get bookRangeWeek => 'Week';

  @override
  String get bookRangePeriod => 'Month (Period)';

  @override
  String get bookRangeYear => 'Year';

  @override
  String get bookRangeCustom => 'Custom';

  @override
  String bookRangeCaptionPeriod(int day) {
    return 'Period starts on day $day';
  }

  @override
  String bookRangeCaptionYear(String year) {
    return 'Year $year';
  }

  @override
  String bookRangeButtonSpoken(String kind, String range) {
    return '$kind, $range. Change range';
  }

  @override
  String bookRangePrevious(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'week': 'Previous week',
      'period': 'Previous period',
      'year': 'Previous year',
      'other': 'Previous range',
    });
    return '$_temp0';
  }

  @override
  String bookRangeNext(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'week': 'Next week',
      'period': 'Next period',
      'year': 'Next year',
      'other': 'Next range',
    });
    return '$_temp0';
  }

  @override
  String get bookRemaining => 'Remaining';

  @override
  String get bookEmptyRangeTitle => 'No transactions in this range';

  @override
  String get bookEmptyRangeBody =>
      'Transactions of this range show here, by day.';

  @override
  String bookWeekdayShort(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      '1': 'Mon',
      '2': 'Tue',
      '3': 'Wed',
      '4': 'Thu',
      '5': 'Fri',
      '6': 'Sat',
      '7': 'Sun',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String bookCalendarDate(String day, String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      '1': 'January',
      '2': 'February',
      '3': 'March',
      '4': 'April',
      '5': 'May',
      '6': 'June',
      '7': 'July',
      '8': 'August',
      '9': 'September',
      '10': 'October',
      '11': 'November',
      '12': 'December',
      'other': '',
    });
    return '$_temp0 $day';
  }

  @override
  String bookCalendarDaySpoken(String day, String totals) {
    return '$day: $totals';
  }

  @override
  String bookCalendarDayEmptySpoken(String day) {
    return '$day, no transactions';
  }

  @override
  String bookCalendarTodaySpoken(String label) {
    return '$label, today';
  }

  @override
  String bookCalendarWeekHeading(String range) {
    return 'Week $range';
  }

  @override
  String bookCalendarOpenDay(String date) {
    return 'Open $date';
  }

  @override
  String bookRangeSpoken(String kind, String range) {
    return '$kind, $range';
  }

  @override
  String bookSpokenRangeSameMonth(String first, String last, String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      '1': 'January',
      '2': 'February',
      '3': 'March',
      '4': 'April',
      '5': 'May',
      '6': 'June',
      '7': 'July',
      '8': 'August',
      '9': 'September',
      '10': 'October',
      '11': 'November',
      '12': 'December',
      'other': '',
    });
    return '$_temp0 $first to $last';
  }

  @override
  String bookSpokenRange(String first, String last) {
    return '$first to $last';
  }

  @override
  String bookPeriodRowSpoken(
    String kind,
    String range,
    String income,
    String expense,
    String remaining,
  ) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'week': 'Week',
      'other': 'Period',
    });
    return '$_temp0 $range: Income $income, Expense $expense, Remaining $remaining';
  }

  @override
  String get bookPeriodRowOpen => 'Show the transactions of this range';

  @override
  String get bookSummaryAccountsHeading => 'Expense by account';

  @override
  String get bookSummaryExpenseTotal => 'Total expense';

  @override
  String get bookSummaryNoExpense => 'No expense in this range';

  @override
  String bookSummaryAccountSpoken(String account, String amount) {
    return '$account: Expense $amount';
  }

  @override
  String bookSummaryTotalSpoken(String amount) {
    return 'Total expense: $amount';
  }

  @override
  String get bookSearchLabel => 'Search notes';

  @override
  String get bookSearchClear => 'Clear search';

  @override
  String get bookFilterFieldAccounts => 'Money account';

  @override
  String get bookFilterFieldCategories => 'Category';

  @override
  String get bookFilterFieldCreators => 'Created by';

  @override
  String get bookFilterFieldTags => 'Tag';

  @override
  String get bookFilterFieldKinds => 'Type';

  @override
  String get bookFilterFieldDays => 'Date range';

  @override
  String bookFilterChip(String field, String value) {
    return '$field: $value';
  }

  @override
  String get bookFilterAll => 'All';

  @override
  String get bookFilterEveryone => 'Everyone';

  @override
  String get bookFilterWholePeriod => 'Whole Period';

  @override
  String get bookFilterWholeRange => 'Whole range';

  @override
  String bookFilterMore(String first, int count) {
    return '$first +$count';
  }

  @override
  String bookFilterAllOfType(String type) {
    return 'All $type';
  }

  @override
  String get bookFilterByType => 'By type';

  @override
  String get bookFilterByAccount => 'Each money account';

  @override
  String bookFilterClearField(String field) {
    return 'Clear $field filter';
  }

  @override
  String get bookFilterDone => 'Done';

  @override
  String get bookFilterNoTags => 'No tags yet.';

  @override
  String get bookFilterPickDays => 'Choose dates…';

  @override
  String bookFilterMatchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions match',
      one: '1 transaction matches',
    );
    return '$_temp0';
  }

  @override
  String get bookResultsTitle => 'Totals for the results';

  @override
  String get bookNoMatchTitle => 'No matching transactions.';

  @override
  String get bookNoMatchBody => 'Try fewer filters or other words.';

  @override
  String get bookFilterClearAll => 'Clear filters';

  @override
  String get bookSearchOpen => 'Search transactions';

  @override
  String get bookSearchClose => 'Close search';

  @override
  String get bookFilterButton => 'Filters';

  @override
  String bookFilterButtonActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Filters, $count conditions on',
      one: 'Filters, 1 condition on',
    );
    return '$_temp0';
  }

  @override
  String bookFilterButtonCount(int count) {
    return 'Filters ($count)';
  }

  @override
  String get bookFilterFieldFunds => 'Fund';

  @override
  String bookFilterRowLabel(String field, String value) {
    return '$field, $value';
  }

  @override
  String bookAccountCardTitle(String account, String range) {
    return '$account · $range';
  }

  @override
  String get bookAccountOpening => 'Opening balance';

  @override
  String get bookAccountTransferIn => 'Transfers in';

  @override
  String get bookAccountTransferOut => 'Transfers out';

  @override
  String get bookAccountClosing => 'Closing balance';

  @override
  String bookAccountCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return '$_temp0';
  }

  @override
  String bookAccountExpenseCount(int count, int fees) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    String _temp1 = intl.Intl.pluralLogic(
      fees,
      locale: localeName,
      other: '$fees transfer fees',
      one: '1 transfer fee',
    );
    return '$_temp0 + $_temp1';
  }

  @override
  String bookAccountTransferCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transfers',
      one: '1 transfer',
    );
    return '$_temp0';
  }

  @override
  String get bookAccountFormula =>
      'Closing balance = Opening balance + Income − Expense + Transfers in − Transfers out. Transfer fees count as Expense.';

  @override
  String bookAccountTileSpoken(String label, String amount, String detail) {
    return '$label: $amount, $detail';
  }

  @override
  String get bookAccountNoBalance => 'no balance of its own';

  @override
  String get reportsTabReport => 'Report';

  @override
  String get reportsTabTrend => 'Trends';

  @override
  String get reportsTabBudget => 'Budget';

  @override
  String reportsTabSelectedSpoken(String name, int index, int count) {
    return '$name, tab $index of $count, selected';
  }

  @override
  String get reportsBreakdownLabel => 'Report by';

  @override
  String get reportsBreakdownCategory => 'Category';

  @override
  String get reportsBreakdownAccount => 'Account';

  @override
  String get reportsBreakdownFund => 'Fund';

  @override
  String get reportsBreakdownCreator => 'Creator';

  @override
  String get reportsOptions => 'Report options';

  @override
  String get reportsOptionOn => 'on';

  @override
  String get reportsOptionOff => 'off';

  @override
  String summaryStripKindSelected(String kind) {
    return '$kind, selected';
  }

  @override
  String get budgetEditShort => 'Edit';

  @override
  String get budgetEmptyAction => 'Set a budget';

  @override
  String get reportsKindLabel => 'Expense or income';

  @override
  String get reportsSummaryHeading => 'Summary';

  @override
  String get reportsChartHeading => 'Chart';

  @override
  String reportsDetailHeading(String tab) {
    return 'Details by $tab';
  }

  @override
  String reportsChartTitle(String kind, String tab) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'income': 'Income by $tab',
      'other': 'Expense by $tab',
    });
    return '$_temp0';
  }

  @override
  String reportsChartLargest(
    String kind,
    String name,
    String amount,
    int percent,
  ) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'income': 'Largest income',
      'other': 'Largest expense',
    });
    return '$_temp0: $name $amount, $percent%';
  }

  @override
  String reportsPercent(int percent) {
    return '$percent%';
  }

  @override
  String get reportsShowTable => 'View as table';

  @override
  String get reportsShowChart => 'View as chart';

  @override
  String get reportsTableAmount => 'Amount';

  @override
  String get reportsTableShare => 'Share';

  @override
  String reportsSubcategoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count subcategories',
      one: '1 subcategory',
    );
    return '$_temp0';
  }

  @override
  String reportsParentOnly(String category) {
    return '$category only';
  }

  @override
  String reportsRowSpoken(String name, String amount) {
    return '$name, $amount';
  }

  @override
  String reportsSpokenMore(String text, String more) {
    return '$text, $more';
  }

  @override
  String reportsSubcategorySpoken(String name, String amount) {
    return '$name: $amount';
  }

  @override
  String get reportsExpanded => 'expanded';

  @override
  String get reportsCollapsed => 'collapsed';

  @override
  String get reportsEmptyTitle => 'No transactions in this range';

  @override
  String get reportsEmptyBody =>
      'Choose another range above to see its report.';

  @override
  String get reportsNoIncome => 'No income in this range';

  @override
  String get reportsExcludeAdjustments =>
      'Leave balance adjustments out of income and expense';

  @override
  String get reportsAdjustmentsExcluded => 'Balance adjustments left out';

  @override
  String get reportsFundDeposit => 'Paid in';

  @override
  String get reportsFundWithdrawal => 'Taken out';

  @override
  String reportsFundCellSpoken(String label, String amount) {
    return '$label $amount';
  }

  @override
  String reportsFundRowSpoken(
    String name,
    String income,
    String expense,
    String deposit,
    String withdrawal,
  ) {
    return '$name: $income, $expense, $deposit, $withdrawal';
  }

  @override
  String get reportsFundEmpty => 'No fund transactions in this range';

  @override
  String get exportTitle => 'Export';

  @override
  String get exportFormatHeading => 'Format';

  @override
  String get exportFormatXlsx => 'Excel (.xlsx)';

  @override
  String get exportFormatCsv => 'CSV';

  @override
  String get exportFormatJson => 'JSON';

  @override
  String get exportRangeHeading => 'Range';

  @override
  String get exportRangeViewed => 'Range in view';

  @override
  String get exportRangeAll => 'All data';

  @override
  String get exportRangeCustom => 'Custom';

  @override
  String exportRunExcel(String range) {
    return 'Export Excel · $range';
  }

  @override
  String exportRunCsv(String range) {
    return 'Export CSV · $range';
  }

  @override
  String exportRunJson(String range) {
    return 'Export JSON · $range';
  }

  @override
  String get exportWorking => 'Creating the file…';

  @override
  String get exportFailed => 'Couldn\'t create the file';

  @override
  String get exportRetry => 'Try again';

  @override
  String get exportToFile => 'Export to file';

  @override
  String get exportPrivateFund => 'Private fund';

  @override
  String get exportYes => 'Yes';

  @override
  String get exportSheetTransactions => 'Transactions';

  @override
  String get exportSheetAccounts => 'Accounts';

  @override
  String get exportSheetCategories => 'Categories';

  @override
  String get exportSheetInfo => 'Info';

  @override
  String get exportInfoFormatVersion => 'Format version';

  @override
  String get exportInfoRange => 'Range';

  @override
  String get exportInfoExportedAt => 'Exported at';

  @override
  String get exportColumnDate => 'Date';

  @override
  String get exportColumnTime => 'Time';

  @override
  String get exportColumnKind => 'Type';

  @override
  String get exportColumnAmount => 'Amount';

  @override
  String get exportColumnCurrency => 'Currency';

  @override
  String get exportColumnAccount => 'Account';

  @override
  String get exportColumnToAccount => 'To account';

  @override
  String get exportColumnFxRate => 'Exchange rate';

  @override
  String get exportColumnToAmount => 'Amount received';

  @override
  String get exportColumnFee => 'Fee';

  @override
  String get exportColumnCategory => 'Category';

  @override
  String get exportColumnSubcategory => 'Subcategory';

  @override
  String get exportColumnNote => 'Note';

  @override
  String get exportColumnTags => 'Tags';

  @override
  String get exportColumnAdjustment => 'Balance adjustment';

  @override
  String get exportColumnCreatedBy => 'Recorded by';

  @override
  String get exportColumnId => 'ID';

  @override
  String get exportColumnDeleted => 'Deleted';

  @override
  String get exportColumnName => 'Name';

  @override
  String get exportColumnGroup => 'Group';

  @override
  String get exportColumnInitialBalance => 'Initial balance';

  @override
  String get exportColumnIncludeInTotal => 'Include in total';

  @override
  String get exportColumnHidden => 'Hidden';

  @override
  String get exportColumnParent => 'Parent category';

  @override
  String get settingsDataHeading => 'Data';

  @override
  String get settingsExportRow => 'Export Excel, CSV, JSON';

  @override
  String get bookMore => 'More';

  @override
  String get failureRecentSignInRequired =>
      'For your security, sign in again and try again.';

  @override
  String get deleteHouseholdAction => 'Delete household';

  @override
  String deleteHouseholdTitle(String household) {
    return 'Delete $household?';
  }

  @override
  String deleteHouseholdMembersBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The household has $count members. Once it is deleted, nobody can see or write its book.',
      one: 'The household has 1 member. Once it is deleted, nobody can see or write its book.',
    );
    return '$_temp0';
  }

  @override
  String deleteHouseholdTransactionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return '$_temp0';
  }

  @override
  String deleteHouseholdAccountCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts',
      one: '1 account',
    );
    return '$_temp0';
  }

  @override
  String deleteHouseholdDataBody(String transactions, String accounts) {
    return 'Deleted for good: $transactions, $accounts, and every category, template, edit history and the private funds of every member.';
  }

  @override
  String get deleteHouseholdDataBodyUnknown =>
      'Deleted for good: every transaction, account, category, template, edit history and the private funds of every member.';

  @override
  String get deleteHouseholdKeepBody =>
      'This cannot be undone. Server backups keep the data for at most 14 more days, then it is gone there too. To keep the data, export it to a file first.';

  @override
  String get deleteHouseholdOnlyMemberBody =>
      'You are the only member, so leaving the household deletes it.';

  @override
  String deleteHouseholdPendingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count changes in this household have not synced yet. If you delete the household now, they are discarded.',
      one: '1 change in this household has not synced yet. If you delete the household now, it is discarded.',
    );
    return '$_temp0';
  }

  @override
  String get deleteHouseholdContinue => 'Continue';

  @override
  String deleteHouseholdFinalTitle(String household) {
    return 'Delete $household for good?';
  }

  @override
  String get deleteHouseholdFinalBody =>
      'This is the last step. The household and all its data are deleted at once, for every member.';

  @override
  String get deleteHouseholdReauthBody =>
      'For your security, sign in again to delete the household.';

  @override
  String get deleteHouseholdReauthAction => 'Sign in again and delete';

  @override
  String get deleteHouseholdDiscardAndDelete => 'Discard changes and delete';

  @override
  String get deleteHouseholdWrongPassword => 'Wrong password';

  @override
  String get deleteHouseholdNetworkRequired =>
      'You need a connection to delete the household.';

  @override
  String householdDeletedTitle(String household) {
    return '$household was deleted';
  }

  @override
  String get householdDeletedTitleUnnamed => 'This household was deleted';

  @override
  String get householdDeletedBody =>
      'The owner deleted the household and all its data on the server. Its data on this device will be cleared.';

  @override
  String get settingsAboutHeading => 'About & legal';

  @override
  String get settingsAboutPrivacyPolicy => 'Privacy policy';

  @override
  String get settingsAboutWithdrawConsent => 'Withdraw consent';

  @override
  String get withdrawConsentTitle => 'Withdraw consent';

  @override
  String get withdrawConsentBody =>
      'Turn an item off to stop sending that data from now on. Each change is saved as a new consent record.';

  @override
  String get withdrawConsentCoreTitle => 'Withdraw consent to data processing';

  @override
  String get withdrawConsentCoreBody =>
      'The app needs to process your data to work, so withdrawing means deleting your account.';

  @override
  String get deleteUserAccountAction => 'Delete account';

  @override
  String get deleteUserAccountTitle => 'Delete your account?';

  @override
  String get deleteUserAccountFromWithdrawBody =>
      'Withdrawing consent to data processing means deleting your account.';

  @override
  String get deleteUserAccountDeletedBody =>
      'Deleted for good: your sign-in account, settings, note suggestions and your private funds in every household.';

  @override
  String deleteUserAccountHouseholdsBody(int count, String households) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The households that have only you are deleted too, with all their data: $households.',
      one:
          'The household that has only you is deleted too, with all its data: $households.',
    );
    return '$_temp0';
  }

  @override
  String get deleteUserAccountKeptBody =>
      'Kept: the transactions you recorded in households that others stay in, now recorded by “Thành viên cũ” (former member); the consent records and the action log (without amounts or notes), as the privacy policy says.';

  @override
  String deleteUserAccountPendingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count changes on this device have not synced yet. If you delete your account now, they are discarded.',
      one: '1 change on this device has not synced yet. If you delete your account now, it is discarded.',
    );
    return '$_temp0';
  }

  @override
  String deleteUserAccountOwnerLabel(String household) {
    return 'New owner of $household';
  }

  @override
  String get deleteUserAccountOwnerAuto => 'Automatic';

  @override
  String deleteUserAccountOwnerOption(String name, String role) {
    return '$name · $role';
  }

  @override
  String get deleteUserAccountOwnerRule =>
      'Automatic: the editor who joined first; with no editor, the member who joined first. Never a child member.';

  @override
  String get deleteUserAccountLoading => 'Loading your households…';

  @override
  String get deleteUserAccountHouseholdUnnamed => 'A household';

  @override
  String get deleteUserAccountFinalTitle => 'Delete your account for good?';

  @override
  String get deleteUserAccountFinalBody =>
      'This is the last step. Your account and your data are deleted at once, then the app signs out of this device.';

  @override
  String get deleteUserAccountReauthBody =>
      'For your security, sign in again to delete your account.';

  @override
  String get deleteUserAccountDiscardAndDelete =>
      'Discard changes and delete account';

  @override
  String get deleteUserAccountNetworkRequired =>
      'You need a connection to delete your account.';

  @override
  String get deleteAccountPageTitle => 'Delete your OurMoney account';

  @override
  String get deleteAccountPageIntro =>
      'This page deletes your OurMoney account and your data without the app. Sign in with the account you use in the app.';

  @override
  String get deleteAccountPageHowTo =>
      'How it works: sign in, tap “Delete account” and confirm the two steps. The deletion happens at once, with no waiting period; households with only you in them are deleted with all their data. Server backups expire on their own within 14 days at most.';

  @override
  String deleteAccountPageSignedInAs(String account) {
    return 'Signed in as $account';
  }

  @override
  String get deleteAccountPageOtherAccount => 'Use another account';

  @override
  String get deleteAccountPageDeletedTitle => 'This account has been deleted';

  @override
  String get deleteAccountPageDeletedBody =>
      'The data in use has been deleted, except what the privacy policy says is kept (transactions in households that still have other members, the consent records and the action log). Server backups expire on their own within 14 days at most.';

  @override
  String get deleteAccountPageDeleteAnother => 'Delete another account';

  @override
  String get fundFormScopePrivate => 'Private';

  @override
  String get fundFormScopePrivateHelper =>
      'Only you see a private fund, its balance and its transactions, not even the owner. Other members can only transfer money into it.';

  @override
  String get fundFormReceivingDefault => 'Default receiving fund';

  @override
  String get fundFormReceivingDefaultHelper =>
      'Money other members transfer to you goes into this fund.';

  @override
  String get fundFormReceivingDefaultFirstHelper =>
      'You have no default receiving fund yet, so this fund is it: money other members transfer to you goes here.';

  @override
  String get fundFormReceivingDefaultCurrentHelper =>
      'This is your default receiving fund. To change it, turn it on in another private fund.';

  @override
  String get fundFormReceivingDefaultArchivedHelper =>
      'An archived fund does not receive transfers.';

  @override
  String get fundFormNewReceivingLabel => 'New default receiving fund';

  @override
  String get fundFormNewReceivingHelper =>
      'This fund is your default receiving fund. Choose the private fund that receives money instead.';

  @override
  String get fundFormNewReceivingEmpty => 'Choose a new default receiving fund';

  @override
  String get fundNoReceivingWarning =>
      'You will have no private fund left to receive money: other members will not be able to transfer money to you.';

  @override
  String get privateFundBadge => 'Private fund';

  @override
  String privateFundOwnerLabel(String fund) {
    return '$fund, private fund, only you can see it';
  }

  @override
  String get privateFundHeaderLabel => 'Private fund, only you can see it';

  @override
  String get emptyFundsEditorBody =>
      'The owner has not created a shared fund yet. You can create a private fund: only you see its name, balance and transactions.';

  @override
  String get categoryFormIconLabel => 'Icon';

  @override
  String get categoryIconNone => 'No icon';

  @override
  String get categoryIconPickerTitle => 'Choose an icon';

  @override
  String get categoryIconPickerSearch => 'Search icons';

  @override
  String get categoryIconPickerEmpty => 'No icon matches.';

  @override
  String get categoryIconGroupFood => 'Food and drink';

  @override
  String get categoryIconGroupTransport => 'Transport';

  @override
  String get categoryIconGroupHome => 'Home';

  @override
  String get categoryIconGroupShopping => 'Shopping';

  @override
  String get categoryIconGroupHealth => 'Health';

  @override
  String get categoryIconGroupEducation => 'Education';

  @override
  String get categoryIconGroupFun => 'Entertainment';

  @override
  String get categoryIconGroupFamily => 'Family';

  @override
  String get categoryIconGroupIncome => 'Income';

  @override
  String get categoryIconGroupOther => 'Other';

  @override
  String get settingsColorThemeRow => 'Color theme';

  @override
  String get colorThemeTitle => 'Color theme';

  @override
  String get colorThemeDefaultLabel => 'Default';

  @override
  String get colorThemePremiumLabel => 'Premium · coming soon';

  @override
  String get colorThemePremiumSheetTitle => 'Premium themes';

  @override
  String get colorThemePremiumSheetBody =>
      'This theme belongs to a paid plan, coming soon. For now you can use the 5 free themes.';

  @override
  String get colorThemeNameDeepBlue => 'Deep Blue';

  @override
  String get colorThemeNameBigStone => 'Big Stone';

  @override
  String get colorThemeNameMoney => 'Money';

  @override
  String get colorThemeNameIndigoM3 => 'Indigo';

  @override
  String get colorThemeNameSakura => 'Sakura';

  @override
  String get colorThemeNameMandyRed => 'Mandy Red';

  @override
  String get colorThemeNameJungle => 'Jungle';

  @override
  String get colorThemeNameGold => 'Gold';

  @override
  String get colorThemeNameDeepPurple => 'Deep Purple';

  @override
  String get colorThemeNameOuterSpace => 'Outer Space';

  @override
  String get colorThemeNameBarossa => 'Barossa';

  @override
  String get accountTypeCreditCard => 'Credit card';

  @override
  String get accountGroupDefaultCreditCard => 'Credit cards';

  @override
  String get accountTypeLoan => 'Loan';

  @override
  String get accountGroupDefaultLoan => 'Loans';

  @override
  String get accountTypeOverdraft => 'Overdraft';

  @override
  String get accountGroupDefaultOverdraft => 'Overdrafts';

  @override
  String get accountTypeSavings => 'Savings';

  @override
  String get accountGroupDefaultSavings => 'Savings';

  @override
  String get accountTypeInvestment => 'Investment';

  @override
  String get accountGroupDefaultInvestment => 'Investments';

  @override
  String get accountTypeInsurance => 'Insurance';

  @override
  String get accountGroupDefaultInsurance => 'Insurance';

  @override
  String get accountTypeRealEstate => 'Real estate';

  @override
  String get accountGroupDefaultRealEstate => 'Real estate';

  @override
  String get accountTypeLent => 'Lent';

  @override
  String get accountGroupDefaultLent => 'Lent';

  @override
  String get accountTypeBorrowed => 'Borrowed';

  @override
  String get accountGroupDefaultBorrowed => 'Borrowed';

  @override
  String get accountFormPayingLabel => 'Paying account';

  @override
  String get accountFormPayingHelper => 'The card is paid from this account.';

  @override
  String get accountFormPayingEmpty => 'Choose the paying account.';

  @override
  String get accountFormNoPayingAccount =>
      'The household has no cash, bank or e-wallet account in the same currency yet. Create one first, then create the credit card.';

  @override
  String get accountFormStatementDayLabel => 'Statement day';

  @override
  String get accountFormDueDayLabel => 'Payment due day';

  @override
  String get accountFormDayHelper =>
      'Days 29 to 31 use the last day of a month that does not have that day.';

  @override
  String get accountFormDayEmpty => 'Choose a day.';

  @override
  String get creditCardDebtLabel => 'Outstanding debt';

  @override
  String get creditCardDebtExplain =>
      'Debt is what you spent with the card and have not paid yet.';

  @override
  String get creditCardDebtNone => 'The card has no debt now.';

  @override
  String get creditCardBlockTitle => 'Card';

  @override
  String creditCardBlockPaying(String account) {
    return 'Paid from: $account';
  }

  @override
  String get creditCardBlockPayingGone => 'No longer exists';

  @override
  String creditCardBlockStatement(String day) {
    return 'Statement closes: day $day';
  }

  @override
  String creditCardBlockDue(String day) {
    return 'Payment due: day $day';
  }

  @override
  String get creditCardDueLabel => 'Amount to pay';

  @override
  String creditCardDueExplain(
    String start,
    String end,
    String spend,
    String due,
  ) {
    return 'Spending from $start to $end: $spend. Pay by $due.';
  }

  @override
  String creditCardDuePart(String paid, String end) {
    return 'Already paid since $end: $paid.';
  }

  @override
  String creditCardDueNone(String end) {
    return 'Nothing is due for the statement closed on $end.';
  }

  @override
  String creditCardPayButton(String amount, String account) {
    return 'Pay $amount from $account';
  }

  @override
  String get recordInstallmentLabel => 'Installments';

  @override
  String get recordInstallmentNone => 'No installments';

  @override
  String get recordInstallmentMonthsLabel => 'Months';

  @override
  String recordInstallmentSummary(int months) {
    return '$months months';
  }

  @override
  String recordInstallmentPreview(int months, String part) {
    return '$months × $part';
  }

  @override
  String recordInstallmentPreviewFirst(int months, String part, String first) {
    return '$months × $part, first part $first';
  }

  @override
  String get recordInstallmentInvalid =>
      'Installments run from 2 to 60 months.';

  @override
  String get installmentBlockTitle => 'Installments';

  @override
  String installmentProgress(int paid, int n, String remaining, String total) {
    return 'paid $paid/$n · $remaining left of $total';
  }

  @override
  String installmentPart(String part) {
    return 'Per period: $part';
  }

  @override
  String get installmentDone => 'Fully paid';

  @override
  String get installmentRunningTitle => 'Running installments';

  @override
  String get installmentAttach => 'Add installments';

  @override
  String get installmentEdit => 'Edit installments';

  @override
  String get installmentSettle => 'Settle early';

  @override
  String get installmentPickExpenseTitle =>
      'Choose the expense to pay in installments';

  @override
  String get installmentPickExpenseEmpty =>
      'This card has no expense to attach installments to.';

  @override
  String installmentPickExpenseRow(String day, String amount) {
    return '$day · $amount';
  }

  @override
  String get installmentAttachTitle => 'Add installments to this expense';

  @override
  String get installmentAttachBody =>
      'The expense stays as it is. The paid part is worked out from the purchase date and the statement cycles already closed; it cannot be set by hand.';

  @override
  String get installmentEditTitle => 'Change the number of months';

  @override
  String get installmentEditBody =>
      'The parts not yet due are split again over the new number of months; parts of closed cycles stay paid. The original expense stays as it is; the change goes into its edit history.';

  @override
  String get installmentSettleTitle => 'Settle the installments early?';

  @override
  String installmentSettleBody(String remaining, String day) {
    return 'The part not yet due ($remaining) moves entirely into the next statement cycle, closing on $day. The original expense stays as it is; the change goes into its edit history.';
  }

  @override
  String get installmentMonthsField => 'Months';

  @override
  String installmentDialogPreview(int months, String part, int paid) {
    return '$months × $part · paid $paid/$months';
  }

  @override
  String get installmentDialogInvalid =>
      'Months run from 2 to 60 and must be above the parts already paid.';

  @override
  String get installmentSettled => 'Settled early';

  @override
  String get netWorthTitle => 'Net worth';

  @override
  String netWorthSummary(String trend, String today, String change) {
    String _temp0 = intl.Intl.selectLogic(trend, {
      'up': 'Today $today, up $change from the previous period',
      'down': 'Today $today, down $change from the previous period',
      'same': 'Today $today, unchanged from the previous period',
      'other': 'Today $today',
    });
    return '$_temp0';
  }

  @override
  String get netWorthLegendNet => 'Net worth';

  @override
  String get netWorthLegendAssets => 'Assets';

  @override
  String get netWorthLegendDebt => 'Debt';

  @override
  String get netWorthScopeNote =>
      'Only accounts counted in the total and your own private funds, not other people\'s private funds.';

  @override
  String get netWorthTablePeriod => 'Period';

  @override
  String netWorthPeriodRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String netWorthRowSpoken(
    String period,
    String net,
    String assets,
    String debt,
  ) {
    return '$period: net worth $net, assets $assets, debt $debt';
  }

  @override
  String accountFormCurrencyRate(String currency, String rate, String main) {
    return 'Opening balance is converted at today\'s rate: 1 $currency = $rate $main.';
  }

  @override
  String accountFormBalanceInMain(String amount) {
    return '≈ $amount at today\'s rate.';
  }

  @override
  String get householdSettingsMainCurrency => 'Main currency';

  @override
  String get householdSettingsMainCurrencyHelper =>
      'Read only: the main currency cannot change once the household exists.';

  @override
  String get householdSettingsCurrenciesTitle => 'Secondary currencies';

  @override
  String get householdSettingsCurrenciesEmpty =>
      'No secondary currency yet. Add one to create money accounts in it.';

  @override
  String householdSettingsRateValue(String currency, String rate, String main) {
    return '1 $currency = $rate $main';
  }

  @override
  String get householdSettingsAddCurrency => 'Add secondary currency';

  @override
  String get householdSettingsUpdateAllRates => 'Update all rates';

  @override
  String get householdSettingsRatesAddTitle => 'Add secondary currency';

  @override
  String get householdSettingsRatesUpdateTitle => 'Update all rates';

  @override
  String householdSettingsRateEditTitle(String currency) {
    return 'Rate of $currency';
  }

  @override
  String get householdSettingsRatesHelper =>
      'New transactions and accounts use these rates; saved transactions keep their own. Nothing changes until you save.';

  @override
  String householdSettingsRateFieldLabel(String currency, String main) {
    return '1 $currency = ? $main';
  }

  @override
  String get householdSettingsRateInvalid =>
      'Enter a rate above 0, with at most 10 decimals.';

  @override
  String get householdSettingsRatesSave => 'Save';

  @override
  String get householdSettingsCurrencyPick => 'Currency';

  @override
  String get recordRateLabel => 'Exchange rate';

  @override
  String recordRateSummary(String code, String rate, String symbol) {
    return '1 $code = $rate $symbol';
  }

  @override
  String recordRateApprox(String amount) {
    return '≈ $amount';
  }

  @override
  String get recordRateInvalid => 'Enter an exchange rate above 0';

  @override
  String recordCrossRateLabel(String from, String to) {
    return 'Exchange rate ($from → $to)';
  }

  @override
  String recordToAmountLabel(String code) {
    return 'Amount received ($code)';
  }

  @override
  String get recordRecalculated => 'Recalculated';

  @override
  String get recordToAmountInvalid => 'Enter an amount received above 0';

  @override
  String get navRecurring => 'Recurring transactions';

  @override
  String get recurringEmptyTitle => 'No recurring transactions yet';

  @override
  String get recurringEmptyBody =>
      'A recurring transaction repeats a fixed item, like school fees or electricity, on the schedule you set.';

  @override
  String get recurringCreate => 'Create recurring transaction';

  @override
  String get recurringFormNewTitle => 'New recurring transaction';

  @override
  String get recurringFormEditTitle => 'Edit recurring transaction';

  @override
  String get recurringFormAmountLabel => 'Amount';

  @override
  String get recurringEveryLabel => 'Every';

  @override
  String get recurringIntervalInvalid => 'Enter a number from 1 to 999';

  @override
  String get recurringUnitLabel => 'Repeat unit';

  @override
  String get recurringUnitDay => 'Days';

  @override
  String get recurringUnitWeek => 'Weeks';

  @override
  String get recurringUnitMonth => 'Months';

  @override
  String get recurringUnitYear => 'Years';

  @override
  String get recurringStartLabel => 'Start date';

  @override
  String get recurringShowModeLabel => 'How it shows';

  @override
  String get recurringShowOnDay => 'Show on the day';

  @override
  String get recurringShowFromPeriodStart =>
      'Show from the start of the period';

  @override
  String recurringSchedule(int interval, String unit, String date) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'day': 'days',
      'week': 'weeks',
      'month': 'months',
      'year': 'years',
      'other': '',
    });
    String _temp1 = intl.Intl.selectLogic(unit, {
      'day': 'day',
      'week': 'week',
      'month': 'month',
      'year': 'year',
      'other': '',
    });
    String _temp2 = intl.Intl.pluralLogic(
      interval,
      locale: localeName,
      other: '$_temp0',
      one: '$_temp1',
    );
    return 'Every $interval $_temp2, from $date';
  }

  @override
  String recurringRowSpoken(String title, String detail, String schedule) {
    return '$title, $detail, $schedule';
  }

  @override
  String get recurringDelete => 'Delete recurring transaction';

  @override
  String get recurringDeleteTitle => 'Delete this recurring transaction?';

  @override
  String get recurringDeleteBody =>
      'Transactions already recorded stay as they are.';

  @override
  String get recurringNotFoundTitle => 'This recurring transaction is gone';

  @override
  String get recurringNotFoundBody =>
      'Someone in the household may have deleted it.';

  @override
  String get recurringUpcomingTitle => 'Upcoming occurrences';

  @override
  String get recurringSkipOccurrence => 'Skip this one';

  @override
  String get recurringEditOccurrence => 'Edit this one';

  @override
  String get recurringOccurrenceSkipped => 'Skipped this one';

  @override
  String get recurringOccurrenceError => 'Could not change this occurrence';

  @override
  String get householdSettingsCarryOver => 'Carry over balance to next period';

  @override
  String get householdSettingsCarryOverHelper =>
      'The remaining at the end of each period is added to the start of the next one in the book (Day, Calendar, Summary). Nothing is written to transactions.';

  @override
  String get householdSettingsCarryOverOnTitle => 'Turn on carry-over?';

  @override
  String get householdSettingsCarryOverOffTitle => 'Turn off carry-over?';

  @override
  String get householdSettingsCarryOverConfirmBody =>
      'The views of the book will be worked out again. No transaction is changed. You can change it back at any time.';

  @override
  String get bookCarryOverLabel => 'Carried from previous period';

  @override
  String get categoryDeletedSuffix => ' (deleted)';

  @override
  String get categoryDelete => 'Delete category';

  @override
  String categoryDeleteTitle(String category) {
    return 'Delete category $category?';
  }

  @override
  String get categoryDeleteEmptyBody =>
      'This category has no transactions. You can undo right after deleting it.';

  @override
  String categoryDeleteWithChildren(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Also deletes $count subcategories: $names',
      one: 'Also deletes $count subcategory: $names',
    );
    return '$_temp0';
  }

  @override
  String categoryDeleteScreenTitle(String category) {
    return 'Delete category $category';
  }

  @override
  String categoryDeleteTransactions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count transactions (the trash included) are filed under this category and its subcategories. Choose the category that takes them over.',
      one:
          '$count transaction (the trash included) is filed under this category and its subcategories. Choose the category that takes it over.',
    );
    return '$_temp0';
  }

  @override
  String categoryDeleteChildrenNote(String names) {
    return 'Subcategories deleted with it: $names. To keep one, move it under another parent first.';
  }

  @override
  String get categoryDeleteTargetLabel => 'Move to';

  @override
  String get categoryDeleteTargetNone => 'Choose a category';

  @override
  String get categoryDeletePickerTitle => 'Move transactions to';

  @override
  String get categoryDeleteNoChoices =>
      'No category to move them to. Create or show a category of the same kind first.';

  @override
  String get categoryDeleteSummary =>
      'Templates, recurring transactions and transactions in everyone\'s private funds move too.';

  @override
  String get categoryDeleteSubmit => 'Move and delete';

  @override
  String categoryDeleted(String category) {
    return 'Deleted $category';
  }

  @override
  String categoryDeletedMoved(String category, String target) {
    return 'Deleted $category; its transactions moved to $target';
  }

  @override
  String get categoryDeleteUndo => 'Undo';

  @override
  String categoryRestored(String category) {
    return 'Restored $category';
  }

  @override
  String categoryActions(String category) {
    return 'Actions for category $category';
  }

  @override
  String get settingsImportRow => 'Import from a file';

  @override
  String get importTitle => 'Import from a file';

  @override
  String get importOwnerOnly => 'Only the owner can import files.';

  @override
  String get importSourceHeading => 'Source';

  @override
  String get importSourceTemplate => 'Excel template';

  @override
  String get importSourceTemplateHint =>
      'Download the template, fill in transactions from any source, then pick the filled file.';

  @override
  String get importDownloadTemplate => 'Download the template';

  @override
  String get importTemplateShareFailed => 'Could not get the template file.';

  @override
  String get importTemplateInfoSheet => 'Info';

  @override
  String get importTemplateVersionLabel => 'Template version';

  @override
  String get importPickFile => 'Choose the filled file';

  @override
  String get importReading => 'Reading the file…';

  @override
  String importWrongFormat(String source) {
    return 'The file is not in the $source format';
  }

  @override
  String get importNewerVersion =>
      'This template is newer than this version of the app. Update the app or download a new template.';

  @override
  String get importPreviewHeading => 'Preview';

  @override
  String importPreviewRows(String count) {
    return '$count valid rows will be imported';
  }

  @override
  String importPreviewDuplicates(String count) {
    return '$count duplicate rows will be skipped';
  }

  @override
  String importPreviewErrors(String count) {
    return '$count rows with errors will not be imported';
  }

  @override
  String importErrorRow(String row, String reason) {
    return 'Row $row: $reason';
  }

  @override
  String get importNewAccountsHeading => 'Accounts not in the household yet';

  @override
  String get importNewCategoriesHeading =>
      'Categories not in the household yet';

  @override
  String get importCreateNew => 'Create new';

  @override
  String importSubcategoryOf(String name, String parent) {
    return '$name (in $parent)';
  }

  @override
  String importMapTo(String name) {
    return 'Choose an existing item for $name';
  }

  @override
  String importRun(String count) {
    return 'Import $count rows';
  }

  @override
  String get importOfflineReason => 'A network connection is needed to import';

  @override
  String get importNothingToImport => 'There are no rows to import.';

  @override
  String importProgress(String done, String total) {
    return 'Importing $done / $total rows';
  }

  @override
  String importMilestone(String percent) {
    return '$percent% imported';
  }

  @override
  String importDone(String count) {
    return 'Imported $count rows.';
  }

  @override
  String importInterrupted(String written, String total) {
    return 'The connection was lost: $written / $total rows imported. Continue when you are online; nothing is duplicated.';
  }

  @override
  String importFailed(String written, String total) {
    return 'Could not continue: $written / $total rows imported. Trying again creates no duplicates.';
  }

  @override
  String get importRetry => 'Try again';

  @override
  String get importChooseAnother => 'Choose another file';

  @override
  String get importRedoTitle => 'To set up again';

  @override
  String get importRedoIntro =>
      'Money Manager does not export these. Set them up again so nothing is forgotten.';

  @override
  String get importRedoCardSettings =>
      'Card settings: statement and payment days of each credit or debit card';

  @override
  String get importRedoIncludeInTotal =>
      'Include in total: check which accounts count in the total';

  @override
  String get importRedoTransferAsExpense =>
      'Transfer counts as expense: set it on the accounts that need it';

  @override
  String get importRedoInstallments =>
      'Running installments: attach them to the card expenses (paid part is worked out for you)';

  @override
  String get importRedoRecurring => 'Recurring transactions';

  @override
  String get importRedoTemplates => 'Templates';

  @override
  String get importRedoBudgets => 'Budgets';

  @override
  String get importRedoDayNotes => 'Notes of a day';

  @override
  String get importRedoPhotos =>
      'Photos of transactions (attach them again on each transaction)';

  @override
  String get importRedoOpen => 'Open';

  @override
  String get importDoneAction => 'Done';

  @override
  String get importFeeCategoryName => 'Fee';

  @override
  String get importProblemBadDate => 'The date cannot be read';

  @override
  String get importProblemBadTime => 'The time cannot be read';

  @override
  String get importProblemBadKind =>
      'The type must be Income, Expense or Transfer';

  @override
  String get importProblemBadAmount => 'The amount must be a number above 0';

  @override
  String get importProblemBadCurrency => 'The currency must be a 3-letter code';

  @override
  String get importProblemMissingAccount => 'The account is missing';

  @override
  String get importProblemMissingToAccount =>
      'The destination account is missing';

  @override
  String get importProblemSameAccount =>
      'The destination is the same as the source account';

  @override
  String get importProblemMissingCategory => 'The category is missing';

  @override
  String get importProblemCurrencyMismatch =>
      'The currency differs from the currency of the account';

  @override
  String get importProblemMissingRate =>
      'The exchange rate for this currency is missing';

  @override
  String get importProblemBadToAmount =>
      'The destination amount or rate cannot be used';

  @override
  String get importProblemBadFee => 'The fee must be a number above 0';

  @override
  String get importProblemBadNote =>
      'The note is too long or there are too many tags';

  @override
  String get importProblemBadName =>
      'The name of a new account or category is too long';

  @override
  String get importProblemInvalid => 'The row is not valid';

  @override
  String get importSourceMoneyManager => 'Money Manager';

  @override
  String get importSourceMoneyManagerHint =>
      'Export your data from Money Manager to an Excel file, then pick it. The file holds transactions only, so you set up the new accounts in the preview.';

  @override
  String get importPickExportFile => 'Choose the Money Manager export';

  @override
  String get importOtherMainCurrency =>
      'The main currency of this file is not the household\'s main currency, so it cannot be imported.';

  @override
  String importPreviewCheck(String count) {
    return '$count transfers between two currencies need a check: the received amount is worked out at the current rate';
  }

  @override
  String get importAccountSetupHeading => 'Set up the new accounts';

  @override
  String get importAccountType => 'Type';

  @override
  String get importAccountCurrency => 'Currency';

  @override
  String get importAccountIncludeInTotal => 'Count in total';

  @override
  String get importAccountSeenBalance => 'Balance you see in Money Manager';

  @override
  String importAccountCalculated(String amount) {
    return 'Balance worked out from the file: $amount';
  }

  @override
  String get importAccountUnitsHint =>
      'The file does not say for sure which currency this account uses (it may count units such as gold). Choose one.';

  @override
  String get importAccountGroup => 'Group';

  @override
  String get importAccountGroupNone => 'No group';

  @override
  String get importAccountSeenInvalid => 'This balance cannot be read';

  @override
  String get importHistoryHeading => 'Past imports';

  @override
  String importHistoryRow(String count, String from, String to) {
    return '$count transactions, $from – $to';
  }

  @override
  String importHistoryAt(String date) {
    return 'Imported on $date';
  }

  @override
  String get importUndoAction => 'Undo';

  @override
  String get importUndoOfflineReason =>
      'A network connection is needed to undo';

  @override
  String get importUndoConfirmTitle => 'Undo this import?';

  @override
  String importUndoConfirmBody(String count) {
    return '$count transactions from this import will be deleted. You can import the same file again afterwards.';
  }

  @override
  String importUndoProgress(String done, String total) {
    return 'Undoing $done / $total transactions';
  }

  @override
  String importUndoInterrupted(String done, String total) {
    return 'The network was lost while undoing: $done / $total transactions deleted.';
  }

  @override
  String importUndoFailed(String done, String total) {
    return 'The undo could not go on: $done / $total transactions deleted.';
  }

  @override
  String get importLeftoversHeading => 'Delete what only this import used?';

  @override
  String get importLeftoversBody =>
      'The accounts and categories below have no transactions left.';

  @override
  String get importLeftoversAccounts => 'Accounts';

  @override
  String get importLeftoversCategories => 'Categories';

  @override
  String get importLeftoversDelete => 'Delete selected';

  @override
  String get importLeftoversKeep => 'Keep them';

  @override
  String get importLeftoversFailed => 'Some items could not be deleted.';

  @override
  String get importUndone => 'The import was undone.';

  @override
  String reportsTabAvailableSpoken(String name, int index, int count) {
    return '$name, tab $index of $count';
  }

  @override
  String budgetPeriodName(String label) {
    return 'Period $label';
  }

  @override
  String get budgetEdit => 'Edit budgets';

  @override
  String get budgetListHeading => 'Limits by category';

  @override
  String get budgetNotSet => 'Not set';

  @override
  String get budgetCopiedLabel => 'Copied from the previous period';

  @override
  String get budgetNoCategories =>
      'There is no expense category to set a budget for yet.';

  @override
  String budgetFormTitle(String category) {
    return '$category budget';
  }

  @override
  String get budgetFormCategoryLabel => 'Category';

  @override
  String get budgetFormPeriodLabel => 'Period';

  @override
  String get budgetFormAmountLabel => 'Limit';

  @override
  String budgetCopiedFrom(String amount) {
    return 'Copied from the previous period: $amount';
  }

  @override
  String get budgetCopiedFill => 'Tap to fill in the limit';

  @override
  String budgetSave(String amount) {
    return 'Save · $amount';
  }

  @override
  String get budgetAmountRequired => 'Enter a limit above 0';

  @override
  String get budgetCategoryGoneTitle => 'This category no longer exists';

  @override
  String get budgetCategoryGoneBody =>
      'Choose another expense category in the Budget tab.';

  @override
  String get budgetSummaryHeading => 'Budget against spending';

  @override
  String get budgetSummaryNone => 'No budget is set for this period';

  @override
  String get budgetSummaryAllWithin => 'No category is over budget';

  @override
  String budgetSummaryOverOne(String name, String amount) {
    return '1 category is over budget: $name, over by $amount';
  }

  @override
  String budgetSummaryOverMany(int count, String names, String amount) {
    return '$count categories are over budget: $names, over by $amount in total';
  }

  @override
  String get budgetTotalLabel => 'Total';

  @override
  String budgetSpentOfLimit(String spent, String limit) {
    return '$spent / $limit';
  }

  @override
  String budgetLeft(String amount) {
    return '$amount left';
  }

  @override
  String budgetOver(String amount) {
    return 'Over by $amount';
  }

  @override
  String budgetBarSpoken(
    String name,
    String spent,
    String limit,
    String status,
  ) {
    return '$name: spent $spent of a limit of $limit. $status';
  }

  @override
  String get budgetPrivateNote =>
      'Does not include other members\' private funds';

  @override
  String get budgetViewTable => 'View as table';

  @override
  String get budgetViewBars => 'View as bars';

  @override
  String get budgetTableCategory => 'Category';

  @override
  String get budgetTableLimit => 'Limit';

  @override
  String get budgetTableSpent => 'Spent';

  @override
  String get budgetTableRemaining => 'Left/Over';

  @override
  String get budgetPeriodPrevious => 'Previous period';

  @override
  String get budgetPeriodNext => 'Next period';

  @override
  String get trendTitle => 'Income, Expense and Remaining by period';

  @override
  String trendTitleCategory(String category) {
    return '$category by period';
  }

  @override
  String trendSummaryHighestExpense(String start, String end, String amount) {
    return 'Highest expense: $start – $end, $amount';
  }

  @override
  String trendSummaryHighestIncome(String start, String end, String amount) {
    return 'Highest income: $start – $end, $amount';
  }

  @override
  String get trendSummaryNoExpense => 'No expense in these 6 periods';

  @override
  String get trendSummaryNoIncome => 'No income in these 6 periods';

  @override
  String get trendLegendIncome => 'Income';

  @override
  String get trendLegendExpense => 'Expense';

  @override
  String get trendLegendRemaining => 'Remaining';

  @override
  String get trendTablePeriod => 'Period';

  @override
  String trendRowSpoken(
    String period,
    String income,
    String expense,
    String remaining,
  ) {
    return '$period: Income $income, Expense $expense, Remaining $remaining';
  }

  @override
  String trendRemoveFilter(String category) {
    return 'Remove filter $category';
  }

  @override
  String get trendViewCategory => 'View trend';

  @override
  String trendViewCategorySpoken(String category) {
    return 'View the trend of $category';
  }

  @override
  String trendWindowRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String netWorthRowSummary(String trend, String today, String change) {
    String _temp0 = intl.Intl.selectLogic(trend, {
      'up': 'Net worth $today · up $change from the previous period',
      'down': 'Net worth $today · down $change from the previous period',
      'same': 'Net worth $today · unchanged from the previous period',
      'other': 'Net worth $today',
    });
    return '$_temp0';
  }

  @override
  String get netWorthChartOpened => 'opened';

  @override
  String get netWorthChartCollapsed => 'collapsed';

  @override
  String netWorthNeedsPeriods(int count) {
    return 'needs at least $count periods for a chart';
  }

  @override
  String get moneyAccountsMenu => 'Options';

  @override
  String get bookSelectAction => 'Select';

  @override
  String get bookSelectMultiple => 'Select multiple';

  @override
  String bookSelectionCount(int count) {
    return '$count selected';
  }

  @override
  String get bookSelectionExit => 'Exit selection';

  @override
  String get bookSelectionBar => 'Actions for the selected transactions';

  @override
  String get bookRowCheckbox => 'Select transaction';

  @override
  String bookSelectionBlocked(String name) {
    return 'Cannot bulk edit a transaction with $name\'s private fund';
  }

  @override
  String get bookSelectionBlockedOther =>
      'Cannot bulk edit a transaction with another member\'s private fund';

  @override
  String get bookBatchDate => 'Change date';

  @override
  String get bookBatchNote => 'Note';

  @override
  String get bookBatchAccount => 'Money account';

  @override
  String get bookBatchCategory => 'Category';

  @override
  String get bookBatchTags => 'Tags';

  @override
  String get bookBatchDelete => 'Delete';

  @override
  String get bookSelectAllResults => 'Select all results';

  @override
  String get bookBulkNoteTitle => 'Replace the note';

  @override
  String get bookBulkNoteHint =>
      'The new note replaces the current one. Leave it empty to clear the note.';

  @override
  String get bookBulkNext => 'Continue';

  @override
  String get bookBulkConfirmTitle => 'Bulk edit';

  @override
  String get bookBulkDeleteTitle => 'Bulk delete';

  @override
  String get bookBulkApply => 'Change';

  @override
  String bookBulkConfirmChange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return 'Change $_temp0';
  }

  @override
  String bookBulkConfirmChangeSkip(int count, int skipped, String reasons) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return 'Change $_temp0, skip $skipped ($reasons)';
  }

  @override
  String bookBulkNothing(int skipped, String reasons) {
    return 'No transaction can be changed: skip $skipped ($reasons)';
  }

  @override
  String bookBulkConfirmDelete(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return 'Move $_temp0 to the trash (restorable for 30 days)';
  }

  @override
  String bookBulkConfirmDeleteSkip(int count, int skipped, String reasons) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return 'Move $_temp0 to the trash (restorable for 30 days), skip $skipped ($reasons)';
  }

  @override
  String bookBulkChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return 'Changed $_temp0';
  }

  @override
  String bookBulkDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return 'Moved $_temp0 to the trash';
  }

  @override
  String get bookBulkNeedsNetwork =>
      'A connection is needed to change more than 100 transactions';

  @override
  String get bookBulkReasonUnavailable => 'no longer available';

  @override
  String get bookBulkReasonPrivateFund => 'has another member\'s private fund';

  @override
  String get bookBulkReasonInstallment => 'installment';

  @override
  String get bookBulkReasonTransfer => 'transfer';

  @override
  String get bookBulkReasonKind => 'other type';

  @override
  String get bookBulkReasonCurrency => 'other currency';

  @override
  String get bookBulkReasonZone => 'cannot be moved';

  @override
  String get bookBulkReasonUnchanged => 'already has this value';

  @override
  String get bookBulkReasonInvalid => 'value cannot be used';

  @override
  String get bookViewNotes => 'Notes';

  @override
  String get dayNoteCreate => 'Create';

  @override
  String get dayNoteAddToDay => 'Add note';

  @override
  String dayNoteDayMenuLabel(String day) {
    return 'Day $day';
  }

  @override
  String get dayNoteFormTitleNew => 'New note';

  @override
  String get dayNoteFormTitleEdit => 'Edit note';

  @override
  String get dayNoteDateLabel => 'Day';

  @override
  String get dayNoteTextLabel => 'Note';

  @override
  String get dayNoteColorLabel => 'Colour';

  @override
  String get dayNoteColorNone => 'No colour';

  @override
  String get dayNoteColorChart1 => 'Violet';

  @override
  String get dayNoteColorChart3 => 'Blue';

  @override
  String get dayNoteColorChart5 => 'Cyan';

  @override
  String get dayNoteColorChart6 => 'Indigo';

  @override
  String get dayNoteColorChart7 => 'Magenta';

  @override
  String get dayNoteColorChart8 => 'Pink';

  @override
  String get dayNoteTextRequired => 'Enter the note';

  @override
  String dayNoteTextTooLong(int max) {
    return 'At most $max characters';
  }

  @override
  String get dayNoteDeleteTitle => 'Delete this note?';

  @override
  String get dayNoteDeleteBody => 'This note will be removed from the book.';

  @override
  String get dayNoteGoneTitle => 'This note is gone';

  @override
  String get dayNoteGoneBody => 'The note was deleted.';

  @override
  String dayNoteCardSpoken(String text) {
    return 'Note: $text';
  }

  @override
  String get dayNoteCardEditHint => 'Tap to edit the note';

  @override
  String dayNoteCalendarSpoken(String label) {
    return '$label, has a note';
  }

  @override
  String get dayNoteCalendarIconLabel => 'Has a note';

  @override
  String get dayNotesEmptyTitle => 'No notes yet';

  @override
  String get dayNotesEmptyBody =>
      'Note why a day was unusual, such as “Mum’s birthday”.';

  @override
  String get dayNotesNoMatch => 'No notes match.';

  @override
  String get recordPhotos => 'Photos';

  @override
  String recordPhotosCount(int count) {
    return 'Photos · $count';
  }

  @override
  String get photoSourceTitle => 'Add a receipt photo';

  @override
  String get photoSourceCamera => 'Take a photo';

  @override
  String get photoSourceGallery => 'Choose from the gallery';

  @override
  String get photoReadFailed => 'This photo could not be read.';

  @override
  String photoThumbLabel(int index, int total) {
    return 'Receipt photo $index of $total';
  }

  @override
  String photoRemove(int index) {
    return 'Remove photo $index';
  }

  @override
  String get photoPending => 'Waiting to upload';

  @override
  String get photoFailed => 'Not uploaded';

  @override
  String get photoRetry => 'Retry';

  @override
  String photoRetrySpoken(int index) {
    return 'Retry the upload of photo $index';
  }

  @override
  String get photoLoadFailed =>
      'The photo cannot be shown. Check the connection.';

  @override
  String photoViewerPosition(int index, int total) {
    return 'Photo $index of $total';
  }

  @override
  String get photoViewerPrevious => 'Previous';

  @override
  String get photoViewerNext => 'Next';

  @override
  String get photoViewerSave => 'Save to device';

  @override
  String get photoViewerClose => 'Close';

  @override
  String get photoSaved => 'Photo saved to the device.';

  @override
  String get photoSaveFailed => 'The photo could not be saved.';

  @override
  String get detailPhotosTitle => 'Receipt photos';

  @override
  String get shortcutsMenuItem => 'Keyboard shortcuts';

  @override
  String get shortcutsTitle => 'Keyboard shortcuts';

  @override
  String get skipToTable => 'Skip to the Transactions table';

  @override
  String get shortcutsRowTab =>
      'First Tab stop: skip to the Transactions table';

  @override
  String get shortcutsRowMove => 'Previous or next row of the table';

  @override
  String get shortcutsRowEnds => 'First or last row';

  @override
  String get shortcutsRowPage => 'Back or forward 10 rows';

  @override
  String get shortcutsRowSelect => 'Choose or unchoose the row';

  @override
  String get shortcutsRowOpen => 'Open the transaction details';

  @override
  String get shortcutsRowBar =>
      'From the table to the action bar while rows are chosen';

  @override
  String get shortcutsRowClear => 'Clear the selection';

  @override
  String get shortcutsRowNew => 'New transaction';

  @override
  String get shortcutsRowSearch => 'Go to the search field';

  @override
  String get shortcutsRowSave =>
      'Save in the record form (multi-line note: new line)';

  @override
  String get shortcutsRowSaveAny => 'Save from any field of the record form';

  @override
  String get appLockHeading => 'Security';

  @override
  String get appLockRowLabel => 'Lock app with a PIN';

  @override
  String get appLockRowHelper =>
      'Covers the screen when you leave the app. It is a cover, not encryption.';

  @override
  String get appLockTimeoutLabel => 'Ask for the PIN again';

  @override
  String get appLockTimeoutImmediately => 'Every time I come back';

  @override
  String get appLockTimeoutOneMinute => 'After 1 minute';

  @override
  String get appLockTimeoutFiveMinutes => 'After 5 minutes';

  @override
  String get appLockTimeoutFifteenMinutes => 'After 15 minutes';

  @override
  String get appLockTimeoutOneHour => 'After 1 hour';

  @override
  String get appLockTimeoutFourHours => 'After 4 hours';

  @override
  String get appLockTimeoutOnlyWhenLeaving => 'Only when I leave the app';

  @override
  String get appLockBiometricLabel => 'Unlock with biometrics';

  @override
  String get appLockBiometricHelper =>
      'The fingerprint or face of this device. The PIN still works.';

  @override
  String get appLockBiometricFailed =>
      'This device could not turn biometrics on.';

  @override
  String get appLockBiometricReason => 'Unlock OurMoney';

  @override
  String get appLockSetupTitle => 'Turn on app lock';

  @override
  String get appLockSetupEnterPin => 'Choose a PIN of 4 to 6 digits';

  @override
  String get appLockSetupConfirmPin => 'Enter the PIN again';

  @override
  String get appLockSetupMismatch =>
      'The two entries do not match. Start again.';

  @override
  String get appLockSetupTimeoutTitle => 'How long before asking again?';

  @override
  String get appLockSetupBiometricTitle => 'Use biometrics to unlock?';

  @override
  String get appLockSetupBiometricBody =>
      'You can still enter the PIN at any time.';

  @override
  String get appLockSetupUseBiometric => 'Use biometrics';

  @override
  String get appLockSetupSkipBiometric => 'Not now';

  @override
  String get appLockSetupContinue => 'Continue';

  @override
  String get appLockSetupTurnOn => 'Turn on lock';

  @override
  String get appLockDisableTitle => 'Turn off app lock';

  @override
  String get appLockDisablePrompt => 'Enter the PIN to turn the lock off';

  @override
  String get pinPadConfirm => 'Confirm';

  @override
  String get pinPadDelete => 'Delete last digit';

  @override
  String pinPadEntered(int count, int total) {
    return 'Entered $count of $total';
  }

  @override
  String get pinPadFieldLabel => 'PIN';

  @override
  String get pinPadBiometricKey => 'Unlock with biometrics';

  @override
  String get pinWrong => 'Wrong PIN';

  @override
  String pinWaiting(int seconds) {
    return 'Too many wrong tries. Try again in $seconds seconds.';
  }

  @override
  String get lockScreenTitle => 'Enter your PIN to open OurMoney';

  @override
  String get lockForgotPin => 'Forgot PIN?';

  @override
  String get lockForgotBody =>
      'You will sign in again to set a new PIN. Your data on this device, including transactions that are not synced yet, stays.';

  @override
  String get lockForgotConfirm => 'Sign in again to set a new PIN';

  @override
  String get lockForgotBack => 'Back';

  @override
  String get lockForgotFailed => 'Could not sign out. Please try again.';

  @override
  String get reminderHeading => 'Reminder';

  @override
  String get reminderRowLabel => 'Daily reminder to record';

  @override
  String get reminderRowHelper =>
      'A notification every day at the time you choose. It works offline.';

  @override
  String get reminderTimeLabel => 'Reminder time';

  @override
  String get reminderDeniedHelper =>
      'Notifications are blocked for OurMoney. Allow them in your phone\'s system settings, then come back to turn this on.';

  @override
  String get reminderSaveFailed => 'Could not save the setting';

  @override
  String get reminderNotificationTitle => 'Time to record';

  @override
  String get reminderNotificationBody =>
      'Take a moment to record today\'s transactions.';

  @override
  String get reminderNotificationAction => 'Record now';

  @override
  String get reminderWebHelper =>
      'A notification every day at the time you choose. It may be late or not arrive, and needs the network at that time.';

  @override
  String get reminderDeniedWebHelper =>
      'Notifications are blocked for OurMoney in your browser. Allow them in the browser\'s site settings, then come back to turn this on.';

  @override
  String get reminderNeedsHomeScreenHelper =>
      'Safari on iPhone sends reminders only to apps added to the Home Screen. Tap Share, choose \"Add to Home Screen\", then open OurMoney from the Home Screen to turn this on.';

  @override
  String get reminderUnsupportedBrowserHelper =>
      'This browser cannot receive reminder notifications. On iPhone it needs iOS 16.4 or later.';

  @override
  String get viewerCannotRecord => 'The Viewer role cannot record transactions';

  @override
  String get widgetExpenseText => 'Expense';

  @override
  String get widgetIncomeText => 'Income';

  @override
  String get widgetTransferText => 'Transfer';

  @override
  String get widgetExpenseLabel => 'Record expense';

  @override
  String get widgetIncomeLabel => 'Record income';

  @override
  String get widgetTransferLabel => 'Record transfer';

  @override
  String get widgetViewOnly => 'View only';

  @override
  String widgetTemplateLabel(String name) {
    return 'Record with template $name';
  }

  @override
  String widgetTotalsPeriod(String range) {
    return 'This Period · $range';
  }

  @override
  String get widgetTotalsLocked => 'Unlock to view';

  @override
  String widgetTotalsDescription(
    String income,
    String expense,
    String remaining,
  ) {
    return 'Income this Period $income, expense this Period $expense, remaining $remaining';
  }

  @override
  String get quickNotificationHeading => 'Quick record';

  @override
  String get quickNotificationRowLabel => 'Quick record notification';

  @override
  String get quickNotificationRowHelper =>
      'Shows in the notification shade so you can record without finding the app. It has the app name and three buttons only, no amounts.';

  @override
  String get quickNotificationDeniedHelper =>
      'Notifications are blocked for OurMoney (or its Quick record channel). Allow them in the system settings, then come back to turn this on.';

  @override
  String get quickNotificationOpenSettings => 'Open system settings';

  @override
  String get quickNotificationBody => 'Tap to record a transaction';

  @override
  String get quickTileLabel => 'Add expense';

  @override
  String get quickTileRowLabel => 'Add tile to Quick Settings';

  @override
  String get quickTileRowHelper =>
      'Pull down the Quick Settings panel and tap the tile to open the expense form.';

  @override
  String get quickTileManualTitle => 'Add the expense tile';

  @override
  String get quickTileManualBody =>
      'Pull down the Quick Settings panel, tap the pencil (Edit), find the \"Add expense\" tile and drag it into the panel.';

  @override
  String get quickTileManualClose => 'Got it';

  @override
  String get announcementHeading => 'Notifications';

  @override
  String get announcementRowLabel => 'News from OurMoney';

  @override
  String get announcementRowHelper =>
      'News and offers from OurMoney. They never contain your ledger data.';

  @override
  String get announcementPermissionNeeded =>
      'Allow notifications to get news from OurMoney';

  @override
  String get announcementPermissionExplain =>
      'OurMoney needs the notification permission to send news and offers. Notifications never contain your ledger data.';

  @override
  String get announcementPermissionLater => 'Not now';

  @override
  String get announcementPermissionContinue => 'Continue';

  @override
  String get announcementChannelName => 'Announcements';

  @override
  String announcementBannerSemantics(String title, String body) {
    return 'News from OurMoney. $title. $body';
  }

  @override
  String get announcementDismiss => 'Dismiss announcement';

  @override
  String get announcementNeedsHomeScreenHelper =>
      'Safari on iPhone sends notifications only to apps added to the Home Screen. Add OurMoney to the Home Screen and open it from there. The banner on Home still shows.';

  @override
  String get announcementUnsupportedBrowserHelper =>
      'This browser cannot receive push notifications. On iPhone it needs iOS 16.4 or later. The banner on Home still shows.';

  @override
  String get announcementDeniedHelper =>
      'Notifications are blocked for OurMoney. Allow them in your phone\'s system settings, then come back to turn this on.';

  @override
  String get announcementDeniedWebHelper =>
      'Notifications are blocked for OurMoney in your browser. Allow them in the browser\'s site settings, then come back to turn this on.';

  @override
  String get settingsIncomeExpenseColorsRow => 'Income/Expense colors';

  @override
  String get incomeExpenseColorsTitle => 'Income/Expense colors';

  @override
  String get incomeExpenseColorsDefaultLabel => 'Default';

  @override
  String get incomeExpenseColorsPairGreenRed => 'Income green, Expense red';

  @override
  String get incomeExpenseColorsPairBlueRed => 'Income blue, Expense red';

  @override
  String get incomeExpenseColorsPairRedGreen => 'Income red, Expense green';

  @override
  String get incomeExpenseColorsPairTealOrange => 'Income teal, Expense orange';

  @override
  String get incomeExpenseColorsPairBlueOrange => 'Income blue, Expense orange';

  @override
  String get incomeExpenseColorsReset => 'Restore default';

  @override
  String get settingsBookOpeningViewRow => 'Book opening view';

  @override
  String get settingsWidgetOpacityRow => 'Widget transparency';

  @override
  String get settingsClearNoteSuggestionsRow => 'Clear note suggestions';

  @override
  String get settingsClearNoteSuggestionsMessage =>
      'This only clears your own note suggestions. Notes on transactions and other members\' suggestions are not deleted. The Note field will suggest again from the notes you use afterwards.';

  @override
  String get settingsClearNoteSuggestionsConfirm => 'Clear suggestions';

  @override
  String get settingsAiConnectionsRow => 'AI connections';

  @override
  String get aiConnectionsTitle => 'AI connections';

  @override
  String get aiConnectionsEnableLabel =>
      'Allow AI connections in this household';

  @override
  String get aiConnectionsEnableHelper =>
      'When on, each member can connect their own AI to read the ledger within what they can see. When off, every connection of the household stops at once.';

  @override
  String get aiConnectionsOwnerOnly =>
      'Only the owner can turn this on or off.';

  @override
  String get aiConnectionsOffMessage =>
      'AI connections are off in this household. Ask the owner to turn them on to create a connection code.';

  @override
  String get aiConnectionsCreate => 'Create connection code';

  @override
  String get aiConnectionsListHeading => 'Your connections';

  @override
  String get aiConnectionsEmpty => 'You have no connections yet.';

  @override
  String get aiConnectionsLoading => 'Loading connections…';

  @override
  String get aiConnectionsRetry => 'Try again';

  @override
  String aiConnectionsExpires(String date) {
    return 'Expires $date';
  }

  @override
  String aiConnectionsLastUsed(String date) {
    return 'Last used $date';
  }

  @override
  String get aiConnectionsNeverUsed => 'Never used';

  @override
  String get aiConnectionsRevoke => 'Revoke';

  @override
  String get aiConnectionsRevokeTitle => 'Revoke this connection?';

  @override
  String get aiConnectionsRevokeMessage =>
      'The AI using this code can no longer read the ledger. This cannot be undone.';

  @override
  String get aiConnectionsConsentTitle =>
      'Your ledger data goes to your AI provider';

  @override
  String get aiConnectionsConsentBody =>
      'When you connect an AI (for example Claude), the ledger data you can see (accounts, categories, transactions, including notes) is sent to the AI provider you choose, under their policy. OurMoney does not control the data once it is sent. You can revoke the connection at any time.';

  @override
  String get aiConnectionsConsentAccept => 'Agree and continue';

  @override
  String get aiConnectionsNameTitle => 'Create connection code';

  @override
  String get aiConnectionsNameLabel => 'Connection name';

  @override
  String get aiConnectionsNameHint => 'Claude on my laptop';

  @override
  String get aiConnectionsLifetimeLabel => 'Valid for';

  @override
  String aiConnectionsLifetimeDays(int count) {
    return '$count days';
  }

  @override
  String get aiConnectionsCreateConfirm => 'Create code';

  @override
  String get aiConnectionsLimitReached =>
      'You already have 5 live connections. Revoke one, then try again.';

  @override
  String get aiConnectionsRevealTitle => 'Your connection code';

  @override
  String get aiConnectionsRevealWarning =>
      'The code is shown once. After you close this, you cannot see it again. Do not share it.';

  @override
  String get aiConnectionsCopy => 'Copy';

  @override
  String get aiConnectionsCopied => 'Copied';

  @override
  String get aiConnectionsClaudeCodeHeading => 'Claude Code';

  @override
  String get aiConnectionsClaudeCodeHelp => 'Run this command in a terminal:';

  @override
  String get aiConnectionsClaudeDesktopHeading => 'Claude Desktop';

  @override
  String get aiConnectionsClaudeDesktopHelp =>
      'Add this to claude_desktop_config.json, under mcpServers:';

  @override
  String get aiConnectionsDone => 'Done';

  @override
  String proposalBannerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count AI proposals waiting',
      one: '1 AI proposal waiting',
    );
    return '$_temp0';
  }

  @override
  String get proposalsTitle => 'AI proposals';

  @override
  String get proposalsRowLabel => 'AI proposals';

  @override
  String get proposalsEmpty => 'No proposals are waiting.';

  @override
  String get proposalActionCreate => 'Add';

  @override
  String get proposalActionEdit => 'Edit';

  @override
  String get proposalActionDelete => 'Delete';

  @override
  String proposalSource(String app, String time) {
    return '$app · $time';
  }

  @override
  String get proposalSourceUnknownApp => 'AI app';

  @override
  String get proposalConfirm => 'Confirm';

  @override
  String get proposalDismiss => 'Dismiss';

  @override
  String get proposalEditFields => 'Edit before saving';

  @override
  String get proposalConfirmAll => 'Confirm all';

  @override
  String get proposalReviewed => 'I have reviewed it';

  @override
  String get proposalChangedWarning =>
      'This transaction was edited after the AI proposed this. Review the current version before you confirm.';

  @override
  String get proposalCurrentLabel => 'Now';

  @override
  String get proposalBlockTargetGone =>
      'This transaction was deleted, so this cannot be applied.';

  @override
  String get proposalBlockNoPermission =>
      'You can no longer record or change this transaction.';

  @override
  String get proposalBlockAccountGone =>
      'A money account in this proposal can no longer be used.';

  @override
  String get proposalBlockCategoryGone =>
      'The category in this proposal can no longer be used.';

  @override
  String get proposalBlockInvalid => 'This proposal is not valid.';

  @override
  String get proposalDismissedSnack => 'Proposal dismissed';

  @override
  String get proposalUndo => 'Undo';

  @override
  String get proposalSaved => 'Saved';

  @override
  String proposalConfirmAllDone(int count) {
    return 'Saved $count proposals.';
  }

  @override
  String proposalConfirmAllPartial(int done, int skipped) {
    return 'Saved $done proposals; $skipped not applied.';
  }

  @override
  String get proposalEditTitle => 'Edit proposal';

  @override
  String get proposalEditDone => 'Done';

  @override
  String get proposalAmountInvalid => 'Enter a valid amount';

  @override
  String get proposalDeleteSummary => 'Delete this transaction';

  @override
  String editHistoryViaAi(String action) {
    return '$action (via AI)';
  }

  @override
  String get aiConnectionsOauthLabel => 'claude.ai';

  @override
  String get mcpAuthorizeTitle => 'Connect an AI app';

  @override
  String get mcpAuthorizeLoading => 'Loading the request…';

  @override
  String mcpAuthorizeIntro(String app) {
    return '$app wants to connect to your OurMoney ledger.';
  }

  @override
  String mcpAuthorizeRedirect(String host) {
    return 'After you choose, you go back to $host.';
  }

  @override
  String get mcpAuthorizeHouseholdLabel => 'Household';

  @override
  String get mcpAuthorizePermissionsHeading => 'This app will be able to';

  @override
  String get mcpAuthorizeScopeRead => 'Read the ledger within what you can see';

  @override
  String get mcpAuthorizeScopePropose =>
      'Propose changes, which you confirm in OurMoney';

  @override
  String get mcpAuthorizeWarning =>
      'Only allow this if you just started connecting from your AI app.';

  @override
  String get mcpAuthorizeAllow => 'Allow';

  @override
  String get mcpAuthorizeDeny => 'Deny';

  @override
  String get mcpAuthorizeDisabled =>
      'AI connections are off in this household. Ask the owner to turn them on, then try again.';

  @override
  String get mcpAuthorizeNoHousehold =>
      'You are not in a household yet. Create or join one first.';

  @override
  String get mcpAuthorizeExpired =>
      'This request has expired or was already used. Start the connection again from your AI app.';

  @override
  String get mcpAuthorizeDoneAllowed => 'Allowed. Go back to your AI app.';

  @override
  String get mcpAuthorizeDoneDenied => 'You denied the connection.';

  @override
  String get mcpAuthorizeOpenApp => 'Open your AI app';

  @override
  String get mcpAuthorizeGoHome => 'Go to OurMoney';

  @override
  String segmentedControlSelectedSpoken(String name, int index, int count) {
    return '$name, selected, $index of $count';
  }

  @override
  String segmentedControlItemSpoken(String name, int index, int count) {
    return '$name, $index of $count';
  }

  @override
  String get dangerZoneTitle => 'Danger zone';

  @override
  String get householdSettingsPeriodGroup => 'Period and week';

  @override
  String get householdSettingsBookGroup => 'Recording';

  @override
  String get householdSettingsCurrencyGroup => 'Currency';

  @override
  String get dangerZoneLeaveHouseholdConsequence =>
      'You lose access to this household\'s book. Your Private funds here are deleted.';

  @override
  String get dangerZoneDeleteHouseholdConsequence =>
      'Deletes the household and all its data for every member. This cannot be undone.';

  @override
  String get dangerZoneDeleteAccountConsequence =>
      'Deletes your sign-in and your data for good. This cannot be undone.';
}
