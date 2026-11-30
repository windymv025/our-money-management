---
title: 'Story 2.8: Dữ liệu Hộ đồng bộ nhanh và xem được khi mất mạng'
type: 'feature'
created: '2026-11-30'
baseline_revision: '2df8fd3a284817de846e8db4df9be873429aa718'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-2-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Chưa đo NFR-2 (≤ 5 giây ở 95% lần đo) trên `dev` bằng hai thiết bị thật; story chỉ đo một lần mỗi loại thay đổi trên Emulator trong automation test.
    evidence: |-
      Phiên tự động không được chạy test trên `dev`. Đo đổi Vai trò và vào Hộ trên `dev` còn cần deploy các Command của Story 2.4–2.7 (`firebase deploy --only functions --project dev`). Cách đo ghi ở `docs/firebase-environments.md`, mục "Live sync and offline (Story 2.8)".
    location: >-
      docs/firebase-environments.md
    severity: medium
  - summary: >-
      `clearLeftovers` lúc khởi động (web) không có giới hạn thời gian; nếu `clearPersistence` treo thì trang trắng, không vào app.
    evidence: |-
      Chưa kiểm chứng (maybe-false). JS SDK có thể chờ `deleteDatabase` khi tab khác còn mở kết nối IndexedDB; nhưng persistence của tab kia thường tự đóng khi nhận `versionchange` (newVersion null), nên có thể không bao giờ treo. Kiểm bằng hai tab Chrome: tab A giữ app đã đăng nhập, tab B khởi động khi còn dấu `ourmoney.pending_cache_clear`. Nếu treo thì bọc `.timeout(backendInitTimeout, onTimeout: () => false)`.
    location: >-
      lib/app/bootstrap.dart
    severity: medium (unverified)
  - summary: >-
      Thu hồi Lời mời lúc offline được báo "sẽ thu hồi khi có mạng", nhưng lần ghi chờ đó có thể bị xoá khi đăng xuất hay rời Hộ (`clear`), vì cổng đếm thay đổi chờ vẫn luôn là 0; Lời mời khi đó vẫn dùng được tới khi hết hạn.
    evidence: |-
      Có từ Story 2.3 (thu hồi xếp hàng sau 10 giây); Story 2.8 chỉ trả lời ngay. Cổng đếm là bản tạm tới outbox ở Story 3.3b; khi đó nên đếm cả lần ghi Firestore chờ, hoặc báo ở S36.
    location: >-
      lib/data/firestore/firestore_members_repository.dart (revokeInvite)
    severity: low
  - summary: >-
      `LocalStorageCacheClearMarker` (web) chưa có test chạy trên `localStorage` thật.
    evidence: |-
      Repo chưa có lane unit test chạy trong trình duyệt (không có `TestOn`/`--platform chrome`); test dùng marker giả. Kiểm tay "Web, two tabs" ở `docs/firebase-environments.md`. Khi có lane trình duyệt, thêm test set/isSet/unset.
    location: >-
      lib/data/firestore/cache_clear_marker_web.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** Mọi màn Hộ đã đọc bằng listener nên thay đổi của người khác tự hiện, nhưng chưa có gì chứng minh, và app chưa dùng được khi mất mạng như FR-20/NFR-1 đòi:
- web chỉ có cache Firestore bộ nhớ, nên mở lại offline là về S2 (deferred của 1.8, 1.9);
- Android dùng cache mặc định giới hạn 100 MB, trái AD-2 ("không giới hạn");
- không có tín hiệu mạng nào, nên không có `offline-banner`;
- Command chỉ báo "Cần mạng" khi SDK lỗi; tạo Lời mời offline chờ 10 giây rồi để lại một lần ghi chờ;
- Home chưa có chỗ trạng thái đồng bộ.

**Approach:**
- Bật cache persistent không giới hạn ở mọi nền tảng (web: nhiều tab). Trên web, bước dọn cache khi đăng xuất hay rời Hộ mà lỗi (còn tab khác) thì để lại dấu, và dọn lại ở lần khởi động sau.
- Thêm cổng `ConnectivityService` (adapter `connectivity_plus`). Nó nuôi:
  - `offline-banner` dưới top-app-bar ở mọi màn;
  - một lời thông báo cho trình đọc màn hình mỗi lần đổi;
  - bước kiểm trước mỗi Command: offline thì trả `NetworkRequiredFailure` ngay.
- Thêm dòng trạng thái đồng bộ ở đầu Home.
- Automation test đo đồng bộ (≤ 5 giây) và mở lại app offline trên Emulator.

## Boundaries & Constraints

**Always:**
- **Cache (AD-2):** `FirebaseBackendInitializer.initialize` đặt `FirebaseFirestore.instance.settings = firestoreCacheSettings` ngay sau `Firebase.initializeApp`, **trước** `_useEmulator` (trên web `useFirestoreEmulator` tạo instance). Hằng `firestoreCacheSettings` = `Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED, webPersistentTabManager: WebPersistentMultipleTabManager())`.
  - "Máy dùng chung" (`_useSharedDeviceSettings`) không đổi: setter của `cloud_firestore` gộp settings, nên cache bộ nhớ vẫn thắng nếu instance chưa được tạo.
  - Trên Emulator web, instance đã được tạo lúc khởi động, nên "Máy dùng chung" không đổi được cache ở đó. Chỉ là khác biệt của môi trường test: sửa comment "Nothing reads Firestore before sign-in…" ở `integration_test/app_test.dart` và ghi ở docs.
- **Dọn cache trên web nhiều tab (AD-15, deferred của 1.8):**
  - `LocalDataRepository` thêm `Future<bool> clearLeftovers()`: không throw, trả `true` khi vừa dọn xong phần còn sót và cần tải lại trang.
  - `FirestoreLocalDataRepository` nhận `CacheClearMarker` (interface: `bool get isSet`, `set()`, `unset()`). Mặc định chọn lúc biên dịch: web dùng `localStorage['ourmoney.pending_cache_clear']`, nền khác no-op.
  - `clear()` lỗi trên web → `marker.set()` (vẫn báo lỗi như cũ, chỉ mã).
  - `clearLeftovers()`: chưa có dấu → `false`. Có dấu → `clearPersistence()` (instance chưa chạy). Thành công → `unset()`, trả `true`. Lỗi → giữ dấu, báo `ClearLocalDataFailedError(code)`, trả `false`.
  - `bootstrap` tạo repository trước `runApp`, `await clearLeftovers()`; trả `true` thì gọi `reloadPage()` và không `runApp`. Tải lại để "Máy dùng chung" vẫn chọn được cache bộ nhớ.
  - Provider `signedOutElsewhereProvider` (keepAlive, `lib/presentation/auth/signed_out_elsewhere.dart`), được `OurMoneyApp` kích hoạt bằng `ref.listen`, tải lại trang (`pageReloaderProvider`) khi cả bốn điều sau đúng:
    - đang ở web (`isWebProvider`);
    - `authStateProvider` đi từ có người dùng sang `null`;
    - `signOutControllerProvider` là `idle`;
    - `householdExitControllerProvider` không ở `cleaning`.
    
    Mục đích: tab kia nhả cache và dọn lại khi khởi động.
- **Cổng mạng:** `lib/services/connectivity_service.dart`:
  - `abstract interface class ConnectivityService`:
    - `Stream<bool> watchOnline()`: giá trị hiện tại trước, rồi mỗi lần đổi; không lỗi.
    - `Future<bool> isOnline()`: `true` khi không biết.
  - `AlwaysOnlineConnectivityService` (mặc định của provider và test).
  - Adapter `lib/services/impl/connectivity/connectivity_plus_service.dart` (`connectivity_plus: ^7.3.2`).
    - Hàm thuần `isOnlineFrom(List<ConnectivityResult>)`: `false` chỉ khi danh sách khác rỗng và toàn `none`.
    - Lỗi plugin → `true`.
    - `watchOnline` dùng `distinct()`.
  - `providers.dart`:
    - `connectivityServiceProvider` (keepAlive, mặc định `AlwaysOnlineConnectivityService`);
    - `isOnlineProvider` (keepAlive `Stream<bool>`).
  - `bootstrap` tạo một `ConnectivityPlusService`, override provider và truyền nó vào các repository.
- **Kiểm trước Command (AD-5):** `FirestoreHouseholdRepository`, `FirestoreMembersRepository`, `FirestoreConsentRepository` nhận `ConnectivityService? connectivity` (`null` = không kiểm). `connectivity.isOnline()` là `false` thì:
  - `create`, `checkInvite`/`redeemInvite`, `changeRole`, `transferOwnership`, `removeMember`, `leaveHousehold`, `record`: trả `Err(NetworkRequiredFailure())` ngay, không gọi callable, không báo `reporter`;
  - `createInvite`: trả `NetworkRequiredFailure` ngay, không ghi;
  - `revokeInvite`: vẫn ghi (Firestore xếp hàng), không chờ xác nhận, trả `Ok(WriteAck.queued)` ngay (UI hiện `inviteRevokeQueued`).
  - Không đổi ánh xạ lỗi SDK đang có.
- **`OfflineBanner`** (`lib/presentation/sync/offline_banner.dart`, ConsumerWidget): chỉ hiện khi `isOnlineProvider` có giá trị `false`, không thì `SizedBox.shrink()`.
  - Hình: DESIGN `offline-banner`: nền `surfaceContainerHighest`, chữ và icon `onSurface`, icon `Icons.cloud_off`, `AppTypography.labelLg`, `minHeight` 40, padding `spaceSm`/`spaceMd`, khoảng icon–chữ `spaceSm`. Rộng hết khung, chữ xuống dòng khi cỡ chữ lớn. Không màu amber, không chặn thao tác.
  - Chuỗi `offlineBanner`: vi "Offline · sẽ đồng bộ khi có mạng", en "Offline · will sync when you're back online".
  - Semantics: `container: true`, nhãn là chuỗi đó, **không** `liveRegion` (lời thông báo do announcer lo).
- **Chỗ đặt banner:**
  - `AppTopBar`: ngay dưới thanh, trong cùng nền (gồm `DestinationPage` compact/medium, `FullScreenPage`, `AuthPage` có tiêu đề).
  - `DestinationPage` expanded: con đầu tiên của `SafeArea`, phía trên heading, rộng hết vùng nội dung.
  - `AuthPage` không tiêu đề (S1), `SplashScreen`, hai màn của `HouseholdExitGate`: đầu `SafeArea`, phía trên nội dung.
- **`ConnectivityAnnouncer`** (`lib/presentation/sync/connectivity_announcer.dart`): đặt trong `app.dart` `builder`, `RoleChangeSnackbar(ConnectivityAnnouncer(UpdateRequiredGate(HouseholdExitGate(child))))`.
  - Nghe `isOnlineProvider`. Giá trị đầu tiên chỉ thông báo khi là `false`. Sau đó mỗi lần giá trị đổi thì thông báo đúng một lần qua `SemanticsService.sendAnnouncement(View.of(context), …, Directionality.of(context))`: `offlineBanner` khi mất mạng, `onlineAgainAnnouncement` khi có lại (vi "Đã có mạng", en "Back online").
- **Trạng thái đồng bộ (UX-DR384):**
  - Tách viên pill trong `SidebarFooter` (`app_sidebar_nav.dart:285-326`) thành `PendingSyncPill(label)` (`lib/presentation/sync/pending_sync_pill.dart`). Sidebar dùng lại nó, hình không đổi; pill có `Semantics(container: true, label)`.
  - `HomeBody`: con đầu của `Column` là `PendingSyncPill(l10n.homePendingSyncCount(n))` (vi plural "{count} Giao dịch chờ đồng bộ", en "{count} transactions waiting to sync"), chỉ khi `pendingChangeCountProvider` > 0.
  - 0, đang tải hay lỗi → không có gì. Không bao giờ có câu kiểu "đã cập nhật tất cả".
- **Đồng bộ trực tiếp:** giữ mọi đọc dữ liệu Hộ bằng listener (`snapshots`), không thêm `get()` hay `Source`. Thay đổi của người khác hiện lên không kèm snackbar hay thông báo (snackbar đổi Vai trò của chính mình ở 2.6 giữ nguyên).
- Chuỗi chỉ qua ARB `vi` + `en`, bản vi có `@description`. Chỉ `lib/data/` và `lib/services/impl/` import SDK. `domain/` thuần Dart. Không log hay báo lỗi kèm tên hay trạng thái mạng của người dùng.

**Never:**
- Không làm màn Danh mục (S30, Story 3.6) hay Cài đặt Hộ (S23); không thêm repository Danh mục. Xem Design Notes.
- Không đổi `firestore.rules`, Command hay `functions/`. Không đổi timeout của callable. Không thêm outbox (3.3b).
- Không dùng `Source.cache`/`GetOptions`, không chặn đọc khi offline. Không thêm `includeMetadataChanges` mới.
- Không deploy, không chạy test trên `dev`/`prod`, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đổi Vai trò ở máy khác | Chủ hộ ở S21; server đổi `role` của Mai | hàng Mai hiện "Người xem" trong ≤ 5 giây, không snackbar | — |
| Thành viên mới | server thêm `members/{uid}` `active` | hàng mới hiện ở S21 trong ≤ 5 giây | — |
| Lời mời mới | server thêm `invites/{id}` | danh sách Lời mời đang chờ có dòng mới trong ≤ 5 giây | — |
| Mất mạng | `watchOnline` → `false` | banner hiện dưới top bar (expanded: đầu nội dung); trình đọc màn hình nghe "Offline · sẽ đồng bộ khi có mạng" một lần | — |
| Có mạng lại | `false` → `true` | banner ẩn; nghe "Đã có mạng" một lần | — |
| Mở lại offline | đã mở Hộ online; mạng tắt; app dựng lại | vào Home của Hộ, S21 có đủ Thành viên, Period card theo `settings/period`, có banner | — |
| Command offline | `isOnline()` = `false`; tạo Hộ, nhận Lời mời, đổi Vai trò, chuyển quyền, xoá, rời, đồng ý | "Cần mạng để …" + "Thử lại" ngay, không gọi callable | "Thử lại" gửi lại |
| Tạo Lời mời offline | như trên | `inviteNetworkRequired` ngay, Emulator không có Lời mời mới | "Thử lại" |
| Thu hồi offline | như trên | snackbar `inviteRevokeQueued` ngay; ghi khi có mạng | — |
| Số chờ | `pendingChangeCount` = 0 / 2 | Home và sidebar không có gì / "2 Giao dịch chờ đồng bộ" và "2 thay đổi chờ đồng bộ" | — |
| Web, đăng xuất khi có tab khác | `clearPersistence` lỗi `failed-precondition` | để lại dấu; tab kia thấy đăng xuất thì tải lại; lần khởi động sau dọn được thì xoá dấu và tải lại một lần | lỗi chỉ báo mã |
| Plugin mạng lỗi / chưa biết | lỗi hoặc danh sách rỗng | coi là có mạng: không banner, không chặn Command | — |

</intent-contract>

## Code Map

- `lib/services/impl/firebase/firebase_backend_initializer.dart` (:76-90 `initialize`, :94-115 `_useEmulator`) -- đặt `firestoreCacheSettings` giữa `initializeApp` và `_useEmulator`, ở cả hai nhánh.
- `lib/services/impl/firebase/firebase_auth_service.dart` (:305-311 `_useSharedDeviceSettings`) -- giữ nguyên; comment nêu rằng settings được gộp.
- Plugin để tham khảo, không sửa:
  - `cloud_firestore-7.2.0/lib/src/firestore.dart:272` (setter gộp `copyWith`);
  - `cloud_firestore_web-5.9.0/lib/cloud_firestore_web.dart:41-48` (instance lười), `:89` (`useEmulator` tạo instance), `:169-195` (tab manager).
- `lib/data/firestore/firestore_local_data_repository.dart` -- `clear` + báo lỗi; thêm `CacheClearMarker`, `clearLeftovers`. Khuôn import có điều kiện: `lib/app/page_reload.dart`, `page_reload_web.dart`, `page_reload_stub.dart`.
- `lib/domain/sync/local_data_repository.dart` -- port; thêm `clearLeftovers`. `test/support/fake_local_data_repository.dart`: thêm `leftovers` (giá trị trả) và đếm số lần gọi.
- `lib/app/bootstrap.dart` (:116-170) -- tạo `ConnectivityPlusService` và local data repository trước `runApp`; truyền `connectivity:` vào ba repository; `clearLeftovers` rồi `reloadPage`. Thêm tham số `ConnectivityService? connectivity` để test.
- `lib/app/providers.dart` (:68 `isWeb`, :472-481 khuôn provider pending, :486 local data, :500 `pageReloader`) -- thêm `connectivityServiceProvider`, `isOnlineProvider`.
- `lib/services/push_service.dart`, `lib/services/feature_flags.dart` -- khuôn interface + bản mặc định của `lib/services/`.
- Ba repository, đều thêm tham số `connectivity` vào hàm dựng:
  - `lib/data/firestore/firestore_household_repository.dart`: :371 hàm dựng, :470 `create`, :500 `_redeem`;
  - `lib/data/firestore/firestore_members_repository.dart`: :311 hàm dựng; :399 `createInvite`, :423 `revokeInvite`, :257 `awaitServerAck`, :482 `_callMemberCommand`;
  - `lib/data/firestore/firestore_consent_repository.dart`: :129 hàm dựng, :231 `record`.
- Test hiện có của repository: `test/data/firestore/firestore_*_repository_test.dart` (`_FakeFunctions`/`_FakeCallable`). Thêm `FakeConnectivityService` ở `test/support/fake_connectivity_service.dart` (`online` đặt được, `StreamController` broadcast, đếm `isOnline`).
- `lib/presentation/shell/app_top_bar.dart` (:57-118 `build`) -- `Column(mainAxisSize: min)` gồm thanh rồi `OfflineBanner`, trong `ColoredBox`. `preferredSize` không đổi (body đã đệm theo chiều cao thật).
- `lib/presentation/shell/destination_page.dart` (:62-89 nhánh expanded) -- banner trên heading.
- `lib/presentation/auth/auth_page.dart` (:28-60), `lib/presentation/splash/splash_screen.dart`, `lib/presentation/household/household_exit_gate.dart` (:70 `Scaffold`) -- banner ở đầu.
- `lib/presentation/shell/app_sidebar_nav.dart` (:31 `pendingPillIconSize`, :257 `SidebarFooter`, :285-326 pill) -- tách `PendingSyncPill`.
- `lib/presentation/home/home_body.dart` (:61-69 `Column`, con đầu `_SectionHeading`) -- thêm pill.
- `lib/app/app.dart` (:76-98 `build`, `builder`) -- thêm `ConnectivityAnnouncer`; `ref.listen(signedOutElsewhereProvider, (_, _) {})` để kích hoạt.
- `lib/presentation/auth/sign_out_controller.dart` (`SignOutPhase`), `lib/presentation/household/household_exit_controller.dart` (phase `cleaning`) -- trạng thái cho `signedOutElsewhereProvider`.
- `lib/presentation/common/write_access_gate.dart` (:71) -- khuôn band; `test/presentation/common/write_access_gate_test.dart` (:134-156) -- khuôn test semantics, màu, thứ tự dọc.
- `test/support/shell_harness.dart` (:48-132 `pumpShell`, đã có tham số `pendingChanges`) -- thêm tham số `connectivity`. Các test pump `AppTopBar`/`AuthPage`/`SplashScreen` không có `ProviderScope` thì bọc thêm `ProviderScope`.
- Golden: `test/presentation/shell/shell_golden_test.dart` (:13 `goldenPlatforms`, đường dẫn `goldens/${Platform.operatingSystem}/…`). Golden hiện có không đổi vì lúc có mạng banner ẩn.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- dùng lại `pendingSyncCount`, các key `*NetworkRequired`, `inviteRevokeQueued`. Thêm `offlineBanner`, `onlineAgainAnnouncement`, `homePendingSyncCount`.
- `integration_test/app_test.dart`:
  - :161-211 `AppRestartScope` + overrides, nơi thêm `connectivityServiceProvider` và `connectivity:` cho ba repository;
  - :646-656 khối `_joinWithInviteLink`. Sau khối này, cả Android lẫn web đều ở S21 của "Nhà E2E", danh sách Lời mời trống;
  - helper: :1116 `_setRole`, :1821 `_setStatus` (khuôn PATCH REST), :1908 `_readDocument`, :1299 `_readInvites`, :1191 `_pumpUntilFound` (có `timeout`), `takeScreenshot`;
  - các chỗ đếm `reloads`/`restartReloads` phải giữ đúng khi có `signedOutElsewhereProvider` (luồng gọi thẳng `FirebaseAuth.instance.signOut()` chỉ chạy trên Android, nơi provider không làm gì).
- Schema để seed bằng REST: `members/{uid}` theo `functions/test/support/members.ts` (`seedHousehold`) và parser trong `firestore_members_repository.dart`; `invites/{id}` theo payload của `createInvite` (:399).
- `docs/firebase-environments.md` -- thêm mục sau "Removing members and leaving (Story 2.7)" (:326); sửa câu offline ở "Installable web app (Story 1.9)" (:476) và đoạn nhiều tab ở "Sign-out (Story 1.8)" (:386).

## Tasks & Acceptance

**Execution:**
- `pubspec.yaml` -- `flutter pub add connectivity_plus` (đã thử: resolve 7.3.2). Kiểm `flutter build apk`/web không cần quyền thêm (plugin tự gộp `ACCESS_NETWORK_STATE`).
- `lib/services/connectivity_service.dart`, `lib/services/impl/connectivity/connectivity_plus_service.dart` (mới), `providers.dart` -- như Always.
- `firebase_backend_initializer.dart` -- `firestoreCacheSettings` và thứ tự đặt.
- `local_data_repository.dart`, `firestore_local_data_repository.dart` + `cache_clear_marker{,_web,_stub}.dart` (mới, `lib/data/firestore/`), `bootstrap.dart` -- dọn lại phần còn sót trên web.
- `lib/presentation/auth/signed_out_elsewhere.dart` (mới), `app.dart` -- như Always.
- Ba repository Firestore -- kiểm trước Command như Always.
- `lib/presentation/sync/offline_banner.dart`, `connectivity_announcer.dart`, `pending_sync_pill.dart` (mới); `app_top_bar.dart`, `destination_page.dart`, `auth_page.dart`, `splash_screen.dart`, `household_exit_gate.dart`, `app_sidebar_nav.dart`, `home_body.dart` -- như Always.
- ARB `vi`/`en` -- ba key mới. Chạy `flutter pub get` (sinh `lib/l10n/gen/`), rồi `dart run build_runner build`.
- Unit test:
  - `test/services/impl/connectivity_plus_service_test.dart`: `isOnlineFrom` (wifi, mobile, vpn, `[none]`, rỗng, `[none, wifi]`).
  - `test/services/impl/firebase_backend_initializer_test.dart` (hoặc file test sẵn có): `firestoreCacheSettings` có persistent, không giới hạn, nhiều tab.
  - `firestore_local_data_repository_test.dart`: `clear` lỗi → web đặt dấu, nền khác không; `clearLeftovers` không dấu / dọn được / dọn lỗi (giữ dấu, báo mã).
  - `test/app/bootstrap_test.dart`: `clearLeftovers` `true` → tải lại, không `runApp`; `false` → chạy app.
  - Ba repository: offline → `NetworkRequiredFailure`, callable không được gọi, `reporter` không nhận gì; `createInvite` không ghi; `revokeInvite` ghi và trả `queued` ngay; `connectivity` `null` hoặc online → như cũ.
  - `test/presentation/auth/signed_out_elsewhere_test.dart`: web + người dùng → `null` khi `idle` → tải lại một lần; đang đăng xuất / đang `cleaning` / Android / lần đầu đã là `null` → không.
- Widget test:
  - `test/presentation/sync/offline_banner_test.dart`:
    - offline thì có chuỗi và icon, online / đang tải thì không;
    - màu nền `surfaceContainerHighest`; nằm dưới top bar (dy), expanded trên heading;
    - semantics có nhãn, không live region;
    - 360 px + chữ 200% không tràn; vi/en.
  - `connectivity_announcer_test.dart` (`tester.takeAnnouncements()`): online lúc đầu → không thông báo; offline lúc đầu → một lần; đổi → mỗi lần một; giá trị lặp → không.
  - `home_body`/`app_shell` test: pill Home và sidebar ẩn khi 0, hiện "2 Giao dịch chờ đồng bộ" / "2 thay đổi chờ đồng bộ" khi 2.
  - Các màn có network failure (create household, join, members, member detail, consent): một ca mỗi màn với `FakeConnectivityService` offline qua repository Firestore hoặc fake, hiện đúng "Cần mạng…" + "Thử lại".
  - Golden mới `home_offline_compact` (sáng, vi, offline, số chờ 2) cho windows + linux (linux sinh trong container Linux với Flutter 3.50.1).
- `integration_test/app_test.dart`:
  - `ToggleConnectivityService` (trong `integration_test/support/`): override `connectivityServiceProvider` và truyền `connectivity:` cho ba repository.
  - Ngay sau khối `_joinWithInviteLink`, chạy `_liveSyncAndOffline(tester, binding, l10n, householdId:, connectivity:)` trên cả hai nền:
    1. **Đồng bộ trực tiếp**, đo bằng `Stopwatch`, mỗi bước `_pumpUntilFound(timeout: 5 s)`, không có `SnackBar`:
       - REST thêm `members/e2e-sync-member` (`active`, `editor`, `display_name` "Mai E2E", `membership_id` UUID v7) → hàng hiện (ảnh `16a-member-joined`);
       - `_setRole(…, 'viewer')` → hàng hiện "Người xem";
       - REST thêm một Lời mời → `inviteRemainingDays(7)` hiện.
    2. **Offline:** `connectivity.online = false` + `FirebaseFirestore.instance.disableNetwork()` → banner hiện (ảnh `16b-offline`).
       - Android: dựng lại app qua `appRestarterProvider` (whileStopped rỗng) → Home của "Nhà E2E" có Period card → S21 có "Mai E2E" và banner (ảnh `16c-offline-reopened`).
       - Cả hai nền: "Tạo Lời mời" → chọn Vai trò → `inviteNetworkRequired` hiện trong ≤ 2 giây, và REST không có Lời mời mới (ảnh `16d-needs-network`). Đóng sheet.
    3. **Có mạng lại:** `enableNetwork()` + `online = true` → banner mất.
    4. **Dọn:** REST đặt `revoked_at` cho Lời mời vừa thêm và `_setStatus(…, 'removed')` cho Mai; chờ hàng mất, rồi luồng tiếp tục như cũ.
- `docs/firebase-environments.md`, mục "Live sync and offline (Story 2.8)":
  - cache persistent không giới hạn (Android + web nhiều tab), "Máy dùng chung", khác biệt trên Emulator web;
  - dấu dọn lại trên web, tab khác tự tải lại khi đăng xuất;
  - `connectivity_plus` và banner; Command offline;
  - cách đo NFR-2 trên `dev`: hai thiết bị, 20 lần mỗi loại (đổi Vai trò, tạo Lời mời, vào Hộ), ≥ 95% trong ≤ 5 giây; cần deploy Command;
  - danh sách kiểm tay offline: Android chế độ máy bay + mở lại; web DevTools offline + tải lại; Safari iPhone standalone.

**Acceptance Criteria:**
- Given hai máy có mạng và Chủ hộ đang ở S21, when máy kia đổi Vai trò, tạo Lời mời hoặc một Thành viên mới vào Hộ (giả lập bằng REST trên Emulator), then S21 hiện thay đổi trong ≤ 5 giây mà không kéo làm mới và không có snackbar hay thông báo nào.
- Given đã mở Hộ một lần lúc có mạng, when mất mạng và app được dựng lại, then app vào Home của Hộ đó, S21 có danh sách Thành viên, Period card dùng ngày bắt đầu Kỳ của Hộ, tất cả từ cache (Android E2E). Cache bật persistent không giới hạn trên Android và web (unit test của settings).
- Given mất mạng, when người dùng chạy một thao tác cần Command hoặc tạo Lời mời, then app báo "Cần mạng…" kèm "Thử lại" ngay, không gọi callable, không để lại lần ghi chờ.
- Given bất kỳ màn nào (shell compact/expanded, màn con, S1, S3, S4, splash, màn rời Hộ), when mạng mất rồi có lại, then `offline-banner` trung tính hiện dưới top bar (hoặc ở đầu nội dung) rồi tự ẩn, và trình đọc màn hình nhận đúng một thông báo mỗi lần đổi.
- Given số thay đổi chờ đồng bộ bằng 0, when xem Home và sidebar, then không có dòng trạng thái đồng bộ nào và không có câu "đã cập nhật tất cả"; khi số đó > 0 thì Home hiện "N Giao dịch chờ đồng bộ" và sidebar hiện "N thay đổi chờ đồng bộ".
- Given bản web, when dọn cache lỗi vì còn tab khác, then lần khởi động sau dọn lại được và tải lại trang một lần; tab kia tự tải lại khi thấy đã đăng xuất.
- Given automation test Android trên Emulator, when chạy `_liveSyncAndOffline`, then có ảnh `16a`–`16d` và phần còn lại của luồng vẫn pass.

## Spec Change Log

## Review Triage Log

### 2026-11-30 — Review pass
- verdicts: 33 findings — high 0, medium 3, low 24, false 4, maybe-false 2
- findings:
  - `[low]` `[patch]` (Blind) Dọn lại lúc khởi động thất bại thì instance web đã được tạo với cache persistent, nên phiên đó "Máy dùng chung" không đổi được cache; tài liệu lại nói tải lại giữ được lựa chọn này. Chỉ xảy ra khi một tab khác của app còn giữ cache (tức đã có phiên persistent trên trình duyệt đó). Đã vá: comment và docs nêu rõ ngoại lệ.
  - `[low]` `[reject]` (Blind) Người kế tiếp đăng nhập cùng phiên khi cache cũ chưa dọn được (dọn lại lỗi, hoặc tab kia tải lại trước khi có dấu). Trường hợp tranh chấp tự giải: tab tải lại ở S1 không chạy Firestore, nên lần khởi động sau của tab kia dọn được. Còn lại cần một tab khác vẫn đăng nhập. Sửa phải chặn đăng nhập theo dấu.
  - `[low]` `[patch]` (Blind) `clearLeftovers` trả `true` dù `marker.unset()` lỗi, nên tải lại mãi. Đã vá: trả `!marker.isSet`; thêm unit test.
  - `[maybe-false]` `[defer]` (Blind) `clearLeftovers` không có timeout; `clearPersistence` treo thì trang trắng. Chưa rõ JS SDK có chờ `deleteDatabase` khi tab khác mở không (tab kia thường tự đóng khi nhận `versionchange`). Ghi `deferred` (medium, unverified) kèm cách kiểm.
  - `[low]` `[patch]` (Blind) `signedOutElsewhere` bỏ qua mọi phase khác `idle`, nên tab đăng xuất `failed` không nhả cache. Đã vá: chỉ bỏ qua khi `signingOut` hoặc `waitingForSync` (chờ đồng bộ vẫn giữ để không bỏ thay đổi chưa đồng bộ); thêm test.
  - `[low]` `[defer]` (Blind) Thu hồi Lời mời offline được báo "sẽ thu hồi", nhưng lần ghi chờ có thể bị `clear` xoá vì cổng đếm luôn 0. Có từ 2.3 (xếp hàng sau 10 giây); cổng đếm là bản tạm tới 3.3b. Ghi `deferred`.
  - `[low]` `[patch]` (Blind) `OfflineCommandsMembersRepository` nói `revokeInvite` ghi offline nhưng `UnusedFirestore` ném lỗi; thiếu test UI offline cho chuyển quyền, xoá, rời. Đã vá doc comment. Đường UI `queued` đã có test ở `members_screen_test`, repository có test offline; UI offline của chuyển quyền, xoá, rời đã có test với fake trả `NetworkRequiredFailure` từ 2.6/2.7.
  - `[low]` `[reject]` (Blind) Pill Home gọi mọi thay đổi chờ là "Giao dịch". Chuỗi theo EXPERIENCE (:696); ở epic này số luôn 0; nghĩa của cổng đếm do outbox ở 3.3b định.
  - `[medium]` `[defer]` (Blind) NFR-2 chưa thật sự được đo (một mẫu trên localhost). Đã có trong `deferred` (mục đo trên `dev`), không thêm mục trùng.
  - `[low]` `[patch]` (Blind) Automation web không còn phủ "Máy dùng chung". Cùng gốc với dòng VG thứ hai. Đã vá comment của assert.
  - `[low]` `[defer]` (Blind) Đường dọn cache trên web không có test tự động. Cùng gốc với dòng VG thứ tư; repo chưa có lane test trong trình duyệt. Ghi `deferred`.
  - `[low]` `[patch]` (Blind) Dọn E2E để `memberships/{m}` của Mai còn `active`. Đã vá: PATCH thêm `status: removed` cho membership đó.
  - `[low]` `[reject]` (Blind) Nhánh post-frame của `ConnectivityAnnouncer` không bao giờ chạy. Đúng với provider stream, nhưng nhánh này đúng và chạy được khi widget được gắn lại lúc provider đã có giá trị. Không có hại.
  - `[low]` `[patch]` (Blind) Docs "Commands offline" thiếu `checkInvite`. Đã vá.
  - `[low]` `[patch]` (Blind) Token `offline-banner` không được kiểm với DESIGN.md như `pending-pill`. Đã vá: thêm kiểm `offlineBannerMinHeight` trong `shell_design_md_test`.
  - `[low]` `[patch]` (Edge) Dọn lại lỗi thì instance persistent làm mất "Máy dùng chung". Cùng gốc với dòng Blind thứ nhất, cùng bản vá.
  - `[low]` `[patch]` (Edge) `signedOutElsewhere` với `waitingForSync`/`failed`. Cùng gốc với dòng Blind tương ứng, cùng bản vá (`waitingForSync` vẫn giữ có chủ ý).
  - `[maybe-false]` `[defer]` (Edge) `clearLeftovers` treo thì không tới `runApp`. Cùng dòng Blind về timeout, cùng mục `deferred`.
  - `[low]` `[patch]` (Edge) `unset()` lỗi gây vòng tải lại. Cùng bản vá với dòng Blind tương ứng.
  - `[low]` `[patch]` (Edge, claim) Docs nói tải lại giữ "Máy dùng chung", sai khi dọn lại lỗi. Cùng bản vá với dòng Blind thứ nhất.
  - `[medium]` `[patch]` (VG) Không gì kiểm `firestoreCacheSettings` thật sự được đặt lúc khởi động; xoá dòng đặt vẫn pass mọi test. Đã vá: hai nhánh dùng chung một helper; automation test assert `cacheSizeBytes` không giới hạn, `persistenceEnabled`, và tab manager nhiều tab trên web, ngay sau `initialize`.
  - `[low]` `[patch]` (VG) Assert "Máy dùng chung" ở `app_test` đọc settings Dart, không phải cache thật. Đã vá comment: nó chỉ kiểm settings được yêu cầu; instance trên Emulator web đã có cache persistent.
  - `[low]` `[patch]` (VG) `bootstrap_test` không ghim thứ tự `initialize` → `clearLeftovers`. Đã vá: fake backend ghi `initialize` vào log; kỳ vọng `['initialize', 'clearLeftovers', 'reload']`.
  - `[low]` `[defer]` (VG) Marker `localStorage` chưa có test thật. Như filed: không có lane trình duyệt; ghi `deferred`.
  - `[low]` `[patch]` (VG, other) Dọn lại lỗi trên web làm mất "Máy dùng chung". Cùng gốc với dòng Blind thứ nhất, cùng bản vá.
  - `[medium]` `[defer]` (Intent) AC1 nguyên văn đòi hai thiết bị thật trên `dev` và các Command đã deploy; diff đo trên Emulator bằng REST, một mẫu mỗi loại. Như các story 2.4–2.7, phần đo trên `dev` để lại cho Vuong; đã có trong `deferred`, không thêm mục trùng.
  - `[false]` `[reject]` (Intent) "Thiết bị kia thấy Lời mời" đổi thành máy khác của Chủ hộ. `firestore.rules` chỉ cho Chủ hộ đọc `invites`, nên chỉ máy của Chủ hộ thấy được; không có hành vi sai.
  - `[false]` `[reject]` (Intent) Snackbar đổi Vai trò của chính mình trái "không có thông báo". UX-DR (Story 2.6) quy định snackbar này cho Vai trò của chính mình; "không thông báo" là cho thay đổi của người khác (UX-DR383).
  - `[false]` `[reject]` (Intent) Danh mục và Cài đặt Hộ không được xem offline. epics.md giao S30 cho Story 3.6 (UX-DR169) và S23 cho Epic 4; hub chỉ hiện mục đã có màn (UX-DR159). Cài đặt Hộ đang hiện (Period card theo `settings/period`, Tiền chính) được kiểm offline; Danh mục vào cache ngay khi màn của 3.6 đọc nó.
  - `[low]` `[reject]` (Intent) Không có khởi động lạnh thật; web bỏ bước mở lại. `integration_test` không giết được process; `AppRestartScope` trên web tải lại trang. Khởi động lạnh nằm trong danh sách kiểm tay; cache persistent được assert lúc khởi động (bản vá VG).
  - `[low]` `[reject]` (Intent) Automation chỉ kiểm "Cần mạng" ở tạo Lời mời. Các Command khác có test qua adapter Firestore thật với connectivity giả ở widget test và unit test repository.
  - `[low]` `[reject]` (Intent) Banner chỉ được test với connectivity giả; lời thông báo chỉ có widget test; chưa phủ sheet. Automation không tắt được mạng của máy; adapter có unit test; sheet nằm trên màn đã có banner ở top bar.
  - `[false]` `[reject]` (Intent) Phần dọn cache nhiều tab vượt ngoài story. Bật cache persistent trên web (cần cho AC2) buộc phải giữ đúng AD-15 khi đăng xuất; deferred của 1.8 giao việc này cho story bật persistent.

## Design Notes

**Danh mục và Cài đặt Hộ chưa có màn:** S30 thuộc Story 3.6, S23 thuộc Epic 3/4, và hub chỉ hiện mục đã có màn (UX-DR159). Story này dựng cơ chế mà các màn đó sẽ dùng: cache persistent ở mọi nền tảng, mọi đọc bằng listener, banner, kiểm mạng trước Command. Story này kiểm cơ chế đó trên các mặt đã có:
- Thành viên: S21, S22;
- cài đặt Hộ đang hiện: Period card theo `settings/period`, Tiền chính theo `settings/currency`, tên Hộ;
- `config/app` và đồng ý: không bị đưa về S2.

Danh mục vào cache khi màn của 3.6 đọc nó lúc có mạng; LedgerStore ở 3.3 nuôi toàn bộ dữ liệu sổ.

**Vì sao kiểm mạng trước Command:** khi offline thật, SDK đã trả lỗi nhanh (`unavailable` trên Android, `internal` trên web). Kiểm trước vẫn cần vì:
- tạo Lời mời (ghi thẳng) hết phải chờ 10 giây rồi xếp hàng thêm một lần thu hồi;
- câu báo giống nhau ở mọi nền tảng;
- automation test giả lập được offline mà không phải tắt mạng của máy.

Mạng "có mà không chạy" (captive portal) vẫn chờ tới timeout 60 giây của SDK rồi báo cần mạng. Story này không đổi timeout, vì một Command đã chạy xong ở máy chủ mà client hết giờ sẽ báo sai.

**Dọn lại trên web:** `clearPersistence` chỉ chạy được khi không tab nào giữ cache. Hai việc phối hợp:
- tab kia tự tải lại khi thấy đăng xuất; lúc ở S1, nó không dùng Firestore nên không giữ cache;
- mỗi lần khởi động thì dọn phần còn sót.

Sau khi dọn được, trang tải lại thêm một lần: instance vừa tạo để dọn mang settings persistent, và nếu không tải lại thì "Máy dùng chung" không chọn được cache bộ nhớ.

```dart
// bootstrap, sau initializeBackend:
if (await localData.clearLeftovers()) return reloadPage();
```

**Mở lại app trong E2E:** dựng lại `ProviderScope` khi đã `disableNetwork()` mở lại mọi listener, nên chúng chỉ đọc được từ cache persistent. Đây gần đúng một lần mở lại app; khởi động lạnh thật nằm trong danh sách kiểm tay. Web không dựng lại vì `AppRestartScope` sẽ tải lại trang.

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: 0 file đổi
- `flutter analyze` -- expected: không có issue
- `dart run tool/check_imports.dart` -- expected: exit 0
- `flutter test` -- expected: tất cả pass; golden windows + linux mới có mặt
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: pass (không đổi)
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: tất cả pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator -- expected: pass, có ảnh `16a`–`16d`

**Manual checks (if no CLI):**
- `flutter build web --release --dart-define=FLAVOR=dev` chạy được; DevTools offline + tải lại sau một lần online thì vào được Hộ (ghi kết quả vào Auto Run Result nếu chạy được trong headless Chrome).

## Auto Run Result

Status: done

**Tóm tắt:**
- Cache Firestore bật persistent, không giới hạn kích thước, ở mọi nền tảng (`firestoreCacheSettings`; web dùng chung giữa các tab). Nhờ vậy, đã mở Hộ một lần lúc có mạng thì khi offline vẫn vào được Hộ, xem được S21, S22, Period card, kể cả trên web (trước đây web về S2).
- Trên web, dọn cache lỗi vì còn tab khác thì để lại dấu trong `localStorage`; lần khởi động sau dọn lại rồi tải lại trang một lần. Tab khác thấy đã đăng xuất ở nơi khác thì tự tải lại để nhả cache (`signedOutElsewhereProvider`).
- Cổng `ConnectivityService` (adapter `connectivity_plus` 7.3.2) nuôi ba thứ:
  - `OfflineBanner` dưới top bar, ở đầu nội dung khi không có top bar (expanded, S1, splash, màn rời Hộ);
  - `ConnectivityAnnouncer`: một lần thông báo cho trình đọc màn hình mỗi lần đổi;
  - kiểm trước mọi Command: offline thì "Cần mạng…" ngay, không gọi callable. Tạo Lời mời offline không ghi gì; thu hồi được xếp hàng và trả lời ngay.
- `PendingSyncPill` dùng chung cho cuối sidebar và đầu Home ("N Giao dịch chờ đồng bộ"); ẩn khi 0.
- Đồng bộ trực tiếp vẫn dựa trên listener có sẵn; automation test đo trên Emulator.

**File đã đổi:**
- `pubspec.yaml`, `pubspec.lock`: thêm `connectivity_plus`.
- `lib/services/connectivity_service.dart`, `lib/services/impl/connectivity/connectivity_plus_service.dart` (mới): cổng và adapter mạng.
- `lib/services/impl/firebase/firebase_backend_initializer.dart`: `firestoreCacheSettings`, đặt trước `_useEmulator` qua helper chung. `firebase_auth_service.dart`: chỉ comment.
- `lib/data/firestore/cache_clear_marker{,_stub,_web}.dart` (mới), `firestore_local_data_repository.dart`, `lib/domain/sync/local_data_repository.dart`: dấu dọn lại và `clearLeftovers`.
- `lib/data/firestore/command_errors.dart` (`mayReachCommands`), `firestore_household_repository.dart`, `firestore_members_repository.dart`, `firestore_consent_repository.dart`: kiểm mạng trước Command.
- `lib/app/bootstrap.dart` (dọn lại, nối connectivity), `providers.dart` (`connectivityServiceProvider`, `isOnlineProvider`), `app.dart` (announcer, `signedOutElsewhereProvider`).
- `lib/presentation/sync/offline_banner.dart`, `connectivity_announcer.dart`, `pending_sync_pill.dart`, `lib/presentation/auth/signed_out_elsewhere.dart` (mới).
- `app_top_bar.dart`, `destination_page.dart`, `auth_page.dart`, `splash_screen.dart`, `household_exit_gate.dart`: chỗ đặt banner. `app_sidebar_nav.dart`, `home_body.dart`: pill trạng thái đồng bộ.
- ARB `vi`/`en`: `offlineBanner`, `onlineAgainAnnouncement`, `homePendingSyncCount`.
- Test: adapter mạng, settings cache, local data, bootstrap, ba repository offline, `signedOutElsewhere`, banner, announcer, pill Home/sidebar, offline ở các màn có Command, kiểm token DESIGN.md. Golden mới `home_offline_compact` cho windows + linux. Fake/harness: `fake_connectivity_service.dart`, `offline_command_repositories.dart`, `shell_harness.dart`, `auth_harness.dart`…
- `integration_test/app_test.dart`, `integration_test/support/toggle_connectivity_service.dart`: assert settings cache lúc khởi động; bước `_liveSyncAndOffline` với ảnh `16a`–`16d`; sửa số lần tải lại khi đăng xuất ở nơi khác (web).
- `docs/firebase-environments.md`: mục "Live sync and offline (Story 2.8)"; cập nhật các mục 1.8 và 1.9.

**Kết quả review:** 33 phát hiện: high 0, medium 3, low 24, false 4, maybe-false 2.
- Đã vá: 10 entry (medium 1, low 9). Mỗi dòng triage là một phát hiện; các dòng trùng gốc dùng chung một bản vá.
  - (medium) automation test assert settings cache được đặt lúc khởi động; hai nhánh dùng chung helper;
  - (low) `clearLeftovers` chỉ trả `true` khi dấu đã mất (tránh vòng tải lại);
  - (low) `signedOutElsewhere` vẫn tải lại khi tab này đăng xuất `failed`;
  - (low) comment và docs nêu ngoại lệ "Máy dùng chung" khi dọn lại lỗi;
  - (low) comment của assert "Máy dùng chung" trong E2E;
  - (low) `bootstrap_test` ghim thứ tự `initialize` → `clearLeftovers` → `reload`;
  - (low) doc của harness offline;
  - (low) dọn `memberships` của thành viên seed trong E2E;
  - (low) docs thêm `checkInvite`;
  - (low) kiểm `offline-banner` `minHeight` với DESIGN.md.
- Deferred: 3 mục mới:
  - timeout của `clearLeftovers` (medium, unverified);
  - thu hồi Lời mời offline có thể bị `clear` xoá (low, có từ 2.3);
  - marker `localStorage` chưa có test trên trình duyệt (low).

  Mục đo NFR-2 trên `dev` vẫn còn từ lúc lập spec.
- Bị loại (low), lý do từng dòng ở Review Triage Log:
  - đăng nhập người kế tiếp khi cache chưa dọn được;
  - pill Home gọi là "Giao dịch";
  - nhánh post-frame của announcer;
  - không có khởi động lạnh thật, web bỏ bước mở lại;
  - automation chỉ kiểm "Cần mạng" ở tạo Lời mời;
  - banner chỉ test với connectivity giả.
- Sai (false):
  - người thấy Lời mời (Rules chỉ cho Chủ hộ đọc);
  - snackbar Vai trò của chính mình;
  - màn Danh mục và Cài đặt Hộ (Story 3.6, Epic 4);
  - phần dọn cache nhiều tab vượt ngoài story.

**Đề xuất review tiếp:** `false`. Lượt đầu chỉ vá 1 entry medium, không có high.

**Kiểm tra đã chạy (sau bản vá):**
- `dart run build_runner build`: OK.
- `dart format` (mọi file Dart được theo dõi và file mới): 0 file đổi.
- `flutter analyze`: không có issue. `check_imports`: OK.
- `flutter test`: 1595 pass, 1 skip có sẵn.
- Functions lint và build: pass. Emulator: Functions 311/311, Rules 164/164.
- Automation Android (emulator-5554, Firebase Emulator): pass. Thay đổi từ nơi khác hiện sau 166–250 ms; "Cần mạng" hiện sau 301 ms; có ảnh `16a`–`16d`.
  - Sau bản vá, một lần chạy thất bại ở phút 1:47, trước mọi bước của Story 2.8. Không giữ được log của lần đó. Chạy lại không đổi code thì pass.
  - Trước đó, subagent cũng gặp hai lỗi mạng của emulator ở đầu luồng.
- Automation web như CI (không Functions): subagent báo pass trước bản vá; chưa chạy lại sau bản vá. `flutter build web --release --dart-define=FLAVOR=dev`: subagent báo build được.

**Rủi ro còn lại:**
- Chưa đo NFR-2 trên `dev` bằng hai thiết bị. Việc đo cần deploy các Command của Story 2.4–2.7 (deferred).
- Automation Android thỉnh thoảng lỗi ở đầu luồng vì mạng emulator (10.0.2.2), trước phần của story này.
- Khởi động lạnh offline thật (Android chế độ máy bay, web DevTools offline, Safari iPhone standalone) chỉ có trong danh sách kiểm tay ở docs.
- Trên web:
  - nếu dọn lại vẫn lỗi vì một tab khác còn giữ cache, phiên đó không chọn được cache bộ nhớ cho "Máy dùng chung" (đã ghi trong docs);
  - trên Emulator web, "Máy dùng chung" không đổi được cache.
- Chưa chạy `/security-review`; đó là bước của pre-PR gate.
