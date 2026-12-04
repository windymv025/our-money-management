---
title: 'Story 4.1: Kỳ tuỳ chỉnh và ngày đầu tuần'
type: 'feature'
created: '2026-12-03'
baseline_revision: 'a296da00d2c8522590669d6ab14227dc3c0623ad'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Ngày bắt đầu Kỳ chỉ chọn được lúc tạo Hộ (S3); sau đó không ai đổi được, và Hộ chưa có ngày đầu tuần (FR-23). S23 Cài đặt Hộ mới có "Danh mục con".

**Approach:** Lưu ngày đầu tuần cạnh `start_day` trong `households/{hid}/settings/period` (`week_start_day`, 1 = Thứ Hai … 7 = Chủ nhật, thiếu = Thứ Hai), đọc vào `CurrentHousehold`. S23 thêm hai dòng "Ngày bắt đầu Kỳ" và "Ngày đầu tuần": Chủ hộ chạm → sheet chọn → `ConfirmDialog` báo báo cáo sẽ tính lại → ghi qua `HouseholdSettingsRepository`; Người ghi và Người xem chỉ thấy giá trị. Home, Sổ, S26 đã tính Kỳ từ `CurrentHousehold.periodStartDay` nên tự tính lại khi luồng Hộ đổi.

## Boundaries & Constraints

**Always:**
- Là cài đặt của Hộ (Firestore), không lưu trên máy, không ghi vào Giao dịch nào (AD-11).
- `week_start_day` dùng số thứ của Dart (`DateTime.monday` = 1 … `DateTime.sunday` = 7); giá trị thiếu hoặc lạ → `defaultWeekStartDay` (Thứ Hai). `start_day` lạ → `defaultPeriodStartDay` như hiện nay.
- Mỗi lần lưu chỉ merge một trường + `server_updated_at` (serverTimestamp), như `setSubcategoriesEnabled`; lỗi → `Err(SyncRejectedFailure())`, báo `SaveHouseholdSettingsFailedError(code)` chỉ có mã lỗi. Giá trị ngoài miền (Kỳ ngoài 1–28, tuần ngoài 1–7) → `Err(InvalidDataFailure())`, không ghi.
- Rules: chỉ Chủ hộ cập nhật `settings/period`; khoá đổi chỉ trong `start_day`, `week_start_day`, `server_updated_at`; `start_day` luôn là int 1–28; `week_start_day`, nếu có, là int 1–7; `stampedNow()`. Không ai tạo/xoá `period`. Mỗi rule mới có test.
- Thứ tự lựa chọn: ngày 1→28; tuần Thứ Hai→Chủ nhật. Tên thứ và mọi chuỗi qua ARB `vi`/`en`. Chọn lại giá trị đang có thì không hỏi, không ghi.
- Tiếp cận: dòng đọc thành một mục (nhãn + giá trị); sheet dùng `SettingsChoiceRow`; không tràn ở 360 px, chữ 200%.

**Never:**
- Không thêm cách xem Tuần/Lịch/bộ chọn khoảng (4.2, 4.3); không đổi `createHousehold` Command; không lưu cài đặt Kỳ trên máy; không dùng `LedgerWriter` cho cài đặt; không thêm golden mới.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đổi Kỳ | Chủ hộ, Kỳ từ ngày 5, chọn 25, xác nhận | Ghi `start_day: 25`; S23 hiện "Ngày 25"; Home/Sổ tính Kỳ từ ngày 25 ngay (cả offline, qua cache) | — |
| Huỷ | Chọn 25 rồi "Huỷ" ở dialog | Không ghi, giữ "Ngày 5" | — |
| Đổi tuần | Chọn Chủ nhật, xác nhận | Ghi `week_start_day: 7`; S23 hiện "Chủ nhật" | — |
| Hộ cũ | `period` không có `week_start_day` | `weekStartDay` = Thứ Hai | — |
| Bị từ chối | Server từ chối | Snackbar `failureMessage`; S23 trở về giá trị đọc được | Báo lỗi chỉ mã |
| Người ghi/Người xem | Mở S23 | Thấy giá trị, chạm không mở sheet, không ghi | — |

</intent-contract>

## Code Map

- `lib/domain/period/period.dart` -- `defaultWeekStartDay`, `weekStartOf`; thêm `weekStartDays` (Mon→Sun) và `isWeekStartDay`.
- `lib/domain/household/create_household.dart` -- `periodStartDays`, `isPeriodStartDay`, `defaultPeriodStartDay` (dùng lại).
- `lib/domain/household/household.dart` -- `CurrentHousehold` (thêm `weekStartDay`, `==`/`hashCode`), `currentHouseholdFrom` đọc `period['week_start_day']`.
- `lib/domain/household/household_settings_repository.dart` -- port; thêm `setPeriodStartDay`, `setWeekStartDay`.
- `lib/data/firestore/firestore_household_settings_repository.dart` -- `_save(hid, settingId, fields)` dùng lại; `periodSettingsId` ở `firestore_household_repository.dart:30`.
- `lib/presentation/household/household_settings_screen.dart` -- S23 (`HouseholdSettingsBody`); mẫu dòng chủ hộ/chỉ đọc của "Danh mục con".
- `lib/presentation/settings/settings_choice_row.dart` -- dòng lựa chọn có dấu check; `lib/presentation/theme/motion.dart:157` `showAppModalBottomSheet`; `lib/presentation/common/confirm_dialog.dart` `ConfirmDialog`; `lib/presentation/common/failure_message.dart`.
- `lib/presentation/home/home_body.dart:154`, `lib/presentation/book/book_providers.dart:92`, `lib/presentation/accounts/account_detail_screen.dart:179` -- đã đọc `periodStartDay` từ `currentHouseholdProvider` (chỉ đọc, không sửa).
- `firestore.rules:322-357` -- `match /settings/{settingId}`.
- `test/rules/firestore.test.ts:1021-1105` -- test `settings` hiện có (thêm vào đây).
- `test/support/fake_household_settings_repository.dart`, `test/support/fake_household_repository.dart` (`testHousehold`) -- fake cần biết hai setter mới và `weekStartDay`.
- `test/data/firestore/firestore_household_settings_repository_test.dart` -- mẫu test adapter qua `fake_settings_firestore.dart`.
- `test/presentation/household/household_settings_screen_test.dart`, `test/presentation/home/home_body_test.dart:238` -- test widget S23 và Period card.
- `integration_test/app_test.dart:897-906` -- sau `_deleteAndRestoreAccount`, chèn bước mới; mẫu S23 ở `_categories` (`app_test.dart:2970-3040`, đọc `settings` qua REST).

## Tasks & Acceptance

**Execution:**
- `lib/domain/period/period.dart` -- thêm `weekStartDays`, `isWeekStartDay` -- miền giá trị dùng chung.
- `lib/domain/household/household.dart` -- `weekStartDay` trong `CurrentHousehold` và `currentHouseholdFrom` -- đọc cài đặt Hộ.
- `lib/domain/household/household_settings_repository.dart` + `lib/data/firestore/firestore_household_settings_repository.dart` -- `setPeriodStartDay(hid, day:)`, `setWeekStartDay(hid, day:)`, hằng `periodStartDayField = 'start_day'`, `weekStartDayField = 'week_start_day'` -- ghi `settings/period`.
- `firestore.rules` -- mở rộng nhánh `period` như Boundaries; cập nhật chú thích -- quyền ghi.
- `lib/presentation/household/household_settings_screen.dart` -- hai dòng mới trên "Danh mục con" (key `household-settings-period-start`, `household-settings-week-start`), sheet chọn, `ConfirmDialog` (key `household-settings-confirm`), snackbar lỗi -- UI S23.
- `lib/l10n/app_vi.arb`, `lib/l10n/app_en.arb` -- nhãn "Ngày bắt đầu Kỳ"/"Ngày đầu tuần", tiêu đề sheet, tiêu đề + nội dung dialog ("Các báo cáo sẽ tính lại", không Giao dịch nào bị sửa), nút "Đổi", tên bảy thứ (select) -- chuỗi giao diện.
- `test/support/fake_household_settings_repository.dart`, `test/support/fake_household_repository.dart` -- ghi nhận các lời gọi mới, phát lại Hộ với giá trị mới; `testHousehold(weekStartDay:)`.
- `test/domain/household/household_test.dart`, `test/domain/period/period_test.dart` -- đọc `week_start_day` (có, thiếu, lạ), miền giá trị.
- `test/data/firestore/firestore_household_settings_repository_test.dart` -- đường dẫn `settings/period`, merge một trường, lỗi, giá trị ngoài miền không ghi.
- `test/rules/firestore.test.ts` -- Chủ hộ đổi `week_start_day` 1/7 và cùng `start_day`; vai trò khác bị từ chối; 0, 8, 1.5, '1', null, khoá lạ, thiếu `server_updated_at` bị từ chối.
- `test/presentation/household/household_settings_screen_test.dart` -- các dòng Matrix; vi/en; 200% ở 360 px không tràn.
- `test/presentation/home/home_body_test.dart` -- Hộ phát lại với `periodStartDay` mới → Period card đổi khoảng ngay.
- `integration_test/app_test.dart` -- bước `_periodSettings`: hub → S23 → Kỳ ngày 25 → dialog → xác nhận → server `start_day: 25` → Home đổi khoảng; tuần Chủ nhật → server `week_start_day: 7`; trả Kỳ về ngày 5; `takeScreenshot` S23 và dialog.

**Acceptance Criteria:**
- Given Chủ hộ ở S23, when đổi ngày bắt đầu Kỳ hoặc ngày đầu tuần và xác nhận dialog, then `settings/period` trên server có giá trị mới và S23 hiện nó.
- Given Kỳ vừa đổi, when xem Home (và Sổ), then Kỳ hiện tại theo ranh giới mới ngay, không có ghi nào vào sổ.
- Given Người ghi hoặc Người xem, when mở S23, then thấy hai giá trị chỉ đọc; Rules từ chối mọi lần ghi `period` của họ.

## Spec Change Log

## Review Triage Log

### 2026-12-03 — Review pass
- verdicts: 19 findings — high 0, medium 3, low 11, false 5, maybe-false 0
- findings:
  - `[false]` `[reject]` (blind) Ngày đầu tuần chưa có nơi dùng mà dialog nói "báo cáo sẽ tính lại"; `weekStartOf` có tham số mặc định — Intent (Approach + dòng Matrix "Đổi tuần") chỉ đòi lưu và hiện giá trị, dialog "báo cáo sẽ tính lại" do intent quy định cho cả hai; nơi dùng tuần là 4.2/4.3, nằm trong Never.
  - `[medium]` `[patch]` (blind) AC nói "Home (và Sổ)" nhưng chỉ Home có test khi Hộ phát lại với `periodStartDay` mới — Đã thêm `households` cho `pumpBook` và test Sổ đổi khoảng Kỳ 05/11–04/12 → 25/10–24/11 trong `book_screen_test.dart`.
  - `[low]` `[patch]` (blind) Bước `_periodSettings` để tuần ở Chủ nhật cho các bước sau — Bước 5 trả tuần về Thứ Hai và chờ server `week_start_day: 1`.
  - `[low]` `[reject]` (blind) Không có test giữ lưu "đang chờ" (offline) — Cơ chế cache→luồng Hộ giống hệt `setSubcategoriesEnabled` (3.6); fake đã phát giá trị mới trước khi future xong; thêm Completer vào fake là phức tạp thêm cho rủi ro thấp.
  - `[low]` `[reject]` (blind) `_choose` so với `current` lúc build: đổi từ máy khác khi sheet đang mở thì chọn lại giá trị cũ bị bỏ qua — Cần Chủ hộ duy nhất thao tác đồng thời trên hai máy; sửa cần đọc lại provider sau sheet (thêm nhánh), không đáng.
  - `[low]` `[reject]` (blind) Miền giá trị Kỳ ở `create_household.dart`, miền tuần ở `period.dart` — Không có chỗ gọi nào sai; dời helper là refactor ngoài phạm vi, không phải sửa trực tiếp.
  - `[low]` `[patch]` (blind) Mô tả ARB của chuỗi dùng lại chỉ nói S3 — Đã sửa mô tả `@createHouseholdPeriodDay` nêu cả S3 và S23 (`bookWeekday` vốn mô tả chung, giữ nguyên).
  - `[low]` `[patch]` (blind) Thân dialog không nói có đổi lại được (DESIGN `confirm-dialog`: hậu quả + khôi phục được không) — Thêm "Có thể đổi lại bất cứ lúc nào." / "You can change it back at any time." vào hai thân dialog.
  - `[false]` `[reject]` (blind) Rules cho xoá `week_start_day` mà không có test — Nhánh "không có `week_start_day`" đã được test (ghi `start_day` trên Hộ mới chưa có trường); xoá trường cho kết quả đọc là Thứ Hai, khớp "nếu có" của intent.
  - `[low]` `[patch]` (blind) Test 200% không mở dialog tuần; test tiếng Anh không kiểm tra thân dialog — Test 200% chọn Chủ nhật rồi kiểm tra dialog tuần không lỗi; test English kiểm tra `householdSettingsWeekConfirmBody('Monday')`.
  - `[low]` `[reject]` (edge) Chạm đôi trước khi sheet hiện có thể mở hai sheet — Cùng mẫu với các picker khác trong app; cần thêm trạng thái chặn; hiếm gặp.
  - `[low]` `[patch]` (edge) Integration để tuần Chủ nhật — Cùng nguyên nhân và cách sửa với dòng blind ở trên.
  - `[low]` `[reject]` (edge) Bước Home có thể lệch nếu chạy qua nửa đêm — Cửa sổ vài giây; sửa cần ghim đồng hồ, thêm phức tạp.
  - `[medium]` `[patch]` (verification-gap) Sổ chưa bao giờ nhận `periodStartDay` mới trong test — Cùng bản sửa test Sổ ở trên.
  - `[false]` `[reject]` (intent) Ngày đầu tuần chưa có nơi tiêu thụ — Diff theo cách đọc A, khớp dòng Matrix "Đổi tuần"; 4.2/4.3 dùng nó.
  - `[medium]` `[patch]` (intent) Kỳ mới chỉ được kiểm tra trên Home, không trên Sổ/S26 — Đã thêm test Sổ (bề mặt AC); S26 dùng cùng `currentHouseholdProvider.periodStartDay`, không thêm test riêng.
  - `[low]` `[reject]` (intent) Offline/từ chối chỉ kiểm tra qua fake — Như dòng offline ở trên; adapter thật đã có test lỗi chỉ mã; luồng cache là của Firestore SDK.
  - `[false]` `[reject]` (intent) Rules cho một lần cập nhật đổi cả hai trường — Intent ghi rõ "khoá đổi chỉ trong `start_day`, `week_start_day`, `server_updated_at`"; "một trường mỗi lần lưu" là quy tắc của client và đã đúng.
  - `[false]` `[reject]` (intent) Cho xoá `week_start_day` mà không có test — Như dòng Rules ở trên.

## Design Notes

Dòng chủ hộ: `ListTile`-kiểu có nhãn, giá trị bên phải và mũi tên; chạm → `showAppModalBottomSheet` trả số đã chọn (`null` nếu đóng); khác giá trị hiện tại → `showDialog(ConfirmDialog)`; `true` → gọi repository. Sheet 28 dòng phải cuộn (`isScrollControlled` + `ListView`/`DraggableScrollableSheet`), mở với dòng đang chọn trong tầm nhìn nếu dễ làm.

Rules (nhánh `period`):
```
settingId == 'period'
  && changedKeys().hasOnly(['start_day', 'week_start_day', 'server_updated_at'])
  && request.resource.data.start_day is int && 1 <= start_day <= 28
  && (!('week_start_day' in request.resource.data)
      || (week_start_day is int && 1 <= week_start_day <= 7))
```

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- không đổi
- `flutter analyze` và `dart run tool/check_imports.dart` -- không lỗi
- `flutter test` -- tất cả xanh
- `npm --prefix test/rules test` và `npm --prefix functions test` (Emulator đang chạy) -- xanh
- `flutter test integration_test --flavor dev` trên Android emulator, với Emulator đang chạy -- xanh

## Auto Run Result

Status: done

**Tóm tắt:** Chủ hộ đổi được "Ngày bắt đầu Kỳ" (1–28) và "Ngày đầu tuần" (Thứ Hai–Chủ nhật) ở S23: chạm dòng → sheet `SettingsChoiceRow` → `ConfirmDialog` ("Các báo cáo sẽ tính lại… Có thể đổi lại bất cứ lúc nào.") → `HouseholdSettingsRepository` merge một trường + `server_updated_at` vào `settings/period`. `CurrentHousehold.weekStartDay` đọc `week_start_day` (thiếu/lạ → Thứ Hai). Người ghi/Người xem chỉ thấy giá trị. Rules nhánh `period` nhận thêm `week_start_day` (int 1–7, nếu có). Home và Sổ tính Kỳ mới ngay qua luồng Hộ.

**Tệp đã đổi:**
- `firestore.rules` — nhánh `period` cho `week_start_day` 1–7, chú thích cập nhật.
- `lib/domain/period/period.dart` — `weekStartDays`, `isWeekStartDay`.
- `lib/domain/household/household.dart` — `CurrentHousehold.weekStartDay` (cả `==`/`hashCode`), đọc trong `currentHouseholdFrom`.
- `lib/domain/household/household_settings_repository.dart` — port `setPeriodStartDay`, `setWeekStartDay`.
- `lib/data/firestore/firestore_household_settings_repository.dart` — adapter cho hai setter, hằng `periodStartDayField`, `weekStartDayField`, chặn giá trị ngoài miền.
- `lib/presentation/household/household_settings_screen.dart` — hai dòng S23, sheet chọn, dialog xác nhận, snackbar lỗi.
- `lib/l10n/app_vi.arb`, `lib/l10n/app_en.arb` — nhãn, tiêu đề sheet, dialog, nút "Đổi"; mô tả `@createHouseholdPeriodDay` nêu S23.
- `test/support/fake_household_settings_repository.dart`, `test/support/fake_household_repository.dart`, `test/support/book_harness.dart` — fake ghi nhận setter mới, `testHousehold(weekStartDay:)`, `pumpBook(households:)`.
- `test/domain/household/household_test.dart`, `test/domain/period/period_test.dart` — đọc `week_start_day`, miền giá trị.
- `test/data/firestore/firestore_household_settings_repository_test.dart` — đường dẫn, merge, lỗi chỉ mã, ngoài miền không ghi.
- `test/presentation/household/household_settings_screen_test.dart` — mọi dòng Matrix, vi/en, 200% ở 360 px.
- `test/presentation/home/home_body_test.dart`, `test/presentation/book/book_screen_test.dart` — Period card của Home và Sổ đổi khoảng ngay khi Hộ phát lại.
- `test/rules/firestore.test.ts` — 5 test `settings/period` (Story 4.1).
- `integration_test/app_test.dart` — bước `_periodSettings` (Kỳ 25 → server + Home, tuần Chủ nhật → server, trả về ngày 5 và Thứ Hai), ảnh 29a–29e.

**Review:** 19 phát hiện — 0 high, 3 medium, 11 low, 5 false. Patch: 1 nhóm medium (test Sổ đổi Kỳ, gộp 3 phát hiện) và 4 nhóm low (integration trả tuần về Thứ Hai; thân dialog nói đổi lại được; mô tả ARB; test 200%/English cho dialog tuần). Không defer. Bị loại (lý do trong Review Triage Log): ngày đầu tuần chưa có nơi dùng (đúng intent, 4.2/4.3); test offline bằng Completer; `current` cũ khi sửa đồng thời từ hai máy; dời helper miền Kỳ; chạm đôi mở hai sheet; lệch qua nửa đêm trong e2e; offline/từ chối chỉ qua fake; Rules cho cập nhật hai trường và xoá `week_start_day` (khớp intent, nhánh đã có test).

**Follow-up review:** `false` — lượt đầu, patch 0 high, 1 medium, 4 low.

**Kiểm chứng:**
- `dart format --set-exit-if-changed` (theo lô 80 tệp vì giới hạn dòng lệnh Windows) — không đổi.
- `flutter analyze` — không lỗi; `dart run tool/check_imports.dart` — OK.
- `flutter test` — 3051 pass, 1 skip có sẵn.
- `npm --prefix test/rules test` — 323/323; `npm --prefix functions test` — 313/313.
- `flutter test integration_test --flavor dev -d emulator-5554` — 59/59 pass, chạy trước và sau các patch review.

**Rủi ro còn lại:**
- Ngày đầu tuần mới chỉ được lưu và hiện; chưa màn nào tính theo tuần (Story 4.2/4.3 sẽ dùng `CurrentHousehold.weekStartDay`).
- S26 không có test riêng cho Kỳ mới; nó đọc cùng `periodStartDay` như Home và Sổ.
- Firestore Emulator dùng chung đôi lúc trả 500 khi xoá dữ liệu ("Stream is already completed") sau lượt automation test; một lần chạy Rules bị huỷ vì lỗi này, lần chạy lại đều xanh. Đây là trạng thái của Emulator, không phải lỗi code.
