import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('vi'),
    Locale('en'),
  ];

  /// Settings row, and title of its sheet, for how category icons are coloured (Story 4.21).
  ///
  /// In vi, this message translates to:
  /// **'Màu icon danh mục'**
  String get settingsCategoryIconStyleRow;

  /// Category icon style: one colour per icon family. The default.
  ///
  /// In vi, this message translates to:
  /// **'Theo danh mục'**
  String get categoryIconStyleByCategory;

  /// Explains the category icon style 'by category'.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi danh mục một màu theo icon'**
  String get categoryIconStyleByCategoryHelper;

  /// Category icon style: colours of expense, income and transfer.
  ///
  /// In vi, this message translates to:
  /// **'Theo loại giao dịch'**
  String get categoryIconStyleByKind;

  /// Explains the category icon style 'by transaction type'.
  ///
  /// In vi, this message translates to:
  /// **'Màu theo Chi, Thu và Chuyển khoản'**
  String get categoryIconStyleByKindHelper;

  /// Category icon style: no colour, high contrast.
  ///
  /// In vi, this message translates to:
  /// **'Đơn sắc'**
  String get categoryIconStyleMono;

  /// Explains the category icon style 'single colour'.
  ///
  /// In vi, this message translates to:
  /// **'Không màu, tương phản cao'**
  String get categoryIconStyleMonoHelper;

  /// Label on the default category icon style.
  ///
  /// In vi, this message translates to:
  /// **'Mặc định'**
  String get categoryIconStyleDefaultLabel;

  /// App name shown in the window title and task switcher.
  ///
  /// In vi, this message translates to:
  /// **'OurMoney'**
  String get appTitle;

  /// Text on the splash screen while the app starts.
  ///
  /// In vi, this message translates to:
  /// **'Đang mở sổ…'**
  String get splashLoading;

  /// Error: the action needs an internet connection.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng. Hãy kết nối Internet rồi thử lại.'**
  String get failureNetworkRequired;

  /// Error: the user lacks permission for the action.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không có quyền làm việc này.'**
  String get failurePermissionDenied;

  /// Error: the requested data does not exist.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy dữ liệu. Có thể nó đã bị xoá.'**
  String get failureNotFound;

  /// Error: the data was changed elsewhere at the same time.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu vừa được thay đổi ở nơi khác. Hãy xem lại rồi thử lại.'**
  String get failureConflict;

  /// Error: the server rejected a change during sync.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi này không đồng bộ được. Bạn có thể xem lại trong danh sách Không đồng bộ được.'**
  String get failureSyncRejected;

  /// Error: the input or stored data is not valid.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu chưa hợp lệ. Hãy kiểm tra lại.'**
  String get failureInvalidData;

  /// Error: the user must accept the updated terms again.
  ///
  /// In vi, this message translates to:
  /// **'Điều khoản đã thay đổi. Hãy đồng ý lại để tiếp tục.'**
  String get failureConsentRequired;

  /// Error: the invite is past its end (7 days after it was made).
  ///
  /// In vi, this message translates to:
  /// **'Lời mời này đã hết hạn.'**
  String get failureInviteExpired;

  /// Error: the invite was used already; it works only once.
  ///
  /// In vi, this message translates to:
  /// **'Lời mời này đã được dùng.'**
  String get failureInviteUsed;

  /// Error: the household owner revoked the invite.
  ///
  /// In vi, this message translates to:
  /// **'Chủ hộ đã thu hồi Lời mời này.'**
  String get failureInviteRevoked;

  /// Error: too many wrong invite codes; the user is blocked for a few minutes.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã nhập sai quá nhiều lần. Hãy thử lại sau ít phút.'**
  String get failureTooManyAttempts;

  /// Navigation label of the Home destination (bottom bar and sidebar).
  ///
  /// In vi, this message translates to:
  /// **'Trang chủ'**
  String get navHome;

  /// Navigation label of the Book destination, the list of transactions.
  ///
  /// In vi, this message translates to:
  /// **'Sổ'**
  String get navBook;

  /// Navigation label of the Reports destination.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo'**
  String get navReports;

  /// Navigation label of the Accounts tab (money accounts and funds) in the bottom bar and the sidebar.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản'**
  String get navAccounts;

  /// Label of the button that opens the household and settings hub, the sidebar item and the title of the hub.
  ///
  /// In vi, this message translates to:
  /// **'Hộ và Cài đặt'**
  String get navHouseholdAndSettings;

  /// Accessible label of a bottom bar tab: its name and its place among the tabs.
  ///
  /// In vi, this message translates to:
  /// **'{label}, tab {index} trên {count}'**
  String navTabPosition(String label, int index, int count);

  /// Navigation label and screen title of the money accounts list.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền'**
  String get navMoneyAccounts;

  /// Navigation label and screen title of the funds list.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ'**
  String get navFunds;

  /// Navigation label and screen title of the categories list.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục'**
  String get navCategories;

  /// Sidebar label and screen title of the household and its members.
  ///
  /// In vi, this message translates to:
  /// **'Hộ & Thành viên'**
  String get navHouseholdMembers;

  /// Navigation label and screen title of the settings.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt'**
  String get navSettings;

  /// Accessible label and tooltip of the round [+] button in the middle of the bottom bar.
  ///
  /// In vi, this message translates to:
  /// **'Ghi Giao dịch'**
  String get recordTransaction;

  /// Accessible label of the bottom bar and the sidebar.
  ///
  /// In vi, this message translates to:
  /// **'Điều hướng chính'**
  String get mainNavigation;

  /// Sidebar footer: how many changes on this device are not on the server yet. Hidden when 0.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} thay đổi chờ đồng bộ}}'**
  String pendingSyncCount(int count);

  /// Empty state title on Home before the user has a household.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Hộ'**
  String get emptyHomeTitle;

  /// Empty state text on Home before the user has a household.
  ///
  /// In vi, this message translates to:
  /// **'Khi bạn tạo hoặc tham gia một Hộ, tình hình tiền của cả nhà sẽ hiện ở đây.'**
  String get emptyHomeBody;

  /// Empty state title of the Book when it has no transactions.
  ///
  /// In vi, this message translates to:
  /// **'Sổ còn trống'**
  String get emptyBookTitle;

  /// Empty state text of the Book when it has no transactions.
  ///
  /// In vi, this message translates to:
  /// **'Các Giao dịch của Hộ sẽ hiện ở đây, xếp theo ngày.'**
  String get emptyBookBody;

  /// Empty state title of Reports when there is no data.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có gì để báo cáo'**
  String get emptyReportsTitle;

  /// Empty state text of Reports when there is no data.
  ///
  /// In vi, this message translates to:
  /// **'Khi đã có Giao dịch, báo cáo Thu, Chi và Ngân sách theo Kỳ sẽ hiện ở đây.'**
  String get emptyReportsBody;

  /// Empty state title of the Household hub before the user has a household.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Hộ'**
  String get emptyHouseholdTitle;

  /// Empty state text of the Household hub before the user has a household.
  ///
  /// In vi, this message translates to:
  /// **'Khi bạn tạo hoặc tham gia một Hộ, Thành viên, Tài khoản tiền, Quỹ và Danh mục của Hộ sẽ ở đây.'**
  String get emptyHouseholdBody;

  /// Empty state title of the money accounts list.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Tài khoản tiền'**
  String get emptyMoneyAccountsTitle;

  /// Empty state text of the money accounts list.
  ///
  /// In vi, this message translates to:
  /// **'Tiền mặt, tài khoản ngân hàng, ví điện tử và thẻ của Hộ sẽ hiện ở đây.'**
  String get emptyMoneyAccountsBody;

  /// Empty state title of the funds list.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Quỹ'**
  String get emptyFundsTitle;

  /// Empty state text of the funds list.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ chung của Hộ và Quỹ riêng của bạn sẽ hiện ở đây.'**
  String get emptyFundsBody;

  /// Empty state title of the categories list.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Danh mục'**
  String get emptyCategoriesTitle;

  /// Empty state text of the categories list.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục Thu và Chi của Hộ sẽ hiện ở đây.'**
  String get emptyCategoriesBody;

  /// Empty state title of the household and members screen.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Thành viên'**
  String get emptyHouseholdMembersTitle;

  /// Empty state text of the household and members screen.
  ///
  /// In vi, this message translates to:
  /// **'Khi bạn tạo hoặc tham gia một Hộ, các Thành viên và vai trò của họ sẽ hiện ở đây.'**
  String get emptyHouseholdMembersBody;

  /// Empty state title of the settings screen.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có cài đặt nào'**
  String get emptySettingsTitle;

  /// Empty state text of the settings screen.
  ///
  /// In vi, this message translates to:
  /// **'Ngôn ngữ, cỡ chữ, giao diện sáng hoặc tối và các cài đặt khác sẽ ở đây.'**
  String get emptySettingsBody;

  /// Line under the app name on the sign-in screen.
  ///
  /// In vi, this message translates to:
  /// **'Sổ tiền chung của cả nhà'**
  String get authTagline;

  /// Sign-in screen button: sign in or sign up with a Google account.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục với Google'**
  String get authContinueWithGoogle;

  /// Sign-in screen button and title of the email sign-in screen.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập bằng email'**
  String get authSignInWithEmail;

  /// Sign-in screen button and title of the create-account screen.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tài khoản bằng email'**
  String get authCreateAccountWithEmail;

  /// Label of the email field.
  ///
  /// In vi, this message translates to:
  /// **'Email'**
  String get authEmailLabel;

  /// Label of the password field.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu'**
  String get authPasswordLabel;

  /// Accessible label of the button that shows the typed password.
  ///
  /// In vi, this message translates to:
  /// **'Hiện mật khẩu'**
  String get authShowPassword;

  /// Accessible label of the button that hides the typed password again.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn mật khẩu'**
  String get authHidePassword;

  /// Link on the email sign-in screen to the password reset screen.
  ///
  /// In vi, this message translates to:
  /// **'Quên mật khẩu?'**
  String get authForgotPasswordLink;

  /// Button that signs in with the typed email and password; also offered when an email already has an account.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập'**
  String get authSignIn;

  /// Button that creates the account on the create-account screen.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tài khoản'**
  String get authCreateAccount;

  /// Helper text under the new password field, shown before typing.
  ///
  /// In vi, this message translates to:
  /// **'Tối thiểu 8 ký tự'**
  String get authPasswordHelper;

  /// Error under the new password field when it is shorter than 8 characters.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu cần ít nhất 8 ký tự'**
  String get authPasswordTooShort;

  /// Error under the password field when signing in with an empty password.
  ///
  /// In vi, this message translates to:
  /// **'Hãy nhập mật khẩu'**
  String get authPasswordRequired;

  /// Error under the email field when the email is not well formed.
  ///
  /// In vi, this message translates to:
  /// **'Email không hợp lệ'**
  String get authEmailInvalid;

  /// Error after a failed email sign-in. Never says which part was wrong.
  ///
  /// In vi, this message translates to:
  /// **'Email hoặc mật khẩu không đúng'**
  String get authWrongCredentials;

  /// Error after too many sign-in attempts.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại sau ít phút'**
  String get authTooManyRequests;

  /// Error when creating an account for an email that already has one; followed by Sign in and Forgot password buttons.
  ///
  /// In vi, this message translates to:
  /// **'Email này đã có tài khoản'**
  String get authEmailAlreadyInUse;

  /// Title of the password reset screen and button that opens it.
  ///
  /// In vi, this message translates to:
  /// **'Quên mật khẩu'**
  String get authForgotPasswordTitle;

  /// Button on the password reset screen that sends the reset email.
  ///
  /// In vi, this message translates to:
  /// **'Gửi link đặt lại'**
  String get authSendResetLink;

  /// Shown after asking for a reset link, whether or not the email has an account.
  ///
  /// In vi, this message translates to:
  /// **'Nếu email này có tài khoản, chúng tôi đã gửi link đặt lại'**
  String get authResetLinkSent;

  /// Button that returns to the sign-in screen after sending a reset link.
  ///
  /// In vi, this message translates to:
  /// **'Quay lại đăng nhập'**
  String get authBackToSignIn;

  /// Error when a sign-in action fails because the device is offline; followed by a Try again button.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để đăng nhập'**
  String get authNetworkRequired;

  /// Button that runs the failed sign-in action again.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get authTryAgain;

  /// Error when a sign-in action fails for any other reason.
  ///
  /// In vi, this message translates to:
  /// **'Không đăng nhập được. Hãy thử lại.'**
  String get authUnknownError;

  /// Error when signing in again (before deleting) with another account than the signed-in one.
  ///
  /// In vi, this message translates to:
  /// **'Hãy đăng nhập bằng đúng tài khoản đang dùng.'**
  String get authWrongAccount;

  /// Web only: checkbox on the sign-in screen for a computer other people also use.
  ///
  /// In vi, this message translates to:
  /// **'Máy dùng chung'**
  String get authSharedDevice;

  /// Web only: explanation under the shared computer checkbox.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu dữ liệu trên máy này; tải lại hoặc đóng trang là đăng xuất.'**
  String get authSharedDeviceDescription;

  /// Title of the consent screen (S2), shown after the first sign-in and whenever the terms change.
  ///
  /// In vi, this message translates to:
  /// **'Đồng ý xử lý dữ liệu cá nhân'**
  String get consentTitle;

  /// Consent screen: which sensitive personal data the app processes.
  ///
  /// In vi, this message translates to:
  /// **'OurMoney xử lý dữ liệu cá nhân nhạy cảm của bạn: lịch sử giao dịch (số tiền, ngày, ghi chú, Danh mục) và thông tin tài khoản (Tài khoản tiền, số dư, email đăng nhập).'**
  String get consentSensitiveData;

  /// Consent screen: heading of the paragraph on the purpose of the processing.
  ///
  /// In vi, this message translates to:
  /// **'Dùng vào việc gì'**
  String get consentPurposeHeading;

  /// Consent screen: the purpose of the processing.
  ///
  /// In vi, this message translates to:
  /// **'Để ghi chép, đồng bộ và hiển thị sổ tiền của Hộ cho bạn và những Thành viên bạn cho phép, trên mọi thiết bị bạn đăng nhập.'**
  String get consentPurposeBody;

  /// Consent screen: heading of the paragraph on where the data is stored.
  ///
  /// In vi, this message translates to:
  /// **'Lưu ở đâu'**
  String get consentStorageHeading;

  /// Consent screen: where the data is stored (outside Vietnam).
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu được lưu trên Google Firebase tại Singapore, tức là được chuyển ra ngoài Việt Nam. Số liệu sử dụng và báo lỗi, nếu bạn bật, cũng được lưu ngoài Việt Nam.'**
  String get consentStorageBody;

  /// Consent screen: link that opens the privacy policy in the browser.
  ///
  /// In vi, this message translates to:
  /// **'Đọc chính sách bảo mật'**
  String get consentPolicyLink;

  /// Snackbar when the privacy policy link has no address or the browser could not open it.
  ///
  /// In vi, this message translates to:
  /// **'Chưa mở được chính sách bảo mật. Hãy thử lại sau.'**
  String get consentPolicyUnavailable;

  /// Consent screen: heading of the group of optional switches.
  ///
  /// In vi, this message translates to:
  /// **'Không bắt buộc'**
  String get consentOptionalHeading;

  /// Consent screen: optional switch for usage statistics (Analytics). Off by default.
  ///
  /// In vi, this message translates to:
  /// **'Gửi số liệu sử dụng ẩn danh'**
  String get consentAnalyticsTitle;

  /// Consent screen: explanation under the usage statistics switch.
  ///
  /// In vi, this message translates to:
  /// **'Giúp chúng tôi biết tính năng nào được dùng. Không kèm số tiền, ghi chú hay tên Tài khoản tiền, Danh mục, Quỹ.'**
  String get consentAnalyticsBody;

  /// Consent screen: optional switch for error reports. Off by default.
  ///
  /// In vi, this message translates to:
  /// **'Gửi báo lỗi'**
  String get consentErrorReportsTitle;

  /// Consent screen: explanation under the error reports switch.
  ///
  /// In vi, this message translates to:
  /// **'Khi app gặp lỗi, gửi loại lỗi và vị trí trong code để chúng tôi sửa. Không kèm dữ liệu tài chính của bạn.'**
  String get consentErrorReportsBody;

  /// Consent screen: sentence right above the main button saying that tapping it is the required core consent. Quotes the consentAgree label.
  ///
  /// In vi, this message translates to:
  /// **'Chạm “Đồng ý và tiếp tục” là bạn đồng ý cho OurMoney xử lý dữ liệu nêu trên để cung cấp dịch vụ. Việc này bắt buộc để dùng OurMoney.'**
  String get consentCoreNote;

  /// Consent screen: legal note that the Vietnamese text is the binding one.
  ///
  /// In vi, this message translates to:
  /// **'Nếu bản tiếng Việt và bản tiếng Anh khác nhau, bản tiếng Việt có giá trị.'**
  String get consentVietnamesePrevails;

  /// Consent screen: the main button; records the consent and opens the app.
  ///
  /// In vi, this message translates to:
  /// **'Đồng ý và tiếp tục'**
  String get consentAgree;

  /// Consent screen error when saving the consent fails because the device is offline; followed by a Try again button.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để lưu lựa chọn của bạn.'**
  String get consentNetworkRequired;

  /// Consent screen error when saving the consent fails for any other reason.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được lựa chọn của bạn. Hãy thử lại.'**
  String get consentSaveFailed;

  /// Settings screen: heading of the section where the user picks the app language.
  ///
  /// In vi, this message translates to:
  /// **'Ngôn ngữ'**
  String get settingsLanguageHeading;

  /// Name of the Vietnamese language, always written in Vietnamese so a Vietnamese speaker finds it in any language.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Việt'**
  String get languageVietnamese;

  /// Name of the English language, always written in English so an English speaker finds it in any language.
  ///
  /// In vi, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Settings screen: heading of the section with appearance (light/dark) and text size.
  ///
  /// In vi, this message translates to:
  /// **'Hiển thị'**
  String get settingsDisplayHeading;

  /// Settings screen: label above the light, dark and system choices.
  ///
  /// In vi, this message translates to:
  /// **'Giao diện'**
  String get settingsThemeLabel;

  /// Settings screen: appearance choice that follows the device's light or dark setting.
  ///
  /// In vi, this message translates to:
  /// **'Theo hệ thống'**
  String get settingsThemeSystem;

  /// Settings screen: appearance choice that is always light.
  ///
  /// In vi, this message translates to:
  /// **'Sáng'**
  String get settingsThemeLight;

  /// Settings screen: appearance choice that is always dark.
  ///
  /// In vi, this message translates to:
  /// **'Tối'**
  String get settingsThemeDark;

  /// Settings screen: label of the text size control.
  ///
  /// In vi, this message translates to:
  /// **'Cỡ chữ'**
  String get settingsTextSizeLabel;

  /// Settings screen: switch that makes the app follow the device (or browser) text size; when off, a slider sets the size.
  ///
  /// In vi, this message translates to:
  /// **'Theo cỡ chữ của hệ thống'**
  String get settingsTextSizeSystem;

  /// Settings screen: the chosen text size in percent, shown next to the slider and read by screen readers.
  ///
  /// In vi, this message translates to:
  /// **'{percent}%'**
  String settingsTextSizeValue(int percent);

  /// Settings screen: label above a sample line showing how amounts and dates look with the current settings.
  ///
  /// In vi, this message translates to:
  /// **'Xem trước'**
  String get settingsPreviewLabel;

  /// Settings screen: sample line with an amount and a date formatted in the current language.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: {amount}, ngày {date}'**
  String settingsPreviewSample(String amount, String date);

  /// Settings screen: message when the server refused to save a setting.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được cài đặt. Hãy thử lại.'**
  String get settingsSaveFailed;

  /// Button that closes a dialog without doing anything.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ'**
  String get commonCancel;

  /// Sign-out row in Settings, account menu item in the sidebar, and the confirm button of the sign-out dialog.
  ///
  /// In vi, this message translates to:
  /// **'Đăng xuất'**
  String get signOutAction;

  /// Sign-out dialog title when every change is synced.
  ///
  /// In vi, this message translates to:
  /// **'Đăng xuất khỏi máy này?'**
  String get signOutTitle;

  /// Sign-out dialog body: signing out removes the data kept on this device; it stays on the server.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu của bạn trên máy này sẽ được xoá. Mọi thứ vẫn còn trên máy chủ và được tải lại khi bạn đăng nhập.'**
  String get signOutBody;

  /// Sign-out dialog title when some changes on this device are not on the server yet.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{Còn {count} thay đổi chưa đồng bộ}}'**
  String signOutPendingTitle(int count);

  /// Sign-out dialog body when some changes are not synced: the app syncs them first, then signs out.
  ///
  /// In vi, this message translates to:
  /// **'Các thay đổi này chưa lên máy chủ. Đăng xuất bây giờ sẽ làm mất chúng, nên app đồng bộ xong rồi mới đăng xuất.'**
  String get signOutPendingBody;

  /// Sign-out dialog button when some changes are not synced: wait for them to sync, then sign out.
  ///
  /// In vi, this message translates to:
  /// **'Đồng bộ rồi đăng xuất'**
  String get signOutSyncThenSignOut;

  /// Sign-out dialog progress line while waiting for the remaining changes to sync.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{Đang đồng bộ, còn {count} thay đổi. App sẽ đăng xuất khi xong.}}'**
  String signOutSyncing(int count);

  /// Sign-out dialog progress line while signing out and clearing the device.
  ///
  /// In vi, this message translates to:
  /// **'Đang đăng xuất…'**
  String get signOutInProgress;

  /// Sign-out dialog error line when signing out failed; the user is still signed in.
  ///
  /// In vi, this message translates to:
  /// **'Không đăng xuất được. Hãy thử lại.'**
  String get signOutFailed;

  /// Settings screen: heading of the account section (sign-in email, sign out).
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản'**
  String get settingsAccountHeading;

  /// Settings screen: label above the email the user signed in with.
  ///
  /// In vi, this message translates to:
  /// **'Email đăng nhập'**
  String get settingsSignedInEmail;

  /// Sidebar footer: tooltip and screen reader label of the button that opens the account menu.
  ///
  /// In vi, this message translates to:
  /// **'Menu tài khoản'**
  String get accountMenuLabel;

  /// Button that closes a sheet or panel.
  ///
  /// In vi, this message translates to:
  /// **'Đóng'**
  String get commonClose;

  /// S5 title: asks Safari users on iPhone to add the web app to the Home Screen.
  ///
  /// In vi, this message translates to:
  /// **'Thêm OurMoney vào màn hình chính'**
  String get homeScreenHintTitle;

  /// S5: one line under the title saying what adding to the Home Screen gives.
  ///
  /// In vi, this message translates to:
  /// **'Mở OurMoney như một app, ngay từ màn hình chính của iPhone.'**
  String get homeScreenHintIntro;

  /// S5 step 1: tap Safari's Share button; describes its icon and says it is in the "•••" menu from iOS 26.
  ///
  /// In vi, this message translates to:
  /// **'Chạm nút Chia sẻ (ô vuông có mũi tên lên) của Safari. Từ iOS 26, nút này nằm trong menu \"•••\".'**
  String get homeScreenHintStepShare;

  /// S5 step 2: choose the Add to Home Screen action; uses the exact label iOS shows in Vietnamese ("Thêm vào MH chính").
  ///
  /// In vi, this message translates to:
  /// **'Chọn \"Thêm vào MH chính\". Không thấy thì cuộn xuống danh sách.'**
  String get homeScreenHintStepAdd;

  /// S5 step 3: confirm with Add, then open the app from the new icon.
  ///
  /// In vi, this message translates to:
  /// **'Chạm \"Thêm\", rồi mở OurMoney từ biểu tượng mới.'**
  String get homeScreenHintStepConfirm;

  /// S5: heading over the reasons to add the app to the Home Screen.
  ///
  /// In vi, this message translates to:
  /// **'Vì sao nên thêm'**
  String get homeScreenHintWhyHeading;

  /// S5 reason 1: Safari may delete unsynced changes after 7 days without a visit, unless the app is on the Home Screen.
  ///
  /// In vi, this message translates to:
  /// **'Nếu 7 ngày không mở OurMoney trên Safari, Safari có thể xoá các thay đổi chưa đồng bộ trên máy này. Mở từ màn hình chính thì không bị giới hạn này.'**
  String get homeScreenHintWhyData;

  /// S5 reason 2: reminders to record only work once the app is on the Home Screen.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc ghi sổ chỉ chạy khi OurMoney đã có trên màn hình chính.'**
  String get homeScreenHintWhyReminders;

  /// S7 title: this app version is below the minimum and must be updated.
  ///
  /// In vi, this message translates to:
  /// **'Cần cập nhật OurMoney'**
  String get updateRequiredTitle;

  /// S7: says this version can no longer be used and must be updated to continue.
  ///
  /// In vi, this message translates to:
  /// **'Bản OurMoney này đã cũ và không dùng được nữa. Cập nhật lên bản mới để tiếp tục.'**
  String get updateRequiredBody;

  /// S7: the running app version and the lowest version allowed.
  ///
  /// In vi, this message translates to:
  /// **'Bản đang dùng: {current} · Bản tối thiểu: {minimum}'**
  String updateRequiredVersions(String current, String minimum);

  /// S7 main button on Android: opens the app's Google Play page.
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật trên Google Play'**
  String get updateRequiredActionAndroid;

  /// S7 main button on web: reloads the page into the newest version.
  ///
  /// In vi, this message translates to:
  /// **'Tải lại để cập nhật'**
  String get updateRequiredActionWeb;

  /// S7 on web: other open tabs or windows of the app keep the old version; close them, then reload.
  ///
  /// In vi, this message translates to:
  /// **'Nếu OurMoney đang mở ở tab hoặc cửa sổ khác, hãy đóng chúng rồi tải lại.'**
  String get updateRequiredWebTabsHint;

  /// S7 on Android: shown under the button when Google Play could not be opened.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được Google Play. Hãy mở Google Play và tìm OurMoney.'**
  String get updateRequiredOpenFailed;

  /// S3 title: create the user's first household.
  ///
  /// In vi, this message translates to:
  /// **'Tạo Hộ'**
  String get createHouseholdTitle;

  /// S3: one line under the title saying what a household is and that the user becomes its owner.
  ///
  /// In vi, this message translates to:
  /// **'Hộ là sổ tiền chung của cả nhà. Bạn sẽ là Chủ hộ và mời Thành viên sau.'**
  String get createHouseholdIntro;

  /// S3: label of the household name field.
  ///
  /// In vi, this message translates to:
  /// **'Tên Hộ'**
  String get createHouseholdNameLabel;

  /// S3: helper text under the household name field, an example name.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: Nhà Minh'**
  String get createHouseholdNameHelper;

  /// S3: error under the name field when it is empty or only spaces.
  ///
  /// In vi, this message translates to:
  /// **'Hãy nhập tên Hộ'**
  String get createHouseholdNameEmpty;

  /// S3: error under the name field when the name is too long.
  ///
  /// In vi, this message translates to:
  /// **'Tên Hộ tối đa {max} ký tự'**
  String createHouseholdNameTooLong(int max);

  /// S3: label of the choice of the day of the month each period starts on (1 to 28).
  ///
  /// In vi, this message translates to:
  /// **'Ngày bắt đầu Kỳ'**
  String get createHouseholdPeriodLabel;

  /// S3: helper text under the period start day choice.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi Kỳ dài một tháng, tính từ ngày này, ví dụ ngày nhận lương.'**
  String get createHouseholdPeriodHelper;

  /// S3 and S23: one choice of the period start day; on S23 also the value of the period start row.
  ///
  /// In vi, this message translates to:
  /// **'Ngày {day}'**
  String createHouseholdPeriodDay(int day);

  /// S3: label of the choice of the household's main currency.
  ///
  /// In vi, this message translates to:
  /// **'Tiền chính'**
  String get createHouseholdCurrencyLabel;

  /// Name of the Vietnamese dong with its symbol, in a currency choice.
  ///
  /// In vi, this message translates to:
  /// **'Đồng Việt Nam (₫)'**
  String get currencyNameVnd;

  /// Name of the US dollar with its symbol, in a currency choice.
  ///
  /// In vi, this message translates to:
  /// **'Đô la Mỹ (US\$)'**
  String get currencyNameUsd;

  /// Name of the euro with its symbol, in a currency choice.
  ///
  /// In vi, this message translates to:
  /// **'Euro (€)'**
  String get currencyNameEur;

  /// S3: the main button; creates the household and opens its Home.
  ///
  /// In vi, this message translates to:
  /// **'Tạo Hộ'**
  String get createHouseholdSubmit;

  /// S3 error when creating the household fails because the device is offline; followed by a Try again button.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để tạo Hộ'**
  String get createHouseholdNetworkRequired;

  /// S3 error when creating the household fails for any other reason.
  ///
  /// In vi, this message translates to:
  /// **'Không tạo được Hộ. Hãy thử lại.'**
  String get createHouseholdFailed;

  /// S3: text button for users who were invited to an existing household; opens S4 (join with an invite code).
  ///
  /// In vi, this message translates to:
  /// **'Tôi có mã mời'**
  String get createHouseholdHaveInvite;

  /// S4: title of the screen that joins a household with an invite link or code.
  ///
  /// In vi, this message translates to:
  /// **'Vào Hộ bằng Lời mời'**
  String get joinTitle;

  /// S4: line under the title, before the code is checked.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã mời Chủ hộ gửi cho bạn, hoặc mở link mời.'**
  String get joinIntro;

  /// S4: helper text under the invite code field.
  ///
  /// In vi, this message translates to:
  /// **'Có thể dán cả link mời'**
  String get joinCodeHelper;

  /// S4: the main button while entering a code; checks the invite.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get joinContinue;

  /// S4: error under the invite code field for a code that does not exist (or cannot be a code).
  ///
  /// In vi, this message translates to:
  /// **'Mã không đúng hoặc đã hết hạn'**
  String get joinCodeWrong;

  /// S4: shown after the reason when an invite expired, was used or was revoked.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi Chủ hộ gửi Lời mời mới.'**
  String get joinAskOwner;

  /// S4 error when checking or using the invite fails because the device is offline; followed by a Try again button.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để nhận Lời mời'**
  String get joinNetworkRequired;

  /// S4 error when checking or using the invite fails for any other reason.
  ///
  /// In vi, this message translates to:
  /// **'Không nhận được Lời mời. Hãy thử lại.'**
  String get joinFailed;

  /// S4: what the invite leads to, once checked: household name and the role the user gets.
  ///
  /// In vi, this message translates to:
  /// **'Bạn được mời vào Hộ \"{household}\" với Vai trò {role}.'**
  String joinInvited(String household, String role);

  /// S4: the main button once the invite is checked; joins the household and opens its Home.
  ///
  /// In vi, this message translates to:
  /// **'Vào Hộ'**
  String get joinAction;

  /// S4: goes back to the invite code field.
  ///
  /// In vi, this message translates to:
  /// **'Dùng mã khác'**
  String get joinUseAnotherCode;

  /// S4: the user is already a member of the household the invite leads to; household name.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã ở trong Hộ \"{household}\".'**
  String joinAlreadyMember(String household);

  /// S4: the main button when the user is already a member; opens Home of that household.
  ///
  /// In vi, this message translates to:
  /// **'Mở Hộ'**
  String get joinOpenHousehold;

  /// S4, for a user without a household: leaves S4 for S3 (create a household).
  ///
  /// In vi, this message translates to:
  /// **'Tạo Hộ mới'**
  String get joinCreateHousehold;

  /// Role of the member who owns and manages the household.
  ///
  /// In vi, this message translates to:
  /// **'Chủ hộ'**
  String get roleOwner;

  /// Role of a member who records transactions.
  ///
  /// In vi, this message translates to:
  /// **'Người ghi'**
  String get roleEditor;

  /// Role of a member who can only read.
  ///
  /// In vi, this message translates to:
  /// **'Người xem'**
  String get roleViewer;

  /// Screen reader label of the household switcher; name is the household name.
  ///
  /// In vi, this message translates to:
  /// **'Hộ: {name}'**
  String householdSwitcherLabel(String name);

  /// Screen reader hint of the household switcher: tapping it opens the household list (S9).
  ///
  /// In vi, this message translates to:
  /// **'Đổi Hộ'**
  String get householdSwitcherHint;

  /// S9: title of the household list sheet.
  ///
  /// In vi, this message translates to:
  /// **'Chọn Hộ'**
  String get householdSwitcherTitle;

  /// S9: row after the household list; opens S3 to create another household.
  ///
  /// In vi, this message translates to:
  /// **'Tạo Hộ mới'**
  String get householdSwitcherCreate;

  /// S9: row after the household list; opens S4 with an empty invite code field.
  ///
  /// In vi, this message translates to:
  /// **'Tham gia bằng mã'**
  String get householdSwitcherJoin;

  /// Screen reader label of the read-only role chip next to the household switcher.
  ///
  /// In vi, this message translates to:
  /// **'Vai trò của bạn: {role}'**
  String roleChipLabel(String role);

  /// Home: heading of the Period card.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ này'**
  String get homePeriodHeading;

  /// Home Period card: first and last day of the current period.
  ///
  /// In vi, this message translates to:
  /// **'{start} – {end}'**
  String homePeriodRange(String start, String end);

  /// Home Period card: which day of the period today is, out of how many.
  ///
  /// In vi, this message translates to:
  /// **'Ngày {day}/{count}'**
  String homePeriodDay(int day, int count);

  /// Home Period card: label of the large figure, income minus expense of the period.
  ///
  /// In vi, this message translates to:
  /// **'Còn lại trong Kỳ'**
  String get homePeriodRemaining;

  /// Home Period card: label of the income of the period.
  ///
  /// In vi, this message translates to:
  /// **'Thu'**
  String get homePeriodIncome;

  /// Home Period card: label of the expense of the period.
  ///
  /// In vi, this message translates to:
  /// **'Chi'**
  String get homePeriodExpense;

  /// Home Period card: note that internal transfers are not counted, except transfers counted as expense.
  ///
  /// In vi, this message translates to:
  /// **'Không gồm Chuyển khoản nội bộ, trừ Chuyển khoản tính như Chi'**
  String get homePeriodScopeTransfers;

  /// Home Period card: note that other members' private funds are not counted. Always shown.
  ///
  /// In vi, this message translates to:
  /// **'Không gồm Quỹ riêng của người khác'**
  String get homePeriodScopePrivateFunds;

  /// Scope note under a total: one short line (Story 4.13).
  ///
  /// In vi, this message translates to:
  /// **'Không gồm Chuyển khoản, Quỹ riêng người khác'**
  String get scopeNoteLine;

  /// Scope note of the budgets: one short line.
  ///
  /// In vi, this message translates to:
  /// **'Không gồm Quỹ riêng người khác'**
  String get scopeNoteLinePrivateFunds;

  /// Screen reader label of the info button of a scope note.
  ///
  /// In vi, this message translates to:
  /// **'Giải thích con số'**
  String get scopeNoteInfoLabel;

  /// Title of the sheet or dialog opened by the info button of a scope note.
  ///
  /// In vi, this message translates to:
  /// **'Con số này gồm gì'**
  String get scopeNoteSheetTitle;

  /// Sheet of the scope note: the fee rule.
  ///
  /// In vi, this message translates to:
  /// **'Phí chuyển khoản tính là Chi.'**
  String get scopeNoteFees;

  /// Sheet of the scope note: shown while adjustment transactions are left out of the reports.
  ///
  /// In vi, this message translates to:
  /// **'Đã loại Giao dịch điều chỉnh.'**
  String get scopeNoteAdjustmentsExcluded;

  /// Full scope sentence read by screen readers and shown in the sheet.
  ///
  /// In vi, this message translates to:
  /// **'{transfers}. {privateFunds}.'**
  String scopeNoteSentence(String transfers, String privateFunds);

  /// Screen reader sentence of the totals strip of a period.
  ///
  /// In vi, this message translates to:
  /// **'Thu kỳ này {income}, Chi kỳ này {expense}, Còn lại {remaining}'**
  String summaryStripSpokenPeriod(
    String income,
    String expense,
    String remaining,
  );

  /// Screen reader sentence of the totals strip of a range that is not a period.
  ///
  /// In vi, this message translates to:
  /// **'Thu {income}, Chi {expense}, Còn lại {remaining}'**
  String summaryStripSpoken(String income, String expense, String remaining);

  /// Screen reader sentence of the totals strip of the search or filter results.
  ///
  /// In vi, this message translates to:
  /// **'Tổng của kết quả, {count} Giao dịch khớp. Thu {income}, Chi {expense}, Còn lại {remaining}'**
  String summaryStripResultsSpoken(
    int count,
    String income,
    String expense,
    String remaining,
  );

  /// Home Period card: first line, also the heading of the card.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ này · {range} · Ngày {day}/{count}'**
  String homePeriodEyebrow(String range, int day, int count);

  /// Home: heading of the balances of the money accounts.
  ///
  /// In vi, this message translates to:
  /// **'Số dư'**
  String get homeBalancesHeading;

  /// Home, new household, owner only: button that opens the money accounts screen to create the first one.
  ///
  /// In vi, this message translates to:
  /// **'Tạo Tài khoản tiền'**
  String get homeCreateMoneyAccount;

  /// Home, new household, owner: text under No money accounts yet, above the create button.
  ///
  /// In vi, this message translates to:
  /// **'Thêm tiền mặt, tài khoản ngân hàng, ví điện tử hoặc thẻ của Hộ để bắt đầu ghi sổ.'**
  String get homeNoMoneyAccountsOwnerBody;

  /// Home, new household, members other than the owner: text under No money accounts yet.
  ///
  /// In vi, this message translates to:
  /// **'Chủ hộ chưa tạo Tài khoản tiền.'**
  String get homeNoMoneyAccountsOthersBody;

  /// S21: heading of the list of the household's active members.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên'**
  String get membersHeading;

  /// S21: the signed-in user's own row in the members list, their name followed by (You).
  ///
  /// In vi, this message translates to:
  /// **'{name} (Bạn)'**
  String membersYou(String name);

  /// S21: name shown for a member who has not set a display name.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên chưa đặt tên'**
  String get membersUnnamed;

  /// S21: shown instead of the members list when it cannot be read.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được danh sách Thành viên.'**
  String get membersLoadFailed;

  /// S21, owner only: button that starts making an invite (link and code).
  ///
  /// In vi, this message translates to:
  /// **'Tạo Lời mời'**
  String get inviteCreateAction;

  /// Invite sheet: title of the choice of the role the invited person gets.
  ///
  /// In vi, this message translates to:
  /// **'Mời với Vai trò nào?'**
  String get inviteRoleTitle;

  /// Invite sheet: what a Recorder (editor) can do, under the role name.
  ///
  /// In vi, this message translates to:
  /// **'Xem sổ và ghi Giao dịch'**
  String get inviteRoleEditorDescription;

  /// Invite sheet: what a Viewer can do, under the role name.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ xem sổ'**
  String get inviteRoleViewerDescription;

  /// Invite sheet: shown with a progress ring while the server confirms the new invite.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạo Lời mời…'**
  String get inviteCreating;

  /// Invite sheet error when the server did not confirm the invite in time; followed by a Try again button.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để tạo Lời mời'**
  String get inviteNetworkRequired;

  /// Invite sheet: title once the invite is made, with the role the invited person gets.
  ///
  /// In vi, this message translates to:
  /// **'Lời mời cho {role}'**
  String inviteCreatedTitle(String role);

  /// Invite sheet: label above the invite link.
  ///
  /// In vi, this message translates to:
  /// **'Link'**
  String get inviteLinkLabel;

  /// Invite sheet: label above the invite code.
  ///
  /// In vi, this message translates to:
  /// **'Mã mời'**
  String get inviteCodeLabel;

  /// Invite sheet: the invite works once and expires after a number of days.
  ///
  /// In vi, this message translates to:
  /// **'Dùng một lần, hết hạn sau {days} ngày.'**
  String inviteSingleUse(int days);

  /// Invite sheet: button that opens the system share sheet with the invite message.
  ///
  /// In vi, this message translates to:
  /// **'Chia sẻ'**
  String get inviteShareAction;

  /// Invite sheet: button that copies the invite message to the clipboard.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép'**
  String get inviteCopyAction;

  /// Invite sheet: button that closes the sheet once the invite is made.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get inviteDoneAction;

  /// Snackbar when the system share sheet cannot open; the invite stays on screen and can be copied.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được bảng chia sẻ. Hãy bấm \"Sao chép\" rồi dán vào ứng dụng bạn muốn gửi.'**
  String get inviteShareFailed;

  /// Snackbar after the invite message was copied to the clipboard.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép Lời mời'**
  String get inviteCopied;

  /// Text shared or copied for an invite with a link: household name, role, link, formatted code, days before it expires.
  ///
  /// In vi, this message translates to:
  /// **'Mời bạn vào Hộ \"{household}\" trên OurMoney với Vai trò {role}.\nMở link: {link}\nHoặc nhập mã: {code}\nLời mời dùng một lần, hết hạn sau {days} ngày.'**
  String inviteShareMessage(
    String household,
    String role,
    String link,
    String code,
    int days,
  );

  /// Text shared or copied for an invite without a link (no web address known): household name, role, formatted code, days before it expires.
  ///
  /// In vi, this message translates to:
  /// **'Mời bạn vào Hộ \"{household}\" trên OurMoney với Vai trò {role}.\nNhập mã: {code}\nLời mời dùng một lần, hết hạn sau {days} ngày.'**
  String inviteShareMessageNoLink(
    String household,
    String role,
    String code,
    int days,
  );

  /// S21, owner only: heading of the invites not used, revoked or expired yet.
  ///
  /// In vi, this message translates to:
  /// **'Lời mời đang chờ'**
  String get pendingInvitesHeading;

  /// S21, owner only: shown instead of the pending invites when they cannot be read.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được Lời mời đang chờ.'**
  String get pendingInvitesLoadFailed;

  /// Name of S21 in the household hub row and in its phone top bar (the sidebar keeps Household & members).
  ///
  /// In vi, this message translates to:
  /// **'Thành viên & Lời mời'**
  String get membersAndInvitesTitle;

  /// S21, owner only: shown when no invite is pending.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Lời mời nào đang chờ.'**
  String get pendingInvitesEmpty;

  /// S21: how many days a pending invite still works (rounded up).
  ///
  /// In vi, this message translates to:
  /// **'{days, plural, other{Còn {days} ngày}}'**
  String inviteRemainingDays(int days);

  /// S21: how many hours a pending invite still works, when less than a day is left (rounded up, at least 1).
  ///
  /// In vi, this message translates to:
  /// **'{hours, plural, other{Còn {hours} giờ}}'**
  String inviteRemainingHours(int hours);

  /// S21: button on a pending invite that revokes it, after a confirmation.
  ///
  /// In vi, this message translates to:
  /// **'Thu hồi'**
  String get inviteRevokeAction;

  /// Title of the dialog that confirms revoking an invite.
  ///
  /// In vi, this message translates to:
  /// **'Thu hồi Lời mời?'**
  String get inviteRevokeTitle;

  /// Body of the dialog that confirms revoking an invite: what happens.
  ///
  /// In vi, this message translates to:
  /// **'Link và mã của Lời mời này sẽ không dùng được nữa. Người chưa vào Hộ sẽ cần Lời mời mới.'**
  String get inviteRevokeBody;

  /// Snackbar once the server confirmed the revoke.
  ///
  /// In vi, this message translates to:
  /// **'Đã thu hồi Lời mời'**
  String get inviteRevoked;

  /// Snackbar when the revoke did not reach the server in time; it goes up once there is a connection.
  ///
  /// In vi, this message translates to:
  /// **'Lời mời sẽ bị thu hồi khi có mạng'**
  String get inviteRevokeQueued;

  /// Title of S22 (member details), opened from a member row of S21 by the owner.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết Thành viên'**
  String get memberDetailTitle;

  /// S22, owner only: heading of the two roles (Recorder, Viewer) the member can have.
  ///
  /// In vi, this message translates to:
  /// **'Vai trò'**
  String get memberDetailRoleHeading;

  /// S22: shown instead of the member when they left or were removed, or the link names nobody in the household.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên này không còn trong Hộ.'**
  String get memberDetailGone;

  /// Title of the dialog that confirms changing a member's role; role is the new role.
  ///
  /// In vi, this message translates to:
  /// **'Đổi Vai trò thành {role}?'**
  String changeRoleTitle(String role);

  /// Body of the dialog that confirms making a member a Viewer: what they can no longer do; name is the member's name.
  ///
  /// In vi, this message translates to:
  /// **'{name} sẽ chỉ xem được sổ, không ghi hay sửa Giao dịch được nữa.'**
  String changeRoleToViewerBody(String name);

  /// Body of the dialog that confirms making a member a Recorder: what they can do; name is the member's name.
  ///
  /// In vi, this message translates to:
  /// **'{name} sẽ xem sổ và ghi được Giao dịch.'**
  String changeRoleToEditorBody(String name);

  /// Confirm button of the dialog that changes a member's role.
  ///
  /// In vi, this message translates to:
  /// **'Đổi Vai trò'**
  String get changeRoleAction;

  /// Snackbar on S22 once the server changed the member's role; role is the new role.
  ///
  /// In vi, this message translates to:
  /// **'Đã đổi Vai trò thành {role}'**
  String roleChanged(String role);

  /// Snackbar on S22 when the role change cannot reach the server; followed by a Try again action.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để đổi Vai trò'**
  String get changeRoleNetworkRequired;

  /// S22, owner only: button that hands the household over to this member, after a confirmation.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển quyền Chủ hộ'**
  String get transferOwnershipAction;

  /// Title of the dialog that confirms handing the household over; name is the member's name.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển quyền Chủ hộ cho {name}?'**
  String transferOwnershipTitle(String name);

  /// Body of the dialog that confirms handing the household over: the other member becomes the owner, the user gets the role role (Recorder) and loses the management rights; only the owner can give them back. name is the member's name.
  ///
  /// In vi, this message translates to:
  /// **'{name} sẽ thành Chủ hộ. Bạn sẽ thành {role} và không còn quản lý Thành viên, Lời mời hay cài đặt Hộ. Chỉ Chủ hộ mới trả lại quyền này cho bạn được.'**
  String transferOwnershipBody(String name, String role);

  /// Confirm button of the dialog that hands the household over.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển quyền'**
  String get transferOwnershipConfirm;

  /// Snackbar on S22 when handing the household over cannot reach the server; followed by a Try again action.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để chuyển quyền Chủ hộ'**
  String get transferOwnershipNetworkRequired;

  /// Snackbar anywhere in the app when the user's own role in the household shown changed on the server; role is the new role.
  ///
  /// In vi, this message translates to:
  /// **'Vai trò của bạn giờ là {role}'**
  String yourRoleChanged(String role);

  /// Band at the top of an open form when the user lost the right to write; the form keeps its content but cannot save.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không còn quyền ghi — không lưu được'**
  String get writeAccessLost;

  /// S22, owner only: button that removes this member from the household, after a confirmation.
  ///
  /// In vi, this message translates to:
  /// **'Xoá khỏi Hộ'**
  String get memberRemoveAction;

  /// Title of the dialog that confirms removing a member; name is the member's name.
  ///
  /// In vi, this message translates to:
  /// **'Xoá {name} khỏi Hộ?'**
  String memberRemoveTitle(String name);

  /// Body of the dialog that confirms removing a member: they can no longer read or write the book; their transactions stay with their name; their private funds in this household are deleted for good and nobody can restore them. name is the member's name, said once; the rest refers to them as "người này".
  ///
  /// In vi, this message translates to:
  /// **'{name} sẽ không còn xem hay ghi được sổ của Hộ. Các Giao dịch người này đã ghi vẫn ở lại, kèm tên người ghi. Quỹ riêng của người này trong Hộ này bị xoá hẳn, không ai khôi phục được.'**
  String memberRemoveBody(String name);

  /// Snackbar after a member was removed from the household; name is the member's name.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá {name} khỏi Hộ'**
  String memberRemoved(String name);

  /// Snackbar on S22 when removing a member cannot reach the server; followed by a Try again action.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để xoá Thành viên'**
  String get memberRemoveNetworkRequired;

  /// End of S21: button that takes the user out of the household (or, for the owner, leads to choosing a new owner first).
  ///
  /// In vi, this message translates to:
  /// **'Rời Hộ'**
  String get leaveHouseholdAction;

  /// Title of the dialog that confirms leaving the household; household is the household name.
  ///
  /// In vi, this message translates to:
  /// **'Rời Hộ {household}?'**
  String leaveHouseholdTitle(String household);

  /// Body of the dialog that confirms leaving: no more access to the book; the user's transactions stay; their private funds in this household are deleted for good, nobody (not even the user) can see or restore them; export to a file first to keep them.
  ///
  /// In vi, this message translates to:
  /// **'Bạn sẽ không còn xem hay ghi được sổ của Hộ này. Các Giao dịch bạn đã ghi vẫn ở lại. Quỹ riêng của bạn trong Hộ này sẽ bị xoá hẳn, không ai xem hay khôi phục được, kể cả bạn. Muốn giữ thì hãy xuất ra file trước khi rời Hộ.'**
  String get leaveHouseholdBody;

  /// Snackbar on S21 when leaving the household cannot reach the server; followed by a Try again action.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để rời Hộ'**
  String get leaveHouseholdNetworkRequired;

  /// Title of the sheet the owner gets from Leave household while others are in the household.
  ///
  /// In vi, this message translates to:
  /// **'Chọn Chủ hộ mới'**
  String get leaveOwnerTitle;

  /// Sheet for the owner who wants to leave: hand ownership to another member first; the other members are listed below it.
  ///
  /// In vi, this message translates to:
  /// **'Bạn là Chủ hộ: chuyển quyền Chủ hộ cho một Thành viên khác trước, rồi mới rời Hộ được.'**
  String get leaveOwnerBody;

  /// Title of the screen shown when the user's membership ended while the app was open; household is the household name.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không còn trong Hộ {household}'**
  String householdExitTitle(String household);

  /// Title of the screen shown when the user's membership ended, when the household's name was never seen on this device.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không còn trong một Hộ'**
  String get householdExitTitleUnnamed;

  /// Body of the screen shown when the user's membership ended: the owner removed them or they left on another device; the household's data will be removed from this device.
  ///
  /// In vi, this message translates to:
  /// **'Chủ hộ đã xoá bạn khỏi Hộ này, hoặc bạn đã rời Hộ trên máy khác. Dữ liệu của Hộ này sẽ được xoá khỏi máy.'**
  String get householdExitBody;

  /// Button of the screen shown when the user's membership ended; starts removing the household's data from the device.
  ///
  /// In vi, this message translates to:
  /// **'Đã hiểu'**
  String get householdExitConfirm;

  /// Shown with a progress ring while the household data is removed from the device, after a membership ended.
  ///
  /// In vi, this message translates to:
  /// **'Đang xoá dữ liệu Hộ khỏi máy…'**
  String get householdExitCleaning;

  /// Neutral band under the top bar (or at the top of the content) while the device is offline; also what screen readers hear once when the connection is lost. The app keeps working on the data kept on the device.
  ///
  /// In vi, this message translates to:
  /// **'Offline · sẽ đồng bộ khi có mạng'**
  String get offlineBanner;

  /// Screen-reader announcement, said once, when the device is online again after being offline. Never shown on screen.
  ///
  /// In vi, this message translates to:
  /// **'Đã có mạng'**
  String get onlineAgainAnnouncement;

  /// Sync status at the top of Home: how many transactions on this device are not on the server yet. Hidden when 0; never replaced by an 'all up to date' line.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} Giao dịch chờ đồng bộ}}'**
  String homePendingSyncCount(int count);

  /// Sign-out dialog progress line while waiting for the remaining changes to sync and the device is offline: it waits for a connection.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{Đang chờ có mạng để đồng bộ {count} thay đổi. App sẽ đăng xuất khi xong.}}'**
  String signOutWaitingForNetwork(int count);

  /// Added to the dialog that confirms leaving when changes made in this household on this device are not on the server yet: leaving now drops them.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{Còn {count} thay đổi trong Hộ này chưa đồng bộ. Rời Hộ bây giờ thì các thay đổi này sẽ bị bỏ.}}'**
  String leaveHouseholdPendingBody(int count);

  /// Confirm button of the leave dialog while changes of this household wait to sync: drops them and leaves.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ thay đổi và rời Hộ'**
  String get leaveHouseholdDiscardAndLeave;

  /// Screen shown when the user's membership ended, when changes made in that household on this device never reached the server: they can no longer sync.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} thay đổi trong Hộ này chưa đồng bộ và không thể lên máy chủ nữa.}}'**
  String householdExitPendingBody(int count);

  /// Only button of the screen shown when the membership ended, while changes of that household wait to sync: drops them, then removes the household's data from the device.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{Bỏ {count} thay đổi}}'**
  String householdExitDiscard(int count);

  /// Warning band on every screen in Safari on an iPhone when the oldest change waiting to sync is at least a day old; count is every change waiting.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} Giao dịch chưa đồng bộ hơn 1 ngày. Mở OurMoney khi có mạng để đồng bộ.}}'**
  String staleSyncWarning(int count);

  /// Second sentence of the long-unsynced warning, only in a Safari tab (not from the Home Screen): Safari may delete the data after 7 days without a visit.
  ///
  /// In vi, this message translates to:
  /// **'Safari có thể xoá dữ liệu nếu 7 ngày không mở.'**
  String get staleSyncWarningInTab;

  /// Button of the long-unsynced warning in a Safari tab: opens the steps to add OurMoney to the iPhone Home Screen.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào màn hình chính'**
  String get staleSyncAddToHomeScreen;

  /// Generic save button.
  ///
  /// In vi, this message translates to:
  /// **'Lưu'**
  String get commonSave;

  /// Generic delete button.
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get commonDelete;

  /// Money account type: cash (type line of an account card, type choice in the account form).
  ///
  /// In vi, this message translates to:
  /// **'Tiền mặt'**
  String get accountTypeCash;

  /// Money account type: bank account.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản ngân hàng'**
  String get accountTypeBank;

  /// Money account type: debit card, linked to a bank account.
  ///
  /// In vi, this message translates to:
  /// **'Thẻ ghi nợ'**
  String get accountTypeDebitCard;

  /// Money account type: e-wallet.
  ///
  /// In vi, this message translates to:
  /// **'Ví điện tử'**
  String get accountTypeEWallet;

  /// Money account type: shared fund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ chung'**
  String get accountTypeFund;

  /// Name of the default group of cash accounts, created with the first cash account.
  ///
  /// In vi, this message translates to:
  /// **'Tiền mặt'**
  String get accountGroupDefaultCash;

  /// Name of the default group of bank accounts, created with the first bank account.
  ///
  /// In vi, this message translates to:
  /// **'Ngân hàng'**
  String get accountGroupDefaultBank;

  /// Name of the default group of debit cards, created with the first debit card.
  ///
  /// In vi, this message translates to:
  /// **'Thẻ ghi nợ'**
  String get accountGroupDefaultDebitCard;

  /// Name of the default group of e-wallets, created with the first e-wallet.
  ///
  /// In vi, this message translates to:
  /// **'Ví điện tử'**
  String get accountGroupDefaultEWallet;

  /// Name of the default group of shared funds.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ'**
  String get accountGroupDefaultFund;

  /// Label of the total of every money account, at the top of the money accounts screen and of the Balances block on Home.
  ///
  /// In vi, this message translates to:
  /// **'Tổng'**
  String get moneyAccountsTotal;

  /// Section of the money accounts whose group is missing or deleted.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xếp nhóm'**
  String get accountSectionUngrouped;

  /// Section of the hidden money accounts, at the end of the list, with how many there are.
  ///
  /// In vi, this message translates to:
  /// **'Đã ẩn ({count})'**
  String accountSectionHidden(int count);

  /// Screen reader state of an account group header whose accounts show.
  ///
  /// In vi, this message translates to:
  /// **'đã mở'**
  String get accountSectionExpanded;

  /// Screen reader state of an account group header whose accounts are hidden.
  ///
  /// In vi, this message translates to:
  /// **'đã thu gọn'**
  String get accountSectionCollapsed;

  /// Line under an empty account group, shown to the owner only.
  ///
  /// In vi, this message translates to:
  /// **'Nhóm này chưa có Tài khoản tiền.'**
  String get accountSectionEmpty;

  /// Tag on a money account card whose balance does not count in the totals.
  ///
  /// In vi, this message translates to:
  /// **'Không tính vào tổng'**
  String get accountTagNotInTotal;

  /// Type line of a debit card: the bank account its spending is taken from. A debit card shows no balance of its own.
  ///
  /// In vi, this message translates to:
  /// **'Thẻ ghi nợ · Trừ vào {account}'**
  String accountDebitCardLine(String account);

  /// Tooltip of the menu button of the money accounts screen (owner only).
  ///
  /// In vi, this message translates to:
  /// **'Thao tác khác'**
  String get moneyAccountsActions;

  /// Action and dialog title: create an account group.
  ///
  /// In vi, this message translates to:
  /// **'Tạo nhóm'**
  String get accountGroupCreate;

  /// Action and dialog title: rename an account group.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tên nhóm'**
  String get accountGroupRename;

  /// Action: delete an empty account group.
  ///
  /// In vi, this message translates to:
  /// **'Xoá nhóm'**
  String get accountGroupDelete;

  /// Tooltip of the menu button of an account group header (owner only).
  ///
  /// In vi, this message translates to:
  /// **'Thao tác với nhóm {group}'**
  String accountGroupActions(String group);

  /// Label of the name field of the account group dialog.
  ///
  /// In vi, this message translates to:
  /// **'Tên nhóm'**
  String get accountGroupNameLabel;

  /// Error under the group name field when it is empty.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên nhóm.'**
  String get accountGroupNameEmpty;

  /// Error under the group name field when it is too long.
  ///
  /// In vi, this message translates to:
  /// **'Tên nhóm dài tối đa {max} ký tự.'**
  String accountGroupNameTooLong(int max);

  /// Title of the dialog that confirms deleting an empty account group.
  ///
  /// In vi, this message translates to:
  /// **'Xoá nhóm {group}?'**
  String accountGroupDeleteTitle(String group);

  /// Body of the dialog that confirms deleting an empty account group.
  ///
  /// In vi, this message translates to:
  /// **'Nhóm không còn Tài khoản tiền nào nên xoá được.'**
  String get accountGroupDeleteBody;

  /// Action: enter the mode to reorder account groups and accounts (owner only).
  ///
  /// In vi, this message translates to:
  /// **'Sắp xếp'**
  String get moneyAccountsReorder;

  /// Button that leaves the reorder mode.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get moneyAccountsReorderDone;

  /// Button in reorder mode: move the row one place up.
  ///
  /// In vi, this message translates to:
  /// **'Lên'**
  String get reorderMoveUp;

  /// Button in reorder mode: move the row one place down.
  ///
  /// In vi, this message translates to:
  /// **'Xuống'**
  String get reorderMoveDown;

  /// Screen reader label of the Up button of a row in reorder mode.
  ///
  /// In vi, this message translates to:
  /// **'Đưa {item} lên'**
  String reorderMoveUpLabel(String item);

  /// Screen reader label of the Down button of a row in reorder mode.
  ///
  /// In vi, this message translates to:
  /// **'Đưa {item} xuống'**
  String reorderMoveDownLabel(String item);

  /// Screen reader label of the drag handle of a row in reorder mode.
  ///
  /// In vi, this message translates to:
  /// **'Kéo để đổi chỗ {item}'**
  String reorderDragHandle(String item);

  /// Button in reorder mode: move the money account to another group.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển tới nhóm…'**
  String get accountMoveToGroup;

  /// Title of the list of groups to move a money account to.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển {account} tới nhóm'**
  String accountMoveToGroupTitle(String account);

  /// Button on a hidden money account: show it again in its group and in the pickers.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ ẩn'**
  String get accountUnhide;

  /// Screen reader label of the Unhide button of a hidden money account.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ ẩn {account}'**
  String accountUnhideLabel(String account);

  /// Title of the money account form when editing an account.
  ///
  /// In vi, this message translates to:
  /// **'Sửa Tài khoản tiền'**
  String get accountFormEditTitle;

  /// Label of the account type choice of the money account form.
  ///
  /// In vi, this message translates to:
  /// **'Loại'**
  String get accountFormTypeLabel;

  /// Helper under the account type when editing an account.
  ///
  /// In vi, this message translates to:
  /// **'Không đổi được loại sau khi tạo.'**
  String get accountFormTypeFixed;

  /// Label of the name field of the money account form.
  ///
  /// In vi, this message translates to:
  /// **'Tên'**
  String get accountFormNameLabel;

  /// Error under the account name field when it is empty.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên Tài khoản tiền.'**
  String get accountFormNameEmpty;

  /// Error under the account name field when it is too long.
  ///
  /// In vi, this message translates to:
  /// **'Tên dài tối đa {max} ký tự.'**
  String accountFormNameTooLong(int max);

  /// Label of the read-only currency field of the money account form.
  ///
  /// In vi, this message translates to:
  /// **'Tiền tệ'**
  String get accountFormCurrencyLabel;

  /// Helper under the currency of a new account: it is the main currency.
  ///
  /// In vi, this message translates to:
  /// **'Tiền chính của Hộ.'**
  String get accountFormCurrencyMain;

  /// Helper under the currency of a debit card: it follows its linked account.
  ///
  /// In vi, this message translates to:
  /// **'Theo tài khoản liên kết.'**
  String get accountFormCurrencyLinked;

  /// Helper under the currency when editing an account.
  ///
  /// In vi, this message translates to:
  /// **'Không đổi được tiền tệ sau khi tạo.'**
  String get accountFormCurrencyFixed;

  /// Label of the opening balance field of the money account form.
  ///
  /// In vi, this message translates to:
  /// **'Số dư ban đầu'**
  String get accountFormInitialBalanceLabel;

  /// Helper under the opening balance field.
  ///
  /// In vi, this message translates to:
  /// **'Để trống là 0. Được nhập số âm.'**
  String get accountFormInitialBalanceHelper;

  /// Error under an amount field when the text is not an amount.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền chưa đúng.'**
  String get accountFormAmountInvalid;

  /// Error under an amount field with more decimals than the currency has.
  ///
  /// In vi, this message translates to:
  /// **'Quá nhiều chữ số sau dấu thập phân.'**
  String get accountFormAmountTooManyDigits;

  /// Error under an amount field when the amount is too large.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền quá lớn.'**
  String get accountFormAmountTooLarge;

  /// Label of the group choice of the money account form.
  ///
  /// In vi, this message translates to:
  /// **'Nhóm'**
  String get accountFormGroupLabel;

  /// Group choice that creates the default group of the account type when the account is saved.
  ///
  /// In vi, this message translates to:
  /// **'Nhóm mới: {group}'**
  String accountFormNewGroup(String group);

  /// Switch of the money account form: the balance counts in the totals.
  ///
  /// In vi, this message translates to:
  /// **'Tính vào tổng'**
  String get accountFormIncludeInTotal;

  /// Helper of the Count in total switch.
  ///
  /// In vi, this message translates to:
  /// **'Tắt thì Số dư không cộng vào tổng. Giao dịch vẫn hiện.'**
  String get accountFormIncludeInTotalHelper;

  /// Switch of the money account form (savings, insurance, investment, loan): transfers into the account count as expense.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản tính như Chi'**
  String get accountFormTransferAsExpense;

  /// Helper of the transfer-as-expense switch.
  ///
  /// In vi, this message translates to:
  /// **'Tiền chuyển vào tài khoản này tính là Chi, như khi đóng bảo hiểm. Chuyển khoản ra không tính là Thu.'**
  String get accountFormTransferAsExpenseHelper;

  /// Title of the dialog asked when the transfer-as-expense switch changes.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản tính như Chi'**
  String get accountTransferAsExpenseConfirmTitle;

  /// Body of that dialog: the change applies to old transfers too.
  ///
  /// In vi, this message translates to:
  /// **'Áp cho cả Chuyển khoản cũ, báo cáo sẽ tính lại.'**
  String get accountTransferAsExpenseConfirmBody;

  /// Confirm button of that dialog.
  ///
  /// In vi, this message translates to:
  /// **'Áp dụng'**
  String get accountTransferAsExpenseConfirmAction;

  /// Switch of the money account form: hide the account from the pickers.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn'**
  String get accountFormHidden;

  /// Helper of the Hide switch.
  ///
  /// In vi, this message translates to:
  /// **'Không có trong bộ chọn khi ghi mới. Giao dịch cũ và Số dư giữ nguyên.'**
  String get accountFormHiddenHelper;

  /// Label of the linked bank account choice of a debit card.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản liên kết'**
  String get accountFormLinkedLabel;

  /// Helper of the linked account choice of a debit card.
  ///
  /// In vi, this message translates to:
  /// **'Chi bằng thẻ sẽ trừ vào tài khoản này.'**
  String get accountFormLinkedHelper;

  /// Error under the linked account choice when none is chosen.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tài khoản liên kết.'**
  String get accountFormLinkedEmpty;

  /// Shown instead of the linked account choice when the household has no bank account; the save button is off.
  ///
  /// In vi, this message translates to:
  /// **'Hộ chưa có tài khoản ngân hàng. Hãy tạo một tài khoản ngân hàng trước, rồi gắn thẻ ghi nợ vào đó.'**
  String get accountFormNoBankAccount;

  /// Title of the dialog when closing a form with unsaved changes.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ thay đổi?'**
  String get discardChangesTitle;

  /// Body of the dialog when closing a form with unsaved changes.
  ///
  /// In vi, this message translates to:
  /// **'Những gì bạn vừa nhập sẽ không được lưu.'**
  String get discardChangesBody;

  /// Button that closes the form without saving.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ'**
  String get discardChangesDiscard;

  /// Button that keeps the form open.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục sửa'**
  String get discardChangesKeepEditing;

  /// Account form type choice for a shared fund (the account card's type line says 'Quỹ chung').
  ///
  /// In vi, this message translates to:
  /// **'Quỹ'**
  String get accountTypeChoiceFund;

  /// Button on the funds screen, and title of the account form when creating a fund.
  ///
  /// In vi, this message translates to:
  /// **'Tạo Quỹ'**
  String get fundCreate;

  /// Title of the account form when editing a fund.
  ///
  /// In vi, this message translates to:
  /// **'Sửa Quỹ'**
  String get fundFormEditTitle;

  /// Label of the read-only scope field of the fund form.
  ///
  /// In vi, this message translates to:
  /// **'Phạm vi'**
  String get fundFormScopeLabel;

  /// Value of the scope field of the fund form: a shared fund.
  ///
  /// In vi, this message translates to:
  /// **'Chung'**
  String get fundFormScopeShared;

  /// Helper under the scope field of the fund form.
  ///
  /// In vi, this message translates to:
  /// **'Mọi Thành viên thấy Quỹ chung, Số dư và Giao dịch của nó.'**
  String get fundFormScopeHelper;

  /// Switch of the fund form that archives the fund (hides it from the pickers).
  ///
  /// In vi, this message translates to:
  /// **'Lưu trữ'**
  String get fundFormArchive;

  /// Helper under the archive switch of the fund form.
  ///
  /// In vi, this message translates to:
  /// **'Không ghi được Giao dịch mới vào, ra hay trong Quỹ này. Giao dịch cũ và Số dư giữ nguyên.'**
  String get fundFormArchiveHelper;

  /// Header of the section of archived funds on the funds screen.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu trữ ({count})'**
  String fundsArchivedSection(int count);

  /// Button on an archived fund: bring it back to the list and the pickers.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ lưu trữ'**
  String get fundUnarchive;

  /// Screen reader label of the Unarchive button of an archived fund.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ lưu trữ {fund}'**
  String fundUnarchiveLabel(String fund);

  /// Line on the funds screen when every shared fund is archived.
  ///
  /// In vi, this message translates to:
  /// **'Mọi Quỹ đều đã lưu trữ.'**
  String get fundsAllArchived;

  /// Funds screen empty state body for the owner.
  ///
  /// In vi, this message translates to:
  /// **'Tạo Quỹ chung như \"Quỹ chi tiêu nhà\" để cả nhà thấy Số dư của từng quỹ và ghi chi thẳng từ quỹ.'**
  String get emptyFundsOwnerBody;

  /// Funds screen empty state body for members who are not the owner.
  ///
  /// In vi, this message translates to:
  /// **'Chủ hộ chưa tạo Quỹ chung.'**
  String get emptyFundsOthersBody;

  /// Navigation label and title of the household settings screen (S23).
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt Hộ'**
  String get navHouseholdSettings;

  /// Title of the household settings empty state (not shown while the screen has content).
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt Hộ'**
  String get emptyHouseholdSettingsTitle;

  /// Body of the household settings empty state (not shown while the screen has content).
  ///
  /// In vi, this message translates to:
  /// **'Các cài đặt chung của Hộ sẽ hiện ở đây.'**
  String get emptyHouseholdSettingsBody;

  /// Label of the subcategories setting on the household settings screen.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục con'**
  String get householdSettingsSubcategories;

  /// Helper under the subcategories setting.
  ///
  /// In vi, this message translates to:
  /// **'Khi tắt, lúc ghi Giao dịch chỉ chọn được Danh mục cha. Giao dịch cũ giữ nguyên Danh mục con.'**
  String get householdSettingsSubcategoriesHelper;

  /// S23: label of the row of the day of the month each period starts on (1 to 28).
  ///
  /// In vi, this message translates to:
  /// **'Ngày bắt đầu Kỳ'**
  String get householdSettingsPeriodStart;

  /// S23: label of the row of the first day of the week.
  ///
  /// In vi, this message translates to:
  /// **'Ngày đầu tuần'**
  String get householdSettingsWeekStart;

  /// S23: title of the sheet that chooses the period start day.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ngày bắt đầu Kỳ'**
  String get householdSettingsPeriodStartTitle;

  /// S23: title of the sheet that chooses the first day of the week.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ngày đầu tuần'**
  String get householdSettingsWeekStartTitle;

  /// S23: title of the dialog that confirms a new period start day.
  ///
  /// In vi, this message translates to:
  /// **'Đổi ngày bắt đầu Kỳ?'**
  String get householdSettingsPeriodConfirmTitle;

  /// S23: body of the dialog that confirms a new period start day; day is 1 to 28.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi Kỳ sẽ bắt đầu từ ngày {day}. Các báo cáo sẽ tính lại, cả Kỳ hiện tại. Không Giao dịch nào bị sửa. Có thể đổi lại bất cứ lúc nào.'**
  String householdSettingsPeriodConfirmBody(int day);

  /// S23: title of the dialog that confirms a new first day of the week.
  ///
  /// In vi, this message translates to:
  /// **'Đổi ngày đầu tuần?'**
  String get householdSettingsWeekConfirmTitle;

  /// S23: body of the dialog that confirms a new first day of the week; weekday is the name of the day, such as "Chủ Nhật".
  ///
  /// In vi, this message translates to:
  /// **'Mỗi tuần sẽ bắt đầu từ {weekday}. Các báo cáo sẽ tính lại. Không Giao dịch nào bị sửa. Có thể đổi lại bất cứ lúc nào.'**
  String householdSettingsWeekConfirmBody(String weekday);

  /// S23: button of the confirm dialog that saves the new period or week setting.
  ///
  /// In vi, this message translates to:
  /// **'Đổi'**
  String get householdSettingsChange;

  /// Value of a setting that is on, shown to members who cannot change it.
  ///
  /// In vi, this message translates to:
  /// **'Bật'**
  String get settingOn;

  /// Value of a setting that is off, shown to members who cannot change it.
  ///
  /// In vi, this message translates to:
  /// **'Tắt'**
  String get settingOff;

  /// Expense categories: the tab of the categories screen and the kind on the category form.
  ///
  /// In vi, this message translates to:
  /// **'Chi'**
  String get categoryKindExpense;

  /// Income categories: the tab of the categories screen and the kind on the category form.
  ///
  /// In vi, this message translates to:
  /// **'Thu'**
  String get categoryKindIncome;

  /// Line on the categories screen while subcategories are off.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục con đang tắt trong Cài đặt Hộ: khi ghi chỉ chọn được Danh mục cha.'**
  String get categoriesSubcategoriesOff;

  /// Button that opens the category form for a new category; also the title of that form.
  ///
  /// In vi, this message translates to:
  /// **'Tạo Danh mục'**
  String get categoryCreate;

  /// Button on a top-level category that opens the form for a new subcategory of it.
  ///
  /// In vi, this message translates to:
  /// **'Thêm Danh mục con'**
  String get categoryAddChild;

  /// Categories screen empty state title on the expense tab.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Danh mục Chi'**
  String get emptyCategoriesExpenseTitle;

  /// Categories screen empty state title on the income tab.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Danh mục Thu'**
  String get emptyCategoriesIncomeTitle;

  /// Categories screen empty state body for the owner on the expense tab.
  ///
  /// In vi, this message translates to:
  /// **'Tạo Danh mục để phân loại các khoản Chi.'**
  String get emptyCategoriesExpenseOwnerBody;

  /// Categories screen empty state body for the owner on the income tab.
  ///
  /// In vi, this message translates to:
  /// **'Tạo Danh mục để phân loại các khoản Thu.'**
  String get emptyCategoriesIncomeOwnerBody;

  /// Categories screen empty state body for members who are not the owner.
  ///
  /// In vi, this message translates to:
  /// **'Chủ hộ chưa tạo Danh mục nào.'**
  String get emptyCategoriesOthersBody;

  /// Line on the expense tab when every expense category is hidden.
  ///
  /// In vi, this message translates to:
  /// **'Mọi Danh mục Chi đều đã ẩn.'**
  String get categoriesAllHiddenExpense;

  /// Line on the income tab when every income category is hidden.
  ///
  /// In vi, this message translates to:
  /// **'Mọi Danh mục Thu đều đã ẩn.'**
  String get categoriesAllHiddenIncome;

  /// Title of the category form when editing a category.
  ///
  /// In vi, this message translates to:
  /// **'Sửa Danh mục'**
  String get categoryFormEditTitle;

  /// Error under the category name field when it is empty.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên Danh mục.'**
  String get categoryFormNameEmpty;

  /// Label of the parent choice of the category form.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục cha'**
  String get categoryFormParentLabel;

  /// Choice of the parent field: the category is a top-level category.
  ///
  /// In vi, this message translates to:
  /// **'Không có (cấp cha)'**
  String get categoryFormNoParent;

  /// Helper under the disabled parent field of a category that has subcategories.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục này có Danh mục con nên luôn ở cấp cha.'**
  String get categoryFormHasChildren;

  /// Helper under the Hidden switch of the category form.
  ///
  /// In vi, this message translates to:
  /// **'Không chọn được khi ghi Giao dịch mới. Giao dịch cũ giữ tên và vẫn tính trong báo cáo.'**
  String get categoryFormHiddenHelper;

  /// Screen reader label of the Add subcategory button of a category.
  ///
  /// In vi, this message translates to:
  /// **'Thêm Danh mục con vào {category}'**
  String categoryAddChildLabel(String category);

  /// Screen reader label of the Unhide button of a hidden category.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ ẩn {category}'**
  String categoryUnhideLabel(String category);

  /// Visible and spoken label of the amount field.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền'**
  String get amountInputLabel;

  /// Kind of the amount field, spoken after its label: income.
  ///
  /// In vi, this message translates to:
  /// **'Thu'**
  String get amountToneIncome;

  /// Kind of the amount field, spoken after its label: expense.
  ///
  /// In vi, this message translates to:
  /// **'Chi'**
  String get amountToneExpense;

  /// Kind of the amount field, spoken after its label: transfer.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản'**
  String get amountToneTransfer;

  /// Screen reader label of an income amount; amount is the spoken amount, such as "5.000.000 đồng".
  ///
  /// In vi, this message translates to:
  /// **'Thu {amount}'**
  String amountSpokenIncome(String amount);

  /// Screen reader label of a negative income amount; amount is the spoken absolute amount.
  ///
  /// In vi, this message translates to:
  /// **'Giảm thu {amount}'**
  String amountSpokenIncomeReversal(String amount);

  /// Screen reader label of an expense amount; amount is the spoken amount, such as "392.000 đồng".
  ///
  /// In vi, this message translates to:
  /// **'Chi {amount}'**
  String amountSpokenExpense(String amount);

  /// Screen reader label of a negative expense amount (a refund); amount is the spoken absolute amount.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tiền {amount}'**
  String amountSpokenRefund(String amount);

  /// Screen reader label of a transfer amount; amount is the spoken amount.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản {amount}'**
  String amountSpokenTransfer(String amount);

  /// Screen reader text of a negative amount or number; amount is the spoken absolute value.
  ///
  /// In vi, this message translates to:
  /// **'âm {amount}'**
  String amountSpokenNegative(String amount);

  /// Spoken amount in Vietnamese đồng; number is the grouped number, such as "392.000".
  ///
  /// In vi, this message translates to:
  /// **'{number} đồng'**
  String moneySpokenVnd(String number);

  /// Spoken amount in US dollars; number is the grouped number.
  ///
  /// In vi, this message translates to:
  /// **'{number} đô la Mỹ'**
  String moneySpokenUsd(String number);

  /// Spoken amount in euros; number is the grouped number.
  ///
  /// In vi, this message translates to:
  /// **'{number} euro'**
  String moneySpokenEur(String number);

  /// Spoken amount in another currency; number is the grouped number and currency its ISO 4217 code.
  ///
  /// In vi, this message translates to:
  /// **'{number} {currency}'**
  String moneySpokenOther(String number, String currency);

  /// Shown after the result of the amount field when the result was rounded to the currency unit.
  ///
  /// In vi, this message translates to:
  /// **'(đã làm tròn)'**
  String get amountResultRounded;

  /// Screen reader text of the result line of the amount field; amount is the spoken amount.
  ///
  /// In vi, this message translates to:
  /// **'bằng {amount}'**
  String amountResultSpoken(String amount);

  /// Screen reader text after the result of the amount field when it was rounded.
  ///
  /// In vi, this message translates to:
  /// **'đã làm tròn'**
  String get amountRoundedSpoken;

  /// Why an amount cannot be saved yet: nothing is typed.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số tiền'**
  String get amountErrorEmpty;

  /// Error of the amount field: the expression ends with an operator; operator is +, −, × or ÷.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xong — bỏ dấu {operator} ở cuối hoặc gõ tiếp'**
  String amountErrorIncomplete(String operator);

  /// Error of the amount field: the expression starts with an operator; operator is +, × or ÷.
  ///
  /// In vi, this message translates to:
  /// **'Không thể bắt đầu bằng {operator}'**
  String amountErrorStartsWith(String operator);

  /// Error of the amount field: a division by zero.
  ///
  /// In vi, this message translates to:
  /// **'Không chia được cho 0'**
  String get amountErrorDivideByZero;

  /// Error of the amount field: the result is zero.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền phải khác 0'**
  String get amountErrorZero;

  /// Error of the amount field: the result is too large.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền quá lớn'**
  String get amountErrorTooLarge;

  /// Error of the amount field: a number has more decimals than the currency; currency is the currency symbol, such as US$, and count its number of decimals.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, =0{{currency} không có phần thập phân} other{{currency} chỉ có {count} chữ số sau dấu phẩy}}'**
  String amountErrorTooManyDecimals(String currency, int count);

  /// Error of the amount field: the text is not an amount.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền chưa đúng'**
  String get amountErrorInvalid;

  /// Screen reader action of the amount field that clears it.
  ///
  /// In vi, this message translates to:
  /// **'Xoá hết'**
  String get amountClearAll;

  /// Screen reader label of the numeric keypad of the amount field.
  ///
  /// In vi, this message translates to:
  /// **'Bàn phím số'**
  String get keypadLabel;

  /// Screen reader label of the + key of the numeric keypad, also the word for + when the expression is read.
  ///
  /// In vi, this message translates to:
  /// **'cộng'**
  String get keypadPlus;

  /// Screen reader label of the − key of the numeric keypad, also the word for − when the expression is read.
  ///
  /// In vi, this message translates to:
  /// **'trừ'**
  String get keypadMinus;

  /// Screen reader label of the × key of the numeric keypad, also the word for × when the expression is read.
  ///
  /// In vi, this message translates to:
  /// **'nhân'**
  String get keypadTimes;

  /// Screen reader label of the ÷ key of the numeric keypad, also the word for ÷ when the expression is read.
  ///
  /// In vi, this message translates to:
  /// **'chia'**
  String get keypadDivide;

  /// Screen reader label of the 000 key of the numeric keypad.
  ///
  /// In vi, this message translates to:
  /// **'ba số không'**
  String get keypadTripleZero;

  /// Screen reader label of the delete key of the numeric keypad.
  ///
  /// In vi, this message translates to:
  /// **'xoá'**
  String get keypadDelete;

  /// Screen reader label of the decimal mark key of the numeric keypad.
  ///
  /// In vi, this message translates to:
  /// **'dấu phẩy'**
  String get keypadDecimal;

  /// Screen reader hint of a long press on the delete key of the numeric keypad.
  ///
  /// In vi, this message translates to:
  /// **'xoá hết'**
  String get keypadDeleteLongPressHint;

  /// Title of the record form (S11).
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch mới'**
  String get recordFormTitle;

  /// Label of the category field of the record form.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục'**
  String get recordCategoryLabel;

  /// Label of the money account field of the record form.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền'**
  String get recordAccountLabel;

  /// Label of the date and time field of the record form.
  ///
  /// In vi, this message translates to:
  /// **'Ngày giờ'**
  String get recordDateLabel;

  /// Label of the note field of the record form.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú'**
  String get recordNoteLabel;

  /// Read by screen readers for the list of note suggestions under the note field of the record form (Story 3.15): how many notes already used match what was typed. Never 0: the list is hidden then.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} gợi ý}}'**
  String recordNoteSuggestionCount(int count);

  /// Placeholder of the empty category field, title of the category picker and reason the Save button is off.
  ///
  /// In vi, this message translates to:
  /// **'Chọn Danh mục'**
  String get recordPickCategory;

  /// Placeholder of the empty money account field, title of the account picker and reason the Save button is off.
  ///
  /// In vi, this message translates to:
  /// **'Chọn Tài khoản tiền'**
  String get recordPickAccount;

  /// Screen reader label of a picker field of the record form: its label, then its value or placeholder.
  ///
  /// In vi, this message translates to:
  /// **'{label}, {value}'**
  String recordFieldSemantics(String label, String value);

  /// Button above the numeric keypad of the record form: the amount is typed. It hides the keypad and may open the category picker.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get recordKeypadDone;

  /// Label of the search field of the category picker; it matches the names of categories and their parents.
  ///
  /// In vi, this message translates to:
  /// **'Tìm Danh mục'**
  String get recordCategorySearch;

  /// Shown in the category picker when the search finds no category.
  ///
  /// In vi, this message translates to:
  /// **'Không có Danh mục nào khớp.'**
  String get recordCategorySearchEmpty;

  /// Button above the numeric keypad that hides it.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn bàn phím số'**
  String get recordHideKeypad;

  /// Save button of the record form with the worked-out amount, such as "Lưu · 392.000 ₫".
  ///
  /// In vi, this message translates to:
  /// **'Lưu · {amount}'**
  String recordSaveAmount(String amount);

  /// Screen reader label of the Save button of the record form; amount is the spoken amount, such as "Chi 392.000 đồng".
  ///
  /// In vi, this message translates to:
  /// **'Lưu {amount}'**
  String recordSaveSpoken(String amount);

  /// Snackbar after a transaction is saved online; kind is "Chi" or "Thu", amount the formatted amount.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu {kind} {amount}'**
  String recordSaved(String kind, String amount);

  /// Screen reader text of the snackbar after a transaction is saved online; amount is the spoken amount, such as "Chi 392.000 đồng".
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu {amount}'**
  String recordSavedSpoken(String amount);

  /// Snackbar after a transaction is saved while offline.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu trên máy này. Sẽ đồng bộ khi có mạng.'**
  String get recordSavedOffline;

  /// Screen reader text of the snackbar after a transaction is saved while offline; amount is the spoken amount.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu {amount} trên máy này, chờ đồng bộ'**
  String recordSavedOfflineSpoken(String amount);

  /// Title of the dialog asked before closing a record form with data.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ Giao dịch này?'**
  String get recordDiscardTitle;

  /// Status line of a record form filled from the draft kept on the device.
  ///
  /// In vi, this message translates to:
  /// **'Đã khôi phục bản nháp chưa lưu'**
  String get recordDraftRestored;

  /// Value of the date and time field for today; time is the time of day.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay, {time}'**
  String recordDateToday(String time);

  /// Value of the date and time field for yesterday; time is the time of day.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua, {time}'**
  String recordDateYesterday(String time);

  /// Value of the date and time field for tomorrow; time is the time of day.
  ///
  /// In vi, this message translates to:
  /// **'Ngày mai, {time}'**
  String recordDateTomorrow(String time);

  /// Value of the date and time field for another day; day is the date, time the time of day.
  ///
  /// In vi, this message translates to:
  /// **'{day}, {time}'**
  String recordDateOther(String day, String time);

  /// Screen reader label of the ‹ button of the date and time field.
  ///
  /// In vi, this message translates to:
  /// **'Lùi một ngày'**
  String get recordPreviousDay;

  /// Screen reader label of the › button of the date and time field.
  ///
  /// In vi, this message translates to:
  /// **'Tiến một ngày'**
  String get recordNextDay;

  /// The tag chip of the record form with no tag, and the title of the tag sheet.
  ///
  /// In vi, this message translates to:
  /// **'Tag'**
  String get recordTags;

  /// The tag chip of the record form with count tags.
  ///
  /// In vi, this message translates to:
  /// **'Tag · {count}'**
  String recordTagsCount(int count);

  /// Label of the field of the tag sheet where a tag is typed.
  ///
  /// In vi, this message translates to:
  /// **'Tag mới'**
  String get recordTagInputLabel;

  /// Button of the tag sheet that adds the typed tag.
  ///
  /// In vi, this message translates to:
  /// **'Thêm'**
  String get recordTagAdd;

  /// Button of the tag sheet that closes it and keeps the tags.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get recordTagsDone;

  /// Heading of the tags used in other transactions, on the tag sheet.
  ///
  /// In vi, this message translates to:
  /// **'Tag đã dùng'**
  String get recordTagsUsed;

  /// Screen reader label of the remove button of a chosen tag.
  ///
  /// In vi, this message translates to:
  /// **'Xoá Tag {tag}'**
  String recordTagRemove(String tag);

  /// Row of the category picker that picks the parent category without a subcategory.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ {category}'**
  String recordCategoryOnly(String category);

  /// Screen reader label of the row of the category picker that goes back to the parent categories.
  ///
  /// In vi, this message translates to:
  /// **'Quay lại, {category}'**
  String recordCategoryBack(String category);

  /// Title of the category picker when no expense category can be picked.
  ///
  /// In vi, this message translates to:
  /// **'Không có Danh mục Chi đang dùng'**
  String get recordNoCategoriesExpense;

  /// Title of the category picker when no income category can be picked.
  ///
  /// In vi, this message translates to:
  /// **'Không có Danh mục Thu đang dùng'**
  String get recordNoCategoriesIncome;

  /// Explanation of the empty category picker, for the owner.
  ///
  /// In vi, this message translates to:
  /// **'Tạo Danh mục hoặc bật lại Danh mục đã ẩn để ghi.'**
  String get recordNoCategoriesOwnerBody;

  /// Explanation of the empty category picker, for the other members.
  ///
  /// In vi, this message translates to:
  /// **'Nhờ Chủ hộ bật lại Danh mục.'**
  String get recordNoCategoriesOthersBody;

  /// Button of the empty category picker that opens the categories screen (S30).
  ///
  /// In vi, this message translates to:
  /// **'Mở Danh mục'**
  String get recordOpenCategories;

  /// Explanation of the empty money account picker, for the members who cannot create accounts.
  ///
  /// In vi, this message translates to:
  /// **'Chủ hộ chưa tạo Tài khoản tiền nào. Nhờ Chủ hộ tạo để bắt đầu ghi.'**
  String get recordNoAccountsOthersBody;

  /// Heading of the quick record buttons on Home.
  ///
  /// In vi, this message translates to:
  /// **'Ghi nhanh'**
  String get homeQuickRecordHeading;

  /// Visible name of the primary quick record button on Home (the plus is its icon).
  ///
  /// In vi, this message translates to:
  /// **'Ghi khoản chi'**
  String get quickRecordExpense;

  /// Visible name of the secondary income quick record button on Home (the plus is its icon).
  ///
  /// In vi, this message translates to:
  /// **'Thu'**
  String get quickRecordIncome;

  /// Short name of the expense tile of Home's quick entry on a compact or medium window.
  ///
  /// In vi, this message translates to:
  /// **'Chi'**
  String get quickEntryExpenseShort;

  /// Short name of the transfer tile of Home's quick entry on a compact or medium window.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển'**
  String get quickEntryTransferShort;

  /// Screen reader name of the expense quick record button.
  ///
  /// In vi, this message translates to:
  /// **'Ghi khoản chi'**
  String get quickRecordExpenseSemantics;

  /// Screen reader name of the income quick record button.
  ///
  /// In vi, this message translates to:
  /// **'Ghi khoản thu'**
  String get quickRecordIncomeSemantics;

  /// Screen reader name of the transfer quick record button.
  ///
  /// In vi, this message translates to:
  /// **'Ghi Chuyển khoản'**
  String get quickRecordTransferSemantics;

  /// Label of the record button at the top of the expanded sidebar (the plus is its icon).
  ///
  /// In vi, this message translates to:
  /// **'Ghi giao dịch'**
  String get sidebarRecordTransaction;

  /// Label of the primary button in the header of the expanded Book (the plus is its icon).
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch mới'**
  String get bookNewTransaction;

  /// Name of the transfer kind: the third tab of the record form, the quick record button on Home and the kind in the saved snackbar.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản'**
  String get recordKindTransfer;

  /// Fixed label of the source account field of a transfer in the record form.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn'**
  String get recordFromLabel;

  /// Fixed label of the destination account field of a transfer in the record form.
  ///
  /// In vi, this message translates to:
  /// **'Đích'**
  String get recordToLabel;

  /// Placeholder of the empty source field of a transfer, title of its picker, and the reason Save is off while it is empty.
  ///
  /// In vi, this message translates to:
  /// **'Chọn Nguồn'**
  String get recordPickFrom;

  /// Placeholder of the empty destination field of a transfer, title of its picker, and the reason Save is off while it is empty.
  ///
  /// In vi, this message translates to:
  /// **'Chọn Đích'**
  String get recordPickTo;

  /// Tooltip and screen reader label of the button that swaps the source and the destination of a transfer.
  ///
  /// In vi, this message translates to:
  /// **'Đổi chiều Nguồn và Đích'**
  String get recordSwap;

  /// Tooltip and screen reader label of the swap button of a transfer being edited, when it is off because swapping would change the side that holds a private fund of the user; while editing, that fund stays on the same side, so the transfer stays where it is stored.
  ///
  /// In vi, this message translates to:
  /// **'Khi sửa, phía Quỹ riêng giữ nguyên nên không đổi chiều được'**
  String get recordSwapKeepsZone;

  /// Tooltip and screen reader label of the swap button of a transfer whose destination is another member's private fund: only that member moves money out of it.
  ///
  /// In vi, this message translates to:
  /// **'Đích là Quỹ riêng của Thành viên khác nên không đổi chiều được'**
  String get recordSwapMemberFund;

  /// Screen reader hint of the destination field of a transfer being edited whose destination is another member's private fund: it stays as it is.
  ///
  /// In vi, this message translates to:
  /// **'Đích là Quỹ riêng của Thành viên khác, không đổi được khi sửa'**
  String get recordToMemberFundLocked;

  /// Heading of the last group of the transfer destination picker: the private funds of the other members who take transfers.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ riêng của Thành viên khác'**
  String get recordMemberFundsSection;

  /// Line under each member in the group of other members' private funds in the destination picker: their fund names and balances stay hidden.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn tên Quỹ và Số dư'**
  String get recordMemberFundSubtitle;

  /// Screen reader label of a member's row in the destination picker.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ riêng của {name}, tiền vào Quỹ nhận mặc định của {name}'**
  String recordMemberFundSpoken(String name);

  /// Line under the account in the destination picker that is the source of the transfer, and why it cannot be chosen.
  ///
  /// In vi, this message translates to:
  /// **'Đang là Nguồn'**
  String get recordToIsFrom;

  /// Sentence under the destination picker when no account other than the source can be chosen.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản cần một Tài khoản tiền khác'**
  String get recordToNeedsAnother;

  /// Title of the collapsible fee field of a transfer in the record form.
  ///
  /// In vi, this message translates to:
  /// **'Phí'**
  String get recordFeeLabel;

  /// Summary of the collapsed fee field when the transfer has no fee.
  ///
  /// In vi, this message translates to:
  /// **'Không có phí'**
  String get recordFeeNone;

  /// Summary of the collapsed fee field: the fee amount and its category, such as "Phí 3.300 ₫ · Phí".
  ///
  /// In vi, this message translates to:
  /// **'Phí {amount} · {category}'**
  String recordFeeSummary(String amount, String category);

  /// Summary of the collapsed fee field while the fee has no category yet.
  ///
  /// In vi, this message translates to:
  /// **'Phí {amount}'**
  String recordFeeSummaryAmount(String amount);

  /// Label of the fee amount field of a transfer.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền phí'**
  String get recordFeeAmountLabel;

  /// Label of the fee category field of a transfer.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục phí'**
  String get recordFeeCategoryLabel;

  /// Placeholder of the empty fee category field, and the reason Save is off while a fee has no category.
  ///
  /// In vi, this message translates to:
  /// **'Chọn Danh mục phí'**
  String get recordPickFeeCategory;

  /// Caption under the fee fields; account is the name of the source of the transfer.
  ///
  /// In vi, this message translates to:
  /// **'Ghi là khoản Chi của {account}'**
  String recordFeeCaption(String account);

  /// Caption under the fee fields while no source is chosen.
  ///
  /// In vi, this message translates to:
  /// **'Ghi là khoản Chi của Nguồn'**
  String get recordFeeCaptionNoSource;

  /// Reason Save is off when the fee is negative.
  ///
  /// In vi, this message translates to:
  /// **'Phí không được âm'**
  String get recordFeeNegative;

  /// Reason Save is off when the amount of a transfer is not above 0.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền Chuyển khoản phải lớn hơn 0'**
  String get recordTransferAmountPositive;

  /// Reason Save is off when the source and the destination of a transfer are in different currencies (transfers across currencies are not supported yet).
  ///
  /// In vi, this message translates to:
  /// **'Nguồn và Đích cần cùng tiền tệ'**
  String get recordTransferSameCurrency;

  /// Reason Save is off when editing a transfer between two shared accounts after only one side was changed to the user's own private fund: the shared book takes no new private fund side, so both sides must be the user's private funds to move it into their private zone (Story 6.5).
  ///
  /// In vi, this message translates to:
  /// **'Để chuyển vào Quỹ riêng, chọn Quỹ riêng của bạn cho cả Nguồn và Đích'**
  String get recordTransferZonePair;

  /// Heading of the recent transactions block on Home.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch gần đây'**
  String get homeRecentHeading;

  /// Home, link under the balances that opens the money accounts screen
  ///
  /// In vi, this message translates to:
  /// **'Xem Tài khoản tiền'**
  String get homeSeeMoneyAccounts;

  /// Button next to the recent transactions heading on Home that opens the book tab.
  ///
  /// In vi, this message translates to:
  /// **'Xem tất cả trong Sổ'**
  String get homeRecentSeeAll;

  /// Sentence of the recent transactions block on Home when the household has no transaction.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Giao dịch nào.'**
  String get homeRecentEmpty;

  /// Name of a day of the week; weekday is 1 (Monday) to 7 (Sunday).
  ///
  /// In vi, this message translates to:
  /// **'{weekday, select, 1{Thứ Hai} 2{Thứ Ba} 3{Thứ Tư} 4{Thứ Năm} 5{Thứ Sáu} 6{Thứ Bảy} 7{Chủ Nhật} other{}}'**
  String bookWeekday(String weekday);

  /// Heading of a day of the book: the day of the week and the date, such as "Thứ Tư, 25/11/2026".
  ///
  /// In vi, this message translates to:
  /// **'{weekday}, {day}'**
  String bookDayHeading(String weekday, String day);

  /// Heading of today in the book: the day heading followed by "Hôm nay".
  ///
  /// In vi, this message translates to:
  /// **'{day} · Hôm nay'**
  String bookDayToday(String day);

  /// What a screen reader says for the totals of a day of the book; income and expense are spoken amounts.
  ///
  /// In vi, this message translates to:
  /// **'Thu {income}, Chi {expense}'**
  String bookDayTotalsSpoken(String income, String expense);

  /// The word after the month and year of today's day heading.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get bookDayTodayLabel;

  /// What a screen reader says for the day heading of today: the full date followed by "today".
  ///
  /// In vi, this message translates to:
  /// **'{day}, hôm nay'**
  String bookDaySpokenToday(String day);

  /// The action of a day heading that records a transaction on that day; date is the day.
  ///
  /// In vi, this message translates to:
  /// **'Ghi giao dịch ngày {date}'**
  String bookDayRecordAction(String date);

  /// Tag of a transfer row in the book, and the kind of a transfer in the book table and transaction details.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản nội bộ'**
  String get bookTransferTag;

  /// Tag of a transfer row that counts as an expense (Story 7.7).
  ///
  /// In vi, this message translates to:
  /// **'Tính như Chi'**
  String get bookTransferAsExpenseTag;

  /// What a screen reader says for that tag.
  ///
  /// In vi, this message translates to:
  /// **'tính như chi'**
  String get bookTransferAsExpenseSpoken;

  /// Tag of a negative expense (a refund) in the book.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn'**
  String get bookRefundTag;

  /// Tag of a negative income in the book.
  ///
  /// In vi, this message translates to:
  /// **'Giảm thu'**
  String get bookIncomeReversalTag;

  /// Tag of a balance adjustment transaction in the book.
  ///
  /// In vi, this message translates to:
  /// **'Điều chỉnh'**
  String get bookAdjustmentTag;

  /// Pill of a transaction recorded on this device that has not reached the server yet.
  ///
  /// In vi, this message translates to:
  /// **'Chờ đồng bộ'**
  String get bookPendingSync;

  /// Line under the amount of a transfer row with a fee, such as "Phí −3.300 ₫".
  ///
  /// In vi, this message translates to:
  /// **'Phí {amount}'**
  String bookRowFee(String amount);

  /// The two sides of a transfer on a row, such as "Techcombank → MoMo".
  ///
  /// In vi, this message translates to:
  /// **'{from} → {to}'**
  String bookTransferSides(String from, String to);

  /// What a screen reader says for the two sides of a transfer, such as "Techcombank sang MoMo".
  ///
  /// In vi, this message translates to:
  /// **'{from} sang {to}'**
  String bookTransferSidesSpoken(String from, String to);

  /// What a screen reader says for the fee of a transfer row; amount is a spoken amount.
  ///
  /// In vi, this message translates to:
  /// **'phí {amount}'**
  String bookFeeSpoken(String amount);

  /// Last part of the screen reader sentence of a refund row.
  ///
  /// In vi, this message translates to:
  /// **'hoàn tiền'**
  String get bookRefundSpoken;

  /// Last part of the screen reader sentence of a negative income row.
  ///
  /// In vi, this message translates to:
  /// **'giảm thu'**
  String get bookIncomeReversalSpoken;

  /// Last part of the screen reader sentence of a balance adjustment row.
  ///
  /// In vi, this message translates to:
  /// **'điều chỉnh'**
  String get bookAdjustmentSpoken;

  /// Last part of the screen reader sentence of a row waiting to sync.
  ///
  /// In vi, this message translates to:
  /// **'chờ đồng bộ'**
  String get bookPendingSpoken;

  /// Name shown for the creator of a transaction who is no longer known in the household.
  ///
  /// In vi, this message translates to:
  /// **'Thành viên cũ'**
  String get bookFormerMember;

  /// Name shown for the private fund of another member on a transfer; never the fund's name.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ riêng của Thành viên khác'**
  String get bookOthersPrivateFund;

  /// Name shown for the private funds of another member on a transfer, with that member's name; never the fund's name or balance (Story 6.3).
  ///
  /// In vi, this message translates to:
  /// **'Quỹ riêng của {name}'**
  String bookPrivateFundOf(String name);

  /// Screen reader phrase for the private fund side of another member on a transfer: the fund's name and balance stay hidden.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ riêng của {name}, ẩn tên Quỹ và số dư'**
  String bookPrivateFundOfSpoken(String name);

  /// Name shown for a money account the household no longer has.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền không còn'**
  String get bookMissingAccount;

  /// Name shown for a category the household no longer has.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục không còn'**
  String get bookMissingCategory;

  /// Screen reader label of the book while it loads for the first time.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải Sổ'**
  String get bookLoading;

  /// Title of the book when the current period has no transaction.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ này chưa có Giao dịch'**
  String get bookEmptyPeriodTitle;

  /// Explanation of the book when the current period has no transaction.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch của Kỳ hiện ra ở đây, xếp theo ngày.'**
  String get bookEmptyPeriodBody;

  /// Button of the empty book that opens the record form.
  ///
  /// In vi, this message translates to:
  /// **'Ghi Giao dịch'**
  String get bookRecordTransaction;

  /// Kind of an expense in the book table and transaction details.
  ///
  /// In vi, this message translates to:
  /// **'Chi'**
  String get bookKindExpense;

  /// Kind of an income in the book table and transaction details.
  ///
  /// In vi, this message translates to:
  /// **'Thu'**
  String get bookKindIncome;

  /// Caption of the book table; range is the period, such as "05/11/2026 – 04/12/2026".
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch · {range} · mới nhất trước'**
  String bookTableCaption(String range);

  /// Column heading of the date in the book table.
  ///
  /// In vi, this message translates to:
  /// **'Ngày'**
  String get bookColumnDate;

  /// Column heading of the amount in the book table.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền'**
  String get bookColumnAmount;

  /// What a screen reader says for the empty category cell of a transfer in the book table.
  ///
  /// In vi, this message translates to:
  /// **'Không có Danh mục'**
  String get bookNoCategory;

  /// Title of the transaction details screen and side panel.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết Giao dịch'**
  String get transactionDetailTitle;

  /// Title of the group of fields (account, date, note, tags, creator) in the transaction details.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin'**
  String get transactionDetailInfoTitle;

  /// Label of the kind of the transaction in the transaction details, and column heading of the book table.
  ///
  /// In vi, this message translates to:
  /// **'Loại'**
  String get transactionDetailKind;

  /// Label of who created the transaction in the transaction details, and column heading of the book table.
  ///
  /// In vi, this message translates to:
  /// **'Người tạo'**
  String get transactionDetailCreatedBy;

  /// Who created or last edited a transaction and when, such as "Lan · 25/11/2026, 20:05".
  ///
  /// In vi, this message translates to:
  /// **'{name} · {moment}'**
  String transactionDetailBy(String name, String moment);

  /// Value of the note field in the transaction details when the transaction has no note.
  ///
  /// In vi, this message translates to:
  /// **'Không có ghi chú'**
  String get transactionDetailNoNote;

  /// Value of the tags field in the transaction details when the transaction has no tag.
  ///
  /// In vi, this message translates to:
  /// **'Không có Tag'**
  String get transactionDetailNoTags;

  /// Value of the fee field of a transfer in the transaction details, such as "3.300 ₫ · Phí".
  ///
  /// In vi, this message translates to:
  /// **'{amount} · {category}'**
  String transactionDetailFee(String amount, String category);

  /// Icon button (tooltip and screen reader label) in the top bar of the transaction details that edits the transaction.
  ///
  /// In vi, this message translates to:
  /// **'Sửa Giao dịch'**
  String get transactionDetailEdit;

  /// Icon button (tooltip and screen reader label) in the top bar of the transaction details that opens a menu to copy the transaction.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép Giao dịch'**
  String get transactionDetailCopy;

  /// Menu item of the copy menu: the copy keeps the day and time of the original.
  ///
  /// In vi, this message translates to:
  /// **'Giữ ngày gốc'**
  String get transactionCopyKeepDate;

  /// Menu item of the copy menu: the copy takes the current day and time.
  ///
  /// In vi, this message translates to:
  /// **'Lấy hôm nay'**
  String get transactionCopyToday;

  /// Title of the record form (S11) when it is filled as a copy of a saved transaction.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép Giao dịch'**
  String get recordCopyTitle;

  /// Icon button (tooltip and screen reader label) in the top bar of the transaction details that deletes the transaction.
  ///
  /// In vi, this message translates to:
  /// **'Xoá Giao dịch'**
  String get transactionDetailDelete;

  /// Line in the transaction details of a transfer with another member's private fund, telling why there is no edit or delete.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch có Quỹ riêng của {name} — chỉ {name} hoặc người tạo sửa được'**
  String transactionDetailPrivateFundReason(String name);

  /// Line in the transaction details of a transfer another member made into the user's private funds that the device has not yet put in a fund.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch vào Quỹ riêng của bạn, đang chờ xếp vào Quỹ nhận mặc định — sửa được khi đã xếp xong'**
  String get transactionDetailPinPending;

  /// Button in the transaction details of a transfer with the user's own private fund that moves its private fund side to another of their private funds.
  ///
  /// In vi, this message translates to:
  /// **'Đổi Quỹ riêng'**
  String get transactionDetailRepin;

  /// Title of the transaction details when the transaction was deleted or cannot be found.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch này không còn trong Sổ'**
  String get transactionDetailGone;

  /// Explanation under "Giao dịch này không còn trong Sổ" in the transaction details.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch đã bị xoá trên máy này hoặc máy khác, hoặc không có trong Hộ này.'**
  String get transactionDetailGoneBody;

  /// Title of the record form (S11) when it edits a saved transaction.
  ///
  /// In vi, this message translates to:
  /// **'Sửa Giao dịch'**
  String get recordEditTitle;

  /// Caption under the locked Chi | Thu | Chuyển khoản selector when editing a transaction.
  ///
  /// In vi, this message translates to:
  /// **'Không đổi được loại khi sửa.'**
  String get recordEditKindLocked;

  /// Title of the dialog asked before closing the record form with unsaved edits to a saved transaction.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ thay đổi?'**
  String get recordEditDiscardTitle;

  /// Shown when the transaction was deleted: title of the transaction details, and why Save is off in the edit form.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch này đã bị xoá'**
  String get transactionDeleted;

  /// Body under "Giao dịch này đã bị xoá" in the transaction details: how many days are left to restore it from the trash.
  ///
  /// In vi, this message translates to:
  /// **'{days, plural, other{Khôi phục được trong Thùng rác, còn {days} ngày.}}'**
  String transactionDeletedBody(int days);

  /// Button of the transaction details of a deleted transaction that opens the trash.
  ///
  /// In vi, this message translates to:
  /// **'Mở Thùng rác'**
  String get transactionOpenTrash;

  /// Title of the dialog confirming the deletion of a transaction.
  ///
  /// In vi, this message translates to:
  /// **'Xoá Giao dịch này?'**
  String get transactionDeleteTitle;

  /// Body of the dialog confirming the deletion of a transaction.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch sẽ vào Thùng rác và khôi phục được trong 30 ngày.'**
  String get transactionDeleteBody;

  /// Body of the dialog confirming the deletion of a transfer that has a fee.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch sẽ vào Thùng rác và khôi phục được trong 30 ngày. Phí đi kèm cũng bị xoá.'**
  String get transactionDeleteBodyWithFee;

  /// Snackbar after a transaction was deleted.
  ///
  /// In vi, this message translates to:
  /// **'Đã chuyển Giao dịch vào Thùng rác.'**
  String get transactionDeletedSnackbar;

  /// Navigation label and screen title of the trash (S33).
  ///
  /// In vi, this message translates to:
  /// **'Thùng rác'**
  String get navTrash;

  /// First line of the trash (S33): what the list is.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch đã xoá nằm ở đây 30 ngày; trong thời gian đó khôi phục được.'**
  String get trashIntro;

  /// Line of a trash row: how many days are left to restore the transaction.
  ///
  /// In vi, this message translates to:
  /// **'{days, plural, other{Còn {days} ngày để khôi phục}}'**
  String trashDaysLeft(int days);

  /// What a screen reader says for a trash row: the sentence of the transaction row, then the days left to restore it.
  ///
  /// In vi, this message translates to:
  /// **'{days, plural, other{{transaction}, còn {days} ngày để khôi phục}}'**
  String trashRowSpoken(String transaction, int days);

  /// Button of a trash row that restores the transaction.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục'**
  String get trashRestore;

  /// What a screen reader says for the restore button of a trash row; transaction is the kind and the spoken amount, such as "Chi 392.000 đồng".
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục {transaction}'**
  String trashRestoreSpoken(String transaction);

  /// Snackbar after a transaction was restored from the trash.
  ///
  /// In vi, this message translates to:
  /// **'Đã khôi phục Giao dịch.'**
  String get trashRestored;

  /// Title of the empty trash.
  ///
  /// In vi, this message translates to:
  /// **'Thùng rác trống'**
  String get trashEmptyTitle;

  /// Body of the empty trash: what the list is for.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch đã xoá nằm ở đây 30 ngày để bạn khôi phục khi lỡ tay.'**
  String get trashEmptyBody;

  /// Heading of the edit history section of the transaction details (S12).
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử sửa'**
  String get editHistoryTitle;

  /// Edit history: the action of an entry that edited the transaction.
  ///
  /// In vi, this message translates to:
  /// **'Sửa'**
  String get editHistoryUpdate;

  /// Edit history: the action of an entry that deleted the transaction.
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get editHistoryDelete;

  /// Edit history: the action of an entry that restored the transaction.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục'**
  String get editHistoryRestore;

  /// Edit history: the action of a version the server did not keep (a later edit won).
  ///
  /// In vi, this message translates to:
  /// **'Bản sửa không được giữ'**
  String get editHistoryRejected;

  /// Edit history: the action of an entry that moved the transaction from the shared book into a private fund of its creator (Story 6.5); a move into the shared book reads as editHistoryCreate.
  ///
  /// In vi, this message translates to:
  /// **'Đổi nơi ghi'**
  String get editHistoryMove;

  /// Edit history: the last line, when the transaction was created; also the action of a fee an edit of its transfer added, and of a move into the shared book (Story 6.5), which shows nothing of its private version.
  ///
  /// In vi, this message translates to:
  /// **'Tạo'**
  String get editHistoryCreate;

  /// Edit history: the first line of an entry; action is Sửa, Xoá, Khôi phục…, name the member, moment the device date and time.
  ///
  /// In vi, this message translates to:
  /// **'{action} · {name} · {moment}'**
  String editHistoryHeading(String action, String name, String moment);

  /// Edit history: the first line of an entry while the member names load.
  ///
  /// In vi, this message translates to:
  /// **'{action} · {moment}'**
  String editHistoryHeadingNoName(String action, String moment);

  /// Edit history: the first line of an entry about the fee of a transfer.
  ///
  /// In vi, this message translates to:
  /// **'Phí: {heading}'**
  String editHistoryFeeEntry(String heading);

  /// Edit history: one changed field, its value before and after the edit.
  ///
  /// In vi, this message translates to:
  /// **'{field}: {before} → {after}'**
  String editHistoryChange(String field, String before, String after);

  /// One field of a fee an edit added to a transfer, in its edit history: the field name and its value.
  ///
  /// In vi, this message translates to:
  /// **'{field}: {value}'**
  String editHistoryValue(String field, String value);

  /// Edit history: a field value that was empty (no note, no tag).
  ///
  /// In vi, this message translates to:
  /// **'Trống'**
  String get editHistoryEmptyValue;

  /// Edit history: the label of the amount field.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền'**
  String get editHistoryAmount;

  /// Edit history: the label of what the destination of a transfer receives in another currency.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền nhận'**
  String get editHistoryToAmount;

  /// Edit history: a tag on a version of the user that the server did not keep.
  ///
  /// In vi, this message translates to:
  /// **'Không được giữ'**
  String get editHistoryNotKept;

  /// Line on a transaction row (and the one-time notice) when a later edit of another member won over the user's edit.
  ///
  /// In vi, this message translates to:
  /// **'Bản sửa của bạn không được giữ — xem Lịch sử sửa'**
  String get syncLostEdit;

  /// Why a change could not sync: the user lost the right to record.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không còn quyền ghi ở Hộ này'**
  String get syncReasonLostPermissionTitle;

  /// What to do when the user lost the right to record.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi Chủ hộ cấp lại quyền rồi ghi lại.'**
  String get syncReasonLostPermissionHint;

  /// Why a change could not sync: the app version is too old for the server.
  ///
  /// In vi, this message translates to:
  /// **'Bản app này đã cũ'**
  String get syncReasonOldSchemaTitle;

  /// What to do when the app is too old.
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật app rồi ghi lại.'**
  String get syncReasonOldSchemaHint;

  /// Why a change could not sync: the transaction was deleted elsewhere (delete wins).
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch đã bị xoá trên máy khác'**
  String get syncReasonDeletedTitle;

  /// What to do when the transaction was deleted elsewhere.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục trong Thùng rác nếu cần rồi sửa lại.'**
  String get syncReasonDeletedHint;

  /// Why a change could not sync: the device clock is fast.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra giờ trên máy'**
  String get syncReasonClockSkewTitle;

  /// What to do when the device clock is fast.
  ///
  /// In vi, this message translates to:
  /// **'Giờ trên máy này nhanh hơn giờ thật quá 5 phút. Chỉnh lại giờ; thay đổi vẫn nằm trên máy và tự gửi lại.'**
  String get syncReasonClockSkewHint;

  /// Why a change could not sync: a later edit won.
  ///
  /// In vi, this message translates to:
  /// **'Bản sửa của bạn không được giữ'**
  String get syncReasonOlderEditTitle;

  /// What it means when a later edit won.
  ///
  /// In vi, this message translates to:
  /// **'Có bản sửa mới hơn. Bản của bạn nằm trong Lịch sử sửa.'**
  String get syncReasonOlderEditHint;

  /// Why a change could not sync: no known reason.
  ///
  /// In vi, this message translates to:
  /// **'Máy chủ không nhận thay đổi này'**
  String get syncReasonUnknownTitle;

  /// What to do when the reason is not known.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép nội dung rồi ghi lại nếu cần.'**
  String get syncReasonUnknownHint;

  /// A change could not sync and the app does not know why yet.
  ///
  /// In vi, this message translates to:
  /// **'Đang tìm lý do'**
  String get syncReasonPendingTitle;

  /// What happens while the reason is not known yet.
  ///
  /// In vi, this message translates to:
  /// **'App sẽ kiểm tra khi có mạng.'**
  String get syncReasonPendingHint;

  /// Home row (and the one-time notice of several changes): how many changes need a look.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} thay đổi cần xem lại}}'**
  String syncReviewCount(int count);

  /// Title of the screen that lists the changes to review.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi cần xem lại'**
  String get syncReviewTitle;

  /// Changes to review: heading of the transactions whose edit of the user a later edit overwrote.
  ///
  /// In vi, this message translates to:
  /// **'Bản sửa không được giữ'**
  String get syncReviewOverwrittenHeading;

  /// Changes to review: heading of the changes the server refused, kept on this device.
  ///
  /// In vi, this message translates to:
  /// **'Không đồng bộ được'**
  String get syncReviewRejectedHeading;

  /// Changes to review: when the refused change was made (device date and time).
  ///
  /// In vi, this message translates to:
  /// **'Sửa lúc {moment}'**
  String syncReviewEditedAt(String moment);

  /// Changes to review: one transaction of a refused change; kind is Thu/Chi/Chuyển khoản, title the category or "source → destination", day the date.
  ///
  /// In vi, this message translates to:
  /// **'{kind} {amount} · {title} · {day}'**
  String syncReviewTransaction(
    String kind,
    String amount,
    String title,
    String day,
  );

  /// Changes to review: the changes of a refused batch that are not transactions (accounts, categories).
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{và {count} thay đổi khác}}'**
  String syncReviewOthers(int count);

  /// Changes to review: button that copies the change as text.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép'**
  String get syncReviewCopy;

  /// Snackbar after a refused change was copied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép'**
  String get syncReviewCopied;

  /// Changes to review: button that opens the details of the transaction with its edit history.
  ///
  /// In vi, this message translates to:
  /// **'Xem Lịch sử sửa'**
  String get syncReviewOpenHistory;

  /// Changes to review: button (and dialog button) that discards a refused change.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ'**
  String get syncReviewDrop;

  /// Title of the dialog before discarding a refused change.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ thay đổi này?'**
  String get syncReviewDropTitle;

  /// Body of the dialog before discarding a refused change.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi này chỉ nằm trên máy này. Bỏ rồi thì không lấy lại được.'**
  String get syncReviewDropBody;

  /// Changes to review: title of the empty state.
  ///
  /// In vi, this message translates to:
  /// **'Không có gì cần xem lại'**
  String get syncReviewEmptyTitle;

  /// Changes to review: body of the empty state.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi không đồng bộ được và bản sửa không được giữ sẽ hiện ở đây.'**
  String get syncReviewEmptyBody;

  /// Transaction details: button to the changes to review, under the reason a change of this transaction could not sync.
  ///
  /// In vi, this message translates to:
  /// **'Xem thay đổi cần xem lại'**
  String get syncReviewOpen;

  /// One-time notice when the server refused one change; reason is its title, such as "Kiểm tra giờ trên máy".
  ///
  /// In vi, this message translates to:
  /// **'1 thay đổi bị từ chối: {reason}'**
  String syncIssueRefusedOne(String reason);

  /// Sign-out dialog (S36): how many refused changes signing out discards.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} thay đổi không đồng bộ được trên máy này sẽ bị bỏ khi đăng xuất.}}'**
  String signOutRejectedBody(int count);

  /// Removed-from-household screen and the leave household dialog: how many refused changes of that household are discarded.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} thay đổi không đồng bộ được sẽ bị bỏ.}}'**
  String householdExitRejectedBody(int count);

  /// Money account details (S26): the switcher choice showing one period day by day.
  ///
  /// In vi, this message translates to:
  /// **'Ngày'**
  String get accountDetailViewDay;

  /// Money account details (S26): the switcher choice showing one year period by period.
  ///
  /// In vi, this message translates to:
  /// **'Tháng'**
  String get accountDetailViewMonth;

  /// Money account details (S26): the switcher choice showing every year.
  ///
  /// In vi, this message translates to:
  /// **'Năm'**
  String get accountDetailViewYear;

  /// Money account details (S26): screen reader label of the Day / Month / Year switcher.
  ///
  /// In vi, this message translates to:
  /// **'Xem theo'**
  String get accountDetailViewSwitcher;

  /// Money account details (S26): label above the account's balance now.
  ///
  /// In vi, this message translates to:
  /// **'Số dư hiện tại'**
  String get accountDetailCurrentBalance;

  /// Money account details (S26): what came into the account over the range shown.
  ///
  /// In vi, this message translates to:
  /// **'Tiền vào'**
  String get accountDetailInflow;

  /// Money account details (S26): what went out of the account over the range shown.
  ///
  /// In vi, this message translates to:
  /// **'Tiền ra'**
  String get accountDetailOutflow;

  /// Money account details (S26): the balance at the end of the range shown.
  ///
  /// In vi, this message translates to:
  /// **'Số dư cuối kỳ'**
  String get accountDetailClosingBalance;

  /// Money account details (S26): under a day heading, the balance at the end of that day; amount is formatted money.
  ///
  /// In vi, this message translates to:
  /// **'Số dư cuối ngày: {amount}'**
  String accountDetailDayClosing(String amount);

  /// Money account details (S26): on a period or year row, the balance at its end; amount is formatted money.
  ///
  /// In vi, this message translates to:
  /// **'Số dư cuối: {amount}'**
  String accountDetailRowClosing(String amount);

  /// Money account details (S26): what a screen reader says for a day heading or a period or year row; label is the day, period or year, the others spoken amounts.
  ///
  /// In vi, this message translates to:
  /// **'{label}. Tiền vào {inflow}, Tiền ra {outflow}, Số dư cuối {closing}'**
  String accountDetailRowSpoken(
    String label,
    String inflow,
    String outflow,
    String closing,
  );

  /// Money account details (S26) of a debit card, which has no balance: what a screen reader says for a day heading or a period or year row.
  ///
  /// In vi, this message translates to:
  /// **'{label}. Tiền vào {inflow}, Tiền ra {outflow}'**
  String accountDetailRowSpokenNoBalance(
    String label,
    String inflow,
    String outflow,
  );

  /// Money account details (S26): a period that starts on the 1st, such as "Tháng 11/2026".
  ///
  /// In vi, this message translates to:
  /// **'Tháng {month}/{year}'**
  String accountDetailMonthLabel(String month, String year);

  /// Money account details (S26): a year, such as "Năm 2026".
  ///
  /// In vi, this message translates to:
  /// **'Năm {year}'**
  String accountDetailYearLabel(String year);

  /// Money account details (S26): button to the period before (Day view).
  ///
  /// In vi, this message translates to:
  /// **'Kỳ trước'**
  String get accountDetailPreviousPeriod;

  /// Money account details (S26): button to the period after (Day view).
  ///
  /// In vi, this message translates to:
  /// **'Kỳ sau'**
  String get accountDetailNextPeriod;

  /// Money account details (S26): button to the year before (Month view).
  ///
  /// In vi, this message translates to:
  /// **'Năm trước'**
  String get accountDetailPreviousYear;

  /// Money account details (S26): button to the year after (Month view).
  ///
  /// In vi, this message translates to:
  /// **'Năm sau'**
  String get accountDetailNextYear;

  /// Money account details (S26): the range shown has no transaction of the account.
  ///
  /// In vi, this message translates to:
  /// **'Không có Giao dịch trong khoảng này'**
  String get accountDetailEmptyRange;

  /// Money account details (S26): the account is missing or deleted.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền này không còn'**
  String get accountDetailGoneTitle;

  /// Money account details (S26): body under the title when the account is missing or deleted.
  ///
  /// In vi, this message translates to:
  /// **'Có thể nó đã bị xoá.'**
  String get accountDetailGoneBody;

  /// Money account details (S26): the owner's button to edit the account (S25).
  ///
  /// In vi, this message translates to:
  /// **'Sửa'**
  String get accountDetailEdit;

  /// Tag of a hidden money account on its details (S26).
  ///
  /// In vi, this message translates to:
  /// **'Đã ẩn'**
  String get accountTagHidden;

  /// Title of the balance adjustment screen, and the owner's button to it on the money account details (S26).
  ///
  /// In vi, this message translates to:
  /// **'Điều chỉnh số dư'**
  String get balanceAdjustmentTitle;

  /// Balance adjustment: the balance now; amount is formatted money.
  ///
  /// In vi, this message translates to:
  /// **'Số dư hiện tại: {amount}'**
  String balanceAdjustmentCurrent(String amount);

  /// Balance adjustment: label of the amount field where the owner enters the real balance.
  ///
  /// In vi, this message translates to:
  /// **'Số dư thực tế'**
  String get balanceAdjustmentActualLabel;

  /// Balance adjustment: the actual balance minus the balance now, signed; amount is formatted money.
  ///
  /// In vi, this message translates to:
  /// **'Chênh lệch: {amount}'**
  String balanceAdjustmentDifference(String amount);

  /// Balance adjustment: what a screen reader says for a difference above zero; amount is a spoken amount.
  ///
  /// In vi, this message translates to:
  /// **'Chênh lệch: tăng {amount}'**
  String balanceAdjustmentDifferenceUpSpoken(String amount);

  /// Balance adjustment: what a screen reader says for a difference below zero; amount is a spoken amount.
  ///
  /// In vi, this message translates to:
  /// **'Chênh lệch: giảm {amount}'**
  String balanceAdjustmentDifferenceDownSpoken(String amount);

  /// Balance adjustment: the entered balance is the balance now, so Save is off.
  ///
  /// In vi, this message translates to:
  /// **'Số dư đã khớp, không cần điều chỉnh.'**
  String get balanceAdjustmentMatches;

  /// Name of the hidden system category that balance adjustments are filed under, in the language shown when it is created.
  ///
  /// In vi, this message translates to:
  /// **'Điều chỉnh số dư'**
  String get balanceAdjustmentCategoryName;

  /// Navigation label and title of the transaction templates screen (S31).
  ///
  /// In vi, this message translates to:
  /// **'Mẫu giao dịch'**
  String get navTemplates;

  /// Title of the empty state of the transaction templates screen.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Mẫu nào'**
  String get templatesEmptyTitle;

  /// The one sentence of the empty state of the transaction templates screen.
  ///
  /// In vi, this message translates to:
  /// **'Mẫu giúp ghi nhanh khoản hay lặp, như đi chợ.'**
  String get templatesEmptyBody;

  /// Button that opens the form of a new transaction template.
  ///
  /// In vi, this message translates to:
  /// **'Tạo Mẫu'**
  String get templateCreate;

  /// Title of the form of a new transaction template.
  ///
  /// In vi, this message translates to:
  /// **'Mẫu mới'**
  String get templateFormNewTitle;

  /// Title of the form editing a transaction template.
  ///
  /// In vi, this message translates to:
  /// **'Sửa Mẫu'**
  String get templateFormEditTitle;

  /// Label of the name field of the template form.
  ///
  /// In vi, this message translates to:
  /// **'Tên Mẫu'**
  String get templateFormNameLabel;

  /// Why Save is off on the template form: the name is empty.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên Mẫu'**
  String get templateFormNameEmpty;

  /// Label of the amount field of the template form; the amount may be left empty.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền (không bắt buộc)'**
  String get templateFormAmountLabel;

  /// Button of the template form that deletes the template.
  ///
  /// In vi, this message translates to:
  /// **'Xoá Mẫu'**
  String get templateDelete;

  /// Title of the dialog confirming that a template is deleted.
  ///
  /// In vi, this message translates to:
  /// **'Xoá Mẫu này?'**
  String get templateDeleteTitle;

  /// Body of the dialog confirming that a template is deleted.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch đã ghi từ Mẫu này vẫn giữ nguyên.'**
  String get templateDeleteBody;

  /// Shown when the template a form opens for no longer exists or was deleted.
  ///
  /// In vi, this message translates to:
  /// **'Mẫu này không còn'**
  String get templateNotFoundTitle;

  /// Explanation under "This template is gone".
  ///
  /// In vi, this message translates to:
  /// **'Có thể ai đó trong Hộ đã xoá Mẫu này.'**
  String get templateNotFoundBody;

  /// Text button next to the templates heading on Home; opens the templates screen.
  ///
  /// In vi, this message translates to:
  /// **'Sửa'**
  String get templatesEdit;

  /// Button scrolling the Home template row back by one view (expanded windows).
  ///
  /// In vi, this message translates to:
  /// **'Mẫu trước'**
  String get templatesPrevious;

  /// Button scrolling the Home template row forward by one view (expanded windows).
  ///
  /// In vi, this message translates to:
  /// **'Mẫu sau'**
  String get templatesNext;

  /// Title of the record form opened from a template; name is the template name.
  ///
  /// In vi, this message translates to:
  /// **'Mẫu: {name}'**
  String recordFromTemplateTitle(String name);

  /// What a screen reader says for a template chip or row: its name and its detail line.
  ///
  /// In vi, this message translates to:
  /// **'{name}, {detail}'**
  String templateChipSpoken(String name, String detail);

  /// Detail line of a template: its amount and its money account.
  ///
  /// In vi, this message translates to:
  /// **'{amount} · {account}'**
  String templateDetailAmountAccount(String amount, String account);

  /// Accounts of a transfer template: source and destination.
  ///
  /// In vi, this message translates to:
  /// **'{from} → {to}'**
  String templateDetailTransfer(String from, String to);

  /// Owner's button at the end of the money account form (S25) that deletes the account.
  ///
  /// In vi, this message translates to:
  /// **'Xoá Tài khoản tiền'**
  String get accountDelete;

  /// Title of the dialog that confirms deleting a money account; account is its name.
  ///
  /// In vi, this message translates to:
  /// **'Xoá {account}?'**
  String accountDeleteTitle(String account);

  /// Body of the dialog that confirms deleting a money account: how many shown transactions use it (incomes, expenses with fees, transfers), what deleting does, and that it can be restored at any time.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, =0{Tài khoản tiền này chưa có Giao dịch nào. Thu/Chi của nó sẽ ẩn khỏi sổ và báo cáo tới khi khôi phục; khôi phục được bất cứ lúc nào ở Tài khoản tiền đã xoá.} other{{count} Giao dịch có Tài khoản tiền này. Thu/Chi của nó sẽ ẩn khỏi sổ và báo cáo tới khi khôi phục; khôi phục được bất cứ lúc nào ở Tài khoản tiền đã xoá.}}'**
  String accountDeleteBody(int count);

  /// Delete account dialog: line before the list of the other money accounts that have transfers with the deleted one.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản với các Tài khoản tiền sau vẫn hiện và vẫn tính vào Số dư của chúng:'**
  String get accountDeleteTransfersIntro;

  /// Delete account dialog for a bank account: the debit cards linked to it, deleted with it; cards is their names joined by commas.
  ///
  /// In vi, this message translates to:
  /// **'Thẻ ghi nợ liên kết cũng bị xoá: {cards}'**
  String accountDeleteLinkedCards(String cards);

  /// Delete account dialog for a debit card: its expenses stop drawing on its linked bank account until it is restored; bank is that account's name.
  ///
  /// In vi, this message translates to:
  /// **'Chi bằng thẻ này sẽ không còn trừ vào {bank} tới khi khôi phục.'**
  String accountDeleteDebitCardNote(String bank);

  /// Snackbar after a money account was deleted; account is its name.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá {account}.'**
  String accountDeleted(String account);

  /// Snackbar after a deleted money account was restored; account is its name.
  ///
  /// In vi, this message translates to:
  /// **'Đã khôi phục {account}.'**
  String accountRestored(String account);

  /// Owner's row at the end of the money accounts screen (S24) that opens the deleted accounts screen (S28), with how many there are.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{Tài khoản tiền đã xoá ({count})}}'**
  String deletedAccountsEntry(int count);

  /// Title of the deleted money accounts screen (S28).
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền đã xoá'**
  String get deletedAccountsTitle;

  /// Line at the top of the deleted money accounts screen (S28): what restoring does.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục để Tài khoản tiền và Thu/Chi của nó trở lại sổ và báo cáo. Chuyển khoản với Tài khoản tiền còn dùng vẫn hiện ở phía còn dùng.'**
  String get deletedAccountsIntro;

  /// Title of the empty state of the deleted money accounts screen (S28).
  ///
  /// In vi, this message translates to:
  /// **'Không có Tài khoản tiền nào đã xoá'**
  String get deletedAccountsEmptyTitle;

  /// Line of the empty state of the deleted money accounts screen (S28).
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền bạn xoá sẽ nằm ở đây để khôi phục.'**
  String get deletedAccountsEmptyBody;

  /// Line of a deleted money account (S28): the day it was deleted, in the device time zone; date is a formatted day.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá {date}'**
  String deletedAccountsDeletedOn(String date);

  /// Line of a deleted debit card (S28) whose bank account is deleted too, instead of its restore button; bank is that account's name.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục {bank} trước'**
  String deletedAccountsRestoreFirst(String bank);

  /// What a screen reader says for the restore button of a deleted money account (S28); account is its name.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục {account}'**
  String deletedAccountsRestoreLabel(String account);

  /// Screen reader label of the group of book views (Ngày, Lịch, Tuần, Tháng, Tổng kết).
  ///
  /// In vi, this message translates to:
  /// **'Cách xem Sổ'**
  String get bookViewSwitcherLabel;

  /// Book view that lists the transactions day by day.
  ///
  /// In vi, this message translates to:
  /// **'Ngày'**
  String get bookViewDay;

  /// Book view that shows the range as a calendar.
  ///
  /// In vi, this message translates to:
  /// **'Lịch'**
  String get bookViewCalendar;

  /// Book view that shows the totals of each week.
  ///
  /// In vi, this message translates to:
  /// **'Tuần'**
  String get bookViewWeek;

  /// Book view that shows the totals of each period of the year.
  ///
  /// In vi, this message translates to:
  /// **'Tháng'**
  String get bookViewMonth;

  /// Book view that sums up the range.
  ///
  /// In vi, this message translates to:
  /// **'Tổng kết'**
  String get bookViewSummary;

  /// Title of the sheet that chooses the kind of range of the book.
  ///
  /// In vi, this message translates to:
  /// **'Khoảng báo cáo'**
  String get bookRangeSheetTitle;

  /// Kind of range of the book: one week, from the household's first day of the week.
  ///
  /// In vi, this message translates to:
  /// **'Tuần'**
  String get bookRangeWeek;

  /// Kind of range of the book: one period of the household.
  ///
  /// In vi, this message translates to:
  /// **'Tháng (Kỳ)'**
  String get bookRangePeriod;

  /// Kind of range of the book: twelve periods.
  ///
  /// In vi, this message translates to:
  /// **'Năm'**
  String get bookRangeYear;

  /// Kind of range of the book: days the user chooses.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn'**
  String get bookRangeCustom;

  /// Caption under the range of the book when it is a period; day is the period start day (1 to 28).
  ///
  /// In vi, this message translates to:
  /// **'Kỳ bắt đầu ngày {day}'**
  String bookRangeCaptionPeriod(int day);

  /// Caption under the range of the book when it is a year; year is written without grouping, such as 2026.
  ///
  /// In vi, this message translates to:
  /// **'Năm {year}'**
  String bookRangeCaptionYear(String year);

  /// What a screen reader says for the range button of the book; kind is the kind of range, range its first and last days.
  ///
  /// In vi, this message translates to:
  /// **'{kind}, {range}. Đổi khoảng'**
  String bookRangeButtonSpoken(String kind, String range);

  /// Tooltip of the button to the range before; kind is week, period, year or custom.
  ///
  /// In vi, this message translates to:
  /// **'{kind, select, week{Tuần trước} period{Kỳ trước} year{Năm trước} other{Khoảng trước}}'**
  String bookRangePrevious(String kind);

  /// Tooltip of the button to the range after; kind is week, period, year or custom.
  ///
  /// In vi, this message translates to:
  /// **'{kind, select, week{Tuần sau} period{Kỳ sau} year{Năm sau} other{Khoảng sau}}'**
  String bookRangeNext(String kind);

  /// Label of what remains (income minus expense) of a range of the book that is not a period.
  ///
  /// In vi, this message translates to:
  /// **'Còn lại'**
  String get bookRemaining;

  /// Title of the book when the range shown (not a period) has no transaction.
  ///
  /// In vi, this message translates to:
  /// **'Khoảng này chưa có Giao dịch'**
  String get bookEmptyRangeTitle;

  /// Explanation of the book when the range shown (not a period) has no transaction.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch của khoảng này hiện ra ở đây, xếp theo ngày.'**
  String get bookEmptyRangeBody;

  /// Short name of a day of the week, at the top of a calendar column; weekday is 1 (Monday) to 7 (Sunday).
  ///
  /// In vi, this message translates to:
  /// **'{weekday, select, 1{T2} 2{T3} 3{T4} 4{T5} 5{T6} 6{T7} 7{CN} other{}}'**
  String bookWeekdayShort(String weekday);

  /// A day as a screen reader says it in the calendar, such as "24 tháng 11"; day and month are numbers.
  ///
  /// In vi, this message translates to:
  /// **'{day} tháng {month}'**
  String bookCalendarDate(String day, String month);

  /// What a screen reader says for a day of the calendar with transactions; day is the day ("Thứ Ba, 24 tháng 11"), totals its income and expense.
  ///
  /// In vi, this message translates to:
  /// **'{day}: {totals}'**
  String bookCalendarDaySpoken(String day, String totals);

  /// What a screen reader says for a day of the calendar without transactions; day is the day ("Thứ Tư, 25 tháng 11").
  ///
  /// In vi, this message translates to:
  /// **'{day}, không có Giao dịch'**
  String bookCalendarDayEmptySpoken(String day);

  /// What a screen reader says for today in the calendar; label is what it says for the day.
  ///
  /// In vi, this message translates to:
  /// **'{label}, hôm nay'**
  String bookCalendarTodaySpoken(String label);

  /// Heading of a week in the calendar shown as a list (large text); range is its first and last days in the range.
  ///
  /// In vi, this message translates to:
  /// **'Tuần {range}'**
  String bookCalendarWeekHeading(String range);

  /// What a screen reader says a double tap on a day of the calendar does; date is the day, such as "24 tháng 11".
  ///
  /// In vi, this message translates to:
  /// **'Mở ngày {date}'**
  String bookCalendarOpenDay(String date);

  /// What a screen reader says for the range of the book in the Month view, where it is not a button; kind is the kind of range ("Năm"), range its first and last days.
  ///
  /// In vi, this message translates to:
  /// **'{kind}, {range}'**
  String bookRangeSpoken(String kind, String range);

  /// A range of days within one month as a screen reader says it, such as "16 đến 22 tháng 11"; first and last are day numbers, month the month number.
  ///
  /// In vi, this message translates to:
  /// **'{first} đến {last} tháng {month}'**
  String bookSpokenRangeSameMonth(String first, String last, String month);

  /// A range of days over two months as a screen reader says it, such as "30 tháng 11 đến 4 tháng 12"; first and last are days such as "30 tháng 11".
  ///
  /// In vi, this message translates to:
  /// **'{first} đến {last}'**
  String bookSpokenRange(String first, String last);

  /// What a screen reader says for a row of the Week or Month view of the book; kind is week or period, range the days spoken ("16 đến 22 tháng 11"), income, expense and remaining the amounts spoken.
  ///
  /// In vi, this message translates to:
  /// **'{kind, select, week{Tuần} other{Kỳ}} {range}: Thu {income}, Chi {expense}, Còn lại {remaining}'**
  String bookPeriodRowSpoken(
    String kind,
    String range,
    String income,
    String expense,
    String remaining,
  );

  /// What a screen reader says a double tap on a row of the Week or Month view does: it opens the Day view of that range.
  ///
  /// In vi, this message translates to:
  /// **'Xem Giao dịch của khoảng này'**
  String get bookPeriodRowOpen;

  /// Heading of the block of the Summary view of the book that lists the expense of each account over the range.
  ///
  /// In vi, this message translates to:
  /// **'Chi theo Tài khoản tiền'**
  String get bookSummaryAccountsHeading;

  /// Label of the last line of the expense by account block of the Summary view: the expense of the range, the sum of the lines above.
  ///
  /// In vi, this message translates to:
  /// **'Tổng Chi'**
  String get bookSummaryExpenseTotal;

  /// Shown in the expense by account block of the Summary view when the range has transactions but no expense.
  ///
  /// In vi, this message translates to:
  /// **'Không có khoản Chi trong khoảng này'**
  String get bookSummaryNoExpense;

  /// What a screen reader says for a line of the expense by account block of the Summary view; account is the account name, amount the expense spoken ("392.000 đồng", "âm 50.000 đồng").
  ///
  /// In vi, this message translates to:
  /// **'{account}: Chi {amount}'**
  String bookSummaryAccountSpoken(String account, String amount);

  /// What a screen reader says for the total line of the expense by account block of the Summary view; amount is the expense of the range spoken ("392.000 đồng").
  ///
  /// In vi, this message translates to:
  /// **'Tổng Chi: {amount}'**
  String bookSummaryTotalSpoken(String amount);

  /// Label of the search field of the book (Day view and the book table); it searches the notes of the transactions.
  ///
  /// In vi, this message translates to:
  /// **'Tìm theo ghi chú'**
  String get bookSearchLabel;

  /// Tooltip and screen reader label of the button that clears the search field of the book.
  ///
  /// In vi, this message translates to:
  /// **'Xoá từ khoá'**
  String get bookSearchClear;

  /// Name of the account filter chip of the book.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền'**
  String get bookFilterFieldAccounts;

  /// Name of the category filter chip of the book.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục'**
  String get bookFilterFieldCategories;

  /// Name of the filter chip of the book on who created the transactions.
  ///
  /// In vi, this message translates to:
  /// **'Người tạo'**
  String get bookFilterFieldCreators;

  /// Name of the tag filter chip of the book.
  ///
  /// In vi, this message translates to:
  /// **'Tag'**
  String get bookFilterFieldTags;

  /// Name of the filter chip of the book on the kind of transaction (income, expense, transfer).
  ///
  /// In vi, this message translates to:
  /// **'Loại'**
  String get bookFilterFieldKinds;

  /// Name of the filter chip of the book on some days of the range shown.
  ///
  /// In vi, this message translates to:
  /// **'Khoảng thời gian'**
  String get bookFilterFieldDays;

  /// Text of a filter chip of the book; field is the name of the chip ("Danh mục"), value what it keeps ("Tất cả", "Techcombank +2").
  ///
  /// In vi, this message translates to:
  /// **'{field}: {value}'**
  String bookFilterChip(String field, String value);

  /// Value of a filter chip of the book that keeps everything.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get bookFilterAll;

  /// Value of the "created by" filter chip of the book when it keeps everyone.
  ///
  /// In vi, this message translates to:
  /// **'Mọi người'**
  String get bookFilterEveryone;

  /// Value of the date range filter chip of the book when it keeps the whole period shown, and its choice in the sheet.
  ///
  /// In vi, this message translates to:
  /// **'Cả Kỳ'**
  String get bookFilterWholePeriod;

  /// Value of the date range filter chip of the book when it keeps the whole range shown (a week, a year or a custom range), and its choice in the sheet.
  ///
  /// In vi, this message translates to:
  /// **'Cả khoảng'**
  String get bookFilterWholeRange;

  /// Value of a filter chip of the book with several choices: the first one and how many others.
  ///
  /// In vi, this message translates to:
  /// **'{first} +{count}'**
  String bookFilterMore(String first, int count);

  /// A choice of the account filter of the book: every account of a type ("Mọi Quỹ").
  ///
  /// In vi, this message translates to:
  /// **'Mọi {type}'**
  String bookFilterAllOfType(String type);

  /// Heading of the choices by account type in the account filter sheet of the book.
  ///
  /// In vi, this message translates to:
  /// **'Theo loại'**
  String get bookFilterByType;

  /// Heading of the choices of single accounts in the account filter sheet of the book.
  ///
  /// In vi, this message translates to:
  /// **'Từng Tài khoản tiền'**
  String get bookFilterByAccount;

  /// Screen reader label and tooltip of the ✕ of an active filter chip of the book; field is the chip name.
  ///
  /// In vi, this message translates to:
  /// **'Xoá bộ lọc {field}'**
  String bookFilterClearField(String field);

  /// Button of a filter sheet of the book that applies the choices.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get bookFilterDone;

  /// Shown in the tag filter sheet of the book when no transaction has a tag.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Tag nào.'**
  String get bookFilterNoTags;

  /// Choice of the date range filter sheet of the book that opens the date range picker.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ngày…'**
  String get bookFilterPickDays;

  /// How many rows the search and filters of the book keep; shown on the results card and the footer of the book table, and announced to screen readers.
  ///
  /// In vi, this message translates to:
  /// **'{count} Giao dịch khớp'**
  String bookFilterMatchCount(int count);

  /// Screen reader name of the card (and the footer of the book table) with the totals of the search and filter results of the book.
  ///
  /// In vi, this message translates to:
  /// **'Tổng của kết quả'**
  String get bookResultsTitle;

  /// Title of the empty state of the book when the search and filters keep nothing.
  ///
  /// In vi, this message translates to:
  /// **'Không có Giao dịch khớp.'**
  String get bookNoMatchTitle;

  /// Body of the empty state of the book when the search and filters keep nothing.
  ///
  /// In vi, this message translates to:
  /// **'Thử bỏ bớt điều kiện hoặc đổi từ khoá.'**
  String get bookNoMatchBody;

  /// Button of the empty state of the book that clears the search and every filter.
  ///
  /// In vi, this message translates to:
  /// **'Xoá bộ lọc'**
  String get bookFilterClearAll;

  /// Tooltip and screen reader label of the search button of the pinned book header (compact windows); opens the search field.
  ///
  /// In vi, this message translates to:
  /// **'Tìm Giao dịch'**
  String get bookSearchOpen;

  /// Tooltip and screen reader label of the button that closes the search field of the book and drops its words.
  ///
  /// In vi, this message translates to:
  /// **'Đóng tìm'**
  String get bookSearchClose;

  /// Tooltip and label of the filter button of the book header; also the title of the filter sheet.
  ///
  /// In vi, this message translates to:
  /// **'Bộ lọc'**
  String get bookFilterButton;

  /// Screen reader label of the filter button while count filter conditions are on (the search words are not counted).
  ///
  /// In vi, this message translates to:
  /// **'Bộ lọc, đang lọc {count} điều kiện'**
  String bookFilterButtonActive(int count);

  /// Label of the filter button of the expanded book header while count filter conditions are on.
  ///
  /// In vi, this message translates to:
  /// **'Bộ lọc ({count})'**
  String bookFilterButtonCount(int count);

  /// Row of the filter sheet of the book for the funds (a view of the account condition).
  ///
  /// In vi, this message translates to:
  /// **'Quỹ'**
  String get bookFilterFieldFunds;

  /// Screen reader label of a row of the filter sheet: the field and what it keeps.
  ///
  /// In vi, this message translates to:
  /// **'{field}, {value}'**
  String bookFilterRowLabel(String field, String value);

  /// Title of the account card of the book table when it is filtered on one account; account is its name, range the days ("05/11/2026 – 04/12/2026").
  ///
  /// In vi, this message translates to:
  /// **'{account} · {range}'**
  String bookAccountCardTitle(String account, String range);

  /// Label of the tile of the account card of the book table with the balance before the range.
  ///
  /// In vi, this message translates to:
  /// **'Số dư đầu'**
  String get bookAccountOpening;

  /// Label of the tile of the account card of the book table with what internal transfers brought in.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản vào'**
  String get bookAccountTransferIn;

  /// Label of the tile of the account card of the book table with what internal transfers took out.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản ra'**
  String get bookAccountTransferOut;

  /// Label of the balance at the end of the range on the account card of the book table.
  ///
  /// In vi, this message translates to:
  /// **'Số dư cuối'**
  String get bookAccountClosing;

  /// Under the income tile of the account card of the book table: how many transactions.
  ///
  /// In vi, this message translates to:
  /// **'{count} Giao dịch'**
  String bookAccountCount(int count);

  /// Under the expense tile of the account card of the book table: how many expenses and how many transfer fees.
  ///
  /// In vi, this message translates to:
  /// **'{count} Giao dịch + {fees} phí chuyển khoản'**
  String bookAccountExpenseCount(int count, int fees);

  /// Under a transfer tile of the account card of the book table: how many transfers.
  ///
  /// In vi, this message translates to:
  /// **'{count} Chuyển khoản'**
  String bookAccountTransferCount(int count);

  /// The formula line of the account card of the book table.
  ///
  /// In vi, this message translates to:
  /// **'Số dư cuối = Số dư đầu + Thu − Chi + Chuyển khoản vào − Chuyển khoản ra. Phí chuyển khoản tính vào Chi.'**
  String get bookAccountFormula;

  /// What a screen reader says for a tile of the account card of the book table ("Số dư đầu: 18.240.000 đồng, 05/11/2026").
  ///
  /// In vi, this message translates to:
  /// **'{label}: {amount}, {detail}'**
  String bookAccountTileSpoken(String label, String amount, String detail);

  /// What a screen reader says instead of the balance of a debit card on the account card of the book table (it shows "—").
  ///
  /// In vi, this message translates to:
  /// **'không có số dư riêng'**
  String get bookAccountNoBalance;

  /// The first of the three top tabs of Reports: the report of a range (selected).
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo'**
  String get reportsTabReport;

  /// The second top tab of Reports: trends over several ranges (not available yet).
  ///
  /// In vi, this message translates to:
  /// **'Xu hướng'**
  String get reportsTabTrend;

  /// The third top tab of Reports: budgets (not available yet).
  ///
  /// In vi, this message translates to:
  /// **'Ngân sách'**
  String get reportsTabBudget;

  /// What a screen reader says for the selected top tab of Reports ("Báo cáo, tab 1 trên 3, đã chọn").
  ///
  /// In vi, this message translates to:
  /// **'{name}, tab {index} trên {count}, đã chọn'**
  String reportsTabSelectedSpoken(String name, int index, int count);

  /// What a screen reader says for the group of breakdown tabs of Reports (Danh mục · Tài khoản tiền · Quỹ · Người tạo).
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo theo'**
  String get reportsBreakdownLabel;

  /// Breakdown tab of Reports: by category.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục'**
  String get reportsBreakdownCategory;

  /// Breakdown tab of Reports: by account (not available yet).
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền'**
  String get reportsBreakdownAccount;

  /// Breakdown tab of Reports: by fund (not available yet).
  ///
  /// In vi, this message translates to:
  /// **'Quỹ'**
  String get reportsBreakdownFund;

  /// Breakdown tab of Reports: by the member who created the transaction (not available yet).
  ///
  /// In vi, this message translates to:
  /// **'Người tạo'**
  String get reportsBreakdownCreator;

  /// Tooltip and screen reader name of the more (⋮) menu of Reports.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn báo cáo'**
  String get reportsOptions;

  /// What a screen reader adds to a checked menu item of Reports.
  ///
  /// In vi, this message translates to:
  /// **'đã bật'**
  String get reportsOptionOn;

  /// What a screen reader adds to an unchecked menu item of Reports.
  ///
  /// In vi, this message translates to:
  /// **'đã tắt'**
  String get reportsOptionOff;

  /// Screen reader name of the selected Chi or Thu cell of the totals strip of Reports.
  ///
  /// In vi, this message translates to:
  /// **'{kind}, đã chọn'**
  String summaryStripKindSelected(String kind);

  /// Text button at the end of the period row of the budget tab; screen readers say the longer budgetEdit.
  ///
  /// In vi, this message translates to:
  /// **'Sửa'**
  String get budgetEditShort;

  /// Owner button of the empty budget state that starts setting a category limit.
  ///
  /// In vi, this message translates to:
  /// **'Đặt Ngân sách'**
  String get budgetEmptyAction;

  /// What a screen reader says for the Chi · Thu switch of the category breakdown of Reports.
  ///
  /// In vi, this message translates to:
  /// **'Chi hay Thu'**
  String get reportsKindLabel;

  /// Heading above the income, expense and remaining card of Reports.
  ///
  /// In vi, this message translates to:
  /// **'Tóm tắt'**
  String get reportsSummaryHeading;

  /// Heading above the chart of Reports.
  ///
  /// In vi, this message translates to:
  /// **'Biểu đồ'**
  String get reportsChartHeading;

  /// Heading above the list of rows of the breakdown of Reports; tab is the name of the breakdown tab ("Danh mục").
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết theo {tab}'**
  String reportsDetailHeading(String tab);

  /// Title of the chart of Reports; kind is expense or income, tab the name of the breakdown shown (Danh mục, Tài khoản tiền, Người tạo).
  ///
  /// In vi, this message translates to:
  /// **'{kind, select, income{Thu theo {tab}} other{Chi theo {tab}}}'**
  String reportsChartTitle(String kind, String tab);

  /// The line of text that sums up the category chart of Reports: the largest category, its amount and its share; kind is expense or income. Screen readers hear the amount spoken.
  ///
  /// In vi, this message translates to:
  /// **'{kind, select, income{Thu lớn nhất} other{Chi lớn nhất}}: {name} {amount}, {percent}%'**
  String reportsChartLargest(
    String kind,
    String name,
    String amount,
    int percent,
  );

  /// A whole percent of the category breakdown of Reports ("38%").
  ///
  /// In vi, this message translates to:
  /// **'{percent}%'**
  String reportsPercent(int percent);

  /// Button of the chart of Reports that shows its figures as a table.
  ///
  /// In vi, this message translates to:
  /// **'Xem dạng bảng'**
  String get reportsShowTable;

  /// Button of the chart of Reports that shows the chart again instead of the table.
  ///
  /// In vi, this message translates to:
  /// **'Xem dạng biểu đồ'**
  String get reportsShowChart;

  /// Column heading of the table of the chart of Reports: the amount.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền'**
  String get reportsTableAmount;

  /// Column heading of the table of the chart of Reports: the share in percent.
  ///
  /// In vi, this message translates to:
  /// **'Tỷ lệ'**
  String get reportsTableShare;

  /// Under a category of the breakdown of Reports: how many of its subcategories have transactions in the range.
  ///
  /// In vi, this message translates to:
  /// **'{count} Danh mục con'**
  String reportsSubcategoryCount(int count);

  /// A line under a category of the breakdown of Reports: what was recorded on the category itself, not on a subcategory.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ {category}'**
  String reportsParentOnly(String category);

  /// What a screen reader says first for a category of the breakdown of Reports; amount is spoken with its kind ("Chi 7.600.000 đồng").
  ///
  /// In vi, this message translates to:
  /// **'{name}, {amount}'**
  String reportsRowSpoken(String name, String amount);

  /// What a screen reader says for a category of the breakdown of Reports: text, then one more part (how many subcategories, the share, expanded or collapsed).
  ///
  /// In vi, this message translates to:
  /// **'{text}, {more}'**
  String reportsSpokenMore(String text, String more);

  /// What a screen reader says for a subcategory line of the breakdown of Reports; amount is spoken with its kind ("Đi chợ: Chi 392.000 đồng").
  ///
  /// In vi, this message translates to:
  /// **'{name}: {amount}'**
  String reportsSubcategorySpoken(String name, String amount);

  /// Said by screen readers for a category of Reports whose subcategories are shown.
  ///
  /// In vi, this message translates to:
  /// **'đã mở'**
  String get reportsExpanded;

  /// Said by screen readers for a category of Reports whose subcategories are hidden.
  ///
  /// In vi, this message translates to:
  /// **'đã gập'**
  String get reportsCollapsed;

  /// Shown in Reports when no income or expense of the range counts.
  ///
  /// In vi, this message translates to:
  /// **'Không có Giao dịch trong khoảng này'**
  String get reportsEmptyTitle;

  /// Under the empty state of Reports when the range has no income or expense.
  ///
  /// In vi, this message translates to:
  /// **'Chọn khoảng khác ở trên để xem báo cáo của khoảng đó.'**
  String get reportsEmptyBody;

  /// Shown in the category breakdown of Reports, on Thu, when the range has transactions but no income.
  ///
  /// In vi, this message translates to:
  /// **'Không có khoản Thu trong khoảng này'**
  String get reportsNoIncome;

  /// Label of the switch of Reports that leaves balance adjustments out of the summary card and the breakdowns, for this session only.
  ///
  /// In vi, this message translates to:
  /// **'Loại Giao dịch điều chỉnh khỏi Thu/Chi'**
  String get reportsExcludeAdjustments;

  /// Third scope line of the summary card of Reports while balance adjustments are left out.
  ///
  /// In vi, this message translates to:
  /// **'Đã loại Giao dịch điều chỉnh'**
  String get reportsAdjustmentsExcluded;

  /// Label of a cell of a fund row in Reports: what transfers paid into the fund.
  ///
  /// In vi, this message translates to:
  /// **'Nạp vào'**
  String get reportsFundDeposit;

  /// Label of a cell of a fund row in Reports: what transfers took out of the fund.
  ///
  /// In vi, this message translates to:
  /// **'Rút ra'**
  String get reportsFundWithdrawal;

  /// Said by screen readers for one cell of a fund row in Reports: its label and its amount spoken.
  ///
  /// In vi, this message translates to:
  /// **'{label} {amount}'**
  String reportsFundCellSpoken(String label, String amount);

  /// Said by screen readers for a fund row of Reports: the fund's name and its four cells, each already spoken.
  ///
  /// In vi, this message translates to:
  /// **'{name}: {income}, {expense}, {deposit}, {withdrawal}'**
  String reportsFundRowSpoken(
    String name,
    String income,
    String expense,
    String deposit,
    String withdrawal,
  );

  /// Shown on the fund tab of Reports when no transaction of the range touches a fund.
  ///
  /// In vi, this message translates to:
  /// **'Không có Giao dịch của Quỹ trong khoảng này'**
  String get reportsFundEmpty;

  /// Title of the export sheet (S19), and the name of the action that opens it (Reports button, book menu item).
  ///
  /// In vi, this message translates to:
  /// **'Xuất'**
  String get exportTitle;

  /// Export sheet: heading of the file format choices.
  ///
  /// In vi, this message translates to:
  /// **'Định dạng'**
  String get exportFormatHeading;

  /// Export sheet: the Excel format choice.
  ///
  /// In vi, this message translates to:
  /// **'Excel (.xlsx)'**
  String get exportFormatXlsx;

  /// Export sheet: the CSV format choice.
  ///
  /// In vi, this message translates to:
  /// **'CSV'**
  String get exportFormatCsv;

  /// Export sheet: the JSON format choice (full data, only when the sheet opens from Settings).
  ///
  /// In vi, this message translates to:
  /// **'JSON'**
  String get exportFormatJson;

  /// Export sheet: heading of the range choices.
  ///
  /// In vi, this message translates to:
  /// **'Khoảng'**
  String get exportRangeHeading;

  /// Export sheet: export the range shown on the screen the sheet opened from.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ đang xem'**
  String get exportRangeViewed;

  /// Export sheet: export every day; also the range label of such a file and its button.
  ///
  /// In vi, this message translates to:
  /// **'Toàn bộ dữ liệu'**
  String get exportRangeAll;

  /// Export sheet: choose the days with the date range picker.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn'**
  String get exportRangeCustom;

  /// Export sheet: the main button for the Excel format.
  ///
  /// In vi, this message translates to:
  /// **'Xuất Excel · {range}'**
  String exportRunExcel(String range);

  /// Export sheet: the main button for the CSV format.
  ///
  /// In vi, this message translates to:
  /// **'Xuất CSV · {range}'**
  String exportRunCsv(String range);

  /// Export sheet: the main button for the JSON format, which always exports all data.
  ///
  /// In vi, this message translates to:
  /// **'Xuất JSON · {range}'**
  String exportRunJson(String range);

  /// Export sheet: shown with a progress bar while the file is made.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạo file…'**
  String get exportWorking;

  /// Export: the file could not be made or shared.
  ///
  /// In vi, this message translates to:
  /// **'Không tạo được file'**
  String get exportFailed;

  /// Export sheet: runs the same export again after it failed.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get exportRetry;

  /// Button next to Drop on a refused change and on the leave screen: exports the unsynced changes to an Excel file.
  ///
  /// In vi, this message translates to:
  /// **'Xuất ra file'**
  String get exportToFile;

  /// Exported file: the private fund of another member, written without any name.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ riêng'**
  String get exportPrivateFund;

  /// Exported file: yes in a column such as Hidden or Balance adjustment (empty means no).
  ///
  /// In vi, this message translates to:
  /// **'Có'**
  String get exportYes;

  /// Exported file: name of the transactions sheet (at most 31 characters).
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch'**
  String get exportSheetTransactions;

  /// Exported file: name of the accounts sheet (at most 31 characters).
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền'**
  String get exportSheetAccounts;

  /// Exported file: name of the categories sheet (at most 31 characters).
  ///
  /// In vi, this message translates to:
  /// **'Danh mục'**
  String get exportSheetCategories;

  /// Exported file: name of the info sheet (at most 31 characters).
  ///
  /// In vi, this message translates to:
  /// **'Thông tin'**
  String get exportSheetInfo;

  /// Exported file, info sheet: the version of the file layout.
  ///
  /// In vi, this message translates to:
  /// **'Phiên bản định dạng'**
  String get exportInfoFormatVersion;

  /// Exported file, info sheet: the days exported.
  ///
  /// In vi, this message translates to:
  /// **'Khoảng'**
  String get exportInfoRange;

  /// Exported file, info sheet: when the file was made.
  ///
  /// In vi, this message translates to:
  /// **'Thời điểm xuất'**
  String get exportInfoExportedAt;

  /// Exported file: column of the day of a transaction.
  ///
  /// In vi, this message translates to:
  /// **'Ngày'**
  String get exportColumnDate;

  /// Exported file: column of the time of a transaction.
  ///
  /// In vi, this message translates to:
  /// **'Giờ'**
  String get exportColumnTime;

  /// Exported file: column of the kind of a transaction, the type of an account or the kind of a category.
  ///
  /// In vi, this message translates to:
  /// **'Loại'**
  String get exportColumnKind;

  /// Exported file: column of the amount.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền'**
  String get exportColumnAmount;

  /// Exported file: column of the currency code.
  ///
  /// In vi, this message translates to:
  /// **'Tiền tệ'**
  String get exportColumnCurrency;

  /// Exported file: column of the account (the source of a transfer).
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền'**
  String get exportColumnAccount;

  /// Exported file: column of the destination account of a transfer.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền đích'**
  String get exportColumnToAccount;

  /// Exported file: column of the exchange rate to the main currency.
  ///
  /// In vi, this message translates to:
  /// **'Tỷ giá'**
  String get exportColumnFxRate;

  /// Exported file: column of the amount the destination of a transfer receives in its currency.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền đích'**
  String get exportColumnToAmount;

  /// Exported file: column of the fee of a transfer.
  ///
  /// In vi, this message translates to:
  /// **'Phí'**
  String get exportColumnFee;

  /// Exported file: column of the category (the parent of a subcategory).
  ///
  /// In vi, this message translates to:
  /// **'Danh mục'**
  String get exportColumnCategory;

  /// Exported file: column of the subcategory.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục con'**
  String get exportColumnSubcategory;

  /// Exported file: column of the note.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú'**
  String get exportColumnNote;

  /// Exported file: column of the tags.
  ///
  /// In vi, this message translates to:
  /// **'Tag'**
  String get exportColumnTags;

  /// Exported file: column that marks a balance adjustment.
  ///
  /// In vi, this message translates to:
  /// **'Điều chỉnh số dư'**
  String get exportColumnAdjustment;

  /// Exported file: column of the member who recorded the transaction.
  ///
  /// In vi, this message translates to:
  /// **'Người ghi'**
  String get exportColumnCreatedBy;

  /// Exported file: column of the ID.
  ///
  /// In vi, this message translates to:
  /// **'ID'**
  String get exportColumnId;

  /// Exported file of unsynced changes: column that marks a deleted transaction.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá'**
  String get exportColumnDeleted;

  /// Exported file: column of the name of an account or category.
  ///
  /// In vi, this message translates to:
  /// **'Tên'**
  String get exportColumnName;

  /// Exported file: column of the group of an account.
  ///
  /// In vi, this message translates to:
  /// **'Nhóm'**
  String get exportColumnGroup;

  /// Exported file: column of the initial balance of an account.
  ///
  /// In vi, this message translates to:
  /// **'Số dư ban đầu'**
  String get exportColumnInitialBalance;

  /// Exported file: column that marks an account counted in the total.
  ///
  /// In vi, this message translates to:
  /// **'Tính vào tổng'**
  String get exportColumnIncludeInTotal;

  /// Exported file: column that marks a hidden account or category.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn'**
  String get exportColumnHidden;

  /// Exported file: column of the parent of a subcategory.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục cha'**
  String get exportColumnParent;

  /// Settings: heading of the data section (export).
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu'**
  String get settingsDataHeading;

  /// Settings, data section: opens the export sheet.
  ///
  /// In vi, this message translates to:
  /// **'Xuất Excel, CSV, JSON'**
  String get settingsExportRow;

  /// Book: tooltip of the more (⋮) menu button.
  ///
  /// In vi, this message translates to:
  /// **'Thêm'**
  String get bookMore;

  /// Failure message: the action needs a sign-in within the last few minutes (for example deleting a household); the user must sign in again.
  ///
  /// In vi, this message translates to:
  /// **'Vì an toàn, hãy đăng nhập lại rồi thử lại.'**
  String get failureRecentSignInRequired;

  /// End of S21, owner only: button that starts deleting the household (two steps); also the confirm button of the last step.
  ///
  /// In vi, this message translates to:
  /// **'Xoá Hộ'**
  String get deleteHouseholdAction;

  /// Title of step 1 of deleting a household; household is the household name.
  ///
  /// In vi, this message translates to:
  /// **'Xoá Hộ {household}?'**
  String deleteHouseholdTitle(String household);

  /// Step 1 of deleting a household: how many active members it has; afterwards nobody can use its book.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{Hộ có {count} Thành viên. Sau khi xoá, không ai còn xem hay ghi được sổ của Hộ này.}}'**
  String deleteHouseholdMembersBody(int count);

  /// Step 1 of deleting a household: the number of transactions deleted, inserted into deleteHouseholdDataBody.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} Giao dịch}}'**
  String deleteHouseholdTransactionCount(int count);

  /// Step 1 of deleting a household: the number of accounts deleted, inserted into deleteHouseholdDataBody.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} Tài khoản tiền}}'**
  String deleteHouseholdAccountCount(int count);

  /// Step 1 of deleting a household: what is deleted; transactions and accounts are deleteHouseholdTransactionCount and deleteHouseholdAccountCount.
  ///
  /// In vi, this message translates to:
  /// **'Sẽ bị xoá hẳn: {transactions}, {accounts}, cùng mọi Danh mục, Mẫu, lịch sử sửa và Quỹ riêng của mọi Thành viên.'**
  String deleteHouseholdDataBody(String transactions, String accounts);

  /// Step 1 of deleting a household, while the book is not loaded yet: what is deleted, without numbers.
  ///
  /// In vi, this message translates to:
  /// **'Sẽ bị xoá hẳn: mọi Giao dịch, Tài khoản tiền, Danh mục, Mẫu, lịch sử sửa và Quỹ riêng của mọi Thành viên.'**
  String get deleteHouseholdDataBodyUnknown;

  /// Step 1 of deleting a household: it cannot be restored; server backups keep the data at most 14 more days; export to a file first to keep it.
  ///
  /// In vi, this message translates to:
  /// **'Không khôi phục được. Bản sao lưu trên máy chủ còn giữ tối đa 14 ngày rồi cũng bị xoá. Muốn giữ dữ liệu thì hãy xuất ra file trước.'**
  String get deleteHouseholdKeepBody;

  /// Step 1 of deleting a household, opened from Leave household by the owner alone: leaving is deleting.
  ///
  /// In vi, this message translates to:
  /// **'Bạn là Thành viên duy nhất, nên rời Hộ cũng là xoá Hộ.'**
  String get deleteHouseholdOnlyMemberBody;

  /// Added to step 1 of deleting a household when changes of this household on this device are not on the server yet: deleting now drops them.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{Còn {count} thay đổi trong Hộ này chưa đồng bộ. Xoá Hộ bây giờ thì các thay đổi này sẽ bị bỏ.}}'**
  String deleteHouseholdPendingBody(int count);

  /// Step 1 of deleting a household: goes on to the last step.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get deleteHouseholdContinue;

  /// Title of step 2 (the last) of deleting a household; household is the household name.
  ///
  /// In vi, this message translates to:
  /// **'Xoá hẳn Hộ {household}?'**
  String deleteHouseholdFinalTitle(String household);

  /// Step 2 of deleting a household: the last step; everything goes at once for every member.
  ///
  /// In vi, this message translates to:
  /// **'Đây là bước cuối. Hộ và mọi dữ liệu của Hộ sẽ bị xoá ngay cho tất cả Thành viên.'**
  String get deleteHouseholdFinalBody;

  /// Step 2 of deleting a household when the last sign-in is too old: the user must sign in again (Google, or the password field below).
  ///
  /// In vi, this message translates to:
  /// **'Vì an toàn, hãy đăng nhập lại để xoá Hộ.'**
  String get deleteHouseholdReauthBody;

  /// Step 2 of deleting a household when the last sign-in is too old: signs in again, then deletes.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập lại và xoá'**
  String get deleteHouseholdReauthAction;

  /// Confirm button of step 2 of deleting a household while changes of this household wait to sync: drops them and deletes.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ thay đổi và xoá Hộ'**
  String get deleteHouseholdDiscardAndDelete;

  /// Step 2 of deleting a household: the password typed to sign in again is wrong.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu không đúng'**
  String get deleteHouseholdWrongPassword;

  /// Snackbar on S21 when deleting the household cannot reach the server; followed by a Try again action.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để xoá Hộ.'**
  String get deleteHouseholdNetworkRequired;

  /// Title of the screen shown when the owner deleted a household the user is in, while the app was open; household is the household name.
  ///
  /// In vi, this message translates to:
  /// **'Hộ {household} đã bị xoá'**
  String householdDeletedTitle(String household);

  /// Title of the screen shown when a household the user is in was deleted, when its name was never seen on this device.
  ///
  /// In vi, this message translates to:
  /// **'Hộ này đã bị xoá'**
  String get householdDeletedTitleUnnamed;

  /// Body of the screen shown when a household the user is in was deleted: the owner deleted it with all its data; its data on this device will be cleared.
  ///
  /// In vi, this message translates to:
  /// **'Chủ hộ đã xoá Hộ cùng mọi dữ liệu trên máy chủ. Dữ liệu của Hộ trên máy này sẽ được dọn.'**
  String get householdDeletedBody;

  /// Settings: heading of the section with the privacy policy and withdrawing consent, before the account section.
  ///
  /// In vi, this message translates to:
  /// **'Giới thiệu & pháp lý'**
  String get settingsAboutHeading;

  /// Settings, about and legal section: opens the privacy policy in the browser.
  ///
  /// In vi, this message translates to:
  /// **'Chính sách bảo mật'**
  String get settingsAboutPrivacyPolicy;

  /// Settings, about and legal section: opens the sheet that withdraws consent (usage statistics, error reports, or data processing, which means deleting the account).
  ///
  /// In vi, this message translates to:
  /// **'Rút lại đồng ý'**
  String get settingsAboutWithdrawConsent;

  /// Title of the sheet that withdraws or gives consent again for each purpose.
  ///
  /// In vi, this message translates to:
  /// **'Rút lại đồng ý'**
  String get withdrawConsentTitle;

  /// Withdraw consent sheet: turning a switch off stops sending that data from now on; each change is saved as a new consent record.
  ///
  /// In vi, this message translates to:
  /// **'Tắt một mục để ngừng gửi dữ liệu đó từ bây giờ. Mỗi lần đổi được lưu thành một bản ghi đồng ý mới.'**
  String get withdrawConsentBody;

  /// Withdraw consent sheet: row that withdraws consent to processing the user's data, which leads to deleting the account.
  ///
  /// In vi, this message translates to:
  /// **'Rút lại đồng ý xử lý dữ liệu'**
  String get withdrawConsentCoreTitle;

  /// Withdraw consent sheet: under the data processing row; the app needs the data to work, so withdrawing means deleting the account.
  ///
  /// In vi, this message translates to:
  /// **'App cần xử lý dữ liệu của bạn để hoạt động, nên rút lại nghĩa là xoá tài khoản.'**
  String get withdrawConsentCoreBody;

  /// Settings, account section: starts deleting the user's account (two steps); also the confirm button of the last step.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tài khoản'**
  String get deleteUserAccountAction;

  /// Title of step 1 of deleting the user's account.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tài khoản?'**
  String get deleteUserAccountTitle;

  /// First sentence of step 1 of deleting the account when opened from withdrawing consent to data processing.
  ///
  /// In vi, this message translates to:
  /// **'Rút lại đồng ý xử lý dữ liệu nghĩa là xoá tài khoản.'**
  String get deleteUserAccountFromWithdrawBody;

  /// Step 1 of deleting the account: what is deleted for good.
  ///
  /// In vi, this message translates to:
  /// **'Sẽ bị xoá hẳn: tài khoản đăng nhập, cài đặt, gợi ý ghi chú và Quỹ riêng của bạn ở mọi Hộ.'**
  String get deleteUserAccountDeletedBody;

  /// Step 1 of deleting the account: the households where the user is the only member are deleted too; households is their names, separated by commas.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{Hộ chỉ có mình bạn cũng bị xoá cùng mọi dữ liệu: {households}.}}'**
  String deleteUserAccountHouseholdsBody(int count, String households);

  /// Step 1 of deleting the account: what is kept; the transactions the user recorded in households that others stay in show Former member as their author; the consent records and the action log, without amounts or notes, as the privacy policy says.
  ///
  /// In vi, this message translates to:
  /// **'Được giữ lại: Giao dịch bạn đã ghi trong các Hộ còn người khác, người ghi hiện là “Thành viên cũ”; bằng chứng đồng ý và nhật ký thao tác (không chứa số tiền hay ghi chú), theo chính sách bảo mật.'**
  String get deleteUserAccountKeptBody;

  /// Added to step 1 of deleting the account when changes on this device (any household) are not on the server yet: deleting now drops them.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{Còn {count} thay đổi trên máy này chưa đồng bộ. Xoá tài khoản bây giờ thì các thay đổi này sẽ bị bỏ.}}'**
  String deleteUserAccountPendingBody(int count);

  /// Step 1 of deleting the account: label of the choice of the new owner of a household the user owns with other members; household is its name.
  ///
  /// In vi, this message translates to:
  /// **'Chủ hộ mới của {household}'**
  String deleteUserAccountOwnerLabel(String household);

  /// Step 1 of deleting the account: the default choice of the new owner, picked by the rule below it.
  ///
  /// In vi, this message translates to:
  /// **'Tự động'**
  String get deleteUserAccountOwnerAuto;

  /// Step 1 of deleting the account: one member offered as the new owner, by name and role, such as "Lan · Người ghi".
  ///
  /// In vi, this message translates to:
  /// **'{name} · {role}'**
  String deleteUserAccountOwnerOption(String name, String role);

  /// Step 1 of deleting the account: the rule of the automatic choice of the new owner.
  ///
  /// In vi, this message translates to:
  /// **'Tự động: Người ghi vào Hộ sớm nhất; không có Người ghi thì Thành viên vào Hộ sớm nhất. Không bao giờ là Thành viên trẻ em.'**
  String get deleteUserAccountOwnerRule;

  /// Step 1 of deleting the account while the members of the user's households load; Continue stays off.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải các Hộ của bạn…'**
  String get deleteUserAccountLoading;

  /// Step 1 of deleting the account: stands for a household whose name could not be read.
  ///
  /// In vi, this message translates to:
  /// **'Một Hộ'**
  String get deleteUserAccountHouseholdUnnamed;

  /// Title of step 2 (the last) of deleting the account.
  ///
  /// In vi, this message translates to:
  /// **'Xoá hẳn tài khoản?'**
  String get deleteUserAccountFinalTitle;

  /// Step 2 of deleting the account: the last step; everything goes at once and the app signs out of this device.
  ///
  /// In vi, this message translates to:
  /// **'Đây là bước cuối. Tài khoản và dữ liệu của bạn sẽ bị xoá ngay, rồi app đăng xuất khỏi máy này.'**
  String get deleteUserAccountFinalBody;

  /// Step 2 of deleting the account when the last sign-in is too old: the user must sign in again (Google, or the password field below).
  ///
  /// In vi, this message translates to:
  /// **'Vì an toàn, hãy đăng nhập lại để xoá tài khoản.'**
  String get deleteUserAccountReauthBody;

  /// Confirm button of step 2 of deleting the account while changes on this device would be dropped.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ thay đổi và xoá tài khoản'**
  String get deleteUserAccountDiscardAndDelete;

  /// Snackbar on Settings when deleting the account cannot reach the server; followed by a Try again action.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để xoá tài khoản.'**
  String get deleteUserAccountNetworkRequired;

  /// Title of S8, the public web page that deletes an OurMoney account without the app.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tài khoản OurMoney'**
  String get deleteAccountPageTitle;

  /// Intro of S8, the public account deletion page: what it does and which account to sign in with.
  ///
  /// In vi, this message translates to:
  /// **'Trang này xoá tài khoản OurMoney và dữ liệu của bạn mà không cần cài app. Hãy đăng nhập đúng tài khoản bạn dùng trong app.'**
  String get deleteAccountPageIntro;

  /// S8 under the intro, before the deletion: the steps, that the deletion happens at once (households with only the user go too) and when the server backups expire. Followed by what is deleted and what is kept, as Google Play asks of the deletion page.
  ///
  /// In vi, this message translates to:
  /// **'Cách xoá: đăng nhập, chạm “Xoá tài khoản” rồi xác nhận hai bước. Việc xoá diễn ra ngay, không có thời gian chờ; Hộ chỉ có mình bạn cũng bị xoá cùng mọi dữ liệu. Bản sao lưu máy chủ tự hết trong tối đa 14 ngày.'**
  String get deleteAccountPageHowTo;

  /// S8 once signed in: the email of the signed-in account, or its name when it has no email.
  ///
  /// In vi, this message translates to:
  /// **'Đang đăng nhập: {account}'**
  String deleteAccountPageSignedInAs(String account);

  /// Secondary button of S8 once signed in: signs out (the sign-out dialog) to sign in with another account.
  ///
  /// In vi, this message translates to:
  /// **'Dùng tài khoản khác'**
  String get deleteAccountPageOtherAccount;

  /// S8 after the account was deleted; announced to screen readers.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản này đã được xoá'**
  String get deleteAccountPageDeletedTitle;

  /// S8 after the account was deleted: what is gone now, what the privacy policy keeps, and when the server backups expire.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu đang dùng đã bị xoá, trừ phần chính sách bảo mật nêu là được giữ lại (Giao dịch trong các Hộ còn người khác, bằng chứng đồng ý và nhật ký thao tác). Bản sao lưu máy chủ tự hết trong tối đa 14 ngày.'**
  String get deleteAccountPageDeletedBody;

  /// Text button of S8 under "This account has been deleted", while nobody is signed in: opens the sign-in again to delete another account.
  ///
  /// In vi, this message translates to:
  /// **'Xoá một tài khoản khác'**
  String get deleteAccountPageDeleteAnother;

  /// Value of the scope field of the fund form: a private fund (Quỹ riêng) of the user.
  ///
  /// In vi, this message translates to:
  /// **'Riêng'**
  String get fundFormScopePrivate;

  /// Helper under the scope field of the fund form when the scope is private: who sees the fund.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ bạn thấy Quỹ riêng, Số dư và Giao dịch của nó, kể cả Chủ hộ cũng không. Thành viên khác chỉ chuyển tiền vào được.'**
  String get fundFormScopePrivateHelper;

  /// Switch of the private fund form: this fund receives the money other members transfer to the user.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ nhận mặc định'**
  String get fundFormReceivingDefault;

  /// Helper under the default receiving fund switch, when the user may turn it on or off.
  ///
  /// In vi, this message translates to:
  /// **'Tiền Thành viên khác chuyển cho bạn sẽ vào Quỹ này.'**
  String get fundFormReceivingDefaultHelper;

  /// Helper under the default receiving fund switch, on and locked, when the user has no valid default receiving fund (their first private fund).
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa có Quỹ nhận mặc định, nên Quỹ này là Quỹ nhận mặc định: tiền Thành viên khác chuyển cho bạn sẽ vào đây.'**
  String get fundFormReceivingDefaultFirstHelper;

  /// Helper under the default receiving fund switch, on and locked, on the fund that is the default receiving fund.
  ///
  /// In vi, this message translates to:
  /// **'Đây là Quỹ nhận mặc định. Để đổi, bật ở một Quỹ riêng khác.'**
  String get fundFormReceivingDefaultCurrentHelper;

  /// Helper under the default receiving fund switch, off and locked, while the archive switch is on.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ đã lưu trữ không nhận tiền chuyển đến.'**
  String get fundFormReceivingDefaultArchivedHelper;

  /// Label of the required choice of another private fund that becomes the default receiving fund, when the default one is archived or deleted.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ nhận mặc định mới'**
  String get fundFormNewReceivingLabel;

  /// Helper of the choice of a new default receiving fund.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ này đang là Quỹ nhận mặc định. Chọn Quỹ riêng sẽ nhận tiền thay nó.'**
  String get fundFormNewReceivingHelper;

  /// Error when the user archives the default receiving fund without choosing a new one.
  ///
  /// In vi, this message translates to:
  /// **'Chọn Quỹ nhận mặc định mới'**
  String get fundFormNewReceivingEmpty;

  /// Warning when the user archives or deletes their last usable private fund, which is the default receiving fund.
  ///
  /// In vi, this message translates to:
  /// **'Bạn sẽ không còn Quỹ riêng nào nhận tiền: Thành viên khác sẽ không chuyển tiền cho bạn được.'**
  String get fundNoReceivingWarning;

  /// Badge with a lock on a private fund, shown to its owner in place of the type line.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ riêng'**
  String get privateFundBadge;

  /// Screen reader label of a private fund for its owner.
  ///
  /// In vi, this message translates to:
  /// **'{fund}, Quỹ riêng, chỉ bạn thấy'**
  String privateFundOwnerLabel(String fund);

  /// Screen reader label of the private fund badge on the account detail header, where the page title already gives the fund name.
  ///
  /// In vi, this message translates to:
  /// **'Quỹ riêng, chỉ bạn thấy'**
  String get privateFundHeaderLabel;

  /// Funds screen empty state body for an editor, who may create private funds.
  ///
  /// In vi, this message translates to:
  /// **'Chủ hộ chưa tạo Quỹ chung. Bạn có thể tạo Quỹ riêng: chỉ bạn thấy tên, Số dư và Giao dịch của nó.'**
  String get emptyFundsEditorBody;

  /// Label of the icon row of the category form.
  ///
  /// In vi, this message translates to:
  /// **'Icon'**
  String get categoryFormIconLabel;

  /// Choice of no icon in the category icon picker and the icon row of the category form: the first letter of the name shows.
  ///
  /// In vi, this message translates to:
  /// **'Không icon'**
  String get categoryIconNone;

  /// Title of the category icon picker sheet.
  ///
  /// In vi, this message translates to:
  /// **'Chọn icon'**
  String get categoryIconPickerTitle;

  /// Label of the search field of the category icon picker; it matches Vietnamese and English names.
  ///
  /// In vi, this message translates to:
  /// **'Tìm icon'**
  String get categoryIconPickerSearch;

  /// Shown in the category icon picker when the search matches no icon.
  ///
  /// In vi, this message translates to:
  /// **'Không có icon nào khớp.'**
  String get categoryIconPickerEmpty;

  /// Group of the category icon picker.
  ///
  /// In vi, this message translates to:
  /// **'Ăn uống'**
  String get categoryIconGroupFood;

  /// Group of the category icon picker.
  ///
  /// In vi, this message translates to:
  /// **'Đi lại'**
  String get categoryIconGroupTransport;

  /// Group of the category icon picker.
  ///
  /// In vi, this message translates to:
  /// **'Nhà cửa'**
  String get categoryIconGroupHome;

  /// Group of the category icon picker.
  ///
  /// In vi, this message translates to:
  /// **'Mua sắm'**
  String get categoryIconGroupShopping;

  /// Group of the category icon picker.
  ///
  /// In vi, this message translates to:
  /// **'Sức khoẻ'**
  String get categoryIconGroupHealth;

  /// Group of the category icon picker.
  ///
  /// In vi, this message translates to:
  /// **'Giáo dục'**
  String get categoryIconGroupEducation;

  /// Group of the category icon picker.
  ///
  /// In vi, this message translates to:
  /// **'Giải trí'**
  String get categoryIconGroupFun;

  /// Group of the category icon picker.
  ///
  /// In vi, this message translates to:
  /// **'Gia đình'**
  String get categoryIconGroupFamily;

  /// Group of the category icon picker.
  ///
  /// In vi, this message translates to:
  /// **'Thu nhập'**
  String get categoryIconGroupIncome;

  /// Group of the category icon picker.
  ///
  /// In vi, this message translates to:
  /// **'Khác'**
  String get categoryIconGroupOther;

  /// Settings screen: row that opens the color theme grid, under Display.
  ///
  /// In vi, this message translates to:
  /// **'Chủ đề màu'**
  String get settingsColorThemeRow;

  /// Title of the color theme screen.
  ///
  /// In vi, this message translates to:
  /// **'Chủ đề màu'**
  String get colorThemeTitle;

  /// Label of the default color theme (Deep Blue) in the grid.
  ///
  /// In vi, this message translates to:
  /// **'Mặc định'**
  String get colorThemeDefaultLabel;

  /// Label of a locked paid color theme.
  ///
  /// In vi, this message translates to:
  /// **'Premium · sắp có'**
  String get colorThemePremiumLabel;

  /// Title of the sheet that explains a locked color theme.
  ///
  /// In vi, this message translates to:
  /// **'Chủ đề Premium'**
  String get colorThemePremiumSheetTitle;

  /// Body of the sheet that explains a locked color theme; no purchase button.
  ///
  /// In vi, this message translates to:
  /// **'Chủ đề này thuộc Gói trả phí, sắp có. Hiện bạn dùng được 5 chủ đề miễn phí.'**
  String get colorThemePremiumSheetBody;

  /// Name of the deepBlue color theme.
  ///
  /// In vi, this message translates to:
  /// **'Deep Blue'**
  String get colorThemeNameDeepBlue;

  /// Name of the bigStone color theme.
  ///
  /// In vi, this message translates to:
  /// **'Big Stone'**
  String get colorThemeNameBigStone;

  /// Name of the money color theme.
  ///
  /// In vi, this message translates to:
  /// **'Money'**
  String get colorThemeNameMoney;

  /// Name of the indigoM3 color theme.
  ///
  /// In vi, this message translates to:
  /// **'Indigo'**
  String get colorThemeNameIndigoM3;

  /// Name of the sakura color theme.
  ///
  /// In vi, this message translates to:
  /// **'Sakura'**
  String get colorThemeNameSakura;

  /// Name of the mandyRed color theme.
  ///
  /// In vi, this message translates to:
  /// **'Mandy Red'**
  String get colorThemeNameMandyRed;

  /// Name of the jungle color theme.
  ///
  /// In vi, this message translates to:
  /// **'Jungle'**
  String get colorThemeNameJungle;

  /// Name of the gold color theme.
  ///
  /// In vi, this message translates to:
  /// **'Gold'**
  String get colorThemeNameGold;

  /// Name of the deepPurple color theme.
  ///
  /// In vi, this message translates to:
  /// **'Deep Purple'**
  String get colorThemeNameDeepPurple;

  /// Name of the outerSpace color theme.
  ///
  /// In vi, this message translates to:
  /// **'Outer Space'**
  String get colorThemeNameOuterSpace;

  /// Name of the barossa color theme.
  ///
  /// In vi, this message translates to:
  /// **'Barossa'**
  String get colorThemeNameBarossa;

  /// Money account type: credit card.
  ///
  /// In vi, this message translates to:
  /// **'Thẻ tín dụng'**
  String get accountTypeCreditCard;

  /// Name of the default group of credit cards, created with the first credit card.
  ///
  /// In vi, this message translates to:
  /// **'Thẻ tín dụng'**
  String get accountGroupDefaultCreditCard;

  /// Money account type: loan.
  ///
  /// In vi, this message translates to:
  /// **'Khoản vay'**
  String get accountTypeLoan;

  /// Name of the default group of loans accounts, created with the first one.
  ///
  /// In vi, this message translates to:
  /// **'Khoản vay'**
  String get accountGroupDefaultLoan;

  /// Money account type: overdraft.
  ///
  /// In vi, this message translates to:
  /// **'Thấu chi'**
  String get accountTypeOverdraft;

  /// Name of the default group of overdrafts accounts, created with the first one.
  ///
  /// In vi, this message translates to:
  /// **'Thấu chi'**
  String get accountGroupDefaultOverdraft;

  /// Money account type: savings.
  ///
  /// In vi, this message translates to:
  /// **'Tiết kiệm'**
  String get accountTypeSavings;

  /// Name of the default group of savings accounts, created with the first one.
  ///
  /// In vi, this message translates to:
  /// **'Tiết kiệm'**
  String get accountGroupDefaultSavings;

  /// Money account type: investment.
  ///
  /// In vi, this message translates to:
  /// **'Đầu tư'**
  String get accountTypeInvestment;

  /// Name of the default group of investments accounts, created with the first one.
  ///
  /// In vi, this message translates to:
  /// **'Đầu tư'**
  String get accountGroupDefaultInvestment;

  /// Money account type: insurance.
  ///
  /// In vi, this message translates to:
  /// **'Bảo hiểm'**
  String get accountTypeInsurance;

  /// Name of the default group of insurance accounts, created with the first one.
  ///
  /// In vi, this message translates to:
  /// **'Bảo hiểm'**
  String get accountGroupDefaultInsurance;

  /// Money account type: real estate.
  ///
  /// In vi, this message translates to:
  /// **'Bất động sản'**
  String get accountTypeRealEstate;

  /// Name of the default group of real estate accounts, created with the first one.
  ///
  /// In vi, this message translates to:
  /// **'Bất động sản'**
  String get accountGroupDefaultRealEstate;

  /// Money account type: lent.
  ///
  /// In vi, this message translates to:
  /// **'Cho vay'**
  String get accountTypeLent;

  /// Name of the default group of lent accounts, created with the first one.
  ///
  /// In vi, this message translates to:
  /// **'Cho vay'**
  String get accountGroupDefaultLent;

  /// Money account type: borrowed.
  ///
  /// In vi, this message translates to:
  /// **'Đi vay'**
  String get accountTypeBorrowed;

  /// Name of the default group of borrowed accounts, created with the first one.
  ///
  /// In vi, this message translates to:
  /// **'Đi vay'**
  String get accountGroupDefaultBorrowed;

  /// Label of the paying account choice of a credit card.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản thanh toán'**
  String get accountFormPayingLabel;

  /// Helper of the paying account choice of a credit card.
  ///
  /// In vi, this message translates to:
  /// **'Thẻ được trả từ tài khoản này.'**
  String get accountFormPayingHelper;

  /// Error under the paying account choice when none is chosen.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tài khoản thanh toán.'**
  String get accountFormPayingEmpty;

  /// Shown instead of the paying account choice when no account can pay the card.
  ///
  /// In vi, this message translates to:
  /// **'Hộ chưa có tài khoản tiền mặt, ngân hàng hoặc ví điện tử cùng tiền tệ. Hãy tạo một tài khoản trước, rồi tạo thẻ tín dụng.'**
  String get accountFormNoPayingAccount;

  /// Label of the statement closing day choice of a credit card.
  ///
  /// In vi, this message translates to:
  /// **'Ngày chốt sao kê'**
  String get accountFormStatementDayLabel;

  /// Label of the payment due day choice of a credit card.
  ///
  /// In vi, this message translates to:
  /// **'Ngày đến hạn thanh toán'**
  String get accountFormDueDayLabel;

  /// Helper of the statement day and due day choices.
  ///
  /// In vi, this message translates to:
  /// **'Ngày 29 đến 31 lấy ngày cuối tháng khi tháng đó không có ngày này.'**
  String get accountFormDayHelper;

  /// Error under a day choice when none is chosen.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ngày.'**
  String get accountFormDayEmpty;

  /// Credit card details: label of the debt figure (unpaid card spending).
  ///
  /// In vi, this message translates to:
  /// **'Dư nợ'**
  String get creditCardDebtLabel;

  /// Credit card details: explanation under the debt figure.
  ///
  /// In vi, this message translates to:
  /// **'Dư nợ là số tiền đã chi bằng thẻ mà chưa trả.'**
  String get creditCardDebtExplain;

  /// Credit card details: explanation when the card owes nothing.
  ///
  /// In vi, this message translates to:
  /// **'Thẻ hiện không có dư nợ.'**
  String get creditCardDebtNone;

  /// Credit card details: title of the block with the card settings.
  ///
  /// In vi, this message translates to:
  /// **'Thẻ'**
  String get creditCardBlockTitle;

  /// Credit card details: the paying account.
  ///
  /// In vi, this message translates to:
  /// **'Trả từ: {account}'**
  String creditCardBlockPaying(String account);

  /// Credit card details: shown as the paying account name when it was deleted.
  ///
  /// In vi, this message translates to:
  /// **'Không còn'**
  String get creditCardBlockPayingGone;

  /// Credit card details: the statement day.
  ///
  /// In vi, this message translates to:
  /// **'Chốt sao kê: ngày {day}'**
  String creditCardBlockStatement(String day);

  /// Credit card details: the due day.
  ///
  /// In vi, this message translates to:
  /// **'Đến hạn: ngày {day}'**
  String creditCardBlockDue(String day);

  /// Credit card details: label of the amount to pay for the last closed statement.
  ///
  /// In vi, this message translates to:
  /// **'Số phải trả'**
  String get creditCardDueLabel;

  /// Credit card details: explanation under the amount to pay: the cycle, its spending and the due date.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiêu từ {start} đến {end}: {spend}. Hạn trả: {due}.'**
  String creditCardDueExplain(
    String start,
    String end,
    String spend,
    String due,
  );

  /// Credit card details: what was already paid after the statement closed.
  ///
  /// In vi, this message translates to:
  /// **'Đã trả từ sau ngày {end}: {paid}.'**
  String creditCardDuePart(String paid, String end);

  /// Credit card details: shown when nothing is due for the last closed statement.
  ///
  /// In vi, this message translates to:
  /// **'Không có khoản nào phải trả cho kỳ sao kê chốt ngày {end}.'**
  String creditCardDueNone(String end);

  /// Credit card details: button that opens a transfer from the paying account to the card.
  ///
  /// In vi, this message translates to:
  /// **'Trả {amount} từ {account}'**
  String creditCardPayButton(String amount, String account);

  /// Title of the collapsible installment field of a credit card expense in the record form.
  ///
  /// In vi, this message translates to:
  /// **'Trả góp'**
  String get recordInstallmentLabel;

  /// Summary of the collapsed installment field when the expense is not paid in installments.
  ///
  /// In vi, this message translates to:
  /// **'Không trả góp'**
  String get recordInstallmentNone;

  /// Label of the number of months field of the installment field.
  ///
  /// In vi, this message translates to:
  /// **'Số tháng'**
  String get recordInstallmentMonthsLabel;

  /// Summary of the collapsed installment field: the number of months.
  ///
  /// In vi, this message translates to:
  /// **'{months} tháng'**
  String recordInstallmentSummary(int months);

  /// Preview of the installment: the number of months times the amount of one part, such as "6 × 2.000.000 ₫".
  ///
  /// In vi, this message translates to:
  /// **'{months} × {part}'**
  String recordInstallmentPreview(int months, String part);

  /// Preview of the installment when the first part is larger because it takes the remainder.
  ///
  /// In vi, this message translates to:
  /// **'{months} × {part}, phần đầu {first}'**
  String recordInstallmentPreviewFirst(int months, String part, String first);

  /// Reason the record form cannot save: the installment months are not a whole number from 2 to 60.
  ///
  /// In vi, this message translates to:
  /// **'Số tháng trả góp từ 2 đến 60.'**
  String get recordInstallmentInvalid;

  /// Title of the installment block of a transaction's details and of the running installments list of a card.
  ///
  /// In vi, this message translates to:
  /// **'Trả góp'**
  String get installmentBlockTitle;

  /// Progress of an installment plan: parts paid of the total parts, what is left and the full amount.
  ///
  /// In vi, this message translates to:
  /// **'đã trả {paid}/{n} · Còn lại {remaining} trên {total}'**
  String installmentProgress(int paid, int n, String remaining, String total);

  /// The amount of one part of an installment plan.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi kỳ: {part}'**
  String installmentPart(String part);

  /// Shown when every part of an installment plan has been paid.
  ///
  /// In vi, this message translates to:
  /// **'Đã trả hết'**
  String get installmentDone;

  /// Title of the list of running installments on the credit card details.
  ///
  /// In vi, this message translates to:
  /// **'Trả góp đang chạy'**
  String get installmentRunningTitle;

  /// Button on a credit card expense or the card details that attaches an installment plan to an expense already recorded.
  ///
  /// In vi, this message translates to:
  /// **'Gắn Trả góp'**
  String get installmentAttach;

  /// Button that changes the number of months of an installment plan.
  ///
  /// In vi, this message translates to:
  /// **'Sửa Trả góp'**
  String get installmentEdit;

  /// Button that settles an installment plan early.
  ///
  /// In vi, this message translates to:
  /// **'Tất toán sớm'**
  String get installmentSettle;

  /// Title of the list of card expenses that can get an installment plan.
  ///
  /// In vi, this message translates to:
  /// **'Chọn khoản Chi trả góp'**
  String get installmentPickExpenseTitle;

  /// Shown when the card has no expense without an installment plan.
  ///
  /// In vi, this message translates to:
  /// **'Thẻ chưa có khoản Chi nào để gắn Trả góp.'**
  String get installmentPickExpenseEmpty;

  /// One expense in the list to attach installments to: the purchase day and the amount.
  ///
  /// In vi, this message translates to:
  /// **'{day} · {amount}'**
  String installmentPickExpenseRow(String day, String amount);

  /// Title of the dialog that attaches an installment plan.
  ///
  /// In vi, this message translates to:
  /// **'Gắn Trả góp cho khoản Chi'**
  String get installmentAttachTitle;

  /// Explanation in the dialog that attaches an installment plan.
  ///
  /// In vi, this message translates to:
  /// **'Khoản Chi giữ nguyên. Phần đã trả tính từ ngày mua và các chu kỳ sao kê đã chốt, không sửa tay được.'**
  String get installmentAttachBody;

  /// Title of the dialog that changes the installment months.
  ///
  /// In vi, this message translates to:
  /// **'Sửa số tháng Trả góp'**
  String get installmentEditTitle;

  /// Explanation in the dialog that changes the installment months.
  ///
  /// In vi, this message translates to:
  /// **'Các phần chưa đến hạn được chia lại theo số tháng mới; phần của chu kỳ đã chốt vẫn là đã trả. Khoản Chi gốc giữ nguyên, thay đổi ghi vào Lịch sử sửa của khoản Chi.'**
  String get installmentEditBody;

  /// Title of the dialog that settles an installment plan early.
  ///
  /// In vi, this message translates to:
  /// **'Tất toán sớm Trả góp?'**
  String get installmentSettleTitle;

  /// Explanation in the dialog that settles an installment plan early.
  ///
  /// In vi, this message translates to:
  /// **'Phần chưa đến hạn ({remaining}) dồn hết vào chu kỳ sao kê kế tiếp, chốt ngày {day}. Khoản Chi gốc giữ nguyên, thay đổi ghi vào Lịch sử sửa của khoản Chi.'**
  String installmentSettleBody(String remaining, String day);

  /// Label of the months field in the installment dialogs.
  ///
  /// In vi, this message translates to:
  /// **'Số tháng'**
  String get installmentMonthsField;

  /// Live preview in the installment dialogs: months times one part, and the parts paid.
  ///
  /// In vi, this message translates to:
  /// **'{months} × {part} · đã trả {paid}/{months}'**
  String installmentDialogPreview(int months, String part, int paid);

  /// Reason an installment dialog cannot confirm.
  ///
  /// In vi, this message translates to:
  /// **'Số tháng từ 2 đến 60 và lớn hơn số phần đã trả.'**
  String get installmentDialogInvalid;

  /// Shown on an installment plan that was settled early and still has its last cycle to close.
  ///
  /// In vi, this message translates to:
  /// **'Đã tất toán sớm'**
  String get installmentSettled;

  /// Title of the net worth chart at the top of the money accounts screen.
  ///
  /// In vi, this message translates to:
  /// **'Tài sản ròng'**
  String get netWorthTitle;

  /// Text summary of the net worth chart: today's net worth and its change from the end of the previous period (trend: up, down, same, or none for a single period).
  ///
  /// In vi, this message translates to:
  /// **'{trend, select, up{Hôm nay {today}, tăng {change} so với kỳ trước} down{Hôm nay {today}, giảm {change} so với kỳ trước} same{Hôm nay {today}, không đổi so với kỳ trước} other{Hôm nay {today}}}'**
  String netWorthSummary(String trend, String today, String change);

  /// Legend of the net worth line.
  ///
  /// In vi, this message translates to:
  /// **'Tài sản ròng'**
  String get netWorthLegendNet;

  /// Legend of the assets line of the net worth chart.
  ///
  /// In vi, this message translates to:
  /// **'Tài sản'**
  String get netWorthLegendAssets;

  /// Legend of the debt line of the net worth chart.
  ///
  /// In vi, this message translates to:
  /// **'Nợ'**
  String get netWorthLegendDebt;

  /// Note under the net worth chart on what it includes.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ gồm tài khoản tính vào tổng và quỹ riêng của bạn, không gồm quỹ riêng của người khác.'**
  String get netWorthScopeNote;

  /// First column heading of the net worth table: the period.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ'**
  String get netWorthTablePeriod;

  /// A period as its first and last day in the net worth table.
  ///
  /// In vi, this message translates to:
  /// **'{start} – {end}'**
  String netWorthPeriodRange(String start, String end);

  /// What a screen reader says for a row of the net worth table.
  ///
  /// In vi, this message translates to:
  /// **'{period}: tài sản ròng {net}, tài sản {assets}, nợ {debt}'**
  String netWorthRowSpoken(
    String period,
    String net,
    String assets,
    String debt,
  );

  /// Helper under a secondary currency chosen for a new account.
  ///
  /// In vi, this message translates to:
  /// **'Số dư ban đầu quy đổi theo tỷ giá hiện hành: 1 {currency} = {rate} {main}.'**
  String accountFormCurrencyRate(String currency, String rate, String main);

  /// Helper under the opening balance of an account in a secondary currency: its value in the main currency.
  ///
  /// In vi, this message translates to:
  /// **'≈ {amount} theo tỷ giá hiện hành.'**
  String accountFormBalanceInMain(String amount);

  /// S23: label of the read-only main currency row.
  ///
  /// In vi, this message translates to:
  /// **'Tiền chính'**
  String get householdSettingsMainCurrency;

  /// S23: helper under the read-only main currency.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đọc: không đổi được Tiền chính sau khi Hộ đã tạo.'**
  String get householdSettingsMainCurrencyHelper;

  /// S23: heading of the secondary currencies section.
  ///
  /// In vi, this message translates to:
  /// **'Tiền tệ phụ'**
  String get householdSettingsCurrenciesTitle;

  /// S23: text when the household has no secondary currency.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Tiền tệ phụ. Thêm để tạo Tài khoản tiền bằng tiền tệ đó.'**
  String get householdSettingsCurrenciesEmpty;

  /// S23: the current rate of a secondary currency.
  ///
  /// In vi, this message translates to:
  /// **'1 {currency} = {rate} {main}'**
  String householdSettingsRateValue(String currency, String rate, String main);

  /// S23: button that adds a secondary currency with its rate.
  ///
  /// In vi, this message translates to:
  /// **'Thêm Tiền tệ phụ'**
  String get householdSettingsAddCurrency;

  /// S23: button that opens every current rate for editing.
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật mọi tỷ giá'**
  String get householdSettingsUpdateAllRates;

  /// Title of the dialog that adds a secondary currency.
  ///
  /// In vi, this message translates to:
  /// **'Thêm Tiền tệ phụ'**
  String get householdSettingsRatesAddTitle;

  /// Title of the dialog that edits every rate.
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật mọi tỷ giá'**
  String get householdSettingsRatesUpdateTitle;

  /// Title of the dialog that edits one rate.
  ///
  /// In vi, this message translates to:
  /// **'Tỷ giá {currency}'**
  String householdSettingsRateEditTitle(String currency);

  /// Helper in the rates dialog.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch và Tài khoản tiền mới dùng các tỷ giá này; Giao dịch đã lưu giữ tỷ giá của nó. Chỉ đổi khi bạn bấm Lưu.'**
  String get householdSettingsRatesHelper;

  /// Label of a rate field.
  ///
  /// In vi, this message translates to:
  /// **'1 {currency} = ? {main}'**
  String householdSettingsRateFieldLabel(String currency, String main);

  /// Error under a rate field.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tỷ giá lớn hơn 0, tối đa 10 chữ số lẻ.'**
  String get householdSettingsRateInvalid;

  /// Button that saves the rates.
  ///
  /// In vi, this message translates to:
  /// **'Lưu'**
  String get householdSettingsRatesSave;

  /// Label of the currency chooser when adding a secondary currency.
  ///
  /// In vi, this message translates to:
  /// **'Tiền tệ'**
  String get householdSettingsCurrencyPick;

  /// Label of the collapsed exchange-rate field of an income or expense in a secondary currency.
  ///
  /// In vi, this message translates to:
  /// **'Tỷ giá'**
  String get recordRateLabel;

  /// Summary of the collapsed rate field: one unit of the account currency in the main currency.
  ///
  /// In vi, this message translates to:
  /// **'1 {code} = {rate} {symbol}'**
  String recordRateSummary(String code, String rate, String symbol);

  /// Hint under the amount of a secondary-currency entry: its value in the main currency.
  ///
  /// In vi, this message translates to:
  /// **'≈ {amount}'**
  String recordRateApprox(String amount);

  /// Reason Save is off when the exchange rate is empty or not a rate.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tỷ giá lớn hơn 0'**
  String get recordRateInvalid;

  /// Label of the rate field of a transfer across currencies.
  ///
  /// In vi, this message translates to:
  /// **'Tỷ giá ({from} → {to})'**
  String recordCrossRateLabel(String from, String to);

  /// Label of the destination amount field of a transfer across currencies.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền nhận ({code})'**
  String recordToAmountLabel(String code);

  /// Text label under the field that was recalculated after the other one changed.
  ///
  /// In vi, this message translates to:
  /// **'Đã tính lại'**
  String get recordRecalculated;

  /// Reason Save is off when the destination amount of a cross-currency transfer is not above 0.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số tiền nhận lớn hơn 0'**
  String get recordToAmountInvalid;

  /// Navigation label and title of the recurring transactions screen (S32).
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch định kỳ'**
  String get navRecurring;

  /// Title of the empty state of the recurring transactions screen.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có giao dịch định kỳ'**
  String get recurringEmptyTitle;

  /// The one sentence of the empty state of the recurring transactions screen.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch định kỳ lặp lại khoản cố định như học phí, tiền điện theo lịch bạn đặt.'**
  String get recurringEmptyBody;

  /// Button that opens the form of a new recurring transaction.
  ///
  /// In vi, this message translates to:
  /// **'Tạo giao dịch định kỳ'**
  String get recurringCreate;

  /// Title of the form of a new recurring transaction.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch định kỳ mới'**
  String get recurringFormNewTitle;

  /// Title of the form editing a recurring transaction.
  ///
  /// In vi, this message translates to:
  /// **'Sửa giao dịch định kỳ'**
  String get recurringFormEditTitle;

  /// Label of the amount field of the recurring transaction form; the amount is required.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền'**
  String get recurringFormAmountLabel;

  /// Label of the field holding how many days, weeks, months or years pass between two occurrences.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi'**
  String get recurringEveryLabel;

  /// Why Save is off on the recurring transaction form: the repeat count is not from 1 to 999.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số từ 1 đến 999'**
  String get recurringIntervalInvalid;

  /// Accessible label of the group that picks days, weeks, months or years.
  ///
  /// In vi, this message translates to:
  /// **'Đơn vị lặp'**
  String get recurringUnitLabel;

  /// Repeat unit: days.
  ///
  /// In vi, this message translates to:
  /// **'Ngày'**
  String get recurringUnitDay;

  /// Repeat unit: weeks.
  ///
  /// In vi, this message translates to:
  /// **'Tuần'**
  String get recurringUnitWeek;

  /// Repeat unit: months.
  ///
  /// In vi, this message translates to:
  /// **'Tháng'**
  String get recurringUnitMonth;

  /// Repeat unit: years.
  ///
  /// In vi, this message translates to:
  /// **'Năm'**
  String get recurringUnitYear;

  /// Label of the start date field of the recurring transaction form.
  ///
  /// In vi, this message translates to:
  /// **'Ngày bắt đầu'**
  String get recurringStartLabel;

  /// Accessible label of the group that picks when an occurrence shows in the ledger.
  ///
  /// In vi, this message translates to:
  /// **'Cách hiện'**
  String get recurringShowModeLabel;

  /// Show mode: an occurrence shows on its exact day.
  ///
  /// In vi, this message translates to:
  /// **'Hiện vào đúng ngày'**
  String get recurringShowOnDay;

  /// Show mode: an occurrence shows from the first day of the period that holds its day.
  ///
  /// In vi, this message translates to:
  /// **'Hiện từ ngày đầu Kỳ'**
  String get recurringShowFromPeriodStart;

  /// Schedule line of a recurring transaction, like "Every 1 month, from 05/01"; unit is day, week, month or year; date is the start day without its year.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi {interval} {unit, select, day{ngày} week{tuần} month{tháng} year{năm} other{}}, từ {date}'**
  String recurringSchedule(int interval, String unit, String date);

  /// What a screen reader says for a recurring transaction row: what it is, its amount and account, and its schedule.
  ///
  /// In vi, this message translates to:
  /// **'{title}, {detail}, {schedule}'**
  String recurringRowSpoken(String title, String detail, String schedule);

  /// Button of the recurring transaction form that deletes it.
  ///
  /// In vi, this message translates to:
  /// **'Xoá giao dịch định kỳ'**
  String get recurringDelete;

  /// Title of the dialog confirming that a recurring transaction is deleted.
  ///
  /// In vi, this message translates to:
  /// **'Xoá giao dịch định kỳ này?'**
  String get recurringDeleteTitle;

  /// Body of the dialog confirming that a recurring transaction is deleted.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch đã ghi vẫn giữ nguyên.'**
  String get recurringDeleteBody;

  /// Shown when the recurring transaction a form opens for no longer exists or was deleted.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch định kỳ này không còn'**
  String get recurringNotFoundTitle;

  /// Explanation under "This recurring transaction is gone".
  ///
  /// In vi, this message translates to:
  /// **'Có thể ai đó trong Hộ đã xoá giao dịch này.'**
  String get recurringNotFoundBody;

  /// Heading of the list of coming occurrences under the recurring rules.
  ///
  /// In vi, this message translates to:
  /// **'Lần lặp sắp tới'**
  String get recurringUpcomingTitle;

  /// Button that skips one coming occurrence of a recurring rule.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua lần này'**
  String get recurringSkipOccurrence;

  /// Button and dialog title to change the amount and note of one coming occurrence only.
  ///
  /// In vi, this message translates to:
  /// **'Sửa lần này'**
  String get recurringEditOccurrence;

  /// Snackbar after one occurrence was skipped.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ qua lần này'**
  String get recurringOccurrenceSkipped;

  /// Snackbar when skipping or editing one occurrence failed.
  ///
  /// In vi, this message translates to:
  /// **'Không thực hiện được lần lặp này'**
  String get recurringOccurrenceError;

  /// S23: label of the switch that carries the remaining of each period into the next.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển số dư sang Kỳ sau'**
  String get householdSettingsCarryOver;

  /// S23: helper under the carry-over switch.
  ///
  /// In vi, this message translates to:
  /// **'Số Còn lại cuối mỗi Kỳ được cộng vào đầu Kỳ kế tiếp trong Sổ (Ngày, Lịch, Tổng kết). Không ghi gì vào Giao dịch.'**
  String get householdSettingsCarryOverHelper;

  /// S23: title of the dialog that confirms turning carry-over on.
  ///
  /// In vi, this message translates to:
  /// **'Bật chuyển số dư sang Kỳ sau?'**
  String get householdSettingsCarryOverOnTitle;

  /// S23: title of the dialog that confirms turning carry-over off.
  ///
  /// In vi, this message translates to:
  /// **'Tắt chuyển số dư sang Kỳ sau?'**
  String get householdSettingsCarryOverOffTitle;

  /// S23: body of the dialog that confirms a carry-over change.
  ///
  /// In vi, this message translates to:
  /// **'Các cách xem Sổ sẽ tính lại. Không Giao dịch nào bị sửa. Có thể đổi lại bất cứ lúc nào.'**
  String get householdSettingsCarryOverConfirmBody;

  /// Label of the row at the start of a period that shows what the earlier periods carry (carry-over-row).
  ///
  /// In vi, this message translates to:
  /// **'Chuyển từ Kỳ trước'**
  String get bookCarryOverLabel;

  /// Suffix after the name of a deleted category that no other category took over; keeps its leading space.
  ///
  /// In vi, this message translates to:
  /// **' (đã xoá)'**
  String get categoryDeletedSuffix;

  /// Owner's button at the end of the category form (S31) that deletes the category.
  ///
  /// In vi, this message translates to:
  /// **'Xoá Danh mục'**
  String get categoryDelete;

  /// Title of the dialog that confirms deleting a category with no transactions; category is its name.
  ///
  /// In vi, this message translates to:
  /// **'Xoá Danh mục {category}?'**
  String categoryDeleteTitle(String category);

  /// Body of the delete category dialog when no transaction uses the category.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục này chưa có Giao dịch nào. Có thể hoàn tác ngay sau khi xoá.'**
  String get categoryDeleteEmptyBody;

  /// Delete category dialog for a parent category: the subcategories deleted with it; names is their names joined by commas.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{Cũng xoá {count} Danh mục con: {names}}}'**
  String categoryDeleteWithChildren(int count, String names);

  /// Title of the screen that moves transactions to another category and deletes a category; category is its name.
  ///
  /// In vi, this message translates to:
  /// **'Xoá Danh mục {category}'**
  String categoryDeleteScreenTitle(String category);

  /// Delete category screen: how many transactions are filed under the category and its subcategories.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} Giao dịch (kể cả trong Thùng rác) đang thuộc Danh mục này và Danh mục con của nó. Chọn Danh mục sẽ nhận chúng.}}'**
  String categoryDeleteTransactions(int count);

  /// Delete category screen: the subcategories that are deleted with the category; names is their names joined by commas.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục con sẽ xoá cùng: {names}. Muốn giữ riêng, chuyển Danh mục con sang Danh mục cha khác trước.'**
  String categoryDeleteChildrenNote(String names);

  /// Label of the row that picks the category that takes over the transactions.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển sang'**
  String get categoryDeleteTargetLabel;

  /// Value of the target row before a category is chosen, and the reason the submit button is off.
  ///
  /// In vi, this message translates to:
  /// **'Chọn Danh mục nhận'**
  String get categoryDeleteTargetNone;

  /// Title of the picker of the category that takes over the transactions.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển Giao dịch sang'**
  String get categoryDeletePickerTitle;

  /// Delete category screen: no category can take over the transactions.
  ///
  /// In vi, this message translates to:
  /// **'Không có Danh mục nào để chuyển sang. Tạo hoặc hiện một Danh mục cùng loại trước.'**
  String get categoryDeleteNoChoices;

  /// Delete category screen: what else follows the transactions.
  ///
  /// In vi, this message translates to:
  /// **'Mẫu giao dịch, Giao dịch định kỳ và Giao dịch trong Quỹ riêng của mọi người cũng chuyển theo.'**
  String get categoryDeleteSummary;

  /// Button of the delete category screen that moves the transactions and deletes the category.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển và xoá'**
  String get categoryDeleteSubmit;

  /// Snackbar after a category with no transactions was deleted; category is its name.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá {category}'**
  String categoryDeleted(String category);

  /// Snackbar after a category was deleted and its transactions moved; target is the category that took them over.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá {category}, Giao dịch chuyển sang {target}'**
  String categoryDeletedMoved(String category, String target);

  /// Action of the snackbar after a category was deleted: brings it back.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get categoryDeleteUndo;

  /// Snackbar after the delete of a category was undone.
  ///
  /// In vi, this message translates to:
  /// **'Đã hoàn tác xoá {category}'**
  String categoryRestored(String category);

  /// Tooltip of the menu button of a category row on the categories screen (owner only); category is its name.
  ///
  /// In vi, this message translates to:
  /// **'Thao tác với Danh mục {category}'**
  String categoryActions(String category);

  /// Settings, data section (owner only): opens the import screen S35.
  ///
  /// In vi, this message translates to:
  /// **'Nhập từ file'**
  String get settingsImportRow;

  /// S35 title.
  ///
  /// In vi, this message translates to:
  /// **'Nhập từ file'**
  String get importTitle;

  /// S35 message for a member who is not the owner.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ Chủ hộ nhập được file.'**
  String get importOwnerOnly;

  /// S35 heading of the source choice.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn'**
  String get importSourceHeading;

  /// S35 source name: the OurMoney Excel template.
  ///
  /// In vi, this message translates to:
  /// **'Excel theo mẫu'**
  String get importSourceTemplate;

  /// S35 explanation under the template source.
  ///
  /// In vi, this message translates to:
  /// **'Tải file mẫu, điền Giao dịch từ bất kỳ nguồn nào rồi chọn file đã điền.'**
  String get importSourceTemplateHint;

  /// S35 button that shares or downloads the template file.
  ///
  /// In vi, this message translates to:
  /// **'Tải file mẫu'**
  String get importDownloadTemplate;

  /// S35 error when the template file could not be shared.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được file mẫu.'**
  String get importTemplateShareFailed;

  /// Template file: name of the info sheet (at most 31 characters).
  ///
  /// In vi, this message translates to:
  /// **'Thông tin'**
  String get importTemplateInfoSheet;

  /// Template file, info sheet: the version of the template.
  ///
  /// In vi, this message translates to:
  /// **'Phiên bản mẫu'**
  String get importTemplateVersionLabel;

  /// S35 button that opens the file picker.
  ///
  /// In vi, this message translates to:
  /// **'Chọn file đã điền'**
  String get importPickFile;

  /// S35 progress text while the file is read on the device.
  ///
  /// In vi, this message translates to:
  /// **'Đang đọc file…'**
  String get importReading;

  /// S35 error for a file that is not the chosen source; source is its name.
  ///
  /// In vi, this message translates to:
  /// **'File không đúng định dạng {source}'**
  String importWrongFormat(String source);

  /// S35 error for a template with a newer version.
  ///
  /// In vi, this message translates to:
  /// **'File mẫu này mới hơn bản app đang dùng. Hãy cập nhật app hoặc tải file mẫu mới.'**
  String get importNewerVersion;

  /// S35 heading of the preview.
  ///
  /// In vi, this message translates to:
  /// **'Xem trước'**
  String get importPreviewHeading;

  /// S35 preview: number of rows to import; count is formatted.
  ///
  /// In vi, this message translates to:
  /// **'{count} dòng hợp lệ sẽ được nhập'**
  String importPreviewRows(String count);

  /// S35 preview: number of rows already imported; count is formatted.
  ///
  /// In vi, this message translates to:
  /// **'{count} dòng trùng sẽ bỏ qua'**
  String importPreviewDuplicates(String count);

  /// S35 preview: number of rows with errors; count is formatted.
  ///
  /// In vi, this message translates to:
  /// **'{count} dòng lỗi, sẽ không được nhập'**
  String importPreviewErrors(String count);

  /// S35 preview: one row with an error; row is its number in the sheet.
  ///
  /// In vi, this message translates to:
  /// **'Dòng {row}: {reason}'**
  String importErrorRow(String row, String reason);

  /// S35 preview heading of account names the household does not have.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền chưa có'**
  String get importNewAccountsHeading;

  /// S35 preview heading of category names the household does not have.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục chưa có'**
  String get importNewCategoriesHeading;

  /// S35 preview: the choice that creates an account or category.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mới'**
  String get importCreateNew;

  /// S35 preview: a subcategory name and its category.
  ///
  /// In vi, this message translates to:
  /// **'{name} (trong {parent})'**
  String importSubcategoryOf(String name, String parent);

  /// S35 preview: label of the choice for a new name.
  ///
  /// In vi, this message translates to:
  /// **'Chọn mục có sẵn thay cho {name}'**
  String importMapTo(String name);

  /// S35 main button; count is formatted.
  ///
  /// In vi, this message translates to:
  /// **'Nhập {count} dòng'**
  String importRun(String count);

  /// S35 reason under the disabled import button while offline.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để nhập file'**
  String get importOfflineReason;

  /// S35 preview when no row can be imported.
  ///
  /// In vi, this message translates to:
  /// **'Không có dòng nào để nhập.'**
  String get importNothingToImport;

  /// S35 progress text; done and total are formatted.
  ///
  /// In vi, this message translates to:
  /// **'Đang nhập {done} / {total} dòng'**
  String importProgress(String done, String total);

  /// S35 announcement at each 25% of the import.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhập {percent}%'**
  String importMilestone(String percent);

  /// S35 result after a complete import; count is formatted.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhập {count} dòng.'**
  String importDone(String count);

  /// S35 result after the network was lost.
  ///
  /// In vi, this message translates to:
  /// **'Mất mạng giữa chừng: đã nhập {written} / {total} dòng. Nhập tiếp khi có mạng, không bị trùng.'**
  String importInterrupted(String written, String total);

  /// S35 result after the server or writer refused.
  ///
  /// In vi, this message translates to:
  /// **'Không nhập tiếp được: đã nhập {written} / {total} dòng. Thử lại sẽ không tạo dòng trùng.'**
  String importFailed(String written, String total);

  /// S35 button that continues an interrupted import.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get importRetry;

  /// S35 button that goes back to choosing a file.
  ///
  /// In vi, this message translates to:
  /// **'Chọn file khác'**
  String get importChooseAnother;

  /// S35 end screen heading: what Money Manager could not export.
  ///
  /// In vi, this message translates to:
  /// **'Cần khai lại'**
  String get importRedoTitle;

  /// S35 end screen text above the list of things to redo.
  ///
  /// In vi, this message translates to:
  /// **'Money Manager không xuất những mục này. Khai lại để không bị sót.'**
  String get importRedoIntro;

  /// S35 item to redo, opens the money accounts (S25).
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt thẻ: ngày chốt sổ và ngày thanh toán của từng thẻ'**
  String get importRedoCardSettings;

  /// S35 item to redo, opens the money accounts (S25).
  ///
  /// In vi, this message translates to:
  /// **'Tính vào tổng: kiểm tra Tài khoản tiền nào tính vào tổng'**
  String get importRedoIncludeInTotal;

  /// S35 item to redo, opens the money accounts (S25).
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản tính như Chi: cài cho các Tài khoản tiền cần'**
  String get importRedoTransferAsExpense;

  /// S35 item to redo, opens the money accounts (S27).
  ///
  /// In vi, this message translates to:
  /// **'Trả góp đang chạy: gắn vào các khoản Chi của thẻ (phần đã trả được tính sẵn)'**
  String get importRedoInstallments;

  /// S35 item to redo, opens S32.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch định kỳ'**
  String get importRedoRecurring;

  /// S35 item to redo, opens S31.
  ///
  /// In vi, this message translates to:
  /// **'Mẫu'**
  String get importRedoTemplates;

  /// S35 item to redo, opens the budget tab of the reports.
  ///
  /// In vi, this message translates to:
  /// **'Ngân sách'**
  String get importRedoBudgets;

  /// S35 item to redo, opens the book at the Notes view.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú theo ngày'**
  String get importRedoDayNotes;

  /// S35 item to redo for a feature that is not built yet; plain text.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh của giao dịch (đính lại ở từng giao dịch)'**
  String get importRedoPhotos;

  /// S35 button that opens the screen of an item to redo.
  ///
  /// In vi, this message translates to:
  /// **'Mở'**
  String get importRedoOpen;

  /// S35 button after a complete import.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get importDoneAction;

  /// Name of the expense category made for the fees of imported transfers.
  ///
  /// In vi, this message translates to:
  /// **'Phí'**
  String get importFeeCategoryName;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Ngày không đọc được'**
  String get importProblemBadDate;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Giờ không đọc được'**
  String get importProblemBadTime;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Loại phải là Thu, Chi hoặc Chuyển khoản'**
  String get importProblemBadKind;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền phải là số lớn hơn 0'**
  String get importProblemBadAmount;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Tiền tệ phải là mã 3 chữ cái'**
  String get importProblemBadCurrency;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu Tài khoản tiền'**
  String get importProblemMissingAccount;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu Tài khoản tiền đích'**
  String get importProblemMissingToAccount;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền đích trùng Tài khoản tiền nguồn'**
  String get importProblemSameAccount;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu Danh mục'**
  String get importProblemMissingCategory;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Tiền tệ khác với tiền tệ của Tài khoản tiền'**
  String get importProblemCurrencyMismatch;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu tỷ giá cho tiền tệ này'**
  String get importProblemMissingRate;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền đích hoặc tỷ giá không dùng được'**
  String get importProblemBadToAmount;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Phí phải là số lớn hơn 0'**
  String get importProblemBadFee;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú quá dài hoặc quá nhiều Tag'**
  String get importProblemBadNote;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Tên Tài khoản tiền hoặc Danh mục mới quá dài'**
  String get importProblemBadName;

  /// S35 row error.
  ///
  /// In vi, this message translates to:
  /// **'Dòng không hợp lệ'**
  String get importProblemInvalid;

  /// S35 source name: the Money Manager (Realbyte) Excel export.
  ///
  /// In vi, this message translates to:
  /// **'Money Manager'**
  String get importSourceMoneyManager;

  /// S35 explanation under the Money Manager source.
  ///
  /// In vi, this message translates to:
  /// **'Xuất dữ liệu từ Money Manager ra file Excel rồi chọn file đó. File chỉ có Giao dịch nên bạn khai Tài khoản tiền mới ở bước xem trước.'**
  String get importSourceMoneyManagerHint;

  /// S35 button that opens the file picker for the Money Manager source.
  ///
  /// In vi, this message translates to:
  /// **'Chọn file xuất của Money Manager'**
  String get importPickExportFile;

  /// S35 error for a Money Manager file with another main currency.
  ///
  /// In vi, this message translates to:
  /// **'Tiền chính trong file này khác Tiền chính của Hộ, nên chưa nhập được.'**
  String get importOtherMainCurrency;

  /// S35 preview: transfers whose received amount is a guess; count is formatted.
  ///
  /// In vi, this message translates to:
  /// **'{count} chuyển khoản giữa hai tiền tệ cần kiểm tra: số tiền nhận được tính theo tỷ giá hiện hành'**
  String importPreviewCheck(String count);

  /// S35 Money Manager preview: heading of the new accounts setup.
  ///
  /// In vi, this message translates to:
  /// **'Khai Tài khoản tiền mới'**
  String get importAccountSetupHeading;

  /// S35 account setup: the type choice.
  ///
  /// In vi, this message translates to:
  /// **'Loại'**
  String get importAccountType;

  /// S35 account setup: the currency choice.
  ///
  /// In vi, this message translates to:
  /// **'Tiền tệ'**
  String get importAccountCurrency;

  /// S35 account setup: whether the balance counts in the total.
  ///
  /// In vi, this message translates to:
  /// **'Tính vào tổng'**
  String get importAccountIncludeInTotal;

  /// S35 account setup: field for the balance seen in Money Manager.
  ///
  /// In vi, this message translates to:
  /// **'Số dư đang thấy trong Money Manager'**
  String get importAccountSeenBalance;

  /// S35 account setup: the balance the rows add up to; amount is formatted money.
  ///
  /// In vi, this message translates to:
  /// **'Số dư tính từ file: {amount}'**
  String importAccountCalculated(String amount);

  /// S35 account setup: shown when the currency is not certain.
  ///
  /// In vi, this message translates to:
  /// **'File không nói rõ tài khoản này tính theo tiền tệ nào (có thể tính theo đơn vị như vàng). Hãy chọn.'**
  String get importAccountUnitsHint;

  /// S35 account setup: the account group choice.
  ///
  /// In vi, this message translates to:
  /// **'Nhóm'**
  String get importAccountGroup;

  /// S35 account setup: the choice of no group.
  ///
  /// In vi, this message translates to:
  /// **'Không có nhóm'**
  String get importAccountGroupNone;

  /// S35 account setup: error under the balance field; the opening balance stays 0.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được số dư này'**
  String get importAccountSeenInvalid;

  /// S35 heading of the list of past imports (Story 9.4).
  ///
  /// In vi, this message translates to:
  /// **'Các lần nhập'**
  String get importHistoryHeading;

  /// S35 past import row title; count, from and to (dates) are formatted.
  ///
  /// In vi, this message translates to:
  /// **'{count} giao dịch, {from} – {to}'**
  String importHistoryRow(String count, String from, String to);

  /// S35 past import row subtitle: the day it was imported; date is formatted.
  ///
  /// In vi, this message translates to:
  /// **'Nhập ngày {date}'**
  String importHistoryAt(String date);

  /// S35 button that undoes one past import.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get importUndoAction;

  /// S35 reason under the disabled undo buttons while offline.
  ///
  /// In vi, this message translates to:
  /// **'Cần mạng để hoàn tác'**
  String get importUndoOfflineReason;

  /// S35 undo dialog title.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác lần nhập này?'**
  String get importUndoConfirmTitle;

  /// S35 undo dialog text; count is the number of transactions deleted, formatted.
  ///
  /// In vi, this message translates to:
  /// **'{count} giao dịch của lần nhập này sẽ bị xoá. Bạn có thể nhập lại cùng file sau đó.'**
  String importUndoConfirmBody(String count);

  /// S35 progress of an undo; both numbers are formatted.
  ///
  /// In vi, this message translates to:
  /// **'Đang hoàn tác {done} / {total} giao dịch'**
  String importUndoProgress(String done, String total);

  /// S35 message when the network was lost during an undo.
  ///
  /// In vi, this message translates to:
  /// **'Mất mạng khi hoàn tác: đã xoá {done} / {total} giao dịch.'**
  String importUndoInterrupted(String done, String total);

  /// S35 message when an undo was refused part way.
  ///
  /// In vi, this message translates to:
  /// **'Không hoàn tác tiếp được: đã xoá {done} / {total} giao dịch.'**
  String importUndoFailed(String done, String total);

  /// S35 heading of the proposal after an undo.
  ///
  /// In vi, this message translates to:
  /// **'Xoá luôn những mục chỉ có trong lần nhập này?'**
  String get importLeftoversHeading;

  /// S35 text of the proposal after an undo.
  ///
  /// In vi, this message translates to:
  /// **'Các Tài khoản tiền và Danh mục dưới đây không còn Giao dịch nào.'**
  String get importLeftoversBody;

  /// S35 proposal sub-heading for accounts.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền'**
  String get importLeftoversAccounts;

  /// S35 proposal sub-heading for categories.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục'**
  String get importLeftoversCategories;

  /// S35 proposal button that deletes the ticked items.
  ///
  /// In vi, this message translates to:
  /// **'Xoá mục đã chọn'**
  String get importLeftoversDelete;

  /// S35 proposal button that keeps everything.
  ///
  /// In vi, this message translates to:
  /// **'Giữ lại'**
  String get importLeftoversKeep;

  /// S35 proposal message when a delete failed.
  ///
  /// In vi, this message translates to:
  /// **'Không xoá được một số mục.'**
  String get importLeftoversFailed;

  /// S35 message after an undo with nothing left to propose.
  ///
  /// In vi, this message translates to:
  /// **'Đã hoàn tác lần nhập.'**
  String get importUndone;

  /// What a screen reader says for a top tab of Reports that can be opened but is not selected.
  ///
  /// In vi, this message translates to:
  /// **'{name}, tab {index} trên {count}'**
  String reportsTabAvailableSpoken(String name, int index, int count);

  /// Name of the budget period, label is month/year such as 12/2026.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ {label}'**
  String budgetPeriodName(String label);

  /// Owner button on the budget tab that starts setting a category limit.
  ///
  /// In vi, this message translates to:
  /// **'Sửa Ngân sách'**
  String get budgetEdit;

  /// Heading of the list of category limits on the budget tab.
  ///
  /// In vi, this message translates to:
  /// **'Hạn mức theo Danh mục'**
  String get budgetListHeading;

  /// Shown for an expense category that has no limit.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đặt'**
  String get budgetNotSet;

  /// Label of a limit that comes from an earlier period because this period has none of its own.
  ///
  /// In vi, this message translates to:
  /// **'Sao từ Kỳ trước'**
  String get budgetCopiedLabel;

  /// Empty state of the budget tab.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có Danh mục Chi để đặt Ngân sách.'**
  String get budgetNoCategories;

  /// Title of the budget form.
  ///
  /// In vi, this message translates to:
  /// **'Ngân sách {category}'**
  String budgetFormTitle(String category);

  /// Label of the category row of the budget form.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục'**
  String get budgetFormCategoryLabel;

  /// Label of the period row of the budget form.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ'**
  String get budgetFormPeriodLabel;

  /// Label of the amount field of the budget form.
  ///
  /// In vi, this message translates to:
  /// **'Hạn mức'**
  String get budgetFormAmountLabel;

  /// Line of the budget form that offers the limit of the previous period.
  ///
  /// In vi, this message translates to:
  /// **'Sao từ Kỳ trước: {amount}'**
  String budgetCopiedFrom(String amount);

  /// Hint of the copied limit line.
  ///
  /// In vi, this message translates to:
  /// **'Bấm để điền vào ô hạn mức'**
  String get budgetCopiedFill;

  /// Save button of the budget form, with the limit.
  ///
  /// In vi, this message translates to:
  /// **'Lưu · {amount}'**
  String budgetSave(String amount);

  /// Why Save is off on the budget form: the amount is empty or not above 0.
  ///
  /// In vi, this message translates to:
  /// **'Nhập hạn mức lớn hơn 0'**
  String get budgetAmountRequired;

  /// Title shown when the category of the budget form is gone.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục này không còn'**
  String get budgetCategoryGoneTitle;

  /// Body shown when the category of the budget form is gone.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một Danh mục Chi khác trong tab Ngân sách.'**
  String get budgetCategoryGoneBody;

  /// Heading of the budget block in Book > Summary.
  ///
  /// In vi, this message translates to:
  /// **'Ngân sách so với thực chi'**
  String get budgetSummaryHeading;

  /// Summary line of the budget tab when no category has a budget.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đặt Ngân sách cho Kỳ này'**
  String get budgetSummaryNone;

  /// Summary line when no category is over its budget.
  ///
  /// In vi, this message translates to:
  /// **'Không có Danh mục nào vượt Ngân sách'**
  String get budgetSummaryAllWithin;

  /// Summary line with exactly one category over budget.
  ///
  /// In vi, this message translates to:
  /// **'1 Danh mục vượt Ngân sách: {name}, vượt {amount}'**
  String budgetSummaryOverOne(String name, String amount);

  /// Summary line with several categories over budget; names is a comma separated list.
  ///
  /// In vi, this message translates to:
  /// **'{count} Danh mục vượt Ngân sách: {names}, tổng vượt {amount}'**
  String budgetSummaryOverMany(int count, String names, String amount);

  /// Label of the total row of the budget tab.
  ///
  /// In vi, this message translates to:
  /// **'Tổng'**
  String get budgetTotalLabel;

  /// Spent and limit of a budget bar.
  ///
  /// In vi, this message translates to:
  /// **'{spent} / {limit}'**
  String budgetSpentOfLimit(String spent, String limit);

  /// Text under a budget bar that is within its limit.
  ///
  /// In vi, this message translates to:
  /// **'Còn {amount}'**
  String budgetLeft(String amount);

  /// Text under a budget bar that is over its limit.
  ///
  /// In vi, this message translates to:
  /// **'Vượt {amount}'**
  String budgetOver(String amount);

  /// Screen reader label of a budget bar; status is the left or over text.
  ///
  /// In vi, this message translates to:
  /// **'{name}: đã chi {spent} trên hạn mức {limit}. {status}'**
  String budgetBarSpoken(
    String name,
    String spent,
    String limit,
    String status,
  );

  /// Note under the budget bars.
  ///
  /// In vi, this message translates to:
  /// **'Không gồm Quỹ riêng của người khác'**
  String get budgetPrivateNote;

  /// Button that shows the budget as a table.
  ///
  /// In vi, this message translates to:
  /// **'Xem dạng bảng'**
  String get budgetViewTable;

  /// Button that shows the budget as bars.
  ///
  /// In vi, this message translates to:
  /// **'Xem dạng thanh'**
  String get budgetViewBars;

  /// Column header of the budget table.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục'**
  String get budgetTableCategory;

  /// Column header of the budget table.
  ///
  /// In vi, this message translates to:
  /// **'Hạn mức'**
  String get budgetTableLimit;

  /// Column header of the budget table.
  ///
  /// In vi, this message translates to:
  /// **'Đã chi'**
  String get budgetTableSpent;

  /// Column header of the budget table.
  ///
  /// In vi, this message translates to:
  /// **'Còn/Vượt'**
  String get budgetTableRemaining;

  /// Tooltip of the button to the budget period before.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ trước'**
  String get budgetPeriodPrevious;

  /// Tooltip of the button to the budget period after.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ sau'**
  String get budgetPeriodNext;

  /// Title of the trend chart of Reports.
  ///
  /// In vi, this message translates to:
  /// **'Thu, Chi và Còn lại theo Kỳ'**
  String get trendTitle;

  /// Title of the trend chart filtered to one category.
  ///
  /// In vi, this message translates to:
  /// **'{category} theo Kỳ'**
  String trendTitleCategory(String category);

  /// Text summary of the trend: the period with the largest expense.
  ///
  /// In vi, this message translates to:
  /// **'Chi cao nhất: {start} – {end}, {amount}'**
  String trendSummaryHighestExpense(String start, String end, String amount);

  /// Text summary of the trend: the period with the largest income.
  ///
  /// In vi, this message translates to:
  /// **'Thu cao nhất: {start} – {end}, {amount}'**
  String trendSummaryHighestIncome(String start, String end, String amount);

  /// Text summary of the trend when no period has an expense.
  ///
  /// In vi, this message translates to:
  /// **'Không có khoản chi trong 6 Kỳ này'**
  String get trendSummaryNoExpense;

  /// Text summary of the trend when no period has an income.
  ///
  /// In vi, this message translates to:
  /// **'Không có khoản thu trong 6 Kỳ này'**
  String get trendSummaryNoIncome;

  /// Legend of the trend chart: income bars.
  ///
  /// In vi, this message translates to:
  /// **'Thu'**
  String get trendLegendIncome;

  /// Legend of the trend chart: expense bars.
  ///
  /// In vi, this message translates to:
  /// **'Chi'**
  String get trendLegendExpense;

  /// Legend of the trend chart: the remaining line.
  ///
  /// In vi, this message translates to:
  /// **'Còn lại'**
  String get trendLegendRemaining;

  /// First column heading of the trend table.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ'**
  String get trendTablePeriod;

  /// What a screen reader says for a row of the trend table.
  ///
  /// In vi, this message translates to:
  /// **'{period}: Thu {income}, Chi {expense}, Còn lại {remaining}'**
  String trendRowSpoken(
    String period,
    String income,
    String expense,
    String remaining,
  );

  /// Tooltip of the cross on the category chip of the trend tab.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ lọc {category}'**
  String trendRemoveFilter(String category);

  /// Button under a category row of Reports that opens its trend.
  ///
  /// In vi, this message translates to:
  /// **'Xem xu hướng'**
  String get trendViewCategory;

  /// What a screen reader says for the button that opens the trend of a category.
  ///
  /// In vi, this message translates to:
  /// **'Xem xu hướng của {category}'**
  String trendViewCategorySpoken(String category);

  /// Two days with a dash between: the days of a period or of the whole window of the trend.
  ///
  /// In vi, this message translates to:
  /// **'{start} – {end}'**
  String trendWindowRange(String start, String end);

  /// The one-line summary row of the net worth chart: today's net worth and its change from the previous period (trend: up, down, same, or none for a single period).
  ///
  /// In vi, this message translates to:
  /// **'{trend, select, up{Tài sản ròng {today} · tăng {change} so với Kỳ trước} down{Tài sản ròng {today} · giảm {change} so với Kỳ trước} same{Tài sản ròng {today} · không đổi so với Kỳ trước} other{Tài sản ròng {today}}}'**
  String netWorthRowSummary(String trend, String today, String change);

  /// Read after the net worth summary row when its chart is open.
  ///
  /// In vi, this message translates to:
  /// **'đã mở'**
  String get netWorthChartOpened;

  /// Read after the net worth summary row when its chart is collapsed.
  ///
  /// In vi, this message translates to:
  /// **'đã thu gọn'**
  String get netWorthChartCollapsed;

  /// Read with the net worth summary row when there are too few periods for a chart.
  ///
  /// In vi, this message translates to:
  /// **'cần ít nhất {count} Kỳ để có biểu đồ'**
  String netWorthNeedsPeriods(int count);

  /// Tooltip of the more (3 dots) menu button of the money accounts and account detail screens.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn'**
  String get moneyAccountsMenu;

  /// The book's menu item that starts selecting transactions.
  ///
  /// In vi, this message translates to:
  /// **'Chọn'**
  String get bookSelectAction;

  /// The screen reader action of a transaction row that starts selecting.
  ///
  /// In vi, this message translates to:
  /// **'Chọn nhiều'**
  String get bookSelectMultiple;

  /// Title of the batch action bar.
  ///
  /// In vi, this message translates to:
  /// **'Đã chọn {count}'**
  String bookSelectionCount(int count);

  /// Close button of the batch action bar.
  ///
  /// In vi, this message translates to:
  /// **'Thoát chế độ chọn'**
  String get bookSelectionExit;

  /// Label of the batch action bar.
  ///
  /// In vi, this message translates to:
  /// **'Thao tác với Giao dịch đã chọn'**
  String get bookSelectionBar;

  /// Label of the checkbox of a transaction row.
  ///
  /// In vi, this message translates to:
  /// **'Chọn Giao dịch'**
  String get bookRowCheckbox;

  /// Why the checkbox of a row is off; name is the member.
  ///
  /// In vi, this message translates to:
  /// **'Không sửa hàng loạt được Giao dịch có Quỹ riêng của {name}'**
  String bookSelectionBlocked(String name);

  /// Why the checkbox of a row is off, member not known.
  ///
  /// In vi, this message translates to:
  /// **'Không sửa hàng loạt được Giao dịch có Quỹ riêng của Thành viên khác'**
  String get bookSelectionBlockedOther;

  /// Batch action.
  ///
  /// In vi, this message translates to:
  /// **'Đổi ngày'**
  String get bookBatchDate;

  /// Batch action.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú'**
  String get bookBatchNote;

  /// Batch action.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền'**
  String get bookBatchAccount;

  /// Batch action.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục'**
  String get bookBatchCategory;

  /// Batch action.
  ///
  /// In vi, this message translates to:
  /// **'Tag'**
  String get bookBatchTags;

  /// Batch action.
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get bookBatchDelete;

  /// Button next to the number of matches that selects every result.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tất cả kết quả'**
  String get bookSelectAllResults;

  /// Title of the dialog that asks the new note for the selected transactions.
  ///
  /// In vi, this message translates to:
  /// **'Thay Ghi chú'**
  String get bookBulkNoteTitle;

  /// Hint of the bulk note dialog.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú mới thay hẳn Ghi chú cũ. Để trống để xoá Ghi chú.'**
  String get bookBulkNoteHint;

  /// Button of the bulk note dialog.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get bookBulkNext;

  /// Title of the confirmation of a bulk edit.
  ///
  /// In vi, this message translates to:
  /// **'Đổi hàng loạt'**
  String get bookBulkConfirmTitle;

  /// Title of the confirmation of a bulk delete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá hàng loạt'**
  String get bookBulkDeleteTitle;

  /// Confirm button of a bulk edit.
  ///
  /// In vi, this message translates to:
  /// **'Đổi'**
  String get bookBulkApply;

  /// Confirmation of a bulk edit.
  ///
  /// In vi, this message translates to:
  /// **'Đổi {count} Giao dịch'**
  String bookBulkConfirmChange(int count);

  /// Confirmation of a bulk edit that leaves some transactions; reasons lists why.
  ///
  /// In vi, this message translates to:
  /// **'Đổi {count} Giao dịch, bỏ qua {skipped} ({reasons})'**
  String bookBulkConfirmChangeSkip(int count, int skipped, String reasons);

  /// Shown when a bulk edit would change nothing.
  ///
  /// In vi, this message translates to:
  /// **'Không Giao dịch nào đổi được: bỏ qua {skipped} ({reasons})'**
  String bookBulkNothing(int skipped, String reasons);

  /// Confirmation of a bulk delete.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển {count} Giao dịch vào Thùng rác (khôi phục trong 30 ngày)'**
  String bookBulkConfirmDelete(int count);

  /// Confirmation of a bulk delete that leaves some transactions.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển {count} Giao dịch vào Thùng rác (khôi phục trong 30 ngày), bỏ qua {skipped} ({reasons})'**
  String bookBulkConfirmDeleteSkip(int count, int skipped, String reasons);

  /// Snackbar after a bulk edit.
  ///
  /// In vi, this message translates to:
  /// **'Đã đổi {count} Giao dịch'**
  String bookBulkChanged(int count);

  /// Snackbar after a bulk delete.
  ///
  /// In vi, this message translates to:
  /// **'Đã chuyển {count} Giao dịch vào Thùng rác'**
  String bookBulkDeleted(int count);

  /// Snackbar when the device is offline and the selection is over 100.
  ///
  /// In vi, this message translates to:
  /// **'Cần có mạng để đổi trên 100 Giao dịch'**
  String get bookBulkNeedsNetwork;

  /// Reason a transaction is skipped.
  ///
  /// In vi, this message translates to:
  /// **'không còn'**
  String get bookBulkReasonUnavailable;

  /// Reason a transaction is skipped.
  ///
  /// In vi, this message translates to:
  /// **'có Quỹ riêng của thành viên khác'**
  String get bookBulkReasonPrivateFund;

  /// Reason a transaction is skipped.
  ///
  /// In vi, this message translates to:
  /// **'Trả góp'**
  String get bookBulkReasonInstallment;

  /// Reason a transaction is skipped.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản'**
  String get bookBulkReasonTransfer;

  /// Reason a transaction is skipped.
  ///
  /// In vi, this message translates to:
  /// **'khác loại'**
  String get bookBulkReasonKind;

  /// Reason a transaction is skipped.
  ///
  /// In vi, this message translates to:
  /// **'khác tiền tệ'**
  String get bookBulkReasonCurrency;

  /// Reason a transaction is skipped.
  ///
  /// In vi, this message translates to:
  /// **'không chuyển được'**
  String get bookBulkReasonZone;

  /// Reason a transaction is skipped.
  ///
  /// In vi, this message translates to:
  /// **'đã có giá trị này'**
  String get bookBulkReasonUnchanged;

  /// Reason a transaction is skipped.
  ///
  /// In vi, this message translates to:
  /// **'giá trị không dùng được'**
  String get bookBulkReasonInvalid;

  /// Segment of the book view-switcher: every day note of the household, newest first.
  ///
  /// In vi, this message translates to:
  /// **'Notes'**
  String get bookViewNotes;

  /// Button of the Notes view that opens the day note form.
  ///
  /// In vi, this message translates to:
  /// **'Tạo'**
  String get dayNoteCreate;

  /// Item of the menu of a calendar day: opens the day note form on that day.
  ///
  /// In vi, this message translates to:
  /// **'Thêm ghi chú'**
  String get dayNoteAddToDay;

  /// Title of the menu of a calendar day.
  ///
  /// In vi, this message translates to:
  /// **'Ngày {day}'**
  String dayNoteDayMenuLabel(String day);

  /// Title of the day note form (S15) for a new note.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú mới'**
  String get dayNoteFormTitleNew;

  /// Title of the day note form (S15) for an existing note.
  ///
  /// In vi, this message translates to:
  /// **'Sửa ghi chú'**
  String get dayNoteFormTitleEdit;

  /// Label of the day field of S15.
  ///
  /// In vi, this message translates to:
  /// **'Ngày'**
  String get dayNoteDateLabel;

  /// Label of the text field of S15.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung'**
  String get dayNoteTextLabel;

  /// Label of the colour row of S15.
  ///
  /// In vi, this message translates to:
  /// **'Màu'**
  String get dayNoteColorLabel;

  /// The option of S15 for a note without a colour.
  ///
  /// In vi, this message translates to:
  /// **'Không màu'**
  String get dayNoteColorNone;

  /// Name of the first note colour.
  ///
  /// In vi, this message translates to:
  /// **'Tím'**
  String get dayNoteColorChart1;

  /// Name of the second note colour.
  ///
  /// In vi, this message translates to:
  /// **'Xanh dương'**
  String get dayNoteColorChart3;

  /// Name of the third note colour.
  ///
  /// In vi, this message translates to:
  /// **'Xanh ngọc'**
  String get dayNoteColorChart5;

  /// Name of the fourth note colour.
  ///
  /// In vi, this message translates to:
  /// **'Chàm'**
  String get dayNoteColorChart6;

  /// Name of the fifth note colour.
  ///
  /// In vi, this message translates to:
  /// **'Tím hồng'**
  String get dayNoteColorChart7;

  /// Name of the sixth note colour.
  ///
  /// In vi, this message translates to:
  /// **'Hồng'**
  String get dayNoteColorChart8;

  /// Error of the text field of S15 when it is blank.
  ///
  /// In vi, this message translates to:
  /// **'Nhập nội dung ghi chú'**
  String get dayNoteTextRequired;

  /// Error of the text field of S15 when it is too long.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa {max} ký tự'**
  String dayNoteTextTooLong(int max);

  /// Title of the confirmation before a day note is deleted.
  ///
  /// In vi, this message translates to:
  /// **'Xoá ghi chú?'**
  String get dayNoteDeleteTitle;

  /// Body of the confirmation before a day note is deleted.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú này sẽ bị xoá khỏi Sổ.'**
  String get dayNoteDeleteBody;

  /// Title of S15 when the note does not exist any more.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú này không còn'**
  String get dayNoteGoneTitle;

  /// Body of S15 when the note does not exist any more.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú đã bị xoá.'**
  String get dayNoteGoneBody;

  /// What a screen reader says for a day note card.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú: {text}'**
  String dayNoteCardSpoken(String text);

  /// Hint of a day note card for a member who may edit it.
  ///
  /// In vi, this message translates to:
  /// **'Chạm để sửa ghi chú'**
  String get dayNoteCardEditHint;

  /// A calendar day read out, with a note on it.
  ///
  /// In vi, this message translates to:
  /// **'{label}, có ghi chú'**
  String dayNoteCalendarSpoken(String label);

  /// Label of the note icon in a calendar cell.
  ///
  /// In vi, this message translates to:
  /// **'Có ghi chú'**
  String get dayNoteCalendarIconLabel;

  /// Title of the Notes view with no note.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có ghi chú'**
  String get dayNotesEmptyTitle;

  /// Body of the Notes view with no note.
  ///
  /// In vi, this message translates to:
  /// **'Ghi lại lý do một ngày chi khác thường, ví dụ “Sinh nhật mẹ”.'**
  String get dayNotesEmptyBody;

  /// The Notes view while searching with no match.
  ///
  /// In vi, this message translates to:
  /// **'Không có ghi chú khớp.'**
  String get dayNotesNoMatch;

  /// The photo chip of the record form with no photo.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh'**
  String get recordPhotos;

  /// The photo chip of the record form with count photos.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh · {count}'**
  String recordPhotosCount(int count);

  /// Title of the sheet that asks where the photo comes from.
  ///
  /// In vi, this message translates to:
  /// **'Thêm ảnh hoá đơn'**
  String get photoSourceTitle;

  /// Option of the photo sheet: open the camera.
  ///
  /// In vi, this message translates to:
  /// **'Chụp ảnh'**
  String get photoSourceCamera;

  /// Option of the photo sheet: pick several photos.
  ///
  /// In vi, this message translates to:
  /// **'Chọn từ thư viện'**
  String get photoSourceGallery;

  /// Snackbar when a picked file cannot be compressed as a photo.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được ảnh này.'**
  String get photoReadFailed;

  /// Screen reader label of a photo thumbnail; opens the viewer.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh hoá đơn {index} trên {total}'**
  String photoThumbLabel(int index, int total);

  /// Screen reader label of the round button that removes a photo from the record form.
  ///
  /// In vi, this message translates to:
  /// **'Xoá ảnh {index}'**
  String photoRemove(int index);

  /// Label of a photo that is not uploaded yet.
  ///
  /// In vi, this message translates to:
  /// **'Chờ tải'**
  String get photoPending;

  /// Label of a photo whose upload failed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải được'**
  String get photoFailed;

  /// Button on a photo whose upload failed: upload it again.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get photoRetry;

  /// Screen reader label of the retry button of a photo.
  ///
  /// In vi, this message translates to:
  /// **'Thử tải lại ảnh {index}'**
  String photoRetrySpoken(int index);

  /// Shown in place of a photo whose file cannot be read.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xem được ảnh. Kiểm tra kết nối.'**
  String get photoLoadFailed;

  /// The position in the full-screen photo viewer.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh {index} trên {total}'**
  String photoViewerPosition(int index, int total);

  /// Button of the photo viewer: the photo before.
  ///
  /// In vi, this message translates to:
  /// **'Trước'**
  String get photoViewerPrevious;

  /// Button of the photo viewer: the photo after.
  ///
  /// In vi, this message translates to:
  /// **'Sau'**
  String get photoViewerNext;

  /// Button of the photo viewer: save the photo on the device.
  ///
  /// In vi, this message translates to:
  /// **'Lưu về máy'**
  String get photoViewerSave;

  /// Button of the photo viewer: close it.
  ///
  /// In vi, this message translates to:
  /// **'Đóng'**
  String get photoViewerClose;

  /// Snackbar after a photo is saved on the device.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu ảnh về máy.'**
  String get photoSaved;

  /// Snackbar when saving a photo on the device fails.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được ảnh.'**
  String get photoSaveFailed;

  /// Heading of the photos of a transaction on S12.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh hoá đơn'**
  String get detailPhotosTitle;

  /// Item of the sidebar account menu that opens the shortcut list.
  ///
  /// In vi, this message translates to:
  /// **'Phím tắt'**
  String get shortcutsMenuItem;

  /// Title of the dialog that lists the keyboard shortcuts.
  ///
  /// In vi, this message translates to:
  /// **'Phím tắt'**
  String get shortcutsTitle;

  /// Skip link, the first Tab stop of the expanded layout.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua tới bảng Giao dịch'**
  String get skipToTable;

  /// Shortcut list row.
  ///
  /// In vi, this message translates to:
  /// **'Tab đầu tiên: bỏ qua tới bảng Giao dịch'**
  String get shortcutsRowTab;

  /// Shortcut list row.
  ///
  /// In vi, this message translates to:
  /// **'Sang hàng trước hoặc sau trong bảng'**
  String get shortcutsRowMove;

  /// Shortcut list row.
  ///
  /// In vi, this message translates to:
  /// **'Tới hàng đầu hoặc hàng cuối'**
  String get shortcutsRowEnds;

  /// Shortcut list row.
  ///
  /// In vi, this message translates to:
  /// **'Lùi hoặc tiến 10 hàng'**
  String get shortcutsRowPage;

  /// Shortcut list row.
  ///
  /// In vi, this message translates to:
  /// **'Chọn hoặc bỏ chọn hàng'**
  String get shortcutsRowSelect;

  /// Shortcut list row.
  ///
  /// In vi, this message translates to:
  /// **'Mở chi tiết Giao dịch'**
  String get shortcutsRowOpen;

  /// Shortcut list row.
  ///
  /// In vi, this message translates to:
  /// **'Từ bảng tới thanh thao tác khi đang chọn'**
  String get shortcutsRowBar;

  /// Shortcut list row.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ chọn tất cả'**
  String get shortcutsRowClear;

  /// Shortcut list row.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch mới'**
  String get shortcutsRowNew;

  /// Shortcut list row.
  ///
  /// In vi, this message translates to:
  /// **'Tới ô tìm'**
  String get shortcutsRowSearch;

  /// Shortcut list row.
  ///
  /// In vi, this message translates to:
  /// **'Lưu trong form ghi (ô ghi chú nhiều dòng: xuống dòng)'**
  String get shortcutsRowSave;

  /// Shortcut list row.
  ///
  /// In vi, this message translates to:
  /// **'Lưu từ mọi trường của form ghi'**
  String get shortcutsRowSaveAny;

  /// Settings: group heading of the app lock.
  ///
  /// In vi, this message translates to:
  /// **'Bảo mật'**
  String get appLockHeading;

  /// Settings: switch row that turns the app lock on or off.
  ///
  /// In vi, this message translates to:
  /// **'Khoá app bằng PIN'**
  String get appLockRowLabel;

  /// Settings: helper line under the app lock switch.
  ///
  /// In vi, this message translates to:
  /// **'Che màn hình khi bạn rời app. Đây là màn che, không phải mã hoá.'**
  String get appLockRowHelper;

  /// Settings: row and sheet title for how long away asks for the PIN again.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi lại PIN'**
  String get appLockTimeoutLabel;

  /// App lock timeout choice.
  ///
  /// In vi, this message translates to:
  /// **'Ngay khi quay lại app'**
  String get appLockTimeoutImmediately;

  /// App lock timeout choice.
  ///
  /// In vi, this message translates to:
  /// **'Sau 1 phút'**
  String get appLockTimeoutOneMinute;

  /// App lock timeout choice.
  ///
  /// In vi, this message translates to:
  /// **'Sau 5 phút'**
  String get appLockTimeoutFiveMinutes;

  /// App lock timeout choice.
  ///
  /// In vi, this message translates to:
  /// **'Sau 15 phút'**
  String get appLockTimeoutFifteenMinutes;

  /// App lock timeout choice.
  ///
  /// In vi, this message translates to:
  /// **'Sau 1 giờ'**
  String get appLockTimeoutOneHour;

  /// App lock timeout choice.
  ///
  /// In vi, this message translates to:
  /// **'Sau 4 giờ'**
  String get appLockTimeoutFourHours;

  /// App lock timeout choice: asks only after the app was closed and opened again.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ khi rời app'**
  String get appLockTimeoutOnlyWhenLeaving;

  /// Settings: switch row for fingerprint, face or WebAuthn unlock.
  ///
  /// In vi, this message translates to:
  /// **'Mở khoá bằng sinh trắc'**
  String get appLockBiometricLabel;

  /// Settings: helper line under the biometrics switch.
  ///
  /// In vi, this message translates to:
  /// **'Vân tay hoặc khuôn mặt của thiết bị. PIN vẫn dùng được.'**
  String get appLockBiometricHelper;

  /// Settings: snackbar when biometrics could not be set up.
  ///
  /// In vi, this message translates to:
  /// **'Thiết bị này chưa bật được sinh trắc.'**
  String get appLockBiometricFailed;

  /// Reason shown by the system biometric prompt.
  ///
  /// In vi, this message translates to:
  /// **'Mở khoá OurMoney'**
  String get appLockBiometricReason;

  /// Title of the app lock setup screen.
  ///
  /// In vi, this message translates to:
  /// **'Bật khoá app'**
  String get appLockSetupTitle;

  /// Setup step: enter the new PIN.
  ///
  /// In vi, this message translates to:
  /// **'Đặt PIN từ 4 đến 6 chữ số'**
  String get appLockSetupEnterPin;

  /// Setup step: repeat the new PIN.
  ///
  /// In vi, this message translates to:
  /// **'Nhập lại PIN'**
  String get appLockSetupConfirmPin;

  /// Setup: the repeated PIN differs.
  ///
  /// In vi, this message translates to:
  /// **'Hai lần nhập không giống nhau. Hãy đặt lại.'**
  String get appLockSetupMismatch;

  /// Setup step: choose the timeout.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi lại PIN sau bao lâu?'**
  String get appLockSetupTimeoutTitle;

  /// Setup step: offer biometrics.
  ///
  /// In vi, this message translates to:
  /// **'Dùng sinh trắc để mở khoá?'**
  String get appLockSetupBiometricTitle;

  /// Setup step: biometrics offer, explanation.
  ///
  /// In vi, this message translates to:
  /// **'Bạn vẫn có thể nhập PIN bất cứ lúc nào.'**
  String get appLockSetupBiometricBody;

  /// Setup: button to turn biometrics on.
  ///
  /// In vi, this message translates to:
  /// **'Dùng sinh trắc'**
  String get appLockSetupUseBiometric;

  /// Setup: button to skip biometrics.
  ///
  /// In vi, this message translates to:
  /// **'Không dùng'**
  String get appLockSetupSkipBiometric;

  /// Setup: button to the next step.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get appLockSetupContinue;

  /// Setup: button that turns the lock on.
  ///
  /// In vi, this message translates to:
  /// **'Bật khoá'**
  String get appLockSetupTurnOn;

  /// Title of the screen that asks for the PIN before turning the lock off.
  ///
  /// In vi, this message translates to:
  /// **'Tắt khoá app'**
  String get appLockDisableTitle;

  /// Prompt of the screen that asks for the PIN before turning the lock off.
  ///
  /// In vi, this message translates to:
  /// **'Nhập PIN để tắt khoá'**
  String get appLockDisablePrompt;

  /// PIN pad: confirm key.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận'**
  String get pinPadConfirm;

  /// PIN pad: backspace key, read by screen readers.
  ///
  /// In vi, this message translates to:
  /// **'Xoá số cuối'**
  String get pinPadDelete;

  /// PIN pad: how many digits were entered, read by screen readers; never the digits.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhập {count} trên {total}'**
  String pinPadEntered(int count, int total);

  /// PIN pad: label of the PIN field on the web.
  ///
  /// In vi, this message translates to:
  /// **'PIN'**
  String get pinPadFieldLabel;

  /// PIN pad: biometric key, read by screen readers.
  ///
  /// In vi, this message translates to:
  /// **'Mở khoá bằng sinh trắc'**
  String get pinPadBiometricKey;

  /// PIN pad: the PIN is wrong.
  ///
  /// In vi, this message translates to:
  /// **'PIN không đúng'**
  String get pinWrong;

  /// PIN pad: too many wrong PINs in a row.
  ///
  /// In vi, this message translates to:
  /// **'Nhập sai nhiều lần. Thử lại sau {seconds} giây.'**
  String pinWaiting(int seconds);

  /// S6: title of the lock screen.
  ///
  /// In vi, this message translates to:
  /// **'Nhập PIN để mở OurMoney'**
  String get lockScreenTitle;

  /// S6: link for a forgotten PIN.
  ///
  /// In vi, this message translates to:
  /// **'Quên PIN?'**
  String get lockForgotPin;

  /// S6: explains what Forgot PIN does.
  ///
  /// In vi, this message translates to:
  /// **'Bạn sẽ đăng nhập lại để đặt PIN mới. Dữ liệu trên máy, kể cả Giao dịch chưa đồng bộ, được giữ nguyên.'**
  String get lockForgotBody;

  /// S6: button that signs out so the user can sign in again.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập lại để đặt PIN mới'**
  String get lockForgotConfirm;

  /// S6: button back to the PIN pad.
  ///
  /// In vi, this message translates to:
  /// **'Quay lại'**
  String get lockForgotBack;

  /// S6: signing out for a forgotten PIN failed.
  ///
  /// In vi, this message translates to:
  /// **'Không đăng xuất được. Hãy thử lại.'**
  String get lockForgotFailed;

  /// Settings: group heading of the daily bookkeeping reminder.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc ghi sổ'**
  String get reminderHeading;

  /// Settings: switch row of the daily reminder.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc ghi sổ hằng ngày'**
  String get reminderRowLabel;

  /// Settings: helper of the reminder switch.
  ///
  /// In vi, this message translates to:
  /// **'Một thông báo mỗi ngày vào giờ bạn chọn, cả khi mất mạng.'**
  String get reminderRowHelper;

  /// Settings: row that picks the time of the reminder.
  ///
  /// In vi, this message translates to:
  /// **'Giờ nhắc'**
  String get reminderTimeLabel;

  /// Settings: shown when the system denied the notification permission.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo của OurMoney đang bị chặn. Hãy cho phép trong cài đặt hệ thống của điện thoại, rồi quay lại để bật.'**
  String get reminderDeniedHelper;

  /// Settings: snackbar when the reminder setting could not be saved.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được cài đặt'**
  String get reminderSaveFailed;

  /// Title of the daily reminder notification (no amounts or names).
  ///
  /// In vi, this message translates to:
  /// **'Đến giờ ghi sổ'**
  String get reminderNotificationTitle;

  /// Body of the daily reminder notification (no amounts or names).
  ///
  /// In vi, this message translates to:
  /// **'Dành ít phút ghi lại các giao dịch hôm nay nhé.'**
  String get reminderNotificationBody;

  /// Action button of the reminder notification that opens the expense form.
  ///
  /// In vi, this message translates to:
  /// **'Ghi ngay'**
  String get reminderNotificationAction;

  /// Settings (web): helper of the reminder switch; says the Web Push is best effort and needs the network.
  ///
  /// In vi, this message translates to:
  /// **'Một thông báo mỗi ngày vào giờ bạn chọn. Có thể trễ hoặc không tới; cần mạng lúc đến giờ.'**
  String get reminderWebHelper;

  /// Settings (web): shown when the browser denied the notification permission.
  ///
  /// In vi, this message translates to:
  /// **'Trình duyệt đang chặn thông báo của OurMoney. Hãy cho phép trong cài đặt trang web của trình duyệt, rồi quay lại để bật.'**
  String get reminderDeniedWebHelper;

  /// Settings (web): why the reminder switch is off in an iPhone Safari tab, and how to add the app to the Home Screen.
  ///
  /// In vi, this message translates to:
  /// **'Safari trên iPhone chỉ gửi nhắc cho app đã thêm vào màn hình chính. Chạm nút Chia sẻ, chọn \"Thêm vào MH chính\", rồi mở OurMoney từ màn hình chính để bật nhắc.'**
  String get reminderNeedsHomeScreenHelper;

  /// Settings (web): why the reminder switch is off when the browser cannot receive Web Push (iOS before 16.4, or no push support).
  ///
  /// In vi, this message translates to:
  /// **'Trình duyệt này không nhận được thông báo nhắc. Trên iPhone cần iOS 16.4 trở lên.'**
  String get reminderUnsupportedBrowserHelper;

  /// Snackbar on Home when a Viewer or locked Recorder opened the record form from outside the app.
  ///
  /// In vi, this message translates to:
  /// **'Vai trò Người xem không ghi được Giao dịch'**
  String get viewerCannotRecord;

  /// Text of the expense button of the Android quick-record widget.
  ///
  /// In vi, this message translates to:
  /// **'Chi'**
  String get widgetExpenseText;

  /// Text of the income button of the Android quick-record widget.
  ///
  /// In vi, this message translates to:
  /// **'Thu'**
  String get widgetIncomeText;

  /// Text of the transfer button of the Android quick-record widget.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển khoản'**
  String get widgetTransferText;

  /// Screen reader label of the expense button of the quick-record widget.
  ///
  /// In vi, this message translates to:
  /// **'Ghi Chi'**
  String get widgetExpenseLabel;

  /// Screen reader label of the income button of the quick-record widget.
  ///
  /// In vi, this message translates to:
  /// **'Ghi Thu'**
  String get widgetIncomeLabel;

  /// Screen reader label of the transfer button of the quick-record widget.
  ///
  /// In vi, this message translates to:
  /// **'Ghi Chuyển khoản'**
  String get widgetTransferLabel;

  /// Shown by the quick-record widget, instead of the buttons, to a member who cannot record.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ xem'**
  String get widgetViewOnly;

  /// Screen reader label of a Mẫu button of the quick-record widget.
  ///
  /// In vi, this message translates to:
  /// **'Ghi theo Mẫu {name}'**
  String widgetTemplateLabel(String name);

  /// The Period line of the Period totals widget.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ này · {range}'**
  String widgetTotalsPeriod(String range);

  /// Shown by the Period totals widget, instead of the figures, while the app lock is on.
  ///
  /// In vi, this message translates to:
  /// **'Mở khoá để xem'**
  String get widgetTotalsLocked;

  /// Screen reader sentence of the Period totals widget.
  ///
  /// In vi, this message translates to:
  /// **'Thu kỳ này {income}, Chi kỳ này {expense}, Còn lại {remaining}'**
  String widgetTotalsDescription(
    String income,
    String expense,
    String remaining,
  );

  /// Settings: group heading of the quick-record notification.
  ///
  /// In vi, this message translates to:
  /// **'Ghi nhanh'**
  String get quickNotificationHeading;

  /// Settings: switch that shows the quick-record notification in the notification shade.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo ghi nhanh'**
  String get quickNotificationRowLabel;

  /// Settings: line under the quick-record notification switch; also asks for the notification permission before the system dialog.
  ///
  /// In vi, this message translates to:
  /// **'Hiện trên thanh thông báo để ghi một khoản mà không cần tìm app. Chỉ có tên app và ba nút, không có số tiền.'**
  String get quickNotificationRowHelper;

  /// Settings: shown when the system blocks notifications or the Ghi nhanh channel.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo của OurMoney (hoặc kênh Ghi nhanh) đang bị chặn. Hãy cho phép trong cài đặt hệ thống, rồi quay lại để bật.'**
  String get quickNotificationDeniedHelper;

  /// Settings: button that opens the notification settings of the app in the system settings.
  ///
  /// In vi, this message translates to:
  /// **'Mở cài đặt hệ thống'**
  String get quickNotificationOpenSettings;

  /// Line of the ongoing quick-record notification under the app name.
  ///
  /// In vi, this message translates to:
  /// **'Chạm để ghi một khoản'**
  String get quickNotificationBody;

  /// Label of the Quick Settings tile that opens the expense form.
  ///
  /// In vi, this message translates to:
  /// **'Ghi Chi'**
  String get quickTileLabel;

  /// Settings: row that asks the system to add the Ghi Chi tile to the Quick Settings panel (Android).
  ///
  /// In vi, this message translates to:
  /// **'Thêm ô vào Cài đặt nhanh'**
  String get quickTileRowLabel;

  /// Settings: line under the row that adds the Quick Settings tile.
  ///
  /// In vi, this message translates to:
  /// **'Kéo bảng Cài đặt nhanh xuống và chạm ô Ghi Chi để mở form ghi Chi.'**
  String get quickTileRowHelper;

  /// Title of the dialog that explains how to add the Quick Settings tile by hand (Android below 13).
  ///
  /// In vi, this message translates to:
  /// **'Thêm ô Ghi Chi'**
  String get quickTileManualTitle;

  /// How to add the Ghi Chi tile to the Quick Settings panel by hand.
  ///
  /// In vi, this message translates to:
  /// **'Kéo bảng Cài đặt nhanh xuống, chạm biểu tượng bút chì (Sửa), tìm ô \"Ghi Chi\" rồi kéo nó vào bảng.'**
  String get quickTileManualBody;

  /// Button that closes the dialog on adding the Quick Settings tile by hand.
  ///
  /// In vi, this message translates to:
  /// **'Đã hiểu'**
  String get quickTileManualClose;

  /// Settings: group heading of the notifications from OurMoney.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo'**
  String get announcementHeading;

  /// Settings: switch for the push notifications from OurMoney (news and offers).
  ///
  /// In vi, this message translates to:
  /// **'Thông báo từ OurMoney'**
  String get announcementRowLabel;

  /// Settings: helper of the OurMoney news switch.
  ///
  /// In vi, this message translates to:
  /// **'Tin mới và ưu đãi từ OurMoney. Không chứa dữ liệu sổ của bạn.'**
  String get announcementRowHelper;

  /// Settings: shown under the switch while the notification permission is missing.
  ///
  /// In vi, this message translates to:
  /// **'Cần cho phép thông báo để nhận tin từ OurMoney'**
  String get announcementPermissionNeeded;

  /// Settings: explanation shown before the system asks for the notification permission.
  ///
  /// In vi, this message translates to:
  /// **'OurMoney cần quyền thông báo để gửi tin mới và ưu đãi. Thông báo không chứa dữ liệu sổ của bạn.'**
  String get announcementPermissionExplain;

  /// Settings: button that skips asking for the notification permission.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get announcementPermissionLater;

  /// Settings: button that goes on to the system permission dialog.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get announcementPermissionContinue;

  /// Name of the Android notification channel of the announcements from OurMoney.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo chung'**
  String get announcementChannelName;

  /// What a screen reader says for the announcement banner on Home.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo từ OurMoney. {title}. {body}'**
  String announcementBannerSemantics(String title, String body);

  /// Label of the close button of the announcement banner on Home.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn thông báo'**
  String get announcementDismiss;

  /// Settings (web): why the OurMoney news switch is off in an iPhone Safari tab.
  ///
  /// In vi, this message translates to:
  /// **'Safari trên iPhone chỉ gửi thông báo cho app đã thêm vào màn hình chính. Hãy thêm OurMoney vào màn hình chính và mở từ đó. Banner ở Home vẫn hiện.'**
  String get announcementNeedsHomeScreenHelper;

  /// Settings (web): why the OurMoney news switch is off when the browser cannot receive Web Push.
  ///
  /// In vi, this message translates to:
  /// **'Trình duyệt này không nhận được thông báo đẩy. Trên iPhone cần iOS 16.4 trở lên. Banner ở Home vẫn hiện.'**
  String get announcementUnsupportedBrowserHelper;

  /// Settings: shown when the system denied the notification permission for the OurMoney news.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo đang bị chặn với OurMoney. Hãy cho phép trong cài đặt hệ thống của điện thoại, rồi quay lại để bật.'**
  String get announcementDeniedHelper;

  /// Settings (web): shown when the browser denied the notification permission for the OurMoney news.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo đang bị chặn với OurMoney trong trình duyệt. Hãy cho phép trong cài đặt trang của trình duyệt, rồi quay lại để bật.'**
  String get announcementDeniedWebHelper;

  /// Settings screen, under Display: row that opens the Income/Expense colour pairs; the value is the name of the pair in use.
  ///
  /// In vi, this message translates to:
  /// **'Màu Thu/Chi'**
  String get settingsIncomeExpenseColorsRow;

  /// Title of the sheet where the user picks a pair of Income and Expense colours.
  ///
  /// In vi, this message translates to:
  /// **'Màu Thu/Chi'**
  String get incomeExpenseColorsTitle;

  /// Marks the default pair of Income and Expense colours.
  ///
  /// In vi, this message translates to:
  /// **'Mặc định'**
  String get incomeExpenseColorsDefaultLabel;

  /// Name of the Income/Expense colour pair: green Income, red Expense (default).
  ///
  /// In vi, this message translates to:
  /// **'Thu xanh lá, Chi đỏ'**
  String get incomeExpenseColorsPairGreenRed;

  /// Name of the Income/Expense colour pair: blue Income, red Expense.
  ///
  /// In vi, this message translates to:
  /// **'Thu xanh dương, Chi đỏ'**
  String get incomeExpenseColorsPairBlueRed;

  /// Name of the Income/Expense colour pair: red Income, green Expense.
  ///
  /// In vi, this message translates to:
  /// **'Thu đỏ, Chi xanh lá'**
  String get incomeExpenseColorsPairRedGreen;

  /// Name of the Income/Expense colour pair: teal Income, orange Expense.
  ///
  /// In vi, this message translates to:
  /// **'Thu xanh ngọc, Chi cam'**
  String get incomeExpenseColorsPairTealOrange;

  /// Name of the Income/Expense colour pair: blue Income, orange Expense.
  ///
  /// In vi, this message translates to:
  /// **'Thu xanh dương, Chi cam'**
  String get incomeExpenseColorsPairBlueOrange;

  /// Action in the Income/Expense colours sheet that goes back to the default pair.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục mặc định'**
  String get incomeExpenseColorsReset;

  /// Settings screen, under Display: row that opens the choice of the view the Book tab starts on (Day or Calendar); also the title of that choice.
  ///
  /// In vi, this message translates to:
  /// **'Màn mở đầu của Sổ'**
  String get settingsBookOpeningViewRow;

  /// Settings screen, under Display (Android app only): row that opens the choice of how transparent the home-screen widgets are; also the title of that choice.
  ///
  /// In vi, this message translates to:
  /// **'Độ trong suốt widget'**
  String get settingsWidgetOpacityRow;

  /// Settings screen, under Display: row that opens the confirmation to clear the user's note suggestions; also the title of that dialog.
  ///
  /// In vi, this message translates to:
  /// **'Xoá gợi ý ghi chú'**
  String get settingsClearNoteSuggestionsRow;

  /// Body of the confirmation to clear the user's note suggestions: only their own suggestions go, never notes on transactions.
  ///
  /// In vi, this message translates to:
  /// **'Việc này chỉ xoá các gợi ý ghi chú của riêng bạn. Ghi chú trên các giao dịch và gợi ý của thành viên khác không bị xoá. Ô Ghi chú sẽ gợi ý lại từ các ghi chú bạn dùng sau đó.'**
  String get settingsClearNoteSuggestionsMessage;

  /// Confirm button of the dialog that clears the user's note suggestions.
  ///
  /// In vi, this message translates to:
  /// **'Xoá gợi ý'**
  String get settingsClearNoteSuggestionsConfirm;

  /// Settings: row that opens S41, where members connect an AI such as Claude to the ledger.
  ///
  /// In vi, this message translates to:
  /// **'Kết nối AI'**
  String get settingsAiConnectionsRow;

  /// S41 title.
  ///
  /// In vi, this message translates to:
  /// **'Kết nối AI'**
  String get aiConnectionsTitle;

  /// S41: owner's switch that turns AI connections on for the household.
  ///
  /// In vi, this message translates to:
  /// **'Cho phép kết nối AI trong Hộ'**
  String get aiConnectionsEnableLabel;

  /// S41: helper under the owner's switch.
  ///
  /// In vi, this message translates to:
  /// **'Khi bật, mỗi Thành viên có thể nối AI của mình để đọc sổ trong phạm vi người đó được thấy. Khi tắt, mọi kết nối của Hộ dừng ngay.'**
  String get aiConnectionsEnableHelper;

  /// S41: line shown to members who are not the owner.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ Chủ hộ bật hoặc tắt được.'**
  String get aiConnectionsOwnerOnly;

  /// S41: shown when AI connections are off.
  ///
  /// In vi, this message translates to:
  /// **'Kết nối AI đang tắt trong Hộ này. Nhờ Chủ hộ bật để tạo mã kết nối.'**
  String get aiConnectionsOffMessage;

  /// S41: button that starts creating a connection code.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mã kết nối'**
  String get aiConnectionsCreate;

  /// S41: heading of the list of the member's live connection codes.
  ///
  /// In vi, this message translates to:
  /// **'Kết nối của bạn'**
  String get aiConnectionsListHeading;

  /// S41: empty list.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa có kết nối nào.'**
  String get aiConnectionsEmpty;

  /// S41: shown while the list loads.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải kết nối…'**
  String get aiConnectionsLoading;

  /// S41: button that loads the list again after an error.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get aiConnectionsRetry;

  /// S41: when a connection code stops working.
  ///
  /// In vi, this message translates to:
  /// **'Hết hạn {date}'**
  String aiConnectionsExpires(String date);

  /// S41: when an AI last used a connection code.
  ///
  /// In vi, this message translates to:
  /// **'Dùng lần cuối {date}'**
  String aiConnectionsLastUsed(String date);

  /// S41: a connection code no AI has used yet.
  ///
  /// In vi, this message translates to:
  /// **'Chưa dùng'**
  String get aiConnectionsNeverUsed;

  /// S41: button that revokes a connection code.
  ///
  /// In vi, this message translates to:
  /// **'Thu hồi'**
  String get aiConnectionsRevoke;

  /// S41: title of the confirmation dialog of a revoke.
  ///
  /// In vi, this message translates to:
  /// **'Thu hồi kết nối này?'**
  String get aiConnectionsRevokeTitle;

  /// S41: body of the confirmation dialog of a revoke.
  ///
  /// In vi, this message translates to:
  /// **'AI dùng mã này sẽ không đọc được sổ nữa. Việc này không hoàn tác được.'**
  String get aiConnectionsRevokeMessage;

  /// S41: title of the consent dialog before the first code.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu sổ đi tới nhà cung cấp AI'**
  String get aiConnectionsConsentTitle;

  /// S41: body of the consent dialog before the first code.
  ///
  /// In vi, this message translates to:
  /// **'Khi bạn nối một AI (ví dụ Claude), dữ liệu sổ mà bạn được thấy (Tài khoản tiền, Danh mục, Giao dịch, kể cả ghi chú) sẽ được gửi tới nhà cung cấp AI do bạn chọn, theo chính sách của họ. OurMoney không kiểm soát dữ liệu sau khi đã gửi. Bạn có thể thu hồi kết nối bất cứ lúc nào.'**
  String get aiConnectionsConsentBody;

  /// S41: button of the consent dialog.
  ///
  /// In vi, this message translates to:
  /// **'Đồng ý và tiếp tục'**
  String get aiConnectionsConsentAccept;

  /// S41: title of the sheet where the member names the code and picks its lifetime.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mã kết nối'**
  String get aiConnectionsNameTitle;

  /// S41: label of the name field.
  ///
  /// In vi, this message translates to:
  /// **'Tên kết nối'**
  String get aiConnectionsNameLabel;

  /// S41: example name.
  ///
  /// In vi, this message translates to:
  /// **'Claude trên laptop'**
  String get aiConnectionsNameHint;

  /// S41: label of the lifetime choice.
  ///
  /// In vi, this message translates to:
  /// **'Hạn dùng'**
  String get aiConnectionsLifetimeLabel;

  /// S41: one lifetime choice.
  ///
  /// In vi, this message translates to:
  /// **'{count} ngày'**
  String aiConnectionsLifetimeDays(int count);

  /// S41: button that creates the code.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mã'**
  String get aiConnectionsCreateConfirm;

  /// S41: shown when the server refuses a sixth code.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã có tối đa 5 kết nối còn hiệu lực. Thu hồi một kết nối rồi tạo lại.'**
  String get aiConnectionsLimitReached;

  /// S41: title of token-reveal.
  ///
  /// In vi, this message translates to:
  /// **'Mã kết nối của bạn'**
  String get aiConnectionsRevealTitle;

  /// S41: warning in token-reveal.
  ///
  /// In vi, this message translates to:
  /// **'Mã chỉ hiện một lần. Đóng cửa sổ này là không xem lại được. Đừng chia sẻ mã cho ai.'**
  String get aiConnectionsRevealWarning;

  /// S41: button that copies the code or a command.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép'**
  String get aiConnectionsCopy;

  /// S41: snackbar after copying.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép'**
  String get aiConnectionsCopied;

  /// S41: heading of the Claude Code instructions.
  ///
  /// In vi, this message translates to:
  /// **'Claude Code'**
  String get aiConnectionsClaudeCodeHeading;

  /// S41: line above the Claude Code command.
  ///
  /// In vi, this message translates to:
  /// **'Chạy lệnh này trong terminal:'**
  String get aiConnectionsClaudeCodeHelp;

  /// S41: heading of the Claude Desktop instructions.
  ///
  /// In vi, this message translates to:
  /// **'Claude Desktop'**
  String get aiConnectionsClaudeDesktopHeading;

  /// S41: line above the Claude Desktop settings.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào tệp claude_desktop_config.json, mục mcpServers:'**
  String get aiConnectionsClaudeDesktopHelp;

  /// S41: button that closes token-reveal.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get aiConnectionsDone;

  /// Home: banner that opens S42; count is the number of pending proposals.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} đề xuất từ AI đang chờ}}'**
  String proposalBannerCount(int count);

  /// S42 title.
  ///
  /// In vi, this message translates to:
  /// **'Đề xuất từ AI'**
  String get proposalsTitle;

  /// S41: row that opens S42.
  ///
  /// In vi, this message translates to:
  /// **'Đề xuất từ AI'**
  String get proposalsRowLabel;

  /// S42: empty state.
  ///
  /// In vi, this message translates to:
  /// **'Không có đề xuất nào đang chờ.'**
  String get proposalsEmpty;

  /// S42: action of a proposal that adds a transaction.
  ///
  /// In vi, this message translates to:
  /// **'Thêm'**
  String get proposalActionCreate;

  /// S42: action of a proposal that edits a transaction.
  ///
  /// In vi, this message translates to:
  /// **'Sửa'**
  String get proposalActionEdit;

  /// S42: action of a proposal that deletes a transaction.
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get proposalActionDelete;

  /// S42: the AI app that proposed and when.
  ///
  /// In vi, this message translates to:
  /// **'{app} · {time}'**
  String proposalSource(String app, String time);

  /// S42: name shown when the proposal has no app name.
  ///
  /// In vi, this message translates to:
  /// **'Ứng dụng AI'**
  String get proposalSourceUnknownApp;

  /// S42: button that applies a proposal to the book.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận'**
  String get proposalConfirm;

  /// S42: button that drops a proposal.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ'**
  String get proposalDismiss;

  /// S42: button that opens the sheet to edit the proposed values.
  ///
  /// In vi, this message translates to:
  /// **'Sửa trước khi lưu'**
  String get proposalEditFields;

  /// S42: button that applies every proposal without a warning.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận tất cả'**
  String get proposalConfirmAll;

  /// S42: button that unlocks Confirm on a card with a warning.
  ///
  /// In vi, this message translates to:
  /// **'Tôi đã xem lại'**
  String get proposalReviewed;

  /// S42: warning of a card whose target changed.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch này đã được sửa sau khi AI đề xuất. Xem lại bản hiện tại trước khi xác nhận.'**
  String get proposalChangedWarning;

  /// S42: label of the current values of the target.
  ///
  /// In vi, this message translates to:
  /// **'Hiện tại'**
  String get proposalCurrentLabel;

  /// S42: reason a card only offers Dismiss.
  ///
  /// In vi, this message translates to:
  /// **'Giao dịch này đã bị xoá, không áp dụng được.'**
  String get proposalBlockTargetGone;

  /// S42: reason a card only offers Dismiss.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không còn quyền ghi hoặc sửa giao dịch này.'**
  String get proposalBlockNoPermission;

  /// S42: reason a card only offers Dismiss.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản tiền trong đề xuất không còn dùng được.'**
  String get proposalBlockAccountGone;

  /// S42: reason a card only offers Dismiss.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục trong đề xuất không còn dùng được.'**
  String get proposalBlockCategoryGone;

  /// S42: reason a card only offers Dismiss.
  ///
  /// In vi, this message translates to:
  /// **'Đề xuất này không hợp lệ.'**
  String get proposalBlockInvalid;

  /// S42: snackbar after Dismiss, with Undo for 5 seconds.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ đề xuất'**
  String get proposalDismissedSnack;

  /// S42: snackbar action that brings a dismissed card back.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get proposalUndo;

  /// S42: snackbar after a proposal is confirmed.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu'**
  String get proposalSaved;

  /// S42: snackbar after Confirm all.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu {count} đề xuất.'**
  String proposalConfirmAllDone(int count);

  /// S42: snackbar after Confirm all when some cards were skipped.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu {done} đề xuất, còn {skipped} đề xuất chưa áp.'**
  String proposalConfirmAllPartial(int done, int skipped);

  /// S42: title of the sheet that edits the proposed values.
  ///
  /// In vi, this message translates to:
  /// **'Sửa đề xuất'**
  String get proposalEditTitle;

  /// S42: button that closes the edit sheet.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get proposalEditDone;

  /// S42: error of the amount field.
  ///
  /// In vi, this message translates to:
  /// **'Số tiền không hợp lệ'**
  String get proposalAmountInvalid;

  /// S42: line of a delete proposal.
  ///
  /// In vi, this message translates to:
  /// **'Xoá giao dịch này'**
  String get proposalDeleteSummary;

  /// Edit history: heading of a change confirmed from an AI proposal.
  ///
  /// In vi, this message translates to:
  /// **'{action} (qua AI)'**
  String editHistoryViaAi(String action);

  /// S41: label of a connection made from claude.ai with OAuth.
  ///
  /// In vi, this message translates to:
  /// **'claude.ai'**
  String get aiConnectionsOauthLabel;

  /// S43: title of the page that asks to allow an AI app.
  ///
  /// In vi, this message translates to:
  /// **'Kết nối ứng dụng AI'**
  String get mcpAuthorizeTitle;

  /// S43: shown while the request loads.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải yêu cầu…'**
  String get mcpAuthorizeLoading;

  /// S43: who asks; app is the self-declared name of the AI app.
  ///
  /// In vi, this message translates to:
  /// **'{app} muốn kết nối với sổ OurMoney của bạn.'**
  String mcpAuthorizeIntro(String app);

  /// S43: the domain the browser returns to.
  ///
  /// In vi, this message translates to:
  /// **'Sau khi chọn, bạn được chuyển về {host}.'**
  String mcpAuthorizeRedirect(String host);

  /// S43: label of the household picker.
  ///
  /// In vi, this message translates to:
  /// **'Hộ'**
  String get mcpAuthorizeHouseholdLabel;

  /// S43: heading of the permission list.
  ///
  /// In vi, this message translates to:
  /// **'Ứng dụng này sẽ có thể'**
  String get mcpAuthorizePermissionsHeading;

  /// S43: the read permission.
  ///
  /// In vi, this message translates to:
  /// **'Đọc sổ trong phạm vi bạn xem được'**
  String get mcpAuthorizeScopeRead;

  /// S43: the propose permission.
  ///
  /// In vi, this message translates to:
  /// **'Đề xuất thay đổi, bạn xác nhận trong OurMoney'**
  String get mcpAuthorizeScopePropose;

  /// S43: warning above the buttons.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ cho phép nếu bạn vừa bấm kết nối từ ứng dụng AI của mình.'**
  String get mcpAuthorizeWarning;

  /// S43: button that allows the connection.
  ///
  /// In vi, this message translates to:
  /// **'Cho phép'**
  String get mcpAuthorizeAllow;

  /// S43: button that denies the connection.
  ///
  /// In vi, this message translates to:
  /// **'Từ chối'**
  String get mcpAuthorizeDeny;

  /// S43: the chosen household has AI connections off.
  ///
  /// In vi, this message translates to:
  /// **'Kết nối AI đang tắt trong Hộ này. Nhờ Chủ hộ bật rồi thử lại.'**
  String get mcpAuthorizeDisabled;

  /// S43: the user has no household.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa ở trong Hộ nào. Hãy tạo hoặc tham gia một Hộ trước.'**
  String get mcpAuthorizeNoHousehold;

  /// S43: the request is gone.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu này đã hết hạn hoặc đã được dùng. Hãy bắt đầu kết nối lại từ ứng dụng AI.'**
  String get mcpAuthorizeExpired;

  /// S43: shown after Allow.
  ///
  /// In vi, this message translates to:
  /// **'Đã cho phép. Quay lại ứng dụng AI của bạn.'**
  String get mcpAuthorizeDoneAllowed;

  /// S43: shown after Deny.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã từ chối kết nối.'**
  String get mcpAuthorizeDoneDenied;

  /// S43: button that opens the redirect link again.
  ///
  /// In vi, this message translates to:
  /// **'Mở ứng dụng AI'**
  String get mcpAuthorizeOpenApp;

  /// S43: button that leaves the page.
  ///
  /// In vi, this message translates to:
  /// **'Về OurMoney'**
  String get mcpAuthorizeGoHome;

  /// What a screen reader says for the selected segment of a segmented control.
  ///
  /// In vi, this message translates to:
  /// **'{name}, đã chọn, {index} trên {count}'**
  String segmentedControlSelectedSpoken(String name, int index, int count);

  /// What a screen reader says for a segment that is not selected.
  ///
  /// In vi, this message translates to:
  /// **'{name}, {index} trên {count}'**
  String segmentedControlItemSpoken(String name, int index, int count);

  /// Title of the last group of a screen that holds destructive actions.
  ///
  /// In vi, this message translates to:
  /// **'Vùng nguy hiểm'**
  String get dangerZoneTitle;

  /// Group title on S23: period start day and first day of the week.
  ///
  /// In vi, this message translates to:
  /// **'Kỳ và tuần'**
  String get householdSettingsPeriodGroup;

  /// Group title on S23: subcategories and carry-over.
  ///
  /// In vi, this message translates to:
  /// **'Ghi sổ'**
  String get householdSettingsBookGroup;

  /// Group title on S23: main and secondary currencies.
  ///
  /// In vi, this message translates to:
  /// **'Tiền tệ'**
  String get householdSettingsCurrencyGroup;

  /// One-line consequence under Leave household in the danger zone.
  ///
  /// In vi, this message translates to:
  /// **'Bạn mất quyền xem sổ của Hộ này. Quỹ riêng của bạn ở đây bị xoá.'**
  String get dangerZoneLeaveHouseholdConsequence;

  /// One-line consequence under Delete household in the danger zone.
  ///
  /// In vi, this message translates to:
  /// **'Xoá Hộ và toàn bộ dữ liệu của mọi Thành viên. Không hoàn tác được.'**
  String get dangerZoneDeleteHouseholdConsequence;

  /// One-line consequence under Delete account in the danger zone.
  ///
  /// In vi, this message translates to:
  /// **'Xoá hẳn tài khoản đăng nhập và dữ liệu của bạn. Không hoàn tác được.'**
  String get dangerZoneDeleteAccountConsequence;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
