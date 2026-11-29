---
title: 'Story 1.8 — Đăng xuất sạch dữ liệu trên máy'
type: 'feature'
created: '2026-11-29'
status: 'done'
baseline_revision: '97976a563c3db0331ae69d696a3d33c8c6c6b91b'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/docs/firebase-environments.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Bản web chưa bật cache Firestore persistent như AD-2 yêu cầu (chỉ dùng cache bộ nhớ mặc định).
    evidence: |-
      Không nơi nào trong lib/ đặt `persistenceEnabled: true` hay `persistentCache` cho web; FlutterFire web không truyền settings thì JS SDK dùng cache bộ nhớ. Có từ trước Story 1.8. Story nào bật persistent trên web phải kiểm lại đăng xuất: `clearPersistence` lỗi `failed-precondition` khi còn tab khác mở (review kiến trúc v2), cần báo người dùng hoặc dọn lại.
    location: >-
      lib/services/impl/firebase/firebase_backend_initializer.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** App chưa có cách đăng xuất: `AuthService` không có `signOut`, S34 chưa có mục "Tài khoản", chân sidebar chưa có người dùng và menu, chưa có cổng đếm thay đổi chờ đồng bộ. Máy dùng chung hay máy bán đi vẫn giữ cache Firestore của người cũ (FR-1, AD-15, UX-DR175/183/173).

**Approach:** Thêm S36 (hộp thoại xác nhận) mở từ S34 › Tài khoản › Đăng xuất (mọi khổ) và từ menu người dùng ở chân sidebar (expanded). Xác nhận thì chạy chuỗi: chờ số thay đổi chờ đồng bộ về 0 → xoá token push (port, Epic 1 không làm gì) → `AuthService.signOut()` → `terminate` + `clearPersistence` → trên web tải lại trang → S1. Số đếm đến từ port `domain/sync/` (Epic 1 luôn 0; Epic 3 nối outbox).

## Boundaries & Constraints

**Always:**
- Cổng đếm: `PendingChangesRepository.watchCount()` → `Stream<int>` (giá trị hiện tại rồi mỗi lần đổi). Epic 1 dùng `MemoryPendingChangesRepository` (mặc định 0, test đặt được số). Sidebar footer dùng cùng số này cho pill "N thay đổi chờ đồng bộ".
- S36 (`confirm-dialog` của DESIGN: nền `surface-container-lowest`, bo `rounded.xl`, đệm `space-lg`, rộng tối đa 560 (điện thoại: màn − 2×margin), bóng `level-3`, scrim 0.32, tiêu đề `headline-sm`/`on-surface`, thân `body-md`/`on-surface-variant`, hai `TextButton` căn phải, "Huỷ" trước và nhận focus đầu). Nội dung theo số đếm, cập nhật trực tiếp khi số đổi:
  - Số = 0: tiêu đề `signOutTitle`, thân `signOutBody`, nút "Huỷ" / "Đăng xuất" (màu `primary`, không phải phá huỷ: dữ liệu còn trên máy chủ).
  - Số > 0: tiêu đề `signOutPendingTitle(n)`, thân `signOutPendingBody`, chỉ "Huỷ" / "Đồng bộ rồi đăng xuất" — không có nút đăng xuất ngay. Chọn thì dialog hiện `signOutSyncing(n)` + vòng tiến trình, giữ "Huỷ"; khi số về 0 thì tự đăng xuất. Không hạn chờ (offline chờ tới khi có mạng, EXP L305 `[ASSUMPTION]`).
  - Đang đăng xuất: `signOutInProgress` + vòng tiến trình, hai nút tắt, không đóng được (barrier/back bị chặn bằng `PopScope`).
  - `AuthService.signOut()` lỗi: dialog hiện `signOutFailed` (màu `error`), nút bật lại để thử lại; vẫn đăng nhập, chưa dọn gì.
  - Đóng S36 bằng "Huỷ", barrier hay back (khi được phép) = huỷ: dừng chờ đồng bộ, không gọi gì nữa.
- Chuỗi đăng xuất (`SignOutController`, `@Riverpod(keepAlive: true)`, presentation/auth), đúng thứ tự, mỗi lần chỉ một lượt (chạm lặp bị bỏ qua):
  1. `PushService.removeDeviceToken()` (khi còn đăng nhập; không ném; Epic 1 là `NoopPushService`).
  2. `AuthService.signOut()` → `Err` thì dừng (trạng thái `failed`).
  3. `LocalDataRepository.clear()` — adapter Firestore: `terminate()` rồi `clearPersistence()`; không ném; lỗi → báo `ErrorReporter` một lần `ClearLocalDataFailedError(code)` (chỉ mã, `reason: 'clear local data failed'`) và vẫn đi tiếp.
  4. `PageReloader` (provider, kiểu `void Function()` như `LinkOpener`): web `window.location.reload()` (Firestore web đã `terminate` không dùng lại được nếu không tải lại), Android không làm gì.
  5. S36 tự đóng, rồi `finish()` đưa trạng thái về `idle` → router về S1.
- Router: trong lúc trạng thái `signingOut` (bước 1–5), `authRedirect` không chuyển trang (tham số mới `signingOut`), để không ai vào S1 và đăng nhập lại khi cache đang dọn; ngoài lúc đó giữ nguyên quy tắc cũ.
- `FirebaseAuthService.signOut()`: `_auth.signOut()`; lỗi → `AuthError` qua `authErrorFromCode`, `unknown` thì báo `SignOutFailedError(code)` (chỉ mã, `reason: 'sign-out failed'`), không ném.
- S34: mục cuối "Tài khoản" (`_SectionHeading`): nhóm "Email đăng nhập" với email của `authStateProvider` hiện nguyên văn (ẩn nhóm khi không có email), rồi hàng "Đăng xuất" (icon `logout`, `body-lg`, `minHeight` 56, `FocusRing`, semantics nút) mở S36.
- Chân sidebar (expanded): `AppShell` truyền `SidebarAccount(name: displayName đã trim nếu không rỗng, không thì email)` (role `null` tới Epic 2) và `pendingCount`; hàng người dùng có nút icon `more_vert` (≥ 48, tooltip + semantics `accountMenuLabel`) mở menu một mục "Đăng xuất" → S36.
- Chuỗi mới qua ARB `vi`/`en` có `@mô tả` (Design Notes); log/báo lỗi không có email, tên.

**Never:**
- Không âm thầm bỏ thay đổi chưa đồng bộ: khi số > 0 không có đường nào gọi bước 2–3.
- Không làm: outbox thật (3.3b), token push thật/`users/{uid}/devices` (12.3), dọn widget/nhắc (12.2, 12.4), Xoá tài khoản (5.4), mục "Phím tắt" (11.5), chờ outbox các Hộ khác, đóng tab web khác.
- Không lưu gì trên máy để "dọn sau"; không đổi `firestore.rules`, Functions, `.github/`, `tool/automation/`, `AGENTS.md`; không `firebase deploy`; không gọi Firebase thật trong test.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đăng xuất thường | số 0, chạm "Đăng xuất" ở S36 | gọi theo thứ tự push → signOut → clear → reload; S36 đóng; S1 | N/A |
| Còn thay đổi | số 3 | tiêu đề "Còn 3 thay đổi chưa đồng bộ"; chỉ "Huỷ"/"Đồng bộ rồi đăng xuất" | N/A |
| Chờ rồi xong | chọn "Đồng bộ rồi đăng xuất", số 3 → 1 → 0 | dòng chờ đổi theo số; tới 0 thì chạy chuỗi | N/A |
| Huỷ khi chờ | đang chờ, chạm "Huỷ" rồi số về 0 | S36 đóng; không gọi push/signOut/clear | N/A |
| Số tăng khi mở | S36 số 0, số đổi thành 2 | chuyển sang nội dung số > 0 | N/A |
| signOut lỗi | `AuthError.unknown` / `networkRequired` | S36 ở lại, `signOutFailed`, vẫn đăng nhập, clear không gọi | adapter báo `SignOutFailedError(code)` khi `unknown` |
| Dọn cache lỗi | `clearPersistence` ném `FirebaseException('failed-precondition')` | vẫn về S1, reload vẫn gọi | báo một lần `ClearLocalDataFailedError('failed-precondition')` |
| Firebase chưa chạy | `terminate` ném lỗi không phải `FirebaseException` | như trên | mã `unexpected` |
| Chạm lặp | chạm "Đăng xuất" hai lần nhanh | chuỗi chạy một lần | N/A |

</intent-contract>

## Code Map

- `lib/services/auth_service.dart` -- port `AuthService` (không ném, `Result<_, AuthError>`); thêm `signOut()`. `lib/domain/auth/auth_user.dart:49` -- `AuthError` (có `networkRequired`, `unknown`).
- `lib/services/impl/firebase/firebase_auth_service.dart` -- `authErrorFromCode`, mẫu `SignInFailedError` + `_report` (chỉ mã); thêm `signOut` và `SignOutFailedError`. Test: `test/services/firebase/firebase_auth_service_test.dart` dùng `_FakeFirebaseAuth extends Fake implements FirebaseAuth`, `_FakeFirestore` (L117) — cùng cách cho test adapter dọn cache.
- `lib/data/firestore/firestore_user_settings_repository.dart` -- mẫu adapter: SDK lấy lười (`FirebaseFirestore? firestore`), lỗi báo chỉ mã. FlutterFire: Android `terminate` xoá instance khỏi cache plugin, lần gọi sau tạo instance mới và áp lại settings Dart (kể cả host Emulator, `cloud_firestore-7.2.0/lib/src/firestore.dart:148`); web giữ `_webFirestore` đã terminate (`cloud_firestore_web-5.9.0/lib/cloud_firestore_web.dart:44`) → phải tải lại trang. Web hiện dùng cache bộ nhớ mặc định (chỉ "Máy dùng chung" đặt `persistenceEnabled: false`), nên `clearPersistence` không gặp lỗi nhiều tab ở epic này.
- `lib/app/providers.dart` -- mẫu provider ném khi chưa override, `LinkOpener` (typedef + provider mặc định) là mẫu cho `PageReloader`; `consentState`/`userSettings` theo `uid` nên tự về `null` khi đăng xuất; `consentCollection` tự tắt báo lỗi/Analytics khi đăng xuất.
- `lib/app/bootstrap.dart:47-95` -- `ProviderScope(overrides)`; thêm override `localDataRepositoryProvider` (`FirestoreLocalDataRepository(reporter:)`) và tham số tuỳ chọn `localData:`.
- `lib/app/router.dart:150-180` -- `authRedirect` (thuần, có test `test/app/auth_redirect_test.dart`) và `router` (listen auth/consent qua `ValueNotifier`, `refreshListenable`); thêm notifier thứ ba cho `signingOut`.
- `lib/presentation/shell/app_sidebar_nav.dart` -- `SidebarFooter` (pill + hàng người dùng, chú thích "until Story 1.8 adds the pending-changes port and the user menu"), `SidebarAccount`; `AppSidebarNav(pendingCount:, account:)`. `lib/presentation/shell/app_shell.dart:46` -- tạo `AppSidebarNav` chưa truyền hai tham số này.
- `lib/presentation/settings/settings_screen.dart` -- `_SettingsContent` (Column trong `ConstrainedBox`), `_SectionHeading`, `_GroupLabel`; thêm mục "Tài khoản" cuối. `lib/presentation/shell/destination_page.dart:142` -- `HubLinkRow` (mẫu hàng 56, `FocusRing`, `MergeSemantics`).
- `lib/presentation/theme/app_theme.dart:104` -- `dialogTheme` mới chỉ có `barrierColor`; `app_elevation.dart:79` `level3`; `design_tokens.dart` `AppRadius.xl`, `AppSpacing`, `scrimOpacity`; `_textButtonStyle` (L81).
- `lib/l10n/app_vi.arb` / `app_en.arb` -- `pendingSyncCount` (plural, mẫu cho chuỗi đếm); chưa có chuỗi "Huỷ". `test/l10n/arb_keys_test.dart` đòi en == vi.
- `test/support/fake_auth_service.dart` -- `FakeAuthMethod`, `errorFor`, `hold`, `calls`, `emit`; `appWithAuth`/`pumpAuthApp` (`test/support/auth_harness.dart`) và `test/support/shell_harness.dart:65` — thêm override mặc định cho cache (fake) và số đếm.
- `test/presentation/layout_stress_test.dart` -- mọi màn ở 360×800, 200%, chuỗi +40% (`long_text_localizations.dart`); thêm S36 hai biến thể. Golden: `test/presentation/settings/settings_golden_test.dart` (windows + linux), `flutter_test_config.dart` comparator dung sai.
- `integration_test/app_test.dart:44-405` -- luồng Emulator kết thúc ở S34 (English, tối, 200%); `ProviderScope` override từng provider; `_pumpUntilFound`, `_pumpUntil`, `_tap`, `takeScreenshot`; `usersCollection` từ adapter cài đặt.

## Tasks & Acceptance

**Execution:**
- `lib/domain/sync/pending_changes_repository.dart` -- port `PendingChangesRepository { Stream<int> watchCount(); }`, doc nêu Epic 3 nối outbox.
- `lib/domain/sync/local_data_repository.dart` -- port `LocalDataRepository { Future<void> clear(); }` (không ném; xoá mọi dữ liệu app giữ trên máy).
- `lib/data/memory/memory_pending_changes_repository.dart` -- `MemoryPendingChangesRepository({int count = 0})`, setter `count` phát giá trị mới, `watchCount` phát giá trị hiện tại trước.
- `lib/data/firestore/firestore_local_data_repository.dart` -- `FirestoreLocalDataRepository({ErrorReporter? reporter, FirebaseFirestore? firestore})`: `terminate` → `clearPersistence`; `ClearLocalDataFailedError(code)` + hằng `clearLocalDataFailedReason`.
- `lib/services/push_service.dart` -- `PushService { Future<void> removeDeviceToken(); }` + `NoopPushService` (như `NoopAnalyticsService`).
- `lib/services/auth_service.dart`, `lib/services/impl/firebase/firebase_auth_service.dart` -- `signOut()` theo Boundaries, `SignOutFailedError`, hằng `signOutFailedReason`.
- `lib/app/page_reload.dart` (+ `page_reload_stub.dart`, `page_reload_web.dart` qua import có điều kiện `dart.library.js_interop`) -- `reloadPage()`: web tải lại trang bằng `dart:js_interop`, nơi khác không làm gì; không thêm package.
- `lib/app/providers.dart` (+ `.g.dart` tái tạo) -- `pendingChangesRepositoryProvider` (mặc định `MemoryPendingChangesRepository()`), `pendingChangeCountProvider` (keepAlive `Stream<int>`), `localDataRepositoryProvider` (ném khi chưa override), `pushServiceProvider` (mặc định `NoopPushService`), `typedef PageReloader` + `pageReloaderProvider` (mặc định `reloadPage`).
- `lib/app/bootstrap.dart` -- override `localDataRepositoryProvider`, tham số `localData:`; cập nhật doc.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi ở Design Notes.
- `lib/presentation/auth/sign_out_controller.dart` -- `enum SignOutPhase {idle, waitingForSync, signingOut, failed}`; `SignOutController` (`signOut()` → `Future<bool>` true khi xong bước 4, `cancel()`, `finish()`), nghe `pendingChangeCountProvider` khi chờ.
- `lib/app/router.dart` -- `authRedirect(..., signingOut:)` (mặc định `false`; `true` → `null`); `router` listen `signOutControllerProvider` để làm mới.
- `lib/presentation/common/confirm_dialog.dart` -- `ConfirmDialog` dùng lại được (5.4, 2.x): `Dialog(elevation: 0, backgroundColor: transparent, insetPadding: margin)` bọc `DecoratedBox` (nền `surface-container-lowest`, bo `xl`, bóng `context.appElevation.level3`), `ConstrainedBox(maxWidth: 560)`, đệm `space-lg`, tiêu đề/thân/hàng nút theo Boundaries, thân cuộn được khi chữ lớn; scrim lấy từ `dialogTheme` sẵn có.
- `lib/presentation/auth/sign_out_dialog.dart` -- `showSignOutDialog(BuildContext)` + `SignOutDialog` theo Boundaries; đóng xong mới gọi `finish()`; mọi lần đóng khác gọi `cancel()`.
- `lib/presentation/settings/settings_screen.dart` -- mục "Tài khoản" (email + hàng "Đăng xuất").
- `lib/presentation/shell/app_sidebar_nav.dart`, `app_shell.dart` -- `SidebarFooter` thêm `onSignOut` + nút menu; `AppShell` watch `authStateProvider` (tên/email) và `pendingChangeCountProvider`; sửa chú thích "until Story 1.8".
- `test/support/fake_local_data_repository.dart`, `fake_push_service.dart` -- ghi lại lời gọi (một danh sách thứ tự chung được với `FakeAuthService`), cấu hình chờ/lỗi; `fake_auth_service.dart` thêm `FakeAuthMethod.signOut` (thành công thì `emit(null)`); harness thêm override mặc định (`localData`, `pendingChanges`, `push`, `pageReloader` ghi lại).
- `test/data/memory/memory_pending_changes_repository_test.dart`, `test/data/firestore/firestore_local_data_repository_test.dart` (Fake `FirebaseFirestore`: thứ tự terminate→clear, lỗi `FirebaseException`/khác → báo một lần chỉ mã, không ném), `test/services/firebase/firebase_auth_service_test.dart` (signOut ok/lỗi mã/không phải `FirebaseException`).
- `test/presentation/auth/sign_out_dialog_test.dart` -- mọi dòng ma trận qua `pumpAuthApp` (compact từ S34, expanded từ menu sidebar), thứ tự lời gọi, S1 hiện và S36 không còn, focus đầu ở "Huỷ", barrier/back bị chặn khi đang đăng xuất, en và vi; token `confirm-dialog` so với DESIGN.md qua `test/support/design_md.dart`; golden S36 compact 360×800 sáng số 0 (windows + linux).
- `test/app/auth_redirect_test.dart` -- `signingOut: true` với đăng xuất/đang tải/lỗi consent → `null`; `false` giữ hành vi cũ.
- `test/presentation/shell/*`, `test/presentation/settings/settings_screen_test.dart` -- footer hiện chữ cái đầu + tên (hoặc email), pill theo số đếm, nút menu ≥ 48 có nhãn; S34 hiện email nguyên văn và hàng "Đăng xuất"; cập nhật golden shell/S34 nếu đổi có chủ đích (`--update-goldens`, cả Linux trong WSL).
- `test/presentation/layout_stress_test.dart` -- thêm S36 số 0 và số > 0 (đang chờ).
- `integration_test/app_test.dart` -- override thêm `localDataRepositoryProvider` (adapter thật) và `pageReloaderProvider` (đếm lời gọi, để web không tải lại giữa test); cuối luồng: S34 cuộn tới "Sign out" → S36 (`14-sign-out-dialog`) → xác nhận → S1 (`15-signed-out`), `FirebaseAuth.instance.currentUser == null`, reloader gọi một lần; riêng Android: `users/{uid}` đọc `Source.cache` ném (cache đã dọn), rồi đăng nhập lại bằng email → về khung app (Firestore vẫn chạy sau `terminate`).
- `docs/firebase-environments.md` -- mục "Sign-out (Story 1.8)": thứ tự các bước, vì sao web tải lại trang, port đếm luôn 0 tới Epic 3, ghi offline của cài đặt chưa lên máy chủ sẽ mất khi đăng xuất.

**Acceptance Criteria:**
- Given đang đăng nhập, when chọn Cài đặt › Tài khoản › Đăng xuất (điện thoại) hoặc menu người dùng cuối sidebar (desktop), then S36 hiện.
- Given S36 với số đếm 0, when xác nhận, then cache Firestore được dọn bằng `terminate` + `clearPersistence`, token push được xoá (port), app về S1 (automation Android + web trên Emulator, có ảnh).
- Given số đếm > 0, when mở S36, then chỉ có "Đồng bộ rồi đăng xuất" và "Huỷ", và không đường nào đăng xuất trước khi số về 0.
- Given mọi màn của epic kể cả S36, when 360×800, cỡ chữ 200%, chuỗi dài +40%, vi và en, then không tràn.

## Spec Change Log

## Review Triage Log

### 2026-11-29 — Review pass
- verdicts: 35 findings — high 0, medium 2, low 22, false 11, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) Không đọc lại số đếm trước `signOut` (thay đổi chen vào giữa bị mất) — Epic 1 không có nguồn tạo thay đổi (port luôn 0), khe giữa là lời gọi push no-op; outbox thật và kiểm hành vi thuộc 3.3b; sửa cần thêm nhánh quay lại chờ.
  - `[low]` `[patch]` (blind) S36 và controller lệch khi số đếm đang tải (S36 hiện "Đăng xuất", controller vào chờ "còn 0 thay đổi") — tắt nút xác nhận khi số đếm chưa có.
  - `[low]` `[patch]` (blind) Ghi cài đặt chưa lên máy chủ cũng mất khi online, docs chỉ nói offline — sửa câu trong `docs/firebase-environments.md`.
  - `[false]` `[reject]` (blind) Web có tab khác thì `clearPersistence` lỗi, cache IndexedDB còn — web hiện dùng cache bộ nhớ mặc định (chỉ "Máy dùng chung" đặt `persistenceEnabled: false`, không nơi nào bật persistent), không có IndexedDB dữ liệu người dùng để còn lại.
  - `[low]` `[reject]` (blind) Không có cơ chế dọn lại cache khi bị tắt giữa chừng/dọn lỗi — cửa sổ ~100 ms hoặc lỗi SDK hiếm; sửa cần cờ lưu trên máy + logic khởi động; đã ghi rủi ro trong docs.
  - `[low]` `[reject]` (blind) `_settleSignedOut` kể tên provider bằng tay, listener Epic 2/3 có thể bị bỏ sót — chưa có listener nào khác; provider theo `uid` tự dựng lại khi đăng xuất; cơ chế chung là thiết kế mới, để Epic 3 khi có LedgerStore.
  - `[low]` `[reject]` (blind) Nền sau S36 đổi ngôn ngữ/giao diện về mặc định trong lúc "Đang đăng xuất…" — chớp ngắn (< 1 s) trước khi về S1 vốn theo mặc định; giữ cài đặt cũ cần thêm nhánh trạng thái.
  - `[false]` `[reject]` (blind) Nhiệm vụ khác của AD-15 (widget, nhắc) không ghi trong hợp đồng nên epic sau dễ quên — AC của 12.2 ("đăng xuất… huỷ nhắc cục bộ") và 12.4 ("đăng xuất thì dọn kho widget") trong epics.md đã buộc.
  - `[low]` `[patch]` (blind) `SignOutController` thiếu test trực tiếp (hết hạn chờ, đang tải, …) — gộp với gap VG1/VG3: thêm test hết hạn `signedOutStateTimeout` và test số đếm đang tải; các ca còn lại (thử lại sau lỗi, chặn huỷ khi đang đăng xuất) đã có widget test.
  - `[low]` `[reject]` (blind) Không test nào chạy đường đăng xuất web/tải lại trang — tải lại thật giết driver; cần job `--platform chrome` mới và sửa `.github/` (ngoài phạm vi pipeline); `page_reload_web.dart` được biên dịch trong lần chạy web; kiểm tay trên `dev` ghi ở Verification.
  - `[low]` `[patch]` (blind) Có thể kẹt ở `signingOut` nếu S36 bị đóng theo đường khác — gộp với edge E5: huỷ đồng bộ ngay trong `PopScope.onPopInvokedWithResult`, `_confirm` chỉ pop khi route còn hiện, không thì gọi `finish()`.
  - `[low]` `[patch]` (blind) Doc `unexpectedCode` và tên test nói "Firebase did not start" cho lỗi không phải `FirebaseException`, trong khi `no-app` là `FirebaseException` — sửa doc và tên test.
  - `[low]` `[reject]` (blind) `MemoryPendingChangesRepository` không đóng broadcast controller — không hại thấy được (GC thu hồi); sửa thêm API `dispose` công khai.
  - `[low]` `[patch]` (blind) `AppShell` watch cả `authStateProvider` — đổi sang `select` tên/email.
  - `[false]` `[reject]` (edge) `AuthService.signOut()` ném thì kẹt — hợp đồng port không ném; `FirebaseAuthService.signOut` bắt `on Object`; fake cũng không ném.
  - `[false]` `[reject]` (edge) `removeDeviceToken`/`clear` treo mãi — push là no-op trả ngay; plugin Android `terminate`/`clearPersistence` luôn trả `result.success()` hoặc `sendErrorToFlutter` trong try/catch (`FlutterFirebaseFirestorePlugin.java:443-456, 491-503`); không có đường treo nào được chỉ ra.
  - `[low]` `[reject]` (edge) Số đếm tăng sau lần kiểm 0, trước `clear` — cùng gốc với dòng blind đầu.
  - `[false]` `[reject]` (edge) Token push đã xoá mà `signOut` lỗi thì mất thông báo — Epic 1 chưa có token (`NoopPushService`); ngữ nghĩa thuộc 12.3.
  - `[low]` `[patch]` (edge) Back khi đang chờ rồi số về 0 trước khi `cancel()` chạy → pop nhầm route, router kẹt — gộp với dòng blind về kẹt `signingOut`; vá như trên, thêm widget test.
  - `[low]` `[patch]` (edge) Số đếm đang tải/lỗi → S36 hiện "Đăng xuất" rồi "còn 0 thay đổi" — cùng gốc với dòng blind về đang tải; port không bao giờ lỗi theo hợp đồng.
  - `[false]` `[reject]` (edge) Số đếm âm — chỉ test đặt được setter của bản bộ nhớ; không đường sản xuất nào đặt số âm.
  - `[low]` `[reject]` (edge) Hết hạn chờ trạng thái đăng xuất không được báo lỗi — hiếm (Auth phát `null` ngay sau `signOut`); thêm loại báo lỗi mới là mặt API mới.
  - `[false]` `[reject]` (edge) Web có tab khác thì cache còn — cùng lý do dòng blind về web (cache bộ nhớ).
  - `[low]` `[reject]` (edge) AC "không đường nào đăng xuất trước khi số về 0" chỉ kiểm một lần — cùng gốc với dòng blind đầu.
  - `[medium]` `[patch]` (verification-gap) Không test nhánh hết hạn `signedOutStateTimeout` (bỏ `onTimeout` sẽ kẹt S36 mà không test nào fail) — thêm widget test với fake `signOut` không phát `null`.
  - `[low]` `[patch]` (verification-gap) Không test listener consent/cài đặt đóng trước `clear` — fake ghi lại lúc huỷ stream; test xác nhận đúng thứ tự.
  - `[medium]` `[patch]` (verification-gap) Không test chờ khi số đếm đang tải (nới điều kiện thành `?? 0` sẽ mất bảo vệ FR-1 mà không test nào fail) — thêm test controller với repository chưa phát giá trị.
  - `[low]` `[reject]` (verification-gap) Tải lại trang web không test nào chạy — cùng lý do dòng blind về web (cần job trình duyệt mới, `.github/` ngoài phạm vi).
  - `[low]` `[patch]` (verification-gap, other) S36 hiện bản "đã đồng bộ" khi số đếm đang tải — cùng gốc với dòng blind về đang tải.
  - `[false]` `[reject]` (intent) Web không có cache persistent nên `terminate`+`clearPersistence` không chạm kho bền, chỉ tải lại trang mới dọn — không có dữ liệu bền nào còn lại sau đăng xuất; việc web chưa bật cache persistent (AD-2) có từ trước, ghi `deferred`.
  - `[low]` `[reject]` (intent) S1 trên web trong test đến bằng router chứ không qua tải lại thật — cùng lý do dòng blind về web.
  - `[false]` `[reject]` (intent) Token push không thật sự bị xoá trên máy chủ — chưa có token nào (12.3 tạo); port đã được gọi đúng thứ tự.
  - `[false]` `[reject]` (intent) Ghi cài đặt offline không được đếm — FR-1/UX-DR175 chỉ bảo vệ Giao dịch; AC nói port luôn 0 ở epic này.
  - `[low]` `[reject]` (intent) Automation chỉ đi đường S34, không đi menu sidebar — widget test ở 1280 px phủ đường menu; thêm đường automation không đổi kết quả.
  - `[false]` `[reject]` (intent) Widget, nhắc, outbox Hộ khác của AD-15 không làm — các tính năng chưa tồn tại; thuộc 12.2/12.4/Epic 3.

## Design Notes

- **Thứ tự signOut trước, dọn cache sau:** sau `signOut`, `consentState`/`userSettings` về `Stream.value(null)` nên listener Firestore được huỷ sạch trước `terminate` (nếu `terminate` trước, listener đang mở có thể lỗi → router nhảy S2). Router đứng yên trong lúc `signingOut` nên không ai đăng nhập lại khi cache đang dọn. Nếu `signOut` lỗi thì chưa dọn gì, thử lại an toàn. Rủi ro còn lại: app bị tắt đúng giữa bước 2 và 3 thì cache còn tới lần đăng xuất sau.
- **Token push trước signOut:** khi có (12.3) cần quyền ghi `users/{uid}/devices` lúc còn đăng nhập.
- **Ghi cài đặt offline:** `terminate` không huỷ ghi đang chờ nhưng `clearPersistence` bỏ chúng; cổng đếm chỉ đếm thay đổi sổ (FR-1 nói Giao dịch), nên ghi cài đặt chưa lên máy chủ sẽ mất — chấp nhận, ghi ở docs.
- **Chuỗi (vi / en):** `commonCancel` "Huỷ"/"Cancel"; `signOutAction` "Đăng xuất"/"Sign out"; `signOutTitle` "Đăng xuất khỏi máy này?"/"Sign out on this device?"; `signOutBody` "Dữ liệu của bạn trên máy này sẽ được xoá. Mọi thứ vẫn còn trên máy chủ và được tải lại khi bạn đăng nhập."/"Your data on this device will be removed. Everything stays on the server and comes back when you sign in."; `signOutPendingTitle` "{count, plural, other{Còn {count} thay đổi chưa đồng bộ}}"/"{count, plural, one{1 change is not synced yet} other{{count} changes are not synced yet}}"; `signOutPendingBody` "Các thay đổi này chưa lên máy chủ. Đăng xuất bây giờ sẽ làm mất chúng, nên app đồng bộ xong rồi mới đăng xuất."/"These changes are not on the server yet. Signing out now would lose them, so the app syncs them first, then signs you out."; `signOutSyncThenSignOut` "Đồng bộ rồi đăng xuất"/"Sync, then sign out"; `signOutSyncing` "{count, plural, other{Đang đồng bộ, còn {count} thay đổi. App sẽ đăng xuất khi xong.}}"/"{count, plural, one{Syncing, 1 change left. You will be signed out when it is done.} other{Syncing, {count} changes left. You will be signed out when it is done.}}"; `signOutInProgress` "Đang đăng xuất…"/"Signing out…"; `signOutFailed` "Không đăng xuất được. Hãy thử lại."/"Could not sign out. Please try again."; `settingsAccountHeading` "Tài khoản"/"Account"; `settingsSignedInEmail` "Email đăng nhập"/"Sign-in email"; `accountMenuLabel` "Menu tài khoản"/"Account menu".

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: exit 0
- `flutter analyze` -- expected: không lỗi, không cảnh báo
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test` -- expected: tất cả pass, gồm golden (Linux golden trong WSL như các story trước)
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: thành công (Emulator cần `functions/lib`)
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: pass (không đổi Rules)
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên emulator Android -- expected: pass
- Bản web như CI (chromedriver + `flutter drive` 390×844 trong `emulators:exec`) -- expected: pass, ảnh 14–15

**Manual checks (if no CLI):**
- Trên `dev`: đăng xuất ở web và Android, màn về S1; web tải lại trang.

## Auto Run Result

Status: done

**Tóm tắt:** Người dùng đăng xuất từ S34 › Tài khoản › Đăng xuất (mọi khổ màn) hoặc menu tài khoản (`more_vert`) ở chân sidebar (expanded). S36 hỏi lại theo số thay đổi chờ đồng bộ: 0 → "Huỷ"/"Đăng xuất"; > 0 → chỉ "Huỷ"/"Đồng bộ rồi đăng xuất" (chờ không hạn tới khi số về 0). Xác nhận chạy đúng thứ tự: xoá token push (port, no-op tới 12.3) → `AuthService.signOut()` → chờ app thấy đã đăng xuất để listener consent/cài đặt đóng → `terminate` + `clearPersistence` → web tải lại trang → S36 đóng → S1. Router đứng yên trong lúc dọn để không ai đăng nhập lại khi cache đang dọn. Số đếm đến từ port `domain/sync/PendingChangesRepository` (bản bộ nhớ luôn 0 tới Epic 3) và hiện cả ở pill chân sidebar.

**File thay đổi:**
- `lib/domain/sync/` — port `PendingChangesRepository`, `LocalDataRepository`.
- `lib/data/memory/memory_pending_changes_repository.dart` — số đếm trong bộ nhớ (0 mặc định, test đặt được).
- `lib/data/firestore/firestore_local_data_repository.dart` — `terminate` → `clearPersistence`, báo `ClearLocalDataFailedError(code)` chỉ mã.
- `lib/services/push_service.dart` — `PushService` + `NoopPushService`.
- `lib/services/auth_service.dart`, `impl/firebase/firebase_auth_service.dart` — `signOut()`, `SignOutFailedError(code)`.
- `lib/app/page_reload*.dart` — tải lại trang trên web qua `dart:js_interop`, no-op nơi khác.
- `lib/app/providers.dart`, `bootstrap.dart`, `router.dart` — provider mới, override adapter dọn cache, `authRedirect(signingOut:)`.
- `lib/presentation/auth/sign_out_controller.dart`, `sign_out_dialog.dart` — chuỗi đăng xuất và S36; `lib/presentation/common/confirm_dialog.dart` — `confirm-dialog` dùng lại được.
- `lib/presentation/settings/settings_screen.dart` — mục "Tài khoản" (email, "Đăng xuất"); `lib/presentation/shell/app_sidebar_nav.dart`, `app_shell.dart` — người dùng, pill, menu tài khoản ở chân sidebar.
- `lib/l10n/app_vi.arb`, `app_en.arb` — 13 chuỗi mới.
- `docs/firebase-environments.md` — mục "Sign-out (Story 1.8)".
- `integration_test/app_test.dart` — cuối luồng: S36 (`14-sign-out-dialog`) → S1 (`15-signed-out`); Android kiểm cache đã dọn và đăng nhập lại được; `integration_test/support/screenshots.dart` — hỏi frame lặp lại để `takeScreenshot` trên Android không treo.
- `test/**` — test port/adapter/controller/S36 (mọi dòng ma trận), redirect, shell, S34, kiểm tràn S36, golden S36 (windows + linux), golden S34 và shell expanded cập nhật có chủ đích; fake mới cho cache, push, số đếm.

**Kết quả review (35 phát hiện: 0 high, 2 medium, 22 low, 11 false):**
- Patch đã áp (8 entry): tắt nút xác nhận khi số đếm chưa có; huỷ chờ đồng bộ ngay khi S36 bị đóng (`onPopInvokedWithResult`) và `_confirm` chỉ pop khi route còn hiện, không thì `finish()`; test hết hạn `signedOutStateTimeout` (medium); test listener consent/cài đặt đóng trước `clear`; test controller khi số đếm đang tải (medium); sửa doc/tên test `unexpectedCode`; docs nói rõ ghi cài đặt chưa lên máy chủ mất cả khi online; `AppShell` dùng `select`. Đếm theo verdict entry: medium 2, low 6.
- Defer (ghi ở `deferred`): web chưa bật cache persistent (AD-2), có từ trước; story bật nó phải xử lý `clearPersistence` lỗi khi nhiều tab.
- Bị loại (lý do ở Review Triage Log): không đọc lại số đếm trước `signOut` (chưa có nguồn thay đổi, 3.3b); không dọn lại cache khi bị tắt giữa chừng (cửa sổ ~100 ms, cần cờ lưu trên máy); `_settleSignedOut` kể tên provider (chưa có listener khác); nền đổi cài đặt khi "Đang đăng xuất…" (chớp ngắn); không test tải lại web thật (giết driver, cần job trình duyệt và sửa `.github/`); controller broadcast không đóng; hết hạn chờ không báo lỗi; automation chỉ đi đường S34 (widget test phủ menu sidebar). False: lỗi nhiều tab web (web dùng cache bộ nhớ); nhiệm vụ AD-15 khác (AC 12.2/12.4 đã buộc); `signOut` ném/hàm treo (hợp đồng không ném, plugin luôn trả kết quả); token push khi `signOut` lỗi (chưa có token); số đếm âm; ghi cài đặt không được đếm (FR-1 chỉ nói Giao dịch); token không xoá trên máy chủ; AD-15 widget/nhắc/outbox (chưa có tính năng); web không có kho bền.
- Đề xuất review tiếp: `false` — hai entry medium được patch đều là thiếu test, nay đã có test chạy và pass; không còn rủi ro chưa kiểm cụ thể nào gắn với chúng.

**Kiểm tra đã chạy (sau patch):**
- `dart run build_runner build` — thành công. `dart format --set-exit-if-changed` (mọi file Dart, kể cả mới) — 0 thay đổi. `flutter analyze` — không lỗi. `dart run tool/check_imports.dart` — OK.
- `flutter test` — 715 pass, 1 skip có từ trước (golden Linux do subagent cập nhật trong WSL).
- `npm --prefix functions run lint` và `run build` — thành công; `emulators:exec … "npm --prefix functions test && npm --prefix test/rules test"` — 51/51 và 61/61 pass (trước patch; patch không chạm Functions/Rules).
- `emulators:exec … "flutter test integration_test --flavor dev -d emulator-5554"` — pass (58 s).
- Bản web như CI (chromedriver + `flutter drive` headless 390×844 trong `emulators:exec`) — pass; ảnh 14 (S36 tiếng Anh, tối, 200%) và 15 (S1) đúng.

**Rủi ro còn lại / việc cho người (Vuong):**
- Lần chạy automation Android đầu tiên trong phiên này treo sau bước đồng ý và bị dừng sau 20 phút; hai lần sau pass trong ~1 phút. Không xác định được bước treo (flutter test không in theo bước); có thể còn chập chờn ở gate của `run_epic.sh`.
- `window.location.reload()` sau đăng xuất trên web chỉ được kiểm bằng biên dịch; nên kiểm tay trên `dev`: đăng xuất ở web và Android, về S1, web tải lại trang.
- App bị tắt đúng giữa `signOut` và dọn cache thì cache còn tới lần đăng xuất sau.
- `/security-review` chưa chạy trong phiên này; gate trước PR của `run_epic.sh` sẽ chạy.

