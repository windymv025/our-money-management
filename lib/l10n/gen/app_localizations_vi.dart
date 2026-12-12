// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get settingsCategoryIconStyleRow => 'Màu icon danh mục';

  @override
  String get categoryIconStyleByCategory => 'Theo danh mục';

  @override
  String get categoryIconStyleByCategoryHelper =>
      'Mỗi danh mục một màu theo icon';

  @override
  String get categoryIconStyleByKind => 'Theo loại giao dịch';

  @override
  String get categoryIconStyleByKindHelper =>
      'Màu theo Chi, Thu và Chuyển khoản';

  @override
  String get categoryIconStyleMono => 'Đơn sắc';

  @override
  String get categoryIconStyleMonoHelper => 'Không màu, tương phản cao';

  @override
  String get categoryIconStyleDefaultLabel => 'Mặc định';

  @override
  String get appTitle => 'OurMoney';

  @override
  String get splashLoading => 'Đang mở sổ…';

  @override
  String get failureNetworkRequired =>
      'Cần mạng. Hãy kết nối Internet rồi thử lại.';

  @override
  String get failurePermissionDenied => 'Bạn không có quyền làm việc này.';

  @override
  String get failureNotFound => 'Không tìm thấy dữ liệu. Có thể nó đã bị xoá.';

  @override
  String get failureConflict =>
      'Dữ liệu vừa được thay đổi ở nơi khác. Hãy xem lại rồi thử lại.';

  @override
  String get failureSyncRejected =>
      'Thay đổi này không đồng bộ được. Bạn có thể xem lại trong danh sách Không đồng bộ được.';

  @override
  String get failureInvalidData => 'Dữ liệu chưa hợp lệ. Hãy kiểm tra lại.';

  @override
  String get failureConsentRequired =>
      'Điều khoản đã thay đổi. Hãy đồng ý lại để tiếp tục.';

  @override
  String get failureInviteExpired => 'Lời mời này đã hết hạn.';

  @override
  String get failureInviteUsed => 'Lời mời này đã được dùng.';

  @override
  String get failureInviteRevoked => 'Chủ hộ đã thu hồi Lời mời này.';

  @override
  String get failureTooManyAttempts =>
      'Bạn đã nhập sai quá nhiều lần. Hãy thử lại sau ít phút.';

  @override
  String get navHome => 'Trang chủ';

  @override
  String get navBook => 'Sổ';

  @override
  String get navReports => 'Báo cáo';

  @override
  String get navAccounts => 'Tài khoản';

  @override
  String get navHouseholdAndSettings => 'Hộ và Cài đặt';

  @override
  String navTabPosition(String label, int index, int count) {
    return '$label, tab $index trên $count';
  }

  @override
  String get navMoneyAccounts => 'Tài khoản tiền';

  @override
  String get navFunds => 'Quỹ';

  @override
  String get navCategories => 'Danh mục';

  @override
  String get navHouseholdMembers => 'Hộ & Thành viên';

  @override
  String get navSettings => 'Cài đặt';

  @override
  String get recordTransaction => 'Ghi Giao dịch';

  @override
  String get mainNavigation => 'Điều hướng chính';

  @override
  String pendingSyncCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count thay đổi chờ đồng bộ',
    );
    return '$_temp0';
  }

  @override
  String get emptyHomeTitle => 'Chưa có Hộ';

  @override
  String get emptyHomeBody =>
      'Khi bạn tạo hoặc tham gia một Hộ, tình hình tiền của cả nhà sẽ hiện ở đây.';

  @override
  String get emptyBookTitle => 'Sổ còn trống';

  @override
  String get emptyBookBody =>
      'Các Giao dịch của Hộ sẽ hiện ở đây, xếp theo ngày.';

  @override
  String get emptyReportsTitle => 'Chưa có gì để báo cáo';

  @override
  String get emptyReportsBody =>
      'Khi đã có Giao dịch, báo cáo Thu, Chi và Ngân sách theo Kỳ sẽ hiện ở đây.';

  @override
  String get emptyHouseholdTitle => 'Chưa có Hộ';

  @override
  String get emptyHouseholdBody =>
      'Khi bạn tạo hoặc tham gia một Hộ, Thành viên, Tài khoản tiền, Quỹ và Danh mục của Hộ sẽ ở đây.';

  @override
  String get emptyMoneyAccountsTitle => 'Chưa có Tài khoản tiền';

  @override
  String get emptyMoneyAccountsBody =>
      'Tiền mặt, tài khoản ngân hàng, ví điện tử và thẻ của Hộ sẽ hiện ở đây.';

  @override
  String get emptyFundsTitle => 'Chưa có Quỹ';

  @override
  String get emptyFundsBody =>
      'Quỹ chung của Hộ và Quỹ riêng của bạn sẽ hiện ở đây.';

  @override
  String get emptyCategoriesTitle => 'Chưa có Danh mục';

  @override
  String get emptyCategoriesBody => 'Danh mục Thu và Chi của Hộ sẽ hiện ở đây.';

  @override
  String get emptyHouseholdMembersTitle => 'Chưa có Thành viên';

  @override
  String get emptyHouseholdMembersBody =>
      'Khi bạn tạo hoặc tham gia một Hộ, các Thành viên và vai trò của họ sẽ hiện ở đây.';

  @override
  String get emptySettingsTitle => 'Chưa có cài đặt nào';

  @override
  String get emptySettingsBody =>
      'Ngôn ngữ, cỡ chữ, giao diện sáng hoặc tối và các cài đặt khác sẽ ở đây.';

  @override
  String get authTagline => 'Sổ tiền chung của cả nhà';

  @override
  String get authContinueWithGoogle => 'Tiếp tục với Google';

  @override
  String get authSignInWithEmail => 'Đăng nhập bằng email';

  @override
  String get authCreateAccountWithEmail => 'Tạo tài khoản bằng email';

  @override
  String get authEmailLabel => 'Email';

  @override
  String get authPasswordLabel => 'Mật khẩu';

  @override
  String get authShowPassword => 'Hiện mật khẩu';

  @override
  String get authHidePassword => 'Ẩn mật khẩu';

  @override
  String get authForgotPasswordLink => 'Quên mật khẩu?';

  @override
  String get authSignIn => 'Đăng nhập';

  @override
  String get authCreateAccount => 'Tạo tài khoản';

  @override
  String get authPasswordHelper => 'Tối thiểu 8 ký tự';

  @override
  String get authPasswordTooShort => 'Mật khẩu cần ít nhất 8 ký tự';

  @override
  String get authPasswordRequired => 'Hãy nhập mật khẩu';

  @override
  String get authEmailInvalid => 'Email không hợp lệ';

  @override
  String get authWrongCredentials => 'Email hoặc mật khẩu không đúng';

  @override
  String get authTooManyRequests => 'Thử lại sau ít phút';

  @override
  String get authEmailAlreadyInUse => 'Email này đã có tài khoản';

  @override
  String get authForgotPasswordTitle => 'Quên mật khẩu';

  @override
  String get authSendResetLink => 'Gửi link đặt lại';

  @override
  String get authResetLinkSent =>
      'Nếu email này có tài khoản, chúng tôi đã gửi link đặt lại';

  @override
  String get authBackToSignIn => 'Quay lại đăng nhập';

  @override
  String get authNetworkRequired => 'Cần mạng để đăng nhập';

  @override
  String get authTryAgain => 'Thử lại';

  @override
  String get authUnknownError => 'Không đăng nhập được. Hãy thử lại.';

  @override
  String get authWrongAccount => 'Hãy đăng nhập bằng đúng tài khoản đang dùng.';

  @override
  String get authSharedDevice => 'Máy dùng chung';

  @override
  String get authSharedDeviceDescription =>
      'Không lưu dữ liệu trên máy này; tải lại hoặc đóng trang là đăng xuất.';

  @override
  String get consentTitle => 'Đồng ý xử lý dữ liệu cá nhân';

  @override
  String get consentSensitiveData =>
      'OurMoney xử lý dữ liệu cá nhân nhạy cảm của bạn: lịch sử giao dịch (số tiền, ngày, ghi chú, Danh mục) và thông tin tài khoản (Tài khoản tiền, số dư, email đăng nhập).';

  @override
  String get consentPurposeHeading => 'Dùng vào việc gì';

  @override
  String get consentPurposeBody =>
      'Để ghi chép, đồng bộ và hiển thị sổ tiền của Hộ cho bạn và những Thành viên bạn cho phép, trên mọi thiết bị bạn đăng nhập.';

  @override
  String get consentStorageHeading => 'Lưu ở đâu';

  @override
  String get consentStorageBody =>
      'Dữ liệu được lưu trên Google Firebase tại Singapore, tức là được chuyển ra ngoài Việt Nam. Số liệu sử dụng và báo lỗi, nếu bạn bật, cũng được lưu ngoài Việt Nam.';

  @override
  String get consentPolicyLink => 'Đọc chính sách bảo mật';

  @override
  String get consentPolicyUnavailable =>
      'Chưa mở được chính sách bảo mật. Hãy thử lại sau.';

  @override
  String get consentOptionalHeading => 'Không bắt buộc';

  @override
  String get consentAnalyticsTitle => 'Gửi số liệu sử dụng ẩn danh';

  @override
  String get consentAnalyticsBody =>
      'Giúp chúng tôi biết tính năng nào được dùng. Không kèm số tiền, ghi chú hay tên Tài khoản tiền, Danh mục, Quỹ.';

  @override
  String get consentErrorReportsTitle => 'Gửi báo lỗi';

  @override
  String get consentErrorReportsBody =>
      'Khi app gặp lỗi, gửi loại lỗi và vị trí trong code để chúng tôi sửa. Không kèm dữ liệu tài chính của bạn.';

  @override
  String get consentCoreNote =>
      'Chạm “Đồng ý và tiếp tục” là bạn đồng ý cho OurMoney xử lý dữ liệu nêu trên để cung cấp dịch vụ. Việc này bắt buộc để dùng OurMoney.';

  @override
  String get consentVietnamesePrevails =>
      'Nếu bản tiếng Việt và bản tiếng Anh khác nhau, bản tiếng Việt có giá trị.';

  @override
  String get consentAgree => 'Đồng ý và tiếp tục';

  @override
  String get consentNetworkRequired => 'Cần mạng để lưu lựa chọn của bạn.';

  @override
  String get consentSaveFailed =>
      'Không lưu được lựa chọn của bạn. Hãy thử lại.';

  @override
  String get settingsLanguageHeading => 'Ngôn ngữ';

  @override
  String get languageVietnamese => 'Tiếng Việt';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsDisplayHeading => 'Hiển thị';

  @override
  String get settingsThemeLabel => 'Giao diện';

  @override
  String get settingsThemeSystem => 'Theo hệ thống';

  @override
  String get settingsThemeLight => 'Sáng';

  @override
  String get settingsThemeDark => 'Tối';

  @override
  String get settingsTextSizeLabel => 'Cỡ chữ';

  @override
  String get settingsTextSizeSystem => 'Theo cỡ chữ của hệ thống';

  @override
  String settingsTextSizeValue(int percent) {
    return '$percent%';
  }

  @override
  String get settingsPreviewLabel => 'Xem trước';

  @override
  String settingsPreviewSample(String amount, String date) {
    return 'Ví dụ: $amount, ngày $date';
  }

  @override
  String get settingsSaveFailed => 'Không lưu được cài đặt. Hãy thử lại.';

  @override
  String get commonCancel => 'Huỷ';

  @override
  String get signOutAction => 'Đăng xuất';

  @override
  String get signOutTitle => 'Đăng xuất khỏi máy này?';

  @override
  String get signOutBody =>
      'Dữ liệu của bạn trên máy này sẽ được xoá. Mọi thứ vẫn còn trên máy chủ và được tải lại khi bạn đăng nhập.';

  @override
  String signOutPendingTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Còn $count thay đổi chưa đồng bộ',
    );
    return '$_temp0';
  }

  @override
  String get signOutPendingBody =>
      'Các thay đổi này chưa lên máy chủ. Đăng xuất bây giờ sẽ làm mất chúng, nên app đồng bộ xong rồi mới đăng xuất.';

  @override
  String get signOutSyncThenSignOut => 'Đồng bộ rồi đăng xuất';

  @override
  String signOutSyncing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Đang đồng bộ, còn $count thay đổi. App sẽ đăng xuất khi xong.',
    );
    return '$_temp0';
  }

  @override
  String get signOutInProgress => 'Đang đăng xuất…';

  @override
  String get signOutFailed => 'Không đăng xuất được. Hãy thử lại.';

  @override
  String get settingsAccountHeading => 'Tài khoản';

  @override
  String get settingsSignedInEmail => 'Email đăng nhập';

  @override
  String get accountMenuLabel => 'Menu tài khoản';

  @override
  String get commonClose => 'Đóng';

  @override
  String get homeScreenHintTitle => 'Thêm OurMoney vào màn hình chính';

  @override
  String get homeScreenHintIntro =>
      'Mở OurMoney như một app, ngay từ màn hình chính của iPhone.';

  @override
  String get homeScreenHintStepShare =>
      'Chạm nút Chia sẻ (ô vuông có mũi tên lên) của Safari. Từ iOS 26, nút này nằm trong menu \"•••\".';

  @override
  String get homeScreenHintStepAdd =>
      'Chọn \"Thêm vào MH chính\". Không thấy thì cuộn xuống danh sách.';

  @override
  String get homeScreenHintStepConfirm =>
      'Chạm \"Thêm\", rồi mở OurMoney từ biểu tượng mới.';

  @override
  String get homeScreenHintWhyHeading => 'Vì sao nên thêm';

  @override
  String get homeScreenHintWhyData =>
      'Nếu 7 ngày không mở OurMoney trên Safari, Safari có thể xoá các thay đổi chưa đồng bộ trên máy này. Mở từ màn hình chính thì không bị giới hạn này.';

  @override
  String get homeScreenHintWhyReminders =>
      'Nhắc ghi sổ chỉ chạy khi OurMoney đã có trên màn hình chính.';

  @override
  String get updateRequiredTitle => 'Cần cập nhật OurMoney';

  @override
  String get updateRequiredBody =>
      'Bản OurMoney này đã cũ và không dùng được nữa. Cập nhật lên bản mới để tiếp tục.';

  @override
  String updateRequiredVersions(String current, String minimum) {
    return 'Bản đang dùng: $current · Bản tối thiểu: $minimum';
  }

  @override
  String get updateRequiredActionAndroid => 'Cập nhật trên Google Play';

  @override
  String get updateRequiredActionWeb => 'Tải lại để cập nhật';

  @override
  String get updateRequiredWebTabsHint =>
      'Nếu OurMoney đang mở ở tab hoặc cửa sổ khác, hãy đóng chúng rồi tải lại.';

  @override
  String get updateRequiredOpenFailed =>
      'Không mở được Google Play. Hãy mở Google Play và tìm OurMoney.';

  @override
  String get createHouseholdTitle => 'Tạo Hộ';

  @override
  String get createHouseholdIntro =>
      'Hộ là sổ tiền chung của cả nhà. Bạn sẽ là Chủ hộ và mời Thành viên sau.';

  @override
  String get createHouseholdNameLabel => 'Tên Hộ';

  @override
  String get createHouseholdNameHelper => 'Ví dụ: Nhà Minh';

  @override
  String get createHouseholdNameEmpty => 'Hãy nhập tên Hộ';

  @override
  String createHouseholdNameTooLong(int max) {
    return 'Tên Hộ tối đa $max ký tự';
  }

  @override
  String get createHouseholdPeriodLabel => 'Ngày bắt đầu Kỳ';

  @override
  String get createHouseholdPeriodHelper =>
      'Mỗi Kỳ dài một tháng, tính từ ngày này, ví dụ ngày nhận lương.';

  @override
  String createHouseholdPeriodDay(int day) {
    return 'Ngày $day';
  }

  @override
  String get createHouseholdCurrencyLabel => 'Tiền chính';

  @override
  String get currencyNameVnd => 'Đồng Việt Nam (₫)';

  @override
  String get currencyNameUsd => 'Đô la Mỹ (US\$)';

  @override
  String get currencyNameEur => 'Euro (€)';

  @override
  String get createHouseholdSubmit => 'Tạo Hộ';

  @override
  String get createHouseholdNetworkRequired => 'Cần mạng để tạo Hộ';

  @override
  String get createHouseholdFailed => 'Không tạo được Hộ. Hãy thử lại.';

  @override
  String get createHouseholdHaveInvite => 'Tôi có mã mời';

  @override
  String get joinTitle => 'Vào Hộ bằng Lời mời';

  @override
  String get joinIntro => 'Nhập mã mời Chủ hộ gửi cho bạn, hoặc mở link mời.';

  @override
  String get joinCodeHelper => 'Có thể dán cả link mời';

  @override
  String get joinContinue => 'Tiếp tục';

  @override
  String get joinCodeWrong => 'Mã không đúng hoặc đã hết hạn';

  @override
  String get joinAskOwner => 'Hỏi Chủ hộ gửi Lời mời mới.';

  @override
  String get joinNetworkRequired => 'Cần mạng để nhận Lời mời';

  @override
  String get joinFailed => 'Không nhận được Lời mời. Hãy thử lại.';

  @override
  String joinInvited(String household, String role) {
    return 'Bạn được mời vào Hộ \"$household\" với Vai trò $role.';
  }

  @override
  String get joinAction => 'Vào Hộ';

  @override
  String get joinUseAnotherCode => 'Dùng mã khác';

  @override
  String joinAlreadyMember(String household) {
    return 'Bạn đã ở trong Hộ \"$household\".';
  }

  @override
  String get joinOpenHousehold => 'Mở Hộ';

  @override
  String get joinCreateHousehold => 'Tạo Hộ mới';

  @override
  String get roleOwner => 'Chủ hộ';

  @override
  String get roleEditor => 'Người ghi';

  @override
  String get roleViewer => 'Người xem';

  @override
  String householdSwitcherLabel(String name) {
    return 'Hộ: $name';
  }

  @override
  String get householdSwitcherHint => 'Đổi Hộ';

  @override
  String get householdSwitcherTitle => 'Chọn Hộ';

  @override
  String get householdSwitcherCreate => 'Tạo Hộ mới';

  @override
  String get householdSwitcherJoin => 'Tham gia bằng mã';

  @override
  String roleChipLabel(String role) {
    return 'Vai trò của bạn: $role';
  }

  @override
  String get homePeriodHeading => 'Kỳ này';

  @override
  String homePeriodRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String homePeriodDay(int day, int count) {
    return 'Ngày $day/$count';
  }

  @override
  String get homePeriodRemaining => 'Còn lại trong Kỳ';

  @override
  String get homePeriodIncome => 'Thu';

  @override
  String get homePeriodExpense => 'Chi';

  @override
  String get homePeriodScopeTransfers =>
      'Không gồm Chuyển khoản nội bộ, trừ Chuyển khoản tính như Chi';

  @override
  String get homePeriodScopePrivateFunds =>
      'Không gồm Quỹ riêng của người khác';

  @override
  String get scopeNoteLine => 'Không gồm Chuyển khoản, Quỹ riêng người khác';

  @override
  String get scopeNoteLinePrivateFunds => 'Không gồm Quỹ riêng người khác';

  @override
  String get scopeNoteInfoLabel => 'Giải thích con số';

  @override
  String get scopeNoteSheetTitle => 'Con số này gồm gì';

  @override
  String get scopeNoteFees => 'Phí chuyển khoản tính là Chi.';

  @override
  String get scopeNoteAdjustmentsExcluded => 'Đã loại Giao dịch điều chỉnh.';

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
    return 'Thu kỳ này $income, Chi kỳ này $expense, Còn lại $remaining';
  }

  @override
  String summaryStripSpoken(String income, String expense, String remaining) {
    return 'Thu $income, Chi $expense, Còn lại $remaining';
  }

  @override
  String summaryStripResultsSpoken(
    int count,
    String income,
    String expense,
    String remaining,
  ) {
    return 'Tổng của kết quả, $count Giao dịch khớp. Thu $income, Chi $expense, Còn lại $remaining';
  }

  @override
  String homePeriodEyebrow(String range, int day, int count) {
    return 'Kỳ này · $range · Ngày $day/$count';
  }

  @override
  String get homeBalancesHeading => 'Số dư';

  @override
  String get homeCreateMoneyAccount => 'Tạo Tài khoản tiền';

  @override
  String get homeNoMoneyAccountsOwnerBody =>
      'Thêm tiền mặt, tài khoản ngân hàng, ví điện tử hoặc thẻ của Hộ để bắt đầu ghi sổ.';

  @override
  String get homeNoMoneyAccountsOthersBody => 'Chủ hộ chưa tạo Tài khoản tiền.';

  @override
  String get membersHeading => 'Thành viên';

  @override
  String membersYou(String name) {
    return '$name (Bạn)';
  }

  @override
  String get membersUnnamed => 'Thành viên chưa đặt tên';

  @override
  String get membersLoadFailed => 'Không tải được danh sách Thành viên.';

  @override
  String get inviteCreateAction => 'Tạo Lời mời';

  @override
  String get inviteRoleTitle => 'Mời với Vai trò nào?';

  @override
  String get inviteRoleEditorDescription => 'Xem sổ và ghi Giao dịch';

  @override
  String get inviteRoleViewerDescription => 'Chỉ xem sổ';

  @override
  String get inviteCreating => 'Đang tạo Lời mời…';

  @override
  String get inviteNetworkRequired => 'Cần mạng để tạo Lời mời';

  @override
  String inviteCreatedTitle(String role) {
    return 'Lời mời cho $role';
  }

  @override
  String get inviteLinkLabel => 'Link';

  @override
  String get inviteCodeLabel => 'Mã mời';

  @override
  String inviteSingleUse(int days) {
    return 'Dùng một lần, hết hạn sau $days ngày.';
  }

  @override
  String get inviteShareAction => 'Chia sẻ';

  @override
  String get inviteCopyAction => 'Sao chép';

  @override
  String get inviteDoneAction => 'Xong';

  @override
  String get inviteShareFailed =>
      'Không mở được bảng chia sẻ. Hãy bấm \"Sao chép\" rồi dán vào ứng dụng bạn muốn gửi.';

  @override
  String get inviteCopied => 'Đã sao chép Lời mời';

  @override
  String inviteShareMessage(
    String household,
    String role,
    String link,
    String code,
    int days,
  ) {
    return 'Mời bạn vào Hộ \"$household\" trên OurMoney với Vai trò $role.\nMở link: $link\nHoặc nhập mã: $code\nLời mời dùng một lần, hết hạn sau $days ngày.';
  }

  @override
  String inviteShareMessageNoLink(
    String household,
    String role,
    String code,
    int days,
  ) {
    return 'Mời bạn vào Hộ \"$household\" trên OurMoney với Vai trò $role.\nNhập mã: $code\nLời mời dùng một lần, hết hạn sau $days ngày.';
  }

  @override
  String get pendingInvitesHeading => 'Lời mời đang chờ';

  @override
  String get pendingInvitesLoadFailed => 'Không tải được Lời mời đang chờ.';

  @override
  String get membersAndInvitesTitle => 'Thành viên & Lời mời';

  @override
  String get pendingInvitesEmpty => 'Chưa có Lời mời nào đang chờ.';

  @override
  String inviteRemainingDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Còn $days ngày',
    );
    return '$_temp0';
  }

  @override
  String inviteRemainingHours(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'Còn $hours giờ',
    );
    return '$_temp0';
  }

  @override
  String get inviteRevokeAction => 'Thu hồi';

  @override
  String get inviteRevokeTitle => 'Thu hồi Lời mời?';

  @override
  String get inviteRevokeBody =>
      'Link và mã của Lời mời này sẽ không dùng được nữa. Người chưa vào Hộ sẽ cần Lời mời mới.';

  @override
  String get inviteRevoked => 'Đã thu hồi Lời mời';

  @override
  String get inviteRevokeQueued => 'Lời mời sẽ bị thu hồi khi có mạng';

  @override
  String get memberDetailTitle => 'Chi tiết Thành viên';

  @override
  String get memberDetailRoleHeading => 'Vai trò';

  @override
  String get memberDetailGone => 'Thành viên này không còn trong Hộ.';

  @override
  String changeRoleTitle(String role) {
    return 'Đổi Vai trò thành $role?';
  }

  @override
  String changeRoleToViewerBody(String name) {
    return '$name sẽ chỉ xem được sổ, không ghi hay sửa Giao dịch được nữa.';
  }

  @override
  String changeRoleToEditorBody(String name) {
    return '$name sẽ xem sổ và ghi được Giao dịch.';
  }

  @override
  String get changeRoleAction => 'Đổi Vai trò';

  @override
  String roleChanged(String role) {
    return 'Đã đổi Vai trò thành $role';
  }

  @override
  String get changeRoleNetworkRequired => 'Cần mạng để đổi Vai trò';

  @override
  String get transferOwnershipAction => 'Chuyển quyền Chủ hộ';

  @override
  String transferOwnershipTitle(String name) {
    return 'Chuyển quyền Chủ hộ cho $name?';
  }

  @override
  String transferOwnershipBody(String name, String role) {
    return '$name sẽ thành Chủ hộ. Bạn sẽ thành $role và không còn quản lý Thành viên, Lời mời hay cài đặt Hộ. Chỉ Chủ hộ mới trả lại quyền này cho bạn được.';
  }

  @override
  String get transferOwnershipConfirm => 'Chuyển quyền';

  @override
  String get transferOwnershipNetworkRequired =>
      'Cần mạng để chuyển quyền Chủ hộ';

  @override
  String yourRoleChanged(String role) {
    return 'Vai trò của bạn giờ là $role';
  }

  @override
  String get writeAccessLost => 'Bạn không còn quyền ghi — không lưu được';

  @override
  String get memberRemoveAction => 'Xoá khỏi Hộ';

  @override
  String memberRemoveTitle(String name) {
    return 'Xoá $name khỏi Hộ?';
  }

  @override
  String memberRemoveBody(String name) {
    return '$name sẽ không còn xem hay ghi được sổ của Hộ. Các Giao dịch người này đã ghi vẫn ở lại, kèm tên người ghi. Quỹ riêng của người này trong Hộ này bị xoá hẳn, không ai khôi phục được.';
  }

  @override
  String memberRemoved(String name) {
    return 'Đã xoá $name khỏi Hộ';
  }

  @override
  String get memberRemoveNetworkRequired => 'Cần mạng để xoá Thành viên';

  @override
  String get leaveHouseholdAction => 'Rời Hộ';

  @override
  String leaveHouseholdTitle(String household) {
    return 'Rời Hộ $household?';
  }

  @override
  String get leaveHouseholdBody =>
      'Bạn sẽ không còn xem hay ghi được sổ của Hộ này. Các Giao dịch bạn đã ghi vẫn ở lại. Quỹ riêng của bạn trong Hộ này sẽ bị xoá hẳn, không ai xem hay khôi phục được, kể cả bạn. Muốn giữ thì hãy xuất ra file trước khi rời Hộ.';

  @override
  String get leaveHouseholdNetworkRequired => 'Cần mạng để rời Hộ';

  @override
  String get leaveOwnerTitle => 'Chọn Chủ hộ mới';

  @override
  String get leaveOwnerBody =>
      'Bạn là Chủ hộ: chuyển quyền Chủ hộ cho một Thành viên khác trước, rồi mới rời Hộ được.';

  @override
  String householdExitTitle(String household) {
    return 'Bạn không còn trong Hộ $household';
  }

  @override
  String get householdExitTitleUnnamed => 'Bạn không còn trong một Hộ';

  @override
  String get householdExitBody =>
      'Chủ hộ đã xoá bạn khỏi Hộ này, hoặc bạn đã rời Hộ trên máy khác. Dữ liệu của Hộ này sẽ được xoá khỏi máy.';

  @override
  String get householdExitConfirm => 'Đã hiểu';

  @override
  String get householdExitCleaning => 'Đang xoá dữ liệu Hộ khỏi máy…';

  @override
  String get offlineBanner => 'Offline · sẽ đồng bộ khi có mạng';

  @override
  String get onlineAgainAnnouncement => 'Đã có mạng';

  @override
  String homePendingSyncCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Giao dịch chờ đồng bộ',
    );
    return '$_temp0';
  }

  @override
  String signOutWaitingForNetwork(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Đang chờ có mạng để đồng bộ $count thay đổi. App sẽ đăng xuất khi xong.',
    );
    return '$_temp0';
  }

  @override
  String leaveHouseholdPendingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Còn $count thay đổi trong Hộ này chưa đồng bộ. Rời Hộ bây giờ thì các thay đổi này sẽ bị bỏ.',
    );
    return '$_temp0';
  }

  @override
  String get leaveHouseholdDiscardAndLeave => 'Bỏ thay đổi và rời Hộ';

  @override
  String householdExitPendingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count thay đổi trong Hộ này chưa đồng bộ và không thể lên máy chủ nữa.',
    );
    return '$_temp0';
  }

  @override
  String householdExitDiscard(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bỏ $count thay đổi',
    );
    return '$_temp0';
  }

  @override
  String staleSyncWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Giao dịch chưa đồng bộ hơn 1 ngày. Mở OurMoney khi có mạng để đồng bộ.',
    );
    return '$_temp0';
  }

  @override
  String get staleSyncWarningInTab =>
      'Safari có thể xoá dữ liệu nếu 7 ngày không mở.';

  @override
  String get staleSyncAddToHomeScreen => 'Thêm vào màn hình chính';

  @override
  String get commonSave => 'Lưu';

  @override
  String get commonDelete => 'Xoá';

  @override
  String get accountTypeCash => 'Tiền mặt';

  @override
  String get accountTypeBank => 'Tài khoản ngân hàng';

  @override
  String get accountTypeDebitCard => 'Thẻ ghi nợ';

  @override
  String get accountTypeEWallet => 'Ví điện tử';

  @override
  String get accountTypeFund => 'Quỹ chung';

  @override
  String get accountGroupDefaultCash => 'Tiền mặt';

  @override
  String get accountGroupDefaultBank => 'Ngân hàng';

  @override
  String get accountGroupDefaultDebitCard => 'Thẻ ghi nợ';

  @override
  String get accountGroupDefaultEWallet => 'Ví điện tử';

  @override
  String get accountGroupDefaultFund => 'Quỹ';

  @override
  String get moneyAccountsTotal => 'Tổng';

  @override
  String get accountSectionUngrouped => 'Chưa xếp nhóm';

  @override
  String accountSectionHidden(int count) {
    return 'Đã ẩn ($count)';
  }

  @override
  String get accountSectionExpanded => 'đã mở';

  @override
  String get accountSectionCollapsed => 'đã thu gọn';

  @override
  String get accountSectionEmpty => 'Nhóm này chưa có Tài khoản tiền.';

  @override
  String get accountTagNotInTotal => 'Không tính vào tổng';

  @override
  String accountDebitCardLine(String account) {
    return 'Thẻ ghi nợ · Trừ vào $account';
  }

  @override
  String get moneyAccountsActions => 'Thao tác khác';

  @override
  String get accountGroupCreate => 'Tạo nhóm';

  @override
  String get accountGroupRename => 'Đổi tên nhóm';

  @override
  String get accountGroupDelete => 'Xoá nhóm';

  @override
  String accountGroupActions(String group) {
    return 'Thao tác với nhóm $group';
  }

  @override
  String get accountGroupNameLabel => 'Tên nhóm';

  @override
  String get accountGroupNameEmpty => 'Nhập tên nhóm.';

  @override
  String accountGroupNameTooLong(int max) {
    return 'Tên nhóm dài tối đa $max ký tự.';
  }

  @override
  String accountGroupDeleteTitle(String group) {
    return 'Xoá nhóm $group?';
  }

  @override
  String get accountGroupDeleteBody =>
      'Nhóm không còn Tài khoản tiền nào nên xoá được.';

  @override
  String get moneyAccountsReorder => 'Sắp xếp';

  @override
  String get moneyAccountsReorderDone => 'Xong';

  @override
  String get reorderMoveUp => 'Lên';

  @override
  String get reorderMoveDown => 'Xuống';

  @override
  String reorderMoveUpLabel(String item) {
    return 'Đưa $item lên';
  }

  @override
  String reorderMoveDownLabel(String item) {
    return 'Đưa $item xuống';
  }

  @override
  String reorderDragHandle(String item) {
    return 'Kéo để đổi chỗ $item';
  }

  @override
  String get accountMoveToGroup => 'Chuyển tới nhóm…';

  @override
  String accountMoveToGroupTitle(String account) {
    return 'Chuyển $account tới nhóm';
  }

  @override
  String get accountUnhide => 'Bỏ ẩn';

  @override
  String accountUnhideLabel(String account) {
    return 'Bỏ ẩn $account';
  }

  @override
  String get accountFormEditTitle => 'Sửa Tài khoản tiền';

  @override
  String get accountFormTypeLabel => 'Loại';

  @override
  String get accountFormTypeFixed => 'Không đổi được loại sau khi tạo.';

  @override
  String get accountFormNameLabel => 'Tên';

  @override
  String get accountFormNameEmpty => 'Nhập tên Tài khoản tiền.';

  @override
  String accountFormNameTooLong(int max) {
    return 'Tên dài tối đa $max ký tự.';
  }

  @override
  String get accountFormCurrencyLabel => 'Tiền tệ';

  @override
  String get accountFormCurrencyMain => 'Tiền chính của Hộ.';

  @override
  String get accountFormCurrencyLinked => 'Theo tài khoản liên kết.';

  @override
  String get accountFormCurrencyFixed => 'Không đổi được tiền tệ sau khi tạo.';

  @override
  String get accountFormInitialBalanceLabel => 'Số dư ban đầu';

  @override
  String get accountFormInitialBalanceHelper =>
      'Để trống là 0. Được nhập số âm.';

  @override
  String get accountFormAmountInvalid => 'Số tiền chưa đúng.';

  @override
  String get accountFormAmountTooManyDigits =>
      'Quá nhiều chữ số sau dấu thập phân.';

  @override
  String get accountFormAmountTooLarge => 'Số tiền quá lớn.';

  @override
  String get accountFormGroupLabel => 'Nhóm';

  @override
  String accountFormNewGroup(String group) {
    return 'Nhóm mới: $group';
  }

  @override
  String get accountFormIncludeInTotal => 'Tính vào tổng';

  @override
  String get accountFormIncludeInTotalHelper =>
      'Tắt thì Số dư không cộng vào tổng. Giao dịch vẫn hiện.';

  @override
  String get accountFormTransferAsExpense => 'Chuyển khoản tính như Chi';

  @override
  String get accountFormTransferAsExpenseHelper =>
      'Tiền chuyển vào tài khoản này tính là Chi, như khi đóng bảo hiểm. Chuyển khoản ra không tính là Thu.';

  @override
  String get accountTransferAsExpenseConfirmTitle =>
      'Chuyển khoản tính như Chi';

  @override
  String get accountTransferAsExpenseConfirmBody =>
      'Áp cho cả Chuyển khoản cũ, báo cáo sẽ tính lại.';

  @override
  String get accountTransferAsExpenseConfirmAction => 'Áp dụng';

  @override
  String get accountFormHidden => 'Ẩn';

  @override
  String get accountFormHiddenHelper =>
      'Không có trong bộ chọn khi ghi mới. Giao dịch cũ và Số dư giữ nguyên.';

  @override
  String get accountFormLinkedLabel => 'Tài khoản liên kết';

  @override
  String get accountFormLinkedHelper =>
      'Chi bằng thẻ sẽ trừ vào tài khoản này.';

  @override
  String get accountFormLinkedEmpty => 'Chọn tài khoản liên kết.';

  @override
  String get accountFormNoBankAccount =>
      'Hộ chưa có tài khoản ngân hàng. Hãy tạo một tài khoản ngân hàng trước, rồi gắn thẻ ghi nợ vào đó.';

  @override
  String get discardChangesTitle => 'Bỏ thay đổi?';

  @override
  String get discardChangesBody => 'Những gì bạn vừa nhập sẽ không được lưu.';

  @override
  String get discardChangesDiscard => 'Bỏ';

  @override
  String get discardChangesKeepEditing => 'Tiếp tục sửa';

  @override
  String get accountTypeChoiceFund => 'Quỹ';

  @override
  String get fundCreate => 'Tạo Quỹ';

  @override
  String get fundFormEditTitle => 'Sửa Quỹ';

  @override
  String get fundFormScopeLabel => 'Phạm vi';

  @override
  String get fundFormScopeShared => 'Chung';

  @override
  String get fundFormScopeHelper =>
      'Mọi Thành viên thấy Quỹ chung, Số dư và Giao dịch của nó.';

  @override
  String get fundFormArchive => 'Lưu trữ';

  @override
  String get fundFormArchiveHelper =>
      'Không ghi được Giao dịch mới vào, ra hay trong Quỹ này. Giao dịch cũ và Số dư giữ nguyên.';

  @override
  String fundsArchivedSection(int count) {
    return 'Đã lưu trữ ($count)';
  }

  @override
  String get fundUnarchive => 'Bỏ lưu trữ';

  @override
  String fundUnarchiveLabel(String fund) {
    return 'Bỏ lưu trữ $fund';
  }

  @override
  String get fundsAllArchived => 'Mọi Quỹ đều đã lưu trữ.';

  @override
  String get emptyFundsOwnerBody =>
      'Tạo Quỹ chung như \"Quỹ chi tiêu nhà\" để cả nhà thấy Số dư của từng quỹ và ghi chi thẳng từ quỹ.';

  @override
  String get emptyFundsOthersBody => 'Chủ hộ chưa tạo Quỹ chung.';

  @override
  String get navHouseholdSettings => 'Cài đặt Hộ';

  @override
  String get emptyHouseholdSettingsTitle => 'Cài đặt Hộ';

  @override
  String get emptyHouseholdSettingsBody =>
      'Các cài đặt chung của Hộ sẽ hiện ở đây.';

  @override
  String get householdSettingsSubcategories => 'Danh mục con';

  @override
  String get householdSettingsSubcategoriesHelper =>
      'Khi tắt, lúc ghi Giao dịch chỉ chọn được Danh mục cha. Giao dịch cũ giữ nguyên Danh mục con.';

  @override
  String get householdSettingsPeriodStart => 'Ngày bắt đầu Kỳ';

  @override
  String get householdSettingsWeekStart => 'Ngày đầu tuần';

  @override
  String get householdSettingsPeriodStartTitle => 'Chọn ngày bắt đầu Kỳ';

  @override
  String get householdSettingsWeekStartTitle => 'Chọn ngày đầu tuần';

  @override
  String get householdSettingsPeriodConfirmTitle => 'Đổi ngày bắt đầu Kỳ?';

  @override
  String householdSettingsPeriodConfirmBody(int day) {
    return 'Mỗi Kỳ sẽ bắt đầu từ ngày $day. Các báo cáo sẽ tính lại, cả Kỳ hiện tại. Không Giao dịch nào bị sửa. Có thể đổi lại bất cứ lúc nào.';
  }

  @override
  String get householdSettingsWeekConfirmTitle => 'Đổi ngày đầu tuần?';

  @override
  String householdSettingsWeekConfirmBody(String weekday) {
    return 'Mỗi tuần sẽ bắt đầu từ $weekday. Các báo cáo sẽ tính lại. Không Giao dịch nào bị sửa. Có thể đổi lại bất cứ lúc nào.';
  }

  @override
  String get householdSettingsChange => 'Đổi';

  @override
  String get settingOn => 'Bật';

  @override
  String get settingOff => 'Tắt';

  @override
  String get categoryKindExpense => 'Chi';

  @override
  String get categoryKindIncome => 'Thu';

  @override
  String get categoriesSubcategoriesOff =>
      'Danh mục con đang tắt trong Cài đặt Hộ: khi ghi chỉ chọn được Danh mục cha.';

  @override
  String get categoryCreate => 'Tạo Danh mục';

  @override
  String get categoryAddChild => 'Thêm Danh mục con';

  @override
  String get emptyCategoriesExpenseTitle => 'Chưa có Danh mục Chi';

  @override
  String get emptyCategoriesIncomeTitle => 'Chưa có Danh mục Thu';

  @override
  String get emptyCategoriesExpenseOwnerBody =>
      'Tạo Danh mục để phân loại các khoản Chi.';

  @override
  String get emptyCategoriesIncomeOwnerBody =>
      'Tạo Danh mục để phân loại các khoản Thu.';

  @override
  String get emptyCategoriesOthersBody => 'Chủ hộ chưa tạo Danh mục nào.';

  @override
  String get categoriesAllHiddenExpense => 'Mọi Danh mục Chi đều đã ẩn.';

  @override
  String get categoriesAllHiddenIncome => 'Mọi Danh mục Thu đều đã ẩn.';

  @override
  String get categoryFormEditTitle => 'Sửa Danh mục';

  @override
  String get categoryFormNameEmpty => 'Nhập tên Danh mục.';

  @override
  String get categoryFormParentLabel => 'Danh mục cha';

  @override
  String get categoryFormNoParent => 'Không có (cấp cha)';

  @override
  String get categoryFormHasChildren =>
      'Danh mục này có Danh mục con nên luôn ở cấp cha.';

  @override
  String get categoryFormHiddenHelper =>
      'Không chọn được khi ghi Giao dịch mới. Giao dịch cũ giữ tên và vẫn tính trong báo cáo.';

  @override
  String categoryAddChildLabel(String category) {
    return 'Thêm Danh mục con vào $category';
  }

  @override
  String categoryUnhideLabel(String category) {
    return 'Bỏ ẩn $category';
  }

  @override
  String get amountInputLabel => 'Số tiền';

  @override
  String get amountToneIncome => 'Thu';

  @override
  String get amountToneExpense => 'Chi';

  @override
  String get amountToneTransfer => 'Chuyển khoản';

  @override
  String amountSpokenIncome(String amount) {
    return 'Thu $amount';
  }

  @override
  String amountSpokenIncomeReversal(String amount) {
    return 'Giảm thu $amount';
  }

  @override
  String amountSpokenExpense(String amount) {
    return 'Chi $amount';
  }

  @override
  String amountSpokenRefund(String amount) {
    return 'Hoàn tiền $amount';
  }

  @override
  String amountSpokenTransfer(String amount) {
    return 'Chuyển khoản $amount';
  }

  @override
  String amountSpokenNegative(String amount) {
    return 'âm $amount';
  }

  @override
  String moneySpokenVnd(String number) {
    return '$number đồng';
  }

  @override
  String moneySpokenUsd(String number) {
    return '$number đô la Mỹ';
  }

  @override
  String moneySpokenEur(String number) {
    return '$number euro';
  }

  @override
  String moneySpokenOther(String number, String currency) {
    return '$number $currency';
  }

  @override
  String get amountResultRounded => '(đã làm tròn)';

  @override
  String amountResultSpoken(String amount) {
    return 'bằng $amount';
  }

  @override
  String get amountRoundedSpoken => 'đã làm tròn';

  @override
  String get amountErrorEmpty => 'Nhập số tiền';

  @override
  String amountErrorIncomplete(String operator) {
    return 'Chưa xong — bỏ dấu $operator ở cuối hoặc gõ tiếp';
  }

  @override
  String amountErrorStartsWith(String operator) {
    return 'Không thể bắt đầu bằng $operator';
  }

  @override
  String get amountErrorDivideByZero => 'Không chia được cho 0';

  @override
  String get amountErrorZero => 'Số tiền phải khác 0';

  @override
  String get amountErrorTooLarge => 'Số tiền quá lớn';

  @override
  String amountErrorTooManyDecimals(String currency, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$currency chỉ có $count chữ số sau dấu phẩy',
      zero: '$currency không có phần thập phân',
    );
    return '$_temp0';
  }

  @override
  String get amountErrorInvalid => 'Số tiền chưa đúng';

  @override
  String get amountClearAll => 'Xoá hết';

  @override
  String get keypadLabel => 'Bàn phím số';

  @override
  String get keypadPlus => 'cộng';

  @override
  String get keypadMinus => 'trừ';

  @override
  String get keypadTimes => 'nhân';

  @override
  String get keypadDivide => 'chia';

  @override
  String get keypadTripleZero => 'ba số không';

  @override
  String get keypadDelete => 'xoá';

  @override
  String get keypadDecimal => 'dấu phẩy';

  @override
  String get keypadDeleteLongPressHint => 'xoá hết';

  @override
  String get recordFormTitle => 'Giao dịch mới';

  @override
  String get recordCategoryLabel => 'Danh mục';

  @override
  String get recordAccountLabel => 'Tài khoản tiền';

  @override
  String get recordDateLabel => 'Ngày giờ';

  @override
  String get recordNoteLabel => 'Ghi chú';

  @override
  String recordNoteSuggestionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gợi ý',
    );
    return '$_temp0';
  }

  @override
  String get recordPickCategory => 'Chọn Danh mục';

  @override
  String get recordPickAccount => 'Chọn Tài khoản tiền';

  @override
  String recordFieldSemantics(String label, String value) {
    return '$label, $value';
  }

  @override
  String get recordKeypadDone => 'Xong';

  @override
  String get recordCategorySearch => 'Tìm Danh mục';

  @override
  String get recordCategorySearchEmpty => 'Không có Danh mục nào khớp.';

  @override
  String get recordHideKeypad => 'Ẩn bàn phím số';

  @override
  String recordSaveAmount(String amount) {
    return 'Lưu · $amount';
  }

  @override
  String recordSaveSpoken(String amount) {
    return 'Lưu $amount';
  }

  @override
  String recordSaved(String kind, String amount) {
    return 'Đã lưu $kind $amount';
  }

  @override
  String recordSavedSpoken(String amount) {
    return 'Đã lưu $amount';
  }

  @override
  String get recordSavedOffline =>
      'Đã lưu trên máy này. Sẽ đồng bộ khi có mạng.';

  @override
  String recordSavedOfflineSpoken(String amount) {
    return 'Đã lưu $amount trên máy này, chờ đồng bộ';
  }

  @override
  String get recordDiscardTitle => 'Bỏ Giao dịch này?';

  @override
  String get recordDraftRestored => 'Đã khôi phục bản nháp chưa lưu';

  @override
  String recordDateToday(String time) {
    return 'Hôm nay, $time';
  }

  @override
  String recordDateYesterday(String time) {
    return 'Hôm qua, $time';
  }

  @override
  String recordDateTomorrow(String time) {
    return 'Ngày mai, $time';
  }

  @override
  String recordDateOther(String day, String time) {
    return '$day, $time';
  }

  @override
  String get recordPreviousDay => 'Lùi một ngày';

  @override
  String get recordNextDay => 'Tiến một ngày';

  @override
  String get recordTags => 'Tag';

  @override
  String recordTagsCount(int count) {
    return 'Tag · $count';
  }

  @override
  String get recordTagInputLabel => 'Tag mới';

  @override
  String get recordTagAdd => 'Thêm';

  @override
  String get recordTagsDone => 'Xong';

  @override
  String get recordTagsUsed => 'Tag đã dùng';

  @override
  String recordTagRemove(String tag) {
    return 'Xoá Tag $tag';
  }

  @override
  String recordCategoryOnly(String category) {
    return 'Chỉ $category';
  }

  @override
  String recordCategoryBack(String category) {
    return 'Quay lại, $category';
  }

  @override
  String get recordNoCategoriesExpense => 'Không có Danh mục Chi đang dùng';

  @override
  String get recordNoCategoriesIncome => 'Không có Danh mục Thu đang dùng';

  @override
  String get recordNoCategoriesOwnerBody =>
      'Tạo Danh mục hoặc bật lại Danh mục đã ẩn để ghi.';

  @override
  String get recordNoCategoriesOthersBody => 'Nhờ Chủ hộ bật lại Danh mục.';

  @override
  String get recordOpenCategories => 'Mở Danh mục';

  @override
  String get recordNoAccountsOthersBody =>
      'Chủ hộ chưa tạo Tài khoản tiền nào. Nhờ Chủ hộ tạo để bắt đầu ghi.';

  @override
  String get homeQuickRecordHeading => 'Ghi nhanh';

  @override
  String get quickRecordExpense => 'Ghi khoản chi';

  @override
  String get quickRecordIncome => 'Thu';

  @override
  String get quickEntryExpenseShort => 'Chi';

  @override
  String get quickEntryTransferShort => 'Chuyển';

  @override
  String get quickRecordExpenseSemantics => 'Ghi khoản chi';

  @override
  String get quickRecordIncomeSemantics => 'Ghi khoản thu';

  @override
  String get quickRecordTransferSemantics => 'Ghi Chuyển khoản';

  @override
  String get sidebarRecordTransaction => 'Ghi giao dịch';

  @override
  String get bookNewTransaction => 'Giao dịch mới';

  @override
  String get recordKindTransfer => 'Chuyển khoản';

  @override
  String get recordFromLabel => 'Nguồn';

  @override
  String get recordToLabel => 'Đích';

  @override
  String get recordPickFrom => 'Chọn Nguồn';

  @override
  String get recordPickTo => 'Chọn Đích';

  @override
  String get recordSwap => 'Đổi chiều Nguồn và Đích';

  @override
  String get recordSwapKeepsZone =>
      'Khi sửa, phía Quỹ riêng giữ nguyên nên không đổi chiều được';

  @override
  String get recordSwapMemberFund =>
      'Đích là Quỹ riêng của Thành viên khác nên không đổi chiều được';

  @override
  String get recordToMemberFundLocked =>
      'Đích là Quỹ riêng của Thành viên khác, không đổi được khi sửa';

  @override
  String get recordMemberFundsSection => 'Quỹ riêng của Thành viên khác';

  @override
  String get recordMemberFundSubtitle => 'Ẩn tên Quỹ và Số dư';

  @override
  String recordMemberFundSpoken(String name) {
    return 'Quỹ riêng của $name, tiền vào Quỹ nhận mặc định của $name';
  }

  @override
  String get recordToIsFrom => 'Đang là Nguồn';

  @override
  String get recordToNeedsAnother => 'Chuyển khoản cần một Tài khoản tiền khác';

  @override
  String get recordFeeLabel => 'Phí';

  @override
  String get recordFeeNone => 'Không có phí';

  @override
  String recordFeeSummary(String amount, String category) {
    return 'Phí $amount · $category';
  }

  @override
  String recordFeeSummaryAmount(String amount) {
    return 'Phí $amount';
  }

  @override
  String get recordFeeAmountLabel => 'Số tiền phí';

  @override
  String get recordFeeCategoryLabel => 'Danh mục phí';

  @override
  String get recordPickFeeCategory => 'Chọn Danh mục phí';

  @override
  String recordFeeCaption(String account) {
    return 'Ghi là khoản Chi của $account';
  }

  @override
  String get recordFeeCaptionNoSource => 'Ghi là khoản Chi của Nguồn';

  @override
  String get recordFeeNegative => 'Phí không được âm';

  @override
  String get recordTransferAmountPositive =>
      'Số tiền Chuyển khoản phải lớn hơn 0';

  @override
  String get recordTransferSameCurrency => 'Nguồn và Đích cần cùng tiền tệ';

  @override
  String get recordTransferZonePair =>
      'Để chuyển vào Quỹ riêng, chọn Quỹ riêng của bạn cho cả Nguồn và Đích';

  @override
  String get homeRecentHeading => 'Giao dịch gần đây';

  @override
  String get homeSeeMoneyAccounts => 'Xem Tài khoản tiền';

  @override
  String get homeRecentSeeAll => 'Xem tất cả trong Sổ';

  @override
  String get homeRecentEmpty => 'Chưa có Giao dịch nào.';

  @override
  String bookWeekday(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      '1': 'Thứ Hai',
      '2': 'Thứ Ba',
      '3': 'Thứ Tư',
      '4': 'Thứ Năm',
      '5': 'Thứ Sáu',
      '6': 'Thứ Bảy',
      '7': 'Chủ Nhật',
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
    return '$day · Hôm nay';
  }

  @override
  String bookDayTotalsSpoken(String income, String expense) {
    return 'Thu $income, Chi $expense';
  }

  @override
  String get bookDayTodayLabel => 'Hôm nay';

  @override
  String bookDaySpokenToday(String day) {
    return '$day, hôm nay';
  }

  @override
  String bookDayRecordAction(String date) {
    return 'Ghi giao dịch ngày $date';
  }

  @override
  String get bookTransferTag => 'Chuyển khoản nội bộ';

  @override
  String get bookTransferAsExpenseTag => 'Tính như Chi';

  @override
  String get bookTransferAsExpenseSpoken => 'tính như chi';

  @override
  String get bookRefundTag => 'Hoàn';

  @override
  String get bookIncomeReversalTag => 'Giảm thu';

  @override
  String get bookAdjustmentTag => 'Điều chỉnh';

  @override
  String get bookPendingSync => 'Chờ đồng bộ';

  @override
  String bookRowFee(String amount) {
    return 'Phí $amount';
  }

  @override
  String bookTransferSides(String from, String to) {
    return '$from → $to';
  }

  @override
  String bookTransferSidesSpoken(String from, String to) {
    return '$from sang $to';
  }

  @override
  String bookFeeSpoken(String amount) {
    return 'phí $amount';
  }

  @override
  String get bookRefundSpoken => 'hoàn tiền';

  @override
  String get bookIncomeReversalSpoken => 'giảm thu';

  @override
  String get bookAdjustmentSpoken => 'điều chỉnh';

  @override
  String get bookPendingSpoken => 'chờ đồng bộ';

  @override
  String get bookFormerMember => 'Thành viên cũ';

  @override
  String get bookOthersPrivateFund => 'Quỹ riêng của Thành viên khác';

  @override
  String bookPrivateFundOf(String name) {
    return 'Quỹ riêng của $name';
  }

  @override
  String bookPrivateFundOfSpoken(String name) {
    return 'Quỹ riêng của $name, ẩn tên Quỹ và số dư';
  }

  @override
  String get bookMissingAccount => 'Tài khoản tiền không còn';

  @override
  String get bookMissingCategory => 'Danh mục không còn';

  @override
  String get bookLoading => 'Đang tải Sổ';

  @override
  String get bookEmptyPeriodTitle => 'Kỳ này chưa có Giao dịch';

  @override
  String get bookEmptyPeriodBody =>
      'Giao dịch của Kỳ hiện ra ở đây, xếp theo ngày.';

  @override
  String get bookRecordTransaction => 'Ghi Giao dịch';

  @override
  String get bookKindExpense => 'Chi';

  @override
  String get bookKindIncome => 'Thu';

  @override
  String bookTableCaption(String range) {
    return 'Giao dịch · $range · mới nhất trước';
  }

  @override
  String get bookColumnDate => 'Ngày';

  @override
  String get bookColumnAmount => 'Số tiền';

  @override
  String get bookNoCategory => 'Không có Danh mục';

  @override
  String get transactionDetailTitle => 'Chi tiết Giao dịch';

  @override
  String get transactionDetailInfoTitle => 'Thông tin';

  @override
  String get transactionDetailKind => 'Loại';

  @override
  String get transactionDetailCreatedBy => 'Người tạo';

  @override
  String transactionDetailBy(String name, String moment) {
    return '$name · $moment';
  }

  @override
  String get transactionDetailNoNote => 'Không có ghi chú';

  @override
  String get transactionDetailNoTags => 'Không có Tag';

  @override
  String transactionDetailFee(String amount, String category) {
    return '$amount · $category';
  }

  @override
  String get transactionDetailEdit => 'Sửa Giao dịch';

  @override
  String get transactionDetailCopy => 'Sao chép Giao dịch';

  @override
  String get transactionCopyKeepDate => 'Giữ ngày gốc';

  @override
  String get transactionCopyToday => 'Lấy hôm nay';

  @override
  String get recordCopyTitle => 'Sao chép Giao dịch';

  @override
  String get transactionDetailDelete => 'Xoá Giao dịch';

  @override
  String transactionDetailPrivateFundReason(String name) {
    return 'Giao dịch có Quỹ riêng của $name — chỉ $name hoặc người tạo sửa được';
  }

  @override
  String get transactionDetailPinPending =>
      'Giao dịch vào Quỹ riêng của bạn, đang chờ xếp vào Quỹ nhận mặc định — sửa được khi đã xếp xong';

  @override
  String get transactionDetailRepin => 'Đổi Quỹ riêng';

  @override
  String get transactionDetailGone => 'Giao dịch này không còn trong Sổ';

  @override
  String get transactionDetailGoneBody =>
      'Giao dịch đã bị xoá trên máy này hoặc máy khác, hoặc không có trong Hộ này.';

  @override
  String get recordEditTitle => 'Sửa Giao dịch';

  @override
  String get recordEditKindLocked => 'Không đổi được loại khi sửa.';

  @override
  String get recordEditDiscardTitle => 'Bỏ thay đổi?';

  @override
  String get transactionDeleted => 'Giao dịch này đã bị xoá';

  @override
  String transactionDeletedBody(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Khôi phục được trong Thùng rác, còn $days ngày.',
    );
    return '$_temp0';
  }

  @override
  String get transactionOpenTrash => 'Mở Thùng rác';

  @override
  String get transactionDeleteTitle => 'Xoá Giao dịch này?';

  @override
  String get transactionDeleteBody =>
      'Giao dịch sẽ vào Thùng rác và khôi phục được trong 30 ngày.';

  @override
  String get transactionDeleteBodyWithFee =>
      'Giao dịch sẽ vào Thùng rác và khôi phục được trong 30 ngày. Phí đi kèm cũng bị xoá.';

  @override
  String get transactionDeletedSnackbar => 'Đã chuyển Giao dịch vào Thùng rác.';

  @override
  String get navTrash => 'Thùng rác';

  @override
  String get trashIntro =>
      'Giao dịch đã xoá nằm ở đây 30 ngày; trong thời gian đó khôi phục được.';

  @override
  String trashDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Còn $days ngày để khôi phục',
    );
    return '$_temp0';
  }

  @override
  String trashRowSpoken(String transaction, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$transaction, còn $days ngày để khôi phục',
    );
    return '$_temp0';
  }

  @override
  String get trashRestore => 'Khôi phục';

  @override
  String trashRestoreSpoken(String transaction) {
    return 'Khôi phục $transaction';
  }

  @override
  String get trashRestored => 'Đã khôi phục Giao dịch.';

  @override
  String get trashEmptyTitle => 'Thùng rác trống';

  @override
  String get trashEmptyBody =>
      'Giao dịch đã xoá nằm ở đây 30 ngày để bạn khôi phục khi lỡ tay.';

  @override
  String get editHistoryTitle => 'Lịch sử sửa';

  @override
  String get editHistoryUpdate => 'Sửa';

  @override
  String get editHistoryDelete => 'Xoá';

  @override
  String get editHistoryRestore => 'Khôi phục';

  @override
  String get editHistoryRejected => 'Bản sửa không được giữ';

  @override
  String get editHistoryMove => 'Đổi nơi ghi';

  @override
  String get editHistoryCreate => 'Tạo';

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
    return 'Phí: $heading';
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
  String get editHistoryEmptyValue => 'Trống';

  @override
  String get editHistoryAmount => 'Số tiền';

  @override
  String get editHistoryToAmount => 'Số tiền nhận';

  @override
  String get editHistoryNotKept => 'Không được giữ';

  @override
  String get syncLostEdit => 'Bản sửa của bạn không được giữ — xem Lịch sử sửa';

  @override
  String get syncReasonLostPermissionTitle =>
      'Bạn không còn quyền ghi ở Hộ này';

  @override
  String get syncReasonLostPermissionHint =>
      'Hỏi Chủ hộ cấp lại quyền rồi ghi lại.';

  @override
  String get syncReasonOldSchemaTitle => 'Bản app này đã cũ';

  @override
  String get syncReasonOldSchemaHint => 'Cập nhật app rồi ghi lại.';

  @override
  String get syncReasonDeletedTitle => 'Giao dịch đã bị xoá trên máy khác';

  @override
  String get syncReasonDeletedHint =>
      'Khôi phục trong Thùng rác nếu cần rồi sửa lại.';

  @override
  String get syncReasonClockSkewTitle => 'Kiểm tra giờ trên máy';

  @override
  String get syncReasonClockSkewHint =>
      'Giờ trên máy này nhanh hơn giờ thật quá 5 phút. Chỉnh lại giờ; thay đổi vẫn nằm trên máy và tự gửi lại.';

  @override
  String get syncReasonOlderEditTitle => 'Bản sửa của bạn không được giữ';

  @override
  String get syncReasonOlderEditHint =>
      'Có bản sửa mới hơn. Bản của bạn nằm trong Lịch sử sửa.';

  @override
  String get syncReasonUnknownTitle => 'Máy chủ không nhận thay đổi này';

  @override
  String get syncReasonUnknownHint => 'Sao chép nội dung rồi ghi lại nếu cần.';

  @override
  String get syncReasonPendingTitle => 'Đang tìm lý do';

  @override
  String get syncReasonPendingHint => 'App sẽ kiểm tra khi có mạng.';

  @override
  String syncReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count thay đổi cần xem lại',
    );
    return '$_temp0';
  }

  @override
  String get syncReviewTitle => 'Thay đổi cần xem lại';

  @override
  String get syncReviewOverwrittenHeading => 'Bản sửa không được giữ';

  @override
  String get syncReviewRejectedHeading => 'Không đồng bộ được';

  @override
  String syncReviewEditedAt(String moment) {
    return 'Sửa lúc $moment';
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
      other: 'và $count thay đổi khác',
    );
    return '$_temp0';
  }

  @override
  String get syncReviewCopy => 'Sao chép';

  @override
  String get syncReviewCopied => 'Đã sao chép';

  @override
  String get syncReviewOpenHistory => 'Xem Lịch sử sửa';

  @override
  String get syncReviewDrop => 'Bỏ';

  @override
  String get syncReviewDropTitle => 'Bỏ thay đổi này?';

  @override
  String get syncReviewDropBody =>
      'Thay đổi này chỉ nằm trên máy này. Bỏ rồi thì không lấy lại được.';

  @override
  String get syncReviewEmptyTitle => 'Không có gì cần xem lại';

  @override
  String get syncReviewEmptyBody =>
      'Thay đổi không đồng bộ được và bản sửa không được giữ sẽ hiện ở đây.';

  @override
  String get syncReviewOpen => 'Xem thay đổi cần xem lại';

  @override
  String syncIssueRefusedOne(String reason) {
    return '1 thay đổi bị từ chối: $reason';
  }

  @override
  String signOutRejectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count thay đổi không đồng bộ được trên máy này sẽ bị bỏ khi đăng xuất.',
    );
    return '$_temp0';
  }

  @override
  String householdExitRejectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count thay đổi không đồng bộ được sẽ bị bỏ.',
    );
    return '$_temp0';
  }

  @override
  String get accountDetailViewDay => 'Ngày';

  @override
  String get accountDetailViewMonth => 'Tháng';

  @override
  String get accountDetailViewYear => 'Năm';

  @override
  String get accountDetailViewSwitcher => 'Xem theo';

  @override
  String get accountDetailCurrentBalance => 'Số dư hiện tại';

  @override
  String get accountDetailInflow => 'Tiền vào';

  @override
  String get accountDetailOutflow => 'Tiền ra';

  @override
  String get accountDetailClosingBalance => 'Số dư cuối kỳ';

  @override
  String accountDetailDayClosing(String amount) {
    return 'Số dư cuối ngày: $amount';
  }

  @override
  String accountDetailRowClosing(String amount) {
    return 'Số dư cuối: $amount';
  }

  @override
  String accountDetailRowSpoken(
    String label,
    String inflow,
    String outflow,
    String closing,
  ) {
    return '$label. Tiền vào $inflow, Tiền ra $outflow, Số dư cuối $closing';
  }

  @override
  String accountDetailRowSpokenNoBalance(
    String label,
    String inflow,
    String outflow,
  ) {
    return '$label. Tiền vào $inflow, Tiền ra $outflow';
  }

  @override
  String accountDetailMonthLabel(String month, String year) {
    return 'Tháng $month/$year';
  }

  @override
  String accountDetailYearLabel(String year) {
    return 'Năm $year';
  }

  @override
  String get accountDetailPreviousPeriod => 'Kỳ trước';

  @override
  String get accountDetailNextPeriod => 'Kỳ sau';

  @override
  String get accountDetailPreviousYear => 'Năm trước';

  @override
  String get accountDetailNextYear => 'Năm sau';

  @override
  String get accountDetailEmptyRange => 'Không có Giao dịch trong khoảng này';

  @override
  String get accountDetailGoneTitle => 'Tài khoản tiền này không còn';

  @override
  String get accountDetailGoneBody => 'Có thể nó đã bị xoá.';

  @override
  String get accountDetailEdit => 'Sửa';

  @override
  String get accountTagHidden => 'Đã ẩn';

  @override
  String get balanceAdjustmentTitle => 'Điều chỉnh số dư';

  @override
  String balanceAdjustmentCurrent(String amount) {
    return 'Số dư hiện tại: $amount';
  }

  @override
  String get balanceAdjustmentActualLabel => 'Số dư thực tế';

  @override
  String balanceAdjustmentDifference(String amount) {
    return 'Chênh lệch: $amount';
  }

  @override
  String balanceAdjustmentDifferenceUpSpoken(String amount) {
    return 'Chênh lệch: tăng $amount';
  }

  @override
  String balanceAdjustmentDifferenceDownSpoken(String amount) {
    return 'Chênh lệch: giảm $amount';
  }

  @override
  String get balanceAdjustmentMatches => 'Số dư đã khớp, không cần điều chỉnh.';

  @override
  String get balanceAdjustmentCategoryName => 'Điều chỉnh số dư';

  @override
  String get navTemplates => 'Mẫu giao dịch';

  @override
  String get templatesEmptyTitle => 'Chưa có Mẫu nào';

  @override
  String get templatesEmptyBody =>
      'Mẫu giúp ghi nhanh khoản hay lặp, như đi chợ.';

  @override
  String get templateCreate => 'Tạo Mẫu';

  @override
  String get templateFormNewTitle => 'Mẫu mới';

  @override
  String get templateFormEditTitle => 'Sửa Mẫu';

  @override
  String get templateFormNameLabel => 'Tên Mẫu';

  @override
  String get templateFormNameEmpty => 'Nhập tên Mẫu';

  @override
  String get templateFormAmountLabel => 'Số tiền (không bắt buộc)';

  @override
  String get templateDelete => 'Xoá Mẫu';

  @override
  String get templateDeleteTitle => 'Xoá Mẫu này?';

  @override
  String get templateDeleteBody =>
      'Giao dịch đã ghi từ Mẫu này vẫn giữ nguyên.';

  @override
  String get templateNotFoundTitle => 'Mẫu này không còn';

  @override
  String get templateNotFoundBody => 'Có thể ai đó trong Hộ đã xoá Mẫu này.';

  @override
  String get templatesEdit => 'Sửa';

  @override
  String get templatesPrevious => 'Mẫu trước';

  @override
  String get templatesNext => 'Mẫu sau';

  @override
  String recordFromTemplateTitle(String name) {
    return 'Mẫu: $name';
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
  String get accountDelete => 'Xoá Tài khoản tiền';

  @override
  String accountDeleteTitle(String account) {
    return 'Xoá $account?';
  }

  @override
  String accountDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Giao dịch có Tài khoản tiền này. Thu/Chi của nó sẽ ẩn khỏi sổ và báo cáo tới khi khôi phục; khôi phục được bất cứ lúc nào ở Tài khoản tiền đã xoá.',
      zero: 'Tài khoản tiền này chưa có Giao dịch nào. Thu/Chi của nó sẽ ẩn khỏi sổ và báo cáo tới khi khôi phục; khôi phục được bất cứ lúc nào ở Tài khoản tiền đã xoá.',
    );
    return '$_temp0';
  }

  @override
  String get accountDeleteTransfersIntro =>
      'Chuyển khoản với các Tài khoản tiền sau vẫn hiện và vẫn tính vào Số dư của chúng:';

  @override
  String accountDeleteLinkedCards(String cards) {
    return 'Thẻ ghi nợ liên kết cũng bị xoá: $cards';
  }

  @override
  String accountDeleteDebitCardNote(String bank) {
    return 'Chi bằng thẻ này sẽ không còn trừ vào $bank tới khi khôi phục.';
  }

  @override
  String accountDeleted(String account) {
    return 'Đã xoá $account.';
  }

  @override
  String accountRestored(String account) {
    return 'Đã khôi phục $account.';
  }

  @override
  String deletedAccountsEntry(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tài khoản tiền đã xoá ($count)',
    );
    return '$_temp0';
  }

  @override
  String get deletedAccountsTitle => 'Tài khoản tiền đã xoá';

  @override
  String get deletedAccountsIntro =>
      'Khôi phục để Tài khoản tiền và Thu/Chi của nó trở lại sổ và báo cáo. Chuyển khoản với Tài khoản tiền còn dùng vẫn hiện ở phía còn dùng.';

  @override
  String get deletedAccountsEmptyTitle => 'Không có Tài khoản tiền nào đã xoá';

  @override
  String get deletedAccountsEmptyBody =>
      'Tài khoản tiền bạn xoá sẽ nằm ở đây để khôi phục.';

  @override
  String deletedAccountsDeletedOn(String date) {
    return 'Đã xoá $date';
  }

  @override
  String deletedAccountsRestoreFirst(String bank) {
    return 'Khôi phục $bank trước';
  }

  @override
  String deletedAccountsRestoreLabel(String account) {
    return 'Khôi phục $account';
  }

  @override
  String get bookViewSwitcherLabel => 'Cách xem Sổ';

  @override
  String get bookViewDay => 'Ngày';

  @override
  String get bookViewCalendar => 'Lịch';

  @override
  String get bookViewWeek => 'Tuần';

  @override
  String get bookViewMonth => 'Tháng';

  @override
  String get bookViewSummary => 'Tổng kết';

  @override
  String get bookRangeSheetTitle => 'Khoảng báo cáo';

  @override
  String get bookRangeWeek => 'Tuần';

  @override
  String get bookRangePeriod => 'Tháng (Kỳ)';

  @override
  String get bookRangeYear => 'Năm';

  @override
  String get bookRangeCustom => 'Tuỳ chọn';

  @override
  String bookRangeCaptionPeriod(int day) {
    return 'Kỳ bắt đầu ngày $day';
  }

  @override
  String bookRangeCaptionYear(String year) {
    return 'Năm $year';
  }

  @override
  String bookRangeButtonSpoken(String kind, String range) {
    return '$kind, $range. Đổi khoảng';
  }

  @override
  String bookRangePrevious(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'week': 'Tuần trước',
      'period': 'Kỳ trước',
      'year': 'Năm trước',
      'other': 'Khoảng trước',
    });
    return '$_temp0';
  }

  @override
  String bookRangeNext(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'week': 'Tuần sau',
      'period': 'Kỳ sau',
      'year': 'Năm sau',
      'other': 'Khoảng sau',
    });
    return '$_temp0';
  }

  @override
  String get bookRemaining => 'Còn lại';

  @override
  String get bookEmptyRangeTitle => 'Khoảng này chưa có Giao dịch';

  @override
  String get bookEmptyRangeBody =>
      'Giao dịch của khoảng này hiện ra ở đây, xếp theo ngày.';

  @override
  String bookWeekdayShort(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      '1': 'T2',
      '2': 'T3',
      '3': 'T4',
      '4': 'T5',
      '5': 'T6',
      '6': 'T7',
      '7': 'CN',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String bookCalendarDate(String day, String month) {
    return '$day tháng $month';
  }

  @override
  String bookCalendarDaySpoken(String day, String totals) {
    return '$day: $totals';
  }

  @override
  String bookCalendarDayEmptySpoken(String day) {
    return '$day, không có Giao dịch';
  }

  @override
  String bookCalendarTodaySpoken(String label) {
    return '$label, hôm nay';
  }

  @override
  String bookCalendarWeekHeading(String range) {
    return 'Tuần $range';
  }

  @override
  String bookCalendarOpenDay(String date) {
    return 'Mở ngày $date';
  }

  @override
  String bookRangeSpoken(String kind, String range) {
    return '$kind, $range';
  }

  @override
  String bookSpokenRangeSameMonth(String first, String last, String month) {
    return '$first đến $last tháng $month';
  }

  @override
  String bookSpokenRange(String first, String last) {
    return '$first đến $last';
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
      'week': 'Tuần',
      'other': 'Kỳ',
    });
    return '$_temp0 $range: Thu $income, Chi $expense, Còn lại $remaining';
  }

  @override
  String get bookPeriodRowOpen => 'Xem Giao dịch của khoảng này';

  @override
  String get bookSummaryAccountsHeading => 'Chi theo Tài khoản tiền';

  @override
  String get bookSummaryExpenseTotal => 'Tổng Chi';

  @override
  String get bookSummaryNoExpense => 'Không có khoản Chi trong khoảng này';

  @override
  String bookSummaryAccountSpoken(String account, String amount) {
    return '$account: Chi $amount';
  }

  @override
  String bookSummaryTotalSpoken(String amount) {
    return 'Tổng Chi: $amount';
  }

  @override
  String get bookSearchLabel => 'Tìm theo ghi chú';

  @override
  String get bookSearchClear => 'Xoá từ khoá';

  @override
  String get bookFilterFieldAccounts => 'Tài khoản tiền';

  @override
  String get bookFilterFieldCategories => 'Danh mục';

  @override
  String get bookFilterFieldCreators => 'Người tạo';

  @override
  String get bookFilterFieldTags => 'Tag';

  @override
  String get bookFilterFieldKinds => 'Loại';

  @override
  String get bookFilterFieldDays => 'Khoảng thời gian';

  @override
  String bookFilterChip(String field, String value) {
    return '$field: $value';
  }

  @override
  String get bookFilterAll => 'Tất cả';

  @override
  String get bookFilterEveryone => 'Mọi người';

  @override
  String get bookFilterWholePeriod => 'Cả Kỳ';

  @override
  String get bookFilterWholeRange => 'Cả khoảng';

  @override
  String bookFilterMore(String first, int count) {
    return '$first +$count';
  }

  @override
  String bookFilterAllOfType(String type) {
    return 'Mọi $type';
  }

  @override
  String get bookFilterByType => 'Theo loại';

  @override
  String get bookFilterByAccount => 'Từng Tài khoản tiền';

  @override
  String bookFilterClearField(String field) {
    return 'Xoá bộ lọc $field';
  }

  @override
  String get bookFilterDone => 'Xong';

  @override
  String get bookFilterNoTags => 'Chưa có Tag nào.';

  @override
  String get bookFilterPickDays => 'Chọn ngày…';

  @override
  String bookFilterMatchCount(int count) {
    return '$count Giao dịch khớp';
  }

  @override
  String get bookResultsTitle => 'Tổng của kết quả';

  @override
  String get bookNoMatchTitle => 'Không có Giao dịch khớp.';

  @override
  String get bookNoMatchBody => 'Thử bỏ bớt điều kiện hoặc đổi từ khoá.';

  @override
  String get bookFilterClearAll => 'Xoá bộ lọc';

  @override
  String get bookSearchOpen => 'Tìm Giao dịch';

  @override
  String get bookSearchClose => 'Đóng tìm';

  @override
  String get bookFilterButton => 'Bộ lọc';

  @override
  String bookFilterButtonActive(int count) {
    return 'Bộ lọc, đang lọc $count điều kiện';
  }

  @override
  String bookFilterButtonCount(int count) {
    return 'Bộ lọc ($count)';
  }

  @override
  String get bookFilterFieldFunds => 'Quỹ';

  @override
  String bookFilterRowLabel(String field, String value) {
    return '$field, $value';
  }

  @override
  String bookAccountCardTitle(String account, String range) {
    return '$account · $range';
  }

  @override
  String get bookAccountOpening => 'Số dư đầu';

  @override
  String get bookAccountTransferIn => 'Chuyển khoản vào';

  @override
  String get bookAccountTransferOut => 'Chuyển khoản ra';

  @override
  String get bookAccountClosing => 'Số dư cuối';

  @override
  String bookAccountCount(int count) {
    return '$count Giao dịch';
  }

  @override
  String bookAccountExpenseCount(int count, int fees) {
    return '$count Giao dịch + $fees phí chuyển khoản';
  }

  @override
  String bookAccountTransferCount(int count) {
    return '$count Chuyển khoản';
  }

  @override
  String get bookAccountFormula =>
      'Số dư cuối = Số dư đầu + Thu − Chi + Chuyển khoản vào − Chuyển khoản ra. Phí chuyển khoản tính vào Chi.';

  @override
  String bookAccountTileSpoken(String label, String amount, String detail) {
    return '$label: $amount, $detail';
  }

  @override
  String get bookAccountNoBalance => 'không có số dư riêng';

  @override
  String get reportsTabReport => 'Báo cáo';

  @override
  String get reportsTabTrend => 'Xu hướng';

  @override
  String get reportsTabBudget => 'Ngân sách';

  @override
  String reportsTabSelectedSpoken(String name, int index, int count) {
    return '$name, tab $index trên $count, đã chọn';
  }

  @override
  String get reportsBreakdownLabel => 'Báo cáo theo';

  @override
  String get reportsBreakdownCategory => 'Danh mục';

  @override
  String get reportsBreakdownAccount => 'Tài khoản tiền';

  @override
  String get reportsBreakdownFund => 'Quỹ';

  @override
  String get reportsBreakdownCreator => 'Người tạo';

  @override
  String get reportsOptions => 'Tuỳ chọn báo cáo';

  @override
  String get reportsOptionOn => 'đã bật';

  @override
  String get reportsOptionOff => 'đã tắt';

  @override
  String summaryStripKindSelected(String kind) {
    return '$kind, đã chọn';
  }

  @override
  String get budgetEditShort => 'Sửa';

  @override
  String get budgetEmptyAction => 'Đặt Ngân sách';

  @override
  String get reportsKindLabel => 'Chi hay Thu';

  @override
  String get reportsSummaryHeading => 'Tóm tắt';

  @override
  String get reportsChartHeading => 'Biểu đồ';

  @override
  String reportsDetailHeading(String tab) {
    return 'Chi tiết theo $tab';
  }

  @override
  String reportsChartTitle(String kind, String tab) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'income': 'Thu theo $tab',
      'other': 'Chi theo $tab',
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
      'income': 'Thu lớn nhất',
      'other': 'Chi lớn nhất',
    });
    return '$_temp0: $name $amount, $percent%';
  }

  @override
  String reportsPercent(int percent) {
    return '$percent%';
  }

  @override
  String get reportsShowTable => 'Xem dạng bảng';

  @override
  String get reportsShowChart => 'Xem dạng biểu đồ';

  @override
  String get reportsTableAmount => 'Số tiền';

  @override
  String get reportsTableShare => 'Tỷ lệ';

  @override
  String reportsSubcategoryCount(int count) {
    return '$count Danh mục con';
  }

  @override
  String reportsParentOnly(String category) {
    return 'Chỉ $category';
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
  String get reportsExpanded => 'đã mở';

  @override
  String get reportsCollapsed => 'đã gập';

  @override
  String get reportsEmptyTitle => 'Không có Giao dịch trong khoảng này';

  @override
  String get reportsEmptyBody =>
      'Chọn khoảng khác ở trên để xem báo cáo của khoảng đó.';

  @override
  String get reportsNoIncome => 'Không có khoản Thu trong khoảng này';

  @override
  String get reportsExcludeAdjustments =>
      'Loại Giao dịch điều chỉnh khỏi Thu/Chi';

  @override
  String get reportsAdjustmentsExcluded => 'Đã loại Giao dịch điều chỉnh';

  @override
  String get reportsFundDeposit => 'Nạp vào';

  @override
  String get reportsFundWithdrawal => 'Rút ra';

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
  String get reportsFundEmpty => 'Không có Giao dịch của Quỹ trong khoảng này';

  @override
  String get exportTitle => 'Xuất';

  @override
  String get exportFormatHeading => 'Định dạng';

  @override
  String get exportFormatXlsx => 'Excel (.xlsx)';

  @override
  String get exportFormatCsv => 'CSV';

  @override
  String get exportFormatJson => 'JSON';

  @override
  String get exportRangeHeading => 'Khoảng';

  @override
  String get exportRangeViewed => 'Kỳ đang xem';

  @override
  String get exportRangeAll => 'Toàn bộ dữ liệu';

  @override
  String get exportRangeCustom => 'Tuỳ chọn';

  @override
  String exportRunExcel(String range) {
    return 'Xuất Excel · $range';
  }

  @override
  String exportRunCsv(String range) {
    return 'Xuất CSV · $range';
  }

  @override
  String exportRunJson(String range) {
    return 'Xuất JSON · $range';
  }

  @override
  String get exportWorking => 'Đang tạo file…';

  @override
  String get exportFailed => 'Không tạo được file';

  @override
  String get exportRetry => 'Thử lại';

  @override
  String get exportToFile => 'Xuất ra file';

  @override
  String get exportPrivateFund => 'Quỹ riêng';

  @override
  String get exportYes => 'Có';

  @override
  String get exportSheetTransactions => 'Giao dịch';

  @override
  String get exportSheetAccounts => 'Tài khoản tiền';

  @override
  String get exportSheetCategories => 'Danh mục';

  @override
  String get exportSheetInfo => 'Thông tin';

  @override
  String get exportInfoFormatVersion => 'Phiên bản định dạng';

  @override
  String get exportInfoRange => 'Khoảng';

  @override
  String get exportInfoExportedAt => 'Thời điểm xuất';

  @override
  String get exportColumnDate => 'Ngày';

  @override
  String get exportColumnTime => 'Giờ';

  @override
  String get exportColumnKind => 'Loại';

  @override
  String get exportColumnAmount => 'Số tiền';

  @override
  String get exportColumnCurrency => 'Tiền tệ';

  @override
  String get exportColumnAccount => 'Tài khoản tiền';

  @override
  String get exportColumnToAccount => 'Tài khoản tiền đích';

  @override
  String get exportColumnFxRate => 'Tỷ giá';

  @override
  String get exportColumnToAmount => 'Số tiền đích';

  @override
  String get exportColumnFee => 'Phí';

  @override
  String get exportColumnCategory => 'Danh mục';

  @override
  String get exportColumnSubcategory => 'Danh mục con';

  @override
  String get exportColumnNote => 'Ghi chú';

  @override
  String get exportColumnTags => 'Tag';

  @override
  String get exportColumnAdjustment => 'Điều chỉnh số dư';

  @override
  String get exportColumnCreatedBy => 'Người ghi';

  @override
  String get exportColumnId => 'ID';

  @override
  String get exportColumnDeleted => 'Đã xoá';

  @override
  String get exportColumnName => 'Tên';

  @override
  String get exportColumnGroup => 'Nhóm';

  @override
  String get exportColumnInitialBalance => 'Số dư ban đầu';

  @override
  String get exportColumnIncludeInTotal => 'Tính vào tổng';

  @override
  String get exportColumnHidden => 'Ẩn';

  @override
  String get exportColumnParent => 'Danh mục cha';

  @override
  String get settingsDataHeading => 'Dữ liệu';

  @override
  String get settingsExportRow => 'Xuất Excel, CSV, JSON';

  @override
  String get bookMore => 'Thêm';

  @override
  String get failureRecentSignInRequired =>
      'Vì an toàn, hãy đăng nhập lại rồi thử lại.';

  @override
  String get deleteHouseholdAction => 'Xoá Hộ';

  @override
  String deleteHouseholdTitle(String household) {
    return 'Xoá Hộ $household?';
  }

  @override
  String deleteHouseholdMembersBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Hộ có $count Thành viên. Sau khi xoá, không ai còn xem hay ghi được sổ của Hộ này.',
    );
    return '$_temp0';
  }

  @override
  String deleteHouseholdTransactionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Giao dịch',
    );
    return '$_temp0';
  }

  @override
  String deleteHouseholdAccountCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tài khoản tiền',
    );
    return '$_temp0';
  }

  @override
  String deleteHouseholdDataBody(String transactions, String accounts) {
    return 'Sẽ bị xoá hẳn: $transactions, $accounts, cùng mọi Danh mục, Mẫu, lịch sử sửa và Quỹ riêng của mọi Thành viên.';
  }

  @override
  String get deleteHouseholdDataBodyUnknown =>
      'Sẽ bị xoá hẳn: mọi Giao dịch, Tài khoản tiền, Danh mục, Mẫu, lịch sử sửa và Quỹ riêng của mọi Thành viên.';

  @override
  String get deleteHouseholdKeepBody =>
      'Không khôi phục được. Bản sao lưu trên máy chủ còn giữ tối đa 14 ngày rồi cũng bị xoá. Muốn giữ dữ liệu thì hãy xuất ra file trước.';

  @override
  String get deleteHouseholdOnlyMemberBody =>
      'Bạn là Thành viên duy nhất, nên rời Hộ cũng là xoá Hộ.';

  @override
  String deleteHouseholdPendingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Còn $count thay đổi trong Hộ này chưa đồng bộ. Xoá Hộ bây giờ thì các thay đổi này sẽ bị bỏ.',
    );
    return '$_temp0';
  }

  @override
  String get deleteHouseholdContinue => 'Tiếp tục';

  @override
  String deleteHouseholdFinalTitle(String household) {
    return 'Xoá hẳn Hộ $household?';
  }

  @override
  String get deleteHouseholdFinalBody =>
      'Đây là bước cuối. Hộ và mọi dữ liệu của Hộ sẽ bị xoá ngay cho tất cả Thành viên.';

  @override
  String get deleteHouseholdReauthBody =>
      'Vì an toàn, hãy đăng nhập lại để xoá Hộ.';

  @override
  String get deleteHouseholdReauthAction => 'Đăng nhập lại và xoá';

  @override
  String get deleteHouseholdDiscardAndDelete => 'Bỏ thay đổi và xoá Hộ';

  @override
  String get deleteHouseholdWrongPassword => 'Mật khẩu không đúng';

  @override
  String get deleteHouseholdNetworkRequired => 'Cần mạng để xoá Hộ.';

  @override
  String householdDeletedTitle(String household) {
    return 'Hộ $household đã bị xoá';
  }

  @override
  String get householdDeletedTitleUnnamed => 'Hộ này đã bị xoá';

  @override
  String get householdDeletedBody =>
      'Chủ hộ đã xoá Hộ cùng mọi dữ liệu trên máy chủ. Dữ liệu của Hộ trên máy này sẽ được dọn.';

  @override
  String get settingsAboutHeading => 'Giới thiệu & pháp lý';

  @override
  String get settingsAboutPrivacyPolicy => 'Chính sách bảo mật';

  @override
  String get settingsAboutWithdrawConsent => 'Rút lại đồng ý';

  @override
  String get withdrawConsentTitle => 'Rút lại đồng ý';

  @override
  String get withdrawConsentBody =>
      'Tắt một mục để ngừng gửi dữ liệu đó từ bây giờ. Mỗi lần đổi được lưu thành một bản ghi đồng ý mới.';

  @override
  String get withdrawConsentCoreTitle => 'Rút lại đồng ý xử lý dữ liệu';

  @override
  String get withdrawConsentCoreBody =>
      'App cần xử lý dữ liệu của bạn để hoạt động, nên rút lại nghĩa là xoá tài khoản.';

  @override
  String get deleteUserAccountAction => 'Xoá tài khoản';

  @override
  String get deleteUserAccountTitle => 'Xoá tài khoản?';

  @override
  String get deleteUserAccountFromWithdrawBody =>
      'Rút lại đồng ý xử lý dữ liệu nghĩa là xoá tài khoản.';

  @override
  String get deleteUserAccountDeletedBody =>
      'Sẽ bị xoá hẳn: tài khoản đăng nhập, cài đặt, gợi ý ghi chú và Quỹ riêng của bạn ở mọi Hộ.';

  @override
  String deleteUserAccountHouseholdsBody(int count, String households) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hộ chỉ có mình bạn cũng bị xoá cùng mọi dữ liệu: $households.',
    );
    return '$_temp0';
  }

  @override
  String get deleteUserAccountKeptBody =>
      'Được giữ lại: Giao dịch bạn đã ghi trong các Hộ còn người khác, người ghi hiện là “Thành viên cũ”; bằng chứng đồng ý và nhật ký thao tác (không chứa số tiền hay ghi chú), theo chính sách bảo mật.';

  @override
  String deleteUserAccountPendingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Còn $count thay đổi trên máy này chưa đồng bộ. Xoá tài khoản bây giờ thì các thay đổi này sẽ bị bỏ.',
    );
    return '$_temp0';
  }

  @override
  String deleteUserAccountOwnerLabel(String household) {
    return 'Chủ hộ mới của $household';
  }

  @override
  String get deleteUserAccountOwnerAuto => 'Tự động';

  @override
  String deleteUserAccountOwnerOption(String name, String role) {
    return '$name · $role';
  }

  @override
  String get deleteUserAccountOwnerRule =>
      'Tự động: Người ghi vào Hộ sớm nhất; không có Người ghi thì Thành viên vào Hộ sớm nhất. Không bao giờ là Thành viên trẻ em.';

  @override
  String get deleteUserAccountLoading => 'Đang tải các Hộ của bạn…';

  @override
  String get deleteUserAccountHouseholdUnnamed => 'Một Hộ';

  @override
  String get deleteUserAccountFinalTitle => 'Xoá hẳn tài khoản?';

  @override
  String get deleteUserAccountFinalBody =>
      'Đây là bước cuối. Tài khoản và dữ liệu của bạn sẽ bị xoá ngay, rồi app đăng xuất khỏi máy này.';

  @override
  String get deleteUserAccountReauthBody =>
      'Vì an toàn, hãy đăng nhập lại để xoá tài khoản.';

  @override
  String get deleteUserAccountDiscardAndDelete =>
      'Bỏ thay đổi và xoá tài khoản';

  @override
  String get deleteUserAccountNetworkRequired => 'Cần mạng để xoá tài khoản.';

  @override
  String get deleteAccountPageTitle => 'Xoá tài khoản OurMoney';

  @override
  String get deleteAccountPageIntro =>
      'Trang này xoá tài khoản OurMoney và dữ liệu của bạn mà không cần cài app. Hãy đăng nhập đúng tài khoản bạn dùng trong app.';

  @override
  String get deleteAccountPageHowTo =>
      'Cách xoá: đăng nhập, chạm “Xoá tài khoản” rồi xác nhận hai bước. Việc xoá diễn ra ngay, không có thời gian chờ; Hộ chỉ có mình bạn cũng bị xoá cùng mọi dữ liệu. Bản sao lưu máy chủ tự hết trong tối đa 14 ngày.';

  @override
  String deleteAccountPageSignedInAs(String account) {
    return 'Đang đăng nhập: $account';
  }

  @override
  String get deleteAccountPageOtherAccount => 'Dùng tài khoản khác';

  @override
  String get deleteAccountPageDeletedTitle => 'Tài khoản này đã được xoá';

  @override
  String get deleteAccountPageDeletedBody =>
      'Dữ liệu đang dùng đã bị xoá, trừ phần chính sách bảo mật nêu là được giữ lại (Giao dịch trong các Hộ còn người khác, bằng chứng đồng ý và nhật ký thao tác). Bản sao lưu máy chủ tự hết trong tối đa 14 ngày.';

  @override
  String get deleteAccountPageDeleteAnother => 'Xoá một tài khoản khác';

  @override
  String get fundFormScopePrivate => 'Riêng';

  @override
  String get fundFormScopePrivateHelper =>
      'Chỉ bạn thấy Quỹ riêng, Số dư và Giao dịch của nó, kể cả Chủ hộ cũng không. Thành viên khác chỉ chuyển tiền vào được.';

  @override
  String get fundFormReceivingDefault => 'Quỹ nhận mặc định';

  @override
  String get fundFormReceivingDefaultHelper =>
      'Tiền Thành viên khác chuyển cho bạn sẽ vào Quỹ này.';

  @override
  String get fundFormReceivingDefaultFirstHelper =>
      'Bạn chưa có Quỹ nhận mặc định, nên Quỹ này là Quỹ nhận mặc định: tiền Thành viên khác chuyển cho bạn sẽ vào đây.';

  @override
  String get fundFormReceivingDefaultCurrentHelper =>
      'Đây là Quỹ nhận mặc định. Để đổi, bật ở một Quỹ riêng khác.';

  @override
  String get fundFormReceivingDefaultArchivedHelper =>
      'Quỹ đã lưu trữ không nhận tiền chuyển đến.';

  @override
  String get fundFormNewReceivingLabel => 'Quỹ nhận mặc định mới';

  @override
  String get fundFormNewReceivingHelper =>
      'Quỹ này đang là Quỹ nhận mặc định. Chọn Quỹ riêng sẽ nhận tiền thay nó.';

  @override
  String get fundFormNewReceivingEmpty => 'Chọn Quỹ nhận mặc định mới';

  @override
  String get fundNoReceivingWarning =>
      'Bạn sẽ không còn Quỹ riêng nào nhận tiền: Thành viên khác sẽ không chuyển tiền cho bạn được.';

  @override
  String get privateFundBadge => 'Quỹ riêng';

  @override
  String privateFundOwnerLabel(String fund) {
    return '$fund, Quỹ riêng, chỉ bạn thấy';
  }

  @override
  String get privateFundHeaderLabel => 'Quỹ riêng, chỉ bạn thấy';

  @override
  String get emptyFundsEditorBody =>
      'Chủ hộ chưa tạo Quỹ chung. Bạn có thể tạo Quỹ riêng: chỉ bạn thấy tên, Số dư và Giao dịch của nó.';

  @override
  String get categoryFormIconLabel => 'Icon';

  @override
  String get categoryIconNone => 'Không icon';

  @override
  String get categoryIconPickerTitle => 'Chọn icon';

  @override
  String get categoryIconPickerSearch => 'Tìm icon';

  @override
  String get categoryIconPickerEmpty => 'Không có icon nào khớp.';

  @override
  String get categoryIconGroupFood => 'Ăn uống';

  @override
  String get categoryIconGroupTransport => 'Đi lại';

  @override
  String get categoryIconGroupHome => 'Nhà cửa';

  @override
  String get categoryIconGroupShopping => 'Mua sắm';

  @override
  String get categoryIconGroupHealth => 'Sức khoẻ';

  @override
  String get categoryIconGroupEducation => 'Giáo dục';

  @override
  String get categoryIconGroupFun => 'Giải trí';

  @override
  String get categoryIconGroupFamily => 'Gia đình';

  @override
  String get categoryIconGroupIncome => 'Thu nhập';

  @override
  String get categoryIconGroupOther => 'Khác';

  @override
  String get settingsColorThemeRow => 'Chủ đề màu';

  @override
  String get colorThemeTitle => 'Chủ đề màu';

  @override
  String get colorThemeDefaultLabel => 'Mặc định';

  @override
  String get colorThemePremiumLabel => 'Premium · sắp có';

  @override
  String get colorThemePremiumSheetTitle => 'Chủ đề Premium';

  @override
  String get colorThemePremiumSheetBody =>
      'Chủ đề này thuộc Gói trả phí, sắp có. Hiện bạn dùng được 5 chủ đề miễn phí.';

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
  String get accountTypeCreditCard => 'Thẻ tín dụng';

  @override
  String get accountGroupDefaultCreditCard => 'Thẻ tín dụng';

  @override
  String get accountTypeLoan => 'Khoản vay';

  @override
  String get accountGroupDefaultLoan => 'Khoản vay';

  @override
  String get accountTypeOverdraft => 'Thấu chi';

  @override
  String get accountGroupDefaultOverdraft => 'Thấu chi';

  @override
  String get accountTypeSavings => 'Tiết kiệm';

  @override
  String get accountGroupDefaultSavings => 'Tiết kiệm';

  @override
  String get accountTypeInvestment => 'Đầu tư';

  @override
  String get accountGroupDefaultInvestment => 'Đầu tư';

  @override
  String get accountTypeInsurance => 'Bảo hiểm';

  @override
  String get accountGroupDefaultInsurance => 'Bảo hiểm';

  @override
  String get accountTypeRealEstate => 'Bất động sản';

  @override
  String get accountGroupDefaultRealEstate => 'Bất động sản';

  @override
  String get accountTypeLent => 'Cho vay';

  @override
  String get accountGroupDefaultLent => 'Cho vay';

  @override
  String get accountTypeBorrowed => 'Đi vay';

  @override
  String get accountGroupDefaultBorrowed => 'Đi vay';

  @override
  String get accountFormPayingLabel => 'Tài khoản thanh toán';

  @override
  String get accountFormPayingHelper => 'Thẻ được trả từ tài khoản này.';

  @override
  String get accountFormPayingEmpty => 'Chọn tài khoản thanh toán.';

  @override
  String get accountFormNoPayingAccount =>
      'Hộ chưa có tài khoản tiền mặt, ngân hàng hoặc ví điện tử cùng tiền tệ. Hãy tạo một tài khoản trước, rồi tạo thẻ tín dụng.';

  @override
  String get accountFormStatementDayLabel => 'Ngày chốt sao kê';

  @override
  String get accountFormDueDayLabel => 'Ngày đến hạn thanh toán';

  @override
  String get accountFormDayHelper =>
      'Ngày 29 đến 31 lấy ngày cuối tháng khi tháng đó không có ngày này.';

  @override
  String get accountFormDayEmpty => 'Chọn ngày.';

  @override
  String get creditCardDebtLabel => 'Dư nợ';

  @override
  String get creditCardDebtExplain =>
      'Dư nợ là số tiền đã chi bằng thẻ mà chưa trả.';

  @override
  String get creditCardDebtNone => 'Thẻ hiện không có dư nợ.';

  @override
  String get creditCardBlockTitle => 'Thẻ';

  @override
  String creditCardBlockPaying(String account) {
    return 'Trả từ: $account';
  }

  @override
  String get creditCardBlockPayingGone => 'Không còn';

  @override
  String creditCardBlockStatement(String day) {
    return 'Chốt sao kê: ngày $day';
  }

  @override
  String creditCardBlockDue(String day) {
    return 'Đến hạn: ngày $day';
  }

  @override
  String get creditCardDueLabel => 'Số phải trả';

  @override
  String creditCardDueExplain(
    String start,
    String end,
    String spend,
    String due,
  ) {
    return 'Chi tiêu từ $start đến $end: $spend. Hạn trả: $due.';
  }

  @override
  String creditCardDuePart(String paid, String end) {
    return 'Đã trả từ sau ngày $end: $paid.';
  }

  @override
  String creditCardDueNone(String end) {
    return 'Không có khoản nào phải trả cho kỳ sao kê chốt ngày $end.';
  }

  @override
  String creditCardPayButton(String amount, String account) {
    return 'Trả $amount từ $account';
  }

  @override
  String get recordInstallmentLabel => 'Trả góp';

  @override
  String get recordInstallmentNone => 'Không trả góp';

  @override
  String get recordInstallmentMonthsLabel => 'Số tháng';

  @override
  String recordInstallmentSummary(int months) {
    return '$months tháng';
  }

  @override
  String recordInstallmentPreview(int months, String part) {
    return '$months × $part';
  }

  @override
  String recordInstallmentPreviewFirst(int months, String part, String first) {
    return '$months × $part, phần đầu $first';
  }

  @override
  String get recordInstallmentInvalid => 'Số tháng trả góp từ 2 đến 60.';

  @override
  String get installmentBlockTitle => 'Trả góp';

  @override
  String installmentProgress(int paid, int n, String remaining, String total) {
    return 'đã trả $paid/$n · Còn lại $remaining trên $total';
  }

  @override
  String installmentPart(String part) {
    return 'Mỗi kỳ: $part';
  }

  @override
  String get installmentDone => 'Đã trả hết';

  @override
  String get installmentRunningTitle => 'Trả góp đang chạy';

  @override
  String get installmentAttach => 'Gắn Trả góp';

  @override
  String get installmentEdit => 'Sửa Trả góp';

  @override
  String get installmentSettle => 'Tất toán sớm';

  @override
  String get installmentPickExpenseTitle => 'Chọn khoản Chi trả góp';

  @override
  String get installmentPickExpenseEmpty =>
      'Thẻ chưa có khoản Chi nào để gắn Trả góp.';

  @override
  String installmentPickExpenseRow(String day, String amount) {
    return '$day · $amount';
  }

  @override
  String get installmentAttachTitle => 'Gắn Trả góp cho khoản Chi';

  @override
  String get installmentAttachBody =>
      'Khoản Chi giữ nguyên. Phần đã trả tính từ ngày mua và các chu kỳ sao kê đã chốt, không sửa tay được.';

  @override
  String get installmentEditTitle => 'Sửa số tháng Trả góp';

  @override
  String get installmentEditBody =>
      'Các phần chưa đến hạn được chia lại theo số tháng mới; phần của chu kỳ đã chốt vẫn là đã trả. Khoản Chi gốc giữ nguyên, thay đổi ghi vào Lịch sử sửa của khoản Chi.';

  @override
  String get installmentSettleTitle => 'Tất toán sớm Trả góp?';

  @override
  String installmentSettleBody(String remaining, String day) {
    return 'Phần chưa đến hạn ($remaining) dồn hết vào chu kỳ sao kê kế tiếp, chốt ngày $day. Khoản Chi gốc giữ nguyên, thay đổi ghi vào Lịch sử sửa của khoản Chi.';
  }

  @override
  String get installmentMonthsField => 'Số tháng';

  @override
  String installmentDialogPreview(int months, String part, int paid) {
    return '$months × $part · đã trả $paid/$months';
  }

  @override
  String get installmentDialogInvalid =>
      'Số tháng từ 2 đến 60 và lớn hơn số phần đã trả.';

  @override
  String get installmentSettled => 'Đã tất toán sớm';

  @override
  String get netWorthTitle => 'Tài sản ròng';

  @override
  String netWorthSummary(String trend, String today, String change) {
    String _temp0 = intl.Intl.selectLogic(trend, {
      'up': 'Hôm nay $today, tăng $change so với kỳ trước',
      'down': 'Hôm nay $today, giảm $change so với kỳ trước',
      'same': 'Hôm nay $today, không đổi so với kỳ trước',
      'other': 'Hôm nay $today',
    });
    return '$_temp0';
  }

  @override
  String get netWorthLegendNet => 'Tài sản ròng';

  @override
  String get netWorthLegendAssets => 'Tài sản';

  @override
  String get netWorthLegendDebt => 'Nợ';

  @override
  String get netWorthScopeNote =>
      'Chỉ gồm tài khoản tính vào tổng và quỹ riêng của bạn, không gồm quỹ riêng của người khác.';

  @override
  String get netWorthTablePeriod => 'Kỳ';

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
    return '$period: tài sản ròng $net, tài sản $assets, nợ $debt';
  }

  @override
  String accountFormCurrencyRate(String currency, String rate, String main) {
    return 'Số dư ban đầu quy đổi theo tỷ giá hiện hành: 1 $currency = $rate $main.';
  }

  @override
  String accountFormBalanceInMain(String amount) {
    return '≈ $amount theo tỷ giá hiện hành.';
  }

  @override
  String get householdSettingsMainCurrency => 'Tiền chính';

  @override
  String get householdSettingsMainCurrencyHelper =>
      'Chỉ đọc: không đổi được Tiền chính sau khi Hộ đã tạo.';

  @override
  String get householdSettingsCurrenciesTitle => 'Tiền tệ phụ';

  @override
  String get householdSettingsCurrenciesEmpty =>
      'Chưa có Tiền tệ phụ. Thêm để tạo Tài khoản tiền bằng tiền tệ đó.';

  @override
  String householdSettingsRateValue(String currency, String rate, String main) {
    return '1 $currency = $rate $main';
  }

  @override
  String get householdSettingsAddCurrency => 'Thêm Tiền tệ phụ';

  @override
  String get householdSettingsUpdateAllRates => 'Cập nhật mọi tỷ giá';

  @override
  String get householdSettingsRatesAddTitle => 'Thêm Tiền tệ phụ';

  @override
  String get householdSettingsRatesUpdateTitle => 'Cập nhật mọi tỷ giá';

  @override
  String householdSettingsRateEditTitle(String currency) {
    return 'Tỷ giá $currency';
  }

  @override
  String get householdSettingsRatesHelper =>
      'Giao dịch và Tài khoản tiền mới dùng các tỷ giá này; Giao dịch đã lưu giữ tỷ giá của nó. Chỉ đổi khi bạn bấm Lưu.';

  @override
  String householdSettingsRateFieldLabel(String currency, String main) {
    return '1 $currency = ? $main';
  }

  @override
  String get householdSettingsRateInvalid =>
      'Nhập tỷ giá lớn hơn 0, tối đa 10 chữ số lẻ.';

  @override
  String get householdSettingsRatesSave => 'Lưu';

  @override
  String get householdSettingsCurrencyPick => 'Tiền tệ';

  @override
  String get recordRateLabel => 'Tỷ giá';

  @override
  String recordRateSummary(String code, String rate, String symbol) {
    return '1 $code = $rate $symbol';
  }

  @override
  String recordRateApprox(String amount) {
    return '≈ $amount';
  }

  @override
  String get recordRateInvalid => 'Nhập tỷ giá lớn hơn 0';

  @override
  String recordCrossRateLabel(String from, String to) {
    return 'Tỷ giá ($from → $to)';
  }

  @override
  String recordToAmountLabel(String code) {
    return 'Số tiền nhận ($code)';
  }

  @override
  String get recordRecalculated => 'Đã tính lại';

  @override
  String get recordToAmountInvalid => 'Nhập số tiền nhận lớn hơn 0';

  @override
  String get navRecurring => 'Giao dịch định kỳ';

  @override
  String get recurringEmptyTitle => 'Chưa có giao dịch định kỳ';

  @override
  String get recurringEmptyBody =>
      'Giao dịch định kỳ lặp lại khoản cố định như học phí, tiền điện theo lịch bạn đặt.';

  @override
  String get recurringCreate => 'Tạo giao dịch định kỳ';

  @override
  String get recurringFormNewTitle => 'Giao dịch định kỳ mới';

  @override
  String get recurringFormEditTitle => 'Sửa giao dịch định kỳ';

  @override
  String get recurringFormAmountLabel => 'Số tiền';

  @override
  String get recurringEveryLabel => 'Mỗi';

  @override
  String get recurringIntervalInvalid => 'Nhập số từ 1 đến 999';

  @override
  String get recurringUnitLabel => 'Đơn vị lặp';

  @override
  String get recurringUnitDay => 'Ngày';

  @override
  String get recurringUnitWeek => 'Tuần';

  @override
  String get recurringUnitMonth => 'Tháng';

  @override
  String get recurringUnitYear => 'Năm';

  @override
  String get recurringStartLabel => 'Ngày bắt đầu';

  @override
  String get recurringShowModeLabel => 'Cách hiện';

  @override
  String get recurringShowOnDay => 'Hiện vào đúng ngày';

  @override
  String get recurringShowFromPeriodStart => 'Hiện từ ngày đầu Kỳ';

  @override
  String recurringSchedule(int interval, String unit, String date) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'day': 'ngày',
      'week': 'tuần',
      'month': 'tháng',
      'year': 'năm',
      'other': '',
    });
    return 'Mỗi $interval $_temp0, từ $date';
  }

  @override
  String recurringRowSpoken(String title, String detail, String schedule) {
    return '$title, $detail, $schedule';
  }

  @override
  String get recurringDelete => 'Xoá giao dịch định kỳ';

  @override
  String get recurringDeleteTitle => 'Xoá giao dịch định kỳ này?';

  @override
  String get recurringDeleteBody => 'Giao dịch đã ghi vẫn giữ nguyên.';

  @override
  String get recurringNotFoundTitle => 'Giao dịch định kỳ này không còn';

  @override
  String get recurringNotFoundBody =>
      'Có thể ai đó trong Hộ đã xoá giao dịch này.';

  @override
  String get recurringUpcomingTitle => 'Lần lặp sắp tới';

  @override
  String get recurringSkipOccurrence => 'Bỏ qua lần này';

  @override
  String get recurringEditOccurrence => 'Sửa lần này';

  @override
  String get recurringOccurrenceSkipped => 'Đã bỏ qua lần này';

  @override
  String get recurringOccurrenceError => 'Không thực hiện được lần lặp này';

  @override
  String get householdSettingsCarryOver => 'Chuyển số dư sang Kỳ sau';

  @override
  String get householdSettingsCarryOverHelper =>
      'Số Còn lại cuối mỗi Kỳ được cộng vào đầu Kỳ kế tiếp trong Sổ (Ngày, Lịch, Tổng kết). Không ghi gì vào Giao dịch.';

  @override
  String get householdSettingsCarryOverOnTitle =>
      'Bật chuyển số dư sang Kỳ sau?';

  @override
  String get householdSettingsCarryOverOffTitle =>
      'Tắt chuyển số dư sang Kỳ sau?';

  @override
  String get householdSettingsCarryOverConfirmBody =>
      'Các cách xem Sổ sẽ tính lại. Không Giao dịch nào bị sửa. Có thể đổi lại bất cứ lúc nào.';

  @override
  String get bookCarryOverLabel => 'Chuyển từ Kỳ trước';

  @override
  String get categoryDeletedSuffix => ' (đã xoá)';

  @override
  String get categoryDelete => 'Xoá Danh mục';

  @override
  String categoryDeleteTitle(String category) {
    return 'Xoá Danh mục $category?';
  }

  @override
  String get categoryDeleteEmptyBody =>
      'Danh mục này chưa có Giao dịch nào. Có thể hoàn tác ngay sau khi xoá.';

  @override
  String categoryDeleteWithChildren(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cũng xoá $count Danh mục con: $names',
    );
    return '$_temp0';
  }

  @override
  String categoryDeleteScreenTitle(String category) {
    return 'Xoá Danh mục $category';
  }

  @override
  String categoryDeleteTransactions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Giao dịch (kể cả trong Thùng rác) đang thuộc Danh mục này và Danh mục con của nó. Chọn Danh mục sẽ nhận chúng.',
    );
    return '$_temp0';
  }

  @override
  String categoryDeleteChildrenNote(String names) {
    return 'Danh mục con sẽ xoá cùng: $names. Muốn giữ riêng, chuyển Danh mục con sang Danh mục cha khác trước.';
  }

  @override
  String get categoryDeleteTargetLabel => 'Chuyển sang';

  @override
  String get categoryDeleteTargetNone => 'Chọn Danh mục nhận';

  @override
  String get categoryDeletePickerTitle => 'Chuyển Giao dịch sang';

  @override
  String get categoryDeleteNoChoices =>
      'Không có Danh mục nào để chuyển sang. Tạo hoặc hiện một Danh mục cùng loại trước.';

  @override
  String get categoryDeleteSummary =>
      'Mẫu giao dịch, Giao dịch định kỳ và Giao dịch trong Quỹ riêng của mọi người cũng chuyển theo.';

  @override
  String get categoryDeleteSubmit => 'Chuyển và xoá';

  @override
  String categoryDeleted(String category) {
    return 'Đã xoá $category';
  }

  @override
  String categoryDeletedMoved(String category, String target) {
    return 'Đã xoá $category, Giao dịch chuyển sang $target';
  }

  @override
  String get categoryDeleteUndo => 'Hoàn tác';

  @override
  String categoryRestored(String category) {
    return 'Đã hoàn tác xoá $category';
  }

  @override
  String categoryActions(String category) {
    return 'Thao tác với Danh mục $category';
  }

  @override
  String get settingsImportRow => 'Nhập từ file';

  @override
  String get importTitle => 'Nhập từ file';

  @override
  String get importOwnerOnly => 'Chỉ Chủ hộ nhập được file.';

  @override
  String get importSourceHeading => 'Nguồn';

  @override
  String get importSourceTemplate => 'Excel theo mẫu';

  @override
  String get importSourceTemplateHint =>
      'Tải file mẫu, điền Giao dịch từ bất kỳ nguồn nào rồi chọn file đã điền.';

  @override
  String get importDownloadTemplate => 'Tải file mẫu';

  @override
  String get importTemplateShareFailed => 'Không tải được file mẫu.';

  @override
  String get importTemplateInfoSheet => 'Thông tin';

  @override
  String get importTemplateVersionLabel => 'Phiên bản mẫu';

  @override
  String get importPickFile => 'Chọn file đã điền';

  @override
  String get importReading => 'Đang đọc file…';

  @override
  String importWrongFormat(String source) {
    return 'File không đúng định dạng $source';
  }

  @override
  String get importNewerVersion =>
      'File mẫu này mới hơn bản app đang dùng. Hãy cập nhật app hoặc tải file mẫu mới.';

  @override
  String get importPreviewHeading => 'Xem trước';

  @override
  String importPreviewRows(String count) {
    return '$count dòng hợp lệ sẽ được nhập';
  }

  @override
  String importPreviewDuplicates(String count) {
    return '$count dòng trùng sẽ bỏ qua';
  }

  @override
  String importPreviewErrors(String count) {
    return '$count dòng lỗi, sẽ không được nhập';
  }

  @override
  String importErrorRow(String row, String reason) {
    return 'Dòng $row: $reason';
  }

  @override
  String get importNewAccountsHeading => 'Tài khoản tiền chưa có';

  @override
  String get importNewCategoriesHeading => 'Danh mục chưa có';

  @override
  String get importCreateNew => 'Tạo mới';

  @override
  String importSubcategoryOf(String name, String parent) {
    return '$name (trong $parent)';
  }

  @override
  String importMapTo(String name) {
    return 'Chọn mục có sẵn thay cho $name';
  }

  @override
  String importRun(String count) {
    return 'Nhập $count dòng';
  }

  @override
  String get importOfflineReason => 'Cần mạng để nhập file';

  @override
  String get importNothingToImport => 'Không có dòng nào để nhập.';

  @override
  String importProgress(String done, String total) {
    return 'Đang nhập $done / $total dòng';
  }

  @override
  String importMilestone(String percent) {
    return 'Đã nhập $percent%';
  }

  @override
  String importDone(String count) {
    return 'Đã nhập $count dòng.';
  }

  @override
  String importInterrupted(String written, String total) {
    return 'Mất mạng giữa chừng: đã nhập $written / $total dòng. Nhập tiếp khi có mạng, không bị trùng.';
  }

  @override
  String importFailed(String written, String total) {
    return 'Không nhập tiếp được: đã nhập $written / $total dòng. Thử lại sẽ không tạo dòng trùng.';
  }

  @override
  String get importRetry => 'Thử lại';

  @override
  String get importChooseAnother => 'Chọn file khác';

  @override
  String get importRedoTitle => 'Cần khai lại';

  @override
  String get importRedoIntro =>
      'Money Manager không xuất những mục này. Khai lại để không bị sót.';

  @override
  String get importRedoCardSettings =>
      'Cài đặt thẻ: ngày chốt sổ và ngày thanh toán của từng thẻ';

  @override
  String get importRedoIncludeInTotal =>
      'Tính vào tổng: kiểm tra Tài khoản tiền nào tính vào tổng';

  @override
  String get importRedoTransferAsExpense =>
      'Chuyển khoản tính như Chi: cài cho các Tài khoản tiền cần';

  @override
  String get importRedoInstallments =>
      'Trả góp đang chạy: gắn vào các khoản Chi của thẻ (phần đã trả được tính sẵn)';

  @override
  String get importRedoRecurring => 'Giao dịch định kỳ';

  @override
  String get importRedoTemplates => 'Mẫu';

  @override
  String get importRedoBudgets => 'Ngân sách';

  @override
  String get importRedoDayNotes => 'Ghi chú theo ngày';

  @override
  String get importRedoPhotos =>
      'Ảnh của giao dịch (đính lại ở từng giao dịch)';

  @override
  String get importRedoOpen => 'Mở';

  @override
  String get importDoneAction => 'Xong';

  @override
  String get importFeeCategoryName => 'Phí';

  @override
  String get importProblemBadDate => 'Ngày không đọc được';

  @override
  String get importProblemBadTime => 'Giờ không đọc được';

  @override
  String get importProblemBadKind => 'Loại phải là Thu, Chi hoặc Chuyển khoản';

  @override
  String get importProblemBadAmount => 'Số tiền phải là số lớn hơn 0';

  @override
  String get importProblemBadCurrency => 'Tiền tệ phải là mã 3 chữ cái';

  @override
  String get importProblemMissingAccount => 'Thiếu Tài khoản tiền';

  @override
  String get importProblemMissingToAccount => 'Thiếu Tài khoản tiền đích';

  @override
  String get importProblemSameAccount =>
      'Tài khoản tiền đích trùng Tài khoản tiền nguồn';

  @override
  String get importProblemMissingCategory => 'Thiếu Danh mục';

  @override
  String get importProblemCurrencyMismatch =>
      'Tiền tệ khác với tiền tệ của Tài khoản tiền';

  @override
  String get importProblemMissingRate => 'Thiếu tỷ giá cho tiền tệ này';

  @override
  String get importProblemBadToAmount =>
      'Số tiền đích hoặc tỷ giá không dùng được';

  @override
  String get importProblemBadFee => 'Phí phải là số lớn hơn 0';

  @override
  String get importProblemBadNote => 'Ghi chú quá dài hoặc quá nhiều Tag';

  @override
  String get importProblemBadName =>
      'Tên Tài khoản tiền hoặc Danh mục mới quá dài';

  @override
  String get importProblemInvalid => 'Dòng không hợp lệ';

  @override
  String get importSourceMoneyManager => 'Money Manager';

  @override
  String get importSourceMoneyManagerHint =>
      'Xuất dữ liệu từ Money Manager ra file Excel rồi chọn file đó. File chỉ có Giao dịch nên bạn khai Tài khoản tiền mới ở bước xem trước.';

  @override
  String get importPickExportFile => 'Chọn file xuất của Money Manager';

  @override
  String get importOtherMainCurrency =>
      'Tiền chính trong file này khác Tiền chính của Hộ, nên chưa nhập được.';

  @override
  String importPreviewCheck(String count) {
    return '$count chuyển khoản giữa hai tiền tệ cần kiểm tra: số tiền nhận được tính theo tỷ giá hiện hành';
  }

  @override
  String get importAccountSetupHeading => 'Khai Tài khoản tiền mới';

  @override
  String get importAccountType => 'Loại';

  @override
  String get importAccountCurrency => 'Tiền tệ';

  @override
  String get importAccountIncludeInTotal => 'Tính vào tổng';

  @override
  String get importAccountSeenBalance => 'Số dư đang thấy trong Money Manager';

  @override
  String importAccountCalculated(String amount) {
    return 'Số dư tính từ file: $amount';
  }

  @override
  String get importAccountUnitsHint =>
      'File không nói rõ tài khoản này tính theo tiền tệ nào (có thể tính theo đơn vị như vàng). Hãy chọn.';

  @override
  String get importAccountGroup => 'Nhóm';

  @override
  String get importAccountGroupNone => 'Không có nhóm';

  @override
  String get importAccountSeenInvalid => 'Không đọc được số dư này';

  @override
  String get importHistoryHeading => 'Các lần nhập';

  @override
  String importHistoryRow(String count, String from, String to) {
    return '$count giao dịch, $from – $to';
  }

  @override
  String importHistoryAt(String date) {
    return 'Nhập ngày $date';
  }

  @override
  String get importUndoAction => 'Hoàn tác';

  @override
  String get importUndoOfflineReason => 'Cần mạng để hoàn tác';

  @override
  String get importUndoConfirmTitle => 'Hoàn tác lần nhập này?';

  @override
  String importUndoConfirmBody(String count) {
    return '$count giao dịch của lần nhập này sẽ bị xoá. Bạn có thể nhập lại cùng file sau đó.';
  }

  @override
  String importUndoProgress(String done, String total) {
    return 'Đang hoàn tác $done / $total giao dịch';
  }

  @override
  String importUndoInterrupted(String done, String total) {
    return 'Mất mạng khi hoàn tác: đã xoá $done / $total giao dịch.';
  }

  @override
  String importUndoFailed(String done, String total) {
    return 'Không hoàn tác tiếp được: đã xoá $done / $total giao dịch.';
  }

  @override
  String get importLeftoversHeading =>
      'Xoá luôn những mục chỉ có trong lần nhập này?';

  @override
  String get importLeftoversBody =>
      'Các Tài khoản tiền và Danh mục dưới đây không còn Giao dịch nào.';

  @override
  String get importLeftoversAccounts => 'Tài khoản tiền';

  @override
  String get importLeftoversCategories => 'Danh mục';

  @override
  String get importLeftoversDelete => 'Xoá mục đã chọn';

  @override
  String get importLeftoversKeep => 'Giữ lại';

  @override
  String get importLeftoversFailed => 'Không xoá được một số mục.';

  @override
  String get importUndone => 'Đã hoàn tác lần nhập.';

  @override
  String reportsTabAvailableSpoken(String name, int index, int count) {
    return '$name, tab $index trên $count';
  }

  @override
  String budgetPeriodName(String label) {
    return 'Kỳ $label';
  }

  @override
  String get budgetEdit => 'Sửa Ngân sách';

  @override
  String get budgetListHeading => 'Hạn mức theo Danh mục';

  @override
  String get budgetNotSet => 'Chưa đặt';

  @override
  String get budgetCopiedLabel => 'Sao từ Kỳ trước';

  @override
  String get budgetNoCategories => 'Chưa có Danh mục Chi để đặt Ngân sách.';

  @override
  String budgetFormTitle(String category) {
    return 'Ngân sách $category';
  }

  @override
  String get budgetFormCategoryLabel => 'Danh mục';

  @override
  String get budgetFormPeriodLabel => 'Kỳ';

  @override
  String get budgetFormAmountLabel => 'Hạn mức';

  @override
  String budgetCopiedFrom(String amount) {
    return 'Sao từ Kỳ trước: $amount';
  }

  @override
  String get budgetCopiedFill => 'Bấm để điền vào ô hạn mức';

  @override
  String budgetSave(String amount) {
    return 'Lưu · $amount';
  }

  @override
  String get budgetAmountRequired => 'Nhập hạn mức lớn hơn 0';

  @override
  String get budgetCategoryGoneTitle => 'Danh mục này không còn';

  @override
  String get budgetCategoryGoneBody =>
      'Chọn một Danh mục Chi khác trong tab Ngân sách.';

  @override
  String get budgetSummaryHeading => 'Ngân sách so với thực chi';

  @override
  String get budgetSummaryNone => 'Chưa đặt Ngân sách cho Kỳ này';

  @override
  String get budgetSummaryAllWithin => 'Không có Danh mục nào vượt Ngân sách';

  @override
  String budgetSummaryOverOne(String name, String amount) {
    return '1 Danh mục vượt Ngân sách: $name, vượt $amount';
  }

  @override
  String budgetSummaryOverMany(int count, String names, String amount) {
    return '$count Danh mục vượt Ngân sách: $names, tổng vượt $amount';
  }

  @override
  String get budgetTotalLabel => 'Tổng';

  @override
  String budgetSpentOfLimit(String spent, String limit) {
    return '$spent / $limit';
  }

  @override
  String budgetLeft(String amount) {
    return 'Còn $amount';
  }

  @override
  String budgetOver(String amount) {
    return 'Vượt $amount';
  }

  @override
  String budgetBarSpoken(
    String name,
    String spent,
    String limit,
    String status,
  ) {
    return '$name: đã chi $spent trên hạn mức $limit. $status';
  }

  @override
  String get budgetPrivateNote => 'Không gồm Quỹ riêng của người khác';

  @override
  String get budgetViewTable => 'Xem dạng bảng';

  @override
  String get budgetViewBars => 'Xem dạng thanh';

  @override
  String get budgetTableCategory => 'Danh mục';

  @override
  String get budgetTableLimit => 'Hạn mức';

  @override
  String get budgetTableSpent => 'Đã chi';

  @override
  String get budgetTableRemaining => 'Còn/Vượt';

  @override
  String get budgetPeriodPrevious => 'Kỳ trước';

  @override
  String get budgetPeriodNext => 'Kỳ sau';

  @override
  String get trendTitle => 'Thu, Chi và Còn lại theo Kỳ';

  @override
  String trendTitleCategory(String category) {
    return '$category theo Kỳ';
  }

  @override
  String trendSummaryHighestExpense(String start, String end, String amount) {
    return 'Chi cao nhất: $start – $end, $amount';
  }

  @override
  String trendSummaryHighestIncome(String start, String end, String amount) {
    return 'Thu cao nhất: $start – $end, $amount';
  }

  @override
  String get trendSummaryNoExpense => 'Không có khoản chi trong 6 Kỳ này';

  @override
  String get trendSummaryNoIncome => 'Không có khoản thu trong 6 Kỳ này';

  @override
  String get trendLegendIncome => 'Thu';

  @override
  String get trendLegendExpense => 'Chi';

  @override
  String get trendLegendRemaining => 'Còn lại';

  @override
  String get trendTablePeriod => 'Kỳ';

  @override
  String trendRowSpoken(
    String period,
    String income,
    String expense,
    String remaining,
  ) {
    return '$period: Thu $income, Chi $expense, Còn lại $remaining';
  }

  @override
  String trendRemoveFilter(String category) {
    return 'Bỏ lọc $category';
  }

  @override
  String get trendViewCategory => 'Xem xu hướng';

  @override
  String trendViewCategorySpoken(String category) {
    return 'Xem xu hướng của $category';
  }

  @override
  String trendWindowRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String netWorthRowSummary(String trend, String today, String change) {
    String _temp0 = intl.Intl.selectLogic(trend, {
      'up': 'Tài sản ròng $today · tăng $change so với Kỳ trước',
      'down': 'Tài sản ròng $today · giảm $change so với Kỳ trước',
      'same': 'Tài sản ròng $today · không đổi so với Kỳ trước',
      'other': 'Tài sản ròng $today',
    });
    return '$_temp0';
  }

  @override
  String get netWorthChartOpened => 'đã mở';

  @override
  String get netWorthChartCollapsed => 'đã thu gọn';

  @override
  String netWorthNeedsPeriods(int count) {
    return 'cần ít nhất $count Kỳ để có biểu đồ';
  }

  @override
  String get moneyAccountsMenu => 'Tuỳ chọn';

  @override
  String get bookSelectAction => 'Chọn';

  @override
  String get bookSelectMultiple => 'Chọn nhiều';

  @override
  String bookSelectionCount(int count) {
    return 'Đã chọn $count';
  }

  @override
  String get bookSelectionExit => 'Thoát chế độ chọn';

  @override
  String get bookSelectionBar => 'Thao tác với Giao dịch đã chọn';

  @override
  String get bookRowCheckbox => 'Chọn Giao dịch';

  @override
  String bookSelectionBlocked(String name) {
    return 'Không sửa hàng loạt được Giao dịch có Quỹ riêng của $name';
  }

  @override
  String get bookSelectionBlockedOther =>
      'Không sửa hàng loạt được Giao dịch có Quỹ riêng của Thành viên khác';

  @override
  String get bookBatchDate => 'Đổi ngày';

  @override
  String get bookBatchNote => 'Ghi chú';

  @override
  String get bookBatchAccount => 'Tài khoản tiền';

  @override
  String get bookBatchCategory => 'Danh mục';

  @override
  String get bookBatchTags => 'Tag';

  @override
  String get bookBatchDelete => 'Xoá';

  @override
  String get bookSelectAllResults => 'Chọn tất cả kết quả';

  @override
  String get bookBulkNoteTitle => 'Thay Ghi chú';

  @override
  String get bookBulkNoteHint =>
      'Ghi chú mới thay hẳn Ghi chú cũ. Để trống để xoá Ghi chú.';

  @override
  String get bookBulkNext => 'Tiếp tục';

  @override
  String get bookBulkConfirmTitle => 'Đổi hàng loạt';

  @override
  String get bookBulkDeleteTitle => 'Xoá hàng loạt';

  @override
  String get bookBulkApply => 'Đổi';

  @override
  String bookBulkConfirmChange(int count) {
    return 'Đổi $count Giao dịch';
  }

  @override
  String bookBulkConfirmChangeSkip(int count, int skipped, String reasons) {
    return 'Đổi $count Giao dịch, bỏ qua $skipped ($reasons)';
  }

  @override
  String bookBulkNothing(int skipped, String reasons) {
    return 'Không Giao dịch nào đổi được: bỏ qua $skipped ($reasons)';
  }

  @override
  String bookBulkConfirmDelete(int count) {
    return 'Chuyển $count Giao dịch vào Thùng rác (khôi phục trong 30 ngày)';
  }

  @override
  String bookBulkConfirmDeleteSkip(int count, int skipped, String reasons) {
    return 'Chuyển $count Giao dịch vào Thùng rác (khôi phục trong 30 ngày), bỏ qua $skipped ($reasons)';
  }

  @override
  String bookBulkChanged(int count) {
    return 'Đã đổi $count Giao dịch';
  }

  @override
  String bookBulkDeleted(int count) {
    return 'Đã chuyển $count Giao dịch vào Thùng rác';
  }

  @override
  String get bookBulkNeedsNetwork => 'Cần có mạng để đổi trên 100 Giao dịch';

  @override
  String get bookBulkReasonUnavailable => 'không còn';

  @override
  String get bookBulkReasonPrivateFund => 'có Quỹ riêng của thành viên khác';

  @override
  String get bookBulkReasonInstallment => 'Trả góp';

  @override
  String get bookBulkReasonTransfer => 'Chuyển khoản';

  @override
  String get bookBulkReasonKind => 'khác loại';

  @override
  String get bookBulkReasonCurrency => 'khác tiền tệ';

  @override
  String get bookBulkReasonZone => 'không chuyển được';

  @override
  String get bookBulkReasonUnchanged => 'đã có giá trị này';

  @override
  String get bookBulkReasonInvalid => 'giá trị không dùng được';

  @override
  String get bookViewNotes => 'Notes';

  @override
  String get dayNoteCreate => 'Tạo';

  @override
  String get dayNoteAddToDay => 'Thêm ghi chú';

  @override
  String dayNoteDayMenuLabel(String day) {
    return 'Ngày $day';
  }

  @override
  String get dayNoteFormTitleNew => 'Ghi chú mới';

  @override
  String get dayNoteFormTitleEdit => 'Sửa ghi chú';

  @override
  String get dayNoteDateLabel => 'Ngày';

  @override
  String get dayNoteTextLabel => 'Nội dung';

  @override
  String get dayNoteColorLabel => 'Màu';

  @override
  String get dayNoteColorNone => 'Không màu';

  @override
  String get dayNoteColorChart1 => 'Tím';

  @override
  String get dayNoteColorChart3 => 'Xanh dương';

  @override
  String get dayNoteColorChart5 => 'Xanh ngọc';

  @override
  String get dayNoteColorChart6 => 'Chàm';

  @override
  String get dayNoteColorChart7 => 'Tím hồng';

  @override
  String get dayNoteColorChart8 => 'Hồng';

  @override
  String get dayNoteTextRequired => 'Nhập nội dung ghi chú';

  @override
  String dayNoteTextTooLong(int max) {
    return 'Tối đa $max ký tự';
  }

  @override
  String get dayNoteDeleteTitle => 'Xoá ghi chú?';

  @override
  String get dayNoteDeleteBody => 'Ghi chú này sẽ bị xoá khỏi Sổ.';

  @override
  String get dayNoteGoneTitle => 'Ghi chú này không còn';

  @override
  String get dayNoteGoneBody => 'Ghi chú đã bị xoá.';

  @override
  String dayNoteCardSpoken(String text) {
    return 'Ghi chú: $text';
  }

  @override
  String get dayNoteCardEditHint => 'Chạm để sửa ghi chú';

  @override
  String dayNoteCalendarSpoken(String label) {
    return '$label, có ghi chú';
  }

  @override
  String get dayNoteCalendarIconLabel => 'Có ghi chú';

  @override
  String get dayNotesEmptyTitle => 'Chưa có ghi chú';

  @override
  String get dayNotesEmptyBody =>
      'Ghi lại lý do một ngày chi khác thường, ví dụ “Sinh nhật mẹ”.';

  @override
  String get dayNotesNoMatch => 'Không có ghi chú khớp.';

  @override
  String get recordPhotos => 'Ảnh';

  @override
  String recordPhotosCount(int count) {
    return 'Ảnh · $count';
  }

  @override
  String get photoSourceTitle => 'Thêm ảnh hoá đơn';

  @override
  String get photoSourceCamera => 'Chụp ảnh';

  @override
  String get photoSourceGallery => 'Chọn từ thư viện';

  @override
  String get photoReadFailed => 'Không đọc được ảnh này.';

  @override
  String photoThumbLabel(int index, int total) {
    return 'Ảnh hoá đơn $index trên $total';
  }

  @override
  String photoRemove(int index) {
    return 'Xoá ảnh $index';
  }

  @override
  String get photoPending => 'Chờ tải';

  @override
  String get photoFailed => 'Chưa tải được';

  @override
  String get photoRetry => 'Thử lại';

  @override
  String photoRetrySpoken(int index) {
    return 'Thử tải lại ảnh $index';
  }

  @override
  String get photoLoadFailed => 'Chưa xem được ảnh. Kiểm tra kết nối.';

  @override
  String photoViewerPosition(int index, int total) {
    return 'Ảnh $index trên $total';
  }

  @override
  String get photoViewerPrevious => 'Trước';

  @override
  String get photoViewerNext => 'Sau';

  @override
  String get photoViewerSave => 'Lưu về máy';

  @override
  String get photoViewerClose => 'Đóng';

  @override
  String get photoSaved => 'Đã lưu ảnh về máy.';

  @override
  String get photoSaveFailed => 'Không lưu được ảnh.';

  @override
  String get detailPhotosTitle => 'Ảnh hoá đơn';

  @override
  String get shortcutsMenuItem => 'Phím tắt';

  @override
  String get shortcutsTitle => 'Phím tắt';

  @override
  String get skipToTable => 'Bỏ qua tới bảng Giao dịch';

  @override
  String get shortcutsRowTab => 'Tab đầu tiên: bỏ qua tới bảng Giao dịch';

  @override
  String get shortcutsRowMove => 'Sang hàng trước hoặc sau trong bảng';

  @override
  String get shortcutsRowEnds => 'Tới hàng đầu hoặc hàng cuối';

  @override
  String get shortcutsRowPage => 'Lùi hoặc tiến 10 hàng';

  @override
  String get shortcutsRowSelect => 'Chọn hoặc bỏ chọn hàng';

  @override
  String get shortcutsRowOpen => 'Mở chi tiết Giao dịch';

  @override
  String get shortcutsRowBar => 'Từ bảng tới thanh thao tác khi đang chọn';

  @override
  String get shortcutsRowClear => 'Bỏ chọn tất cả';

  @override
  String get shortcutsRowNew => 'Giao dịch mới';

  @override
  String get shortcutsRowSearch => 'Tới ô tìm';

  @override
  String get shortcutsRowSave =>
      'Lưu trong form ghi (ô ghi chú nhiều dòng: xuống dòng)';

  @override
  String get shortcutsRowSaveAny => 'Lưu từ mọi trường của form ghi';

  @override
  String get appLockHeading => 'Bảo mật';

  @override
  String get appLockRowLabel => 'Khoá app bằng PIN';

  @override
  String get appLockRowHelper =>
      'Che màn hình khi bạn rời app. Đây là màn che, không phải mã hoá.';

  @override
  String get appLockTimeoutLabel => 'Hỏi lại PIN';

  @override
  String get appLockTimeoutImmediately => 'Ngay khi quay lại app';

  @override
  String get appLockTimeoutOneMinute => 'Sau 1 phút';

  @override
  String get appLockTimeoutFiveMinutes => 'Sau 5 phút';

  @override
  String get appLockTimeoutFifteenMinutes => 'Sau 15 phút';

  @override
  String get appLockTimeoutOneHour => 'Sau 1 giờ';

  @override
  String get appLockTimeoutFourHours => 'Sau 4 giờ';

  @override
  String get appLockTimeoutOnlyWhenLeaving => 'Chỉ khi rời app';

  @override
  String get appLockBiometricLabel => 'Mở khoá bằng sinh trắc';

  @override
  String get appLockBiometricHelper =>
      'Vân tay hoặc khuôn mặt của thiết bị. PIN vẫn dùng được.';

  @override
  String get appLockBiometricFailed => 'Thiết bị này chưa bật được sinh trắc.';

  @override
  String get appLockBiometricReason => 'Mở khoá OurMoney';

  @override
  String get appLockSetupTitle => 'Bật khoá app';

  @override
  String get appLockSetupEnterPin => 'Đặt PIN từ 4 đến 6 chữ số';

  @override
  String get appLockSetupConfirmPin => 'Nhập lại PIN';

  @override
  String get appLockSetupMismatch =>
      'Hai lần nhập không giống nhau. Hãy đặt lại.';

  @override
  String get appLockSetupTimeoutTitle => 'Hỏi lại PIN sau bao lâu?';

  @override
  String get appLockSetupBiometricTitle => 'Dùng sinh trắc để mở khoá?';

  @override
  String get appLockSetupBiometricBody =>
      'Bạn vẫn có thể nhập PIN bất cứ lúc nào.';

  @override
  String get appLockSetupUseBiometric => 'Dùng sinh trắc';

  @override
  String get appLockSetupSkipBiometric => 'Không dùng';

  @override
  String get appLockSetupContinue => 'Tiếp tục';

  @override
  String get appLockSetupTurnOn => 'Bật khoá';

  @override
  String get appLockDisableTitle => 'Tắt khoá app';

  @override
  String get appLockDisablePrompt => 'Nhập PIN để tắt khoá';

  @override
  String get pinPadConfirm => 'Xác nhận';

  @override
  String get pinPadDelete => 'Xoá số cuối';

  @override
  String pinPadEntered(int count, int total) {
    return 'Đã nhập $count trên $total';
  }

  @override
  String get pinPadFieldLabel => 'PIN';

  @override
  String get pinPadBiometricKey => 'Mở khoá bằng sinh trắc';

  @override
  String get pinWrong => 'PIN không đúng';

  @override
  String pinWaiting(int seconds) {
    return 'Nhập sai nhiều lần. Thử lại sau $seconds giây.';
  }

  @override
  String get lockScreenTitle => 'Nhập PIN để mở OurMoney';

  @override
  String get lockForgotPin => 'Quên PIN?';

  @override
  String get lockForgotBody =>
      'Bạn sẽ đăng nhập lại để đặt PIN mới. Dữ liệu trên máy, kể cả Giao dịch chưa đồng bộ, được giữ nguyên.';

  @override
  String get lockForgotConfirm => 'Đăng nhập lại để đặt PIN mới';

  @override
  String get lockForgotBack => 'Quay lại';

  @override
  String get lockForgotFailed => 'Không đăng xuất được. Hãy thử lại.';

  @override
  String get reminderHeading => 'Nhắc ghi sổ';

  @override
  String get reminderRowLabel => 'Nhắc ghi sổ hằng ngày';

  @override
  String get reminderRowHelper =>
      'Một thông báo mỗi ngày vào giờ bạn chọn, cả khi mất mạng.';

  @override
  String get reminderTimeLabel => 'Giờ nhắc';

  @override
  String get reminderDeniedHelper =>
      'Thông báo của OurMoney đang bị chặn. Hãy cho phép trong cài đặt hệ thống của điện thoại, rồi quay lại để bật.';

  @override
  String get reminderSaveFailed => 'Không lưu được cài đặt';

  @override
  String get reminderNotificationTitle => 'Đến giờ ghi sổ';

  @override
  String get reminderNotificationBody =>
      'Dành ít phút ghi lại các giao dịch hôm nay nhé.';

  @override
  String get reminderNotificationAction => 'Ghi ngay';

  @override
  String get reminderWebHelper =>
      'Một thông báo mỗi ngày vào giờ bạn chọn. Có thể trễ hoặc không tới; cần mạng lúc đến giờ.';

  @override
  String get reminderDeniedWebHelper =>
      'Trình duyệt đang chặn thông báo của OurMoney. Hãy cho phép trong cài đặt trang web của trình duyệt, rồi quay lại để bật.';

  @override
  String get reminderNeedsHomeScreenHelper =>
      'Safari trên iPhone chỉ gửi nhắc cho app đã thêm vào màn hình chính. Chạm nút Chia sẻ, chọn \"Thêm vào MH chính\", rồi mở OurMoney từ màn hình chính để bật nhắc.';

  @override
  String get reminderUnsupportedBrowserHelper =>
      'Trình duyệt này không nhận được thông báo nhắc. Trên iPhone cần iOS 16.4 trở lên.';

  @override
  String get viewerCannotRecord => 'Vai trò Người xem không ghi được Giao dịch';

  @override
  String get widgetExpenseText => 'Chi';

  @override
  String get widgetIncomeText => 'Thu';

  @override
  String get widgetTransferText => 'Chuyển khoản';

  @override
  String get widgetExpenseLabel => 'Ghi Chi';

  @override
  String get widgetIncomeLabel => 'Ghi Thu';

  @override
  String get widgetTransferLabel => 'Ghi Chuyển khoản';

  @override
  String get widgetViewOnly => 'Chỉ xem';

  @override
  String widgetTemplateLabel(String name) {
    return 'Ghi theo Mẫu $name';
  }

  @override
  String widgetTotalsPeriod(String range) {
    return 'Kỳ này · $range';
  }

  @override
  String get widgetTotalsLocked => 'Mở khoá để xem';

  @override
  String widgetTotalsDescription(
    String income,
    String expense,
    String remaining,
  ) {
    return 'Thu kỳ này $income, Chi kỳ này $expense, Còn lại $remaining';
  }

  @override
  String get quickNotificationHeading => 'Ghi nhanh';

  @override
  String get quickNotificationRowLabel => 'Thông báo ghi nhanh';

  @override
  String get quickNotificationRowHelper =>
      'Hiện trên thanh thông báo để ghi một khoản mà không cần tìm app. Chỉ có tên app và ba nút, không có số tiền.';

  @override
  String get quickNotificationDeniedHelper =>
      'Thông báo của OurMoney (hoặc kênh Ghi nhanh) đang bị chặn. Hãy cho phép trong cài đặt hệ thống, rồi quay lại để bật.';

  @override
  String get quickNotificationOpenSettings => 'Mở cài đặt hệ thống';

  @override
  String get quickNotificationBody => 'Chạm để ghi một khoản';

  @override
  String get quickTileLabel => 'Ghi Chi';

  @override
  String get quickTileRowLabel => 'Thêm ô vào Cài đặt nhanh';

  @override
  String get quickTileRowHelper =>
      'Kéo bảng Cài đặt nhanh xuống và chạm ô Ghi Chi để mở form ghi Chi.';

  @override
  String get quickTileManualTitle => 'Thêm ô Ghi Chi';

  @override
  String get quickTileManualBody =>
      'Kéo bảng Cài đặt nhanh xuống, chạm biểu tượng bút chì (Sửa), tìm ô \"Ghi Chi\" rồi kéo nó vào bảng.';

  @override
  String get quickTileManualClose => 'Đã hiểu';

  @override
  String get announcementHeading => 'Thông báo';

  @override
  String get announcementRowLabel => 'Thông báo từ OurMoney';

  @override
  String get announcementRowHelper =>
      'Tin mới và ưu đãi từ OurMoney. Không chứa dữ liệu sổ của bạn.';

  @override
  String get announcementPermissionNeeded =>
      'Cần cho phép thông báo để nhận tin từ OurMoney';

  @override
  String get announcementPermissionExplain =>
      'OurMoney cần quyền thông báo để gửi tin mới và ưu đãi. Thông báo không chứa dữ liệu sổ của bạn.';

  @override
  String get announcementPermissionLater => 'Để sau';

  @override
  String get announcementPermissionContinue => 'Tiếp tục';

  @override
  String get announcementChannelName => 'Thông báo chung';

  @override
  String announcementBannerSemantics(String title, String body) {
    return 'Thông báo từ OurMoney. $title. $body';
  }

  @override
  String get announcementDismiss => 'Ẩn thông báo';

  @override
  String get announcementNeedsHomeScreenHelper =>
      'Safari trên iPhone chỉ gửi thông báo cho app đã thêm vào màn hình chính. Hãy thêm OurMoney vào màn hình chính và mở từ đó. Banner ở Home vẫn hiện.';

  @override
  String get announcementUnsupportedBrowserHelper =>
      'Trình duyệt này không nhận được thông báo đẩy. Trên iPhone cần iOS 16.4 trở lên. Banner ở Home vẫn hiện.';

  @override
  String get announcementDeniedHelper =>
      'Thông báo đang bị chặn với OurMoney. Hãy cho phép trong cài đặt hệ thống của điện thoại, rồi quay lại để bật.';

  @override
  String get announcementDeniedWebHelper =>
      'Thông báo đang bị chặn với OurMoney trong trình duyệt. Hãy cho phép trong cài đặt trang của trình duyệt, rồi quay lại để bật.';

  @override
  String get settingsIncomeExpenseColorsRow => 'Màu Thu/Chi';

  @override
  String get incomeExpenseColorsTitle => 'Màu Thu/Chi';

  @override
  String get incomeExpenseColorsDefaultLabel => 'Mặc định';

  @override
  String get incomeExpenseColorsPairGreenRed => 'Thu xanh lá, Chi đỏ';

  @override
  String get incomeExpenseColorsPairBlueRed => 'Thu xanh dương, Chi đỏ';

  @override
  String get incomeExpenseColorsPairRedGreen => 'Thu đỏ, Chi xanh lá';

  @override
  String get incomeExpenseColorsPairTealOrange => 'Thu xanh ngọc, Chi cam';

  @override
  String get incomeExpenseColorsPairBlueOrange => 'Thu xanh dương, Chi cam';

  @override
  String get incomeExpenseColorsReset => 'Khôi phục mặc định';

  @override
  String get settingsBookOpeningViewRow => 'Màn mở đầu của Sổ';

  @override
  String get settingsWidgetOpacityRow => 'Độ trong suốt widget';

  @override
  String get settingsClearNoteSuggestionsRow => 'Xoá gợi ý ghi chú';

  @override
  String get settingsClearNoteSuggestionsMessage =>
      'Việc này chỉ xoá các gợi ý ghi chú của riêng bạn. Ghi chú trên các giao dịch và gợi ý của thành viên khác không bị xoá. Ô Ghi chú sẽ gợi ý lại từ các ghi chú bạn dùng sau đó.';

  @override
  String get settingsClearNoteSuggestionsConfirm => 'Xoá gợi ý';

  @override
  String get settingsAiConnectionsRow => 'Kết nối AI';

  @override
  String get aiConnectionsTitle => 'Kết nối AI';

  @override
  String get aiConnectionsEnableLabel => 'Cho phép kết nối AI trong Hộ';

  @override
  String get aiConnectionsEnableHelper =>
      'Khi bật, mỗi Thành viên có thể nối AI của mình để đọc sổ trong phạm vi người đó được thấy. Khi tắt, mọi kết nối của Hộ dừng ngay.';

  @override
  String get aiConnectionsOwnerOnly => 'Chỉ Chủ hộ bật hoặc tắt được.';

  @override
  String get aiConnectionsOffMessage =>
      'Kết nối AI đang tắt trong Hộ này. Nhờ Chủ hộ bật để tạo mã kết nối.';

  @override
  String get aiConnectionsCreate => 'Tạo mã kết nối';

  @override
  String get aiConnectionsListHeading => 'Kết nối của bạn';

  @override
  String get aiConnectionsEmpty => 'Bạn chưa có kết nối nào.';

  @override
  String get aiConnectionsLoading => 'Đang tải kết nối…';

  @override
  String get aiConnectionsRetry => 'Thử lại';

  @override
  String aiConnectionsExpires(String date) {
    return 'Hết hạn $date';
  }

  @override
  String aiConnectionsLastUsed(String date) {
    return 'Dùng lần cuối $date';
  }

  @override
  String get aiConnectionsNeverUsed => 'Chưa dùng';

  @override
  String get aiConnectionsRevoke => 'Thu hồi';

  @override
  String get aiConnectionsRevokeTitle => 'Thu hồi kết nối này?';

  @override
  String get aiConnectionsRevokeMessage =>
      'AI dùng mã này sẽ không đọc được sổ nữa. Việc này không hoàn tác được.';

  @override
  String get aiConnectionsConsentTitle => 'Dữ liệu sổ đi tới nhà cung cấp AI';

  @override
  String get aiConnectionsConsentBody =>
      'Khi bạn nối một AI (ví dụ Claude), dữ liệu sổ mà bạn được thấy (Tài khoản tiền, Danh mục, Giao dịch, kể cả ghi chú) sẽ được gửi tới nhà cung cấp AI do bạn chọn, theo chính sách của họ. OurMoney không kiểm soát dữ liệu sau khi đã gửi. Bạn có thể thu hồi kết nối bất cứ lúc nào.';

  @override
  String get aiConnectionsConsentAccept => 'Đồng ý và tiếp tục';

  @override
  String get aiConnectionsNameTitle => 'Tạo mã kết nối';

  @override
  String get aiConnectionsNameLabel => 'Tên kết nối';

  @override
  String get aiConnectionsNameHint => 'Claude trên laptop';

  @override
  String get aiConnectionsLifetimeLabel => 'Hạn dùng';

  @override
  String aiConnectionsLifetimeDays(int count) {
    return '$count ngày';
  }

  @override
  String get aiConnectionsCreateConfirm => 'Tạo mã';

  @override
  String get aiConnectionsLimitReached =>
      'Bạn đã có tối đa 5 kết nối còn hiệu lực. Thu hồi một kết nối rồi tạo lại.';

  @override
  String get aiConnectionsRevealTitle => 'Mã kết nối của bạn';

  @override
  String get aiConnectionsRevealWarning =>
      'Mã chỉ hiện một lần. Đóng cửa sổ này là không xem lại được. Đừng chia sẻ mã cho ai.';

  @override
  String get aiConnectionsCopy => 'Sao chép';

  @override
  String get aiConnectionsCopied => 'Đã sao chép';

  @override
  String get aiConnectionsClaudeCodeHeading => 'Claude Code';

  @override
  String get aiConnectionsClaudeCodeHelp => 'Chạy lệnh này trong terminal:';

  @override
  String get aiConnectionsClaudeDesktopHeading => 'Claude Desktop';

  @override
  String get aiConnectionsClaudeDesktopHelp =>
      'Thêm vào tệp claude_desktop_config.json, mục mcpServers:';

  @override
  String get aiConnectionsDone => 'Xong';

  @override
  String proposalBannerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count đề xuất từ AI đang chờ',
    );
    return '$_temp0';
  }

  @override
  String get proposalsTitle => 'Đề xuất từ AI';

  @override
  String get proposalsRowLabel => 'Đề xuất từ AI';

  @override
  String get proposalsEmpty => 'Không có đề xuất nào đang chờ.';

  @override
  String get proposalActionCreate => 'Thêm';

  @override
  String get proposalActionEdit => 'Sửa';

  @override
  String get proposalActionDelete => 'Xoá';

  @override
  String proposalSource(String app, String time) {
    return '$app · $time';
  }

  @override
  String get proposalSourceUnknownApp => 'Ứng dụng AI';

  @override
  String get proposalConfirm => 'Xác nhận';

  @override
  String get proposalDismiss => 'Bỏ';

  @override
  String get proposalEditFields => 'Sửa trước khi lưu';

  @override
  String get proposalConfirmAll => 'Xác nhận tất cả';

  @override
  String get proposalReviewed => 'Tôi đã xem lại';

  @override
  String get proposalChangedWarning =>
      'Giao dịch này đã được sửa sau khi AI đề xuất. Xem lại bản hiện tại trước khi xác nhận.';

  @override
  String get proposalCurrentLabel => 'Hiện tại';

  @override
  String get proposalBlockTargetGone =>
      'Giao dịch này đã bị xoá, không áp dụng được.';

  @override
  String get proposalBlockNoPermission =>
      'Bạn không còn quyền ghi hoặc sửa giao dịch này.';

  @override
  String get proposalBlockAccountGone =>
      'Tài khoản tiền trong đề xuất không còn dùng được.';

  @override
  String get proposalBlockCategoryGone =>
      'Danh mục trong đề xuất không còn dùng được.';

  @override
  String get proposalBlockInvalid => 'Đề xuất này không hợp lệ.';

  @override
  String get proposalDismissedSnack => 'Đã bỏ đề xuất';

  @override
  String get proposalUndo => 'Hoàn tác';

  @override
  String get proposalSaved => 'Đã lưu';

  @override
  String proposalConfirmAllDone(int count) {
    return 'Đã lưu $count đề xuất.';
  }

  @override
  String proposalConfirmAllPartial(int done, int skipped) {
    return 'Đã lưu $done đề xuất, còn $skipped đề xuất chưa áp.';
  }

  @override
  String get proposalEditTitle => 'Sửa đề xuất';

  @override
  String get proposalEditDone => 'Xong';

  @override
  String get proposalAmountInvalid => 'Số tiền không hợp lệ';

  @override
  String get proposalDeleteSummary => 'Xoá giao dịch này';

  @override
  String editHistoryViaAi(String action) {
    return '$action (qua AI)';
  }

  @override
  String get aiConnectionsOauthLabel => 'claude.ai';

  @override
  String get mcpAuthorizeTitle => 'Kết nối ứng dụng AI';

  @override
  String get mcpAuthorizeLoading => 'Đang tải yêu cầu…';

  @override
  String mcpAuthorizeIntro(String app) {
    return '$app muốn kết nối với sổ OurMoney của bạn.';
  }

  @override
  String mcpAuthorizeRedirect(String host) {
    return 'Sau khi chọn, bạn được chuyển về $host.';
  }

  @override
  String get mcpAuthorizeHouseholdLabel => 'Hộ';

  @override
  String get mcpAuthorizePermissionsHeading => 'Ứng dụng này sẽ có thể';

  @override
  String get mcpAuthorizeScopeRead => 'Đọc sổ trong phạm vi bạn xem được';

  @override
  String get mcpAuthorizeScopePropose =>
      'Đề xuất thay đổi, bạn xác nhận trong OurMoney';

  @override
  String get mcpAuthorizeWarning =>
      'Chỉ cho phép nếu bạn vừa bấm kết nối từ ứng dụng AI của mình.';

  @override
  String get mcpAuthorizeAllow => 'Cho phép';

  @override
  String get mcpAuthorizeDeny => 'Từ chối';

  @override
  String get mcpAuthorizeDisabled =>
      'Kết nối AI đang tắt trong Hộ này. Nhờ Chủ hộ bật rồi thử lại.';

  @override
  String get mcpAuthorizeNoHousehold =>
      'Bạn chưa ở trong Hộ nào. Hãy tạo hoặc tham gia một Hộ trước.';

  @override
  String get mcpAuthorizeExpired =>
      'Yêu cầu này đã hết hạn hoặc đã được dùng. Hãy bắt đầu kết nối lại từ ứng dụng AI.';

  @override
  String get mcpAuthorizeDoneAllowed =>
      'Đã cho phép. Quay lại ứng dụng AI của bạn.';

  @override
  String get mcpAuthorizeDoneDenied => 'Bạn đã từ chối kết nối.';

  @override
  String get mcpAuthorizeOpenApp => 'Mở ứng dụng AI';

  @override
  String get mcpAuthorizeGoHome => 'Về OurMoney';

  @override
  String segmentedControlSelectedSpoken(String name, int index, int count) {
    return '$name, đã chọn, $index trên $count';
  }

  @override
  String segmentedControlItemSpoken(String name, int index, int count) {
    return '$name, $index trên $count';
  }

  @override
  String get dangerZoneTitle => 'Vùng nguy hiểm';

  @override
  String get householdSettingsPeriodGroup => 'Kỳ và tuần';

  @override
  String get householdSettingsBookGroup => 'Ghi sổ';

  @override
  String get householdSettingsCurrencyGroup => 'Tiền tệ';

  @override
  String get dangerZoneLeaveHouseholdConsequence =>
      'Bạn mất quyền xem sổ của Hộ này. Quỹ riêng của bạn ở đây bị xoá.';

  @override
  String get dangerZoneDeleteHouseholdConsequence =>
      'Xoá Hộ và toàn bộ dữ liệu của mọi Thành viên. Không hoàn tác được.';

  @override
  String get dangerZoneDeleteAccountConsequence =>
      'Xoá hẳn tài khoản đăng nhập và dữ liệu của bạn. Không hoàn tác được.';
}
