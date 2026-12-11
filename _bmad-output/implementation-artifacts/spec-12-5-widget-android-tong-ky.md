---
title: 'Story 12.5: Widget Android tổng Kỳ'
type: 'feature'
created: '2026-12-10'
status: 'done'
baseline_revision: '439437e8e215dd14c164a079be9ca3a11c41ae28'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-12-context.md'
warnings: []
deferred:
  - summary: >-
      Widget tổng Kỳ chưa đổi Kỳ khi qua nửa đêm lúc app đóng (đọc lại kho cũ), và phần Kotlin không có test tự động.
    evidence: |-
      `updatePeriodMillis` chỉ đọc lại kho; kho không có mốc ngày. Chỉ biên dịch được Kotlin; cần kiểm tay hoặc `--android-qa`.
    location: >-
      android/app/src/main/kotlin/com/ourmoney/app/PeriodTotalsWidgetProvider.kt
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Người dùng Android muốn liếc màn hình chính là biết Thu, Chi, Còn lại của Kỳ hiện tại, không phải mở app.

**Approach:** Một widget Android thứ hai (Kotlin `AppWidgetProvider`, 2×1 và 4×1) chỉ đọc một kho cục bộ do app ghi (dòng Kỳ, nhãn, ba số đã định dạng, màu chủ đề). App tính số bằng đúng hàm của thẻ Kỳ ở Home (`incomeExpenseTotals`) và ghi lại mỗi khi sổ, Kỳ, ngôn ngữ, chủ đề hoặc khoá app đổi; khoá app bật thì kho không có số nào, chỉ "Mở khoá để xem".

## Boundaries & Constraints

**Always:**
- Số theo quy tắc FR-25 (`incomeExpenseTotals`: Chuyển khoản tính như Chi khi đích tính vậy; không Carry-over) từ `LedgerStore` của chính người dùng, nên không có Quỹ riêng của người khác. Mọi vai trò xem được.
- Khoá app bật (`AppLockState.enabled`, không phải `locked`): kho không chứa số tiền, widget chỉ tên app và "Mở khoá để xem".
- Chạm widget mở Home qua lối vào AD-28 (`/home` đi qua `allowedQuickRecordLocation`); native không ghi sổ. Đăng xuất, không còn Hộ: kho trống (cổng `clear` xoá mọi kho).
- Màu lấy từ chủ đề màu đang chọn qua kho (sáng/tối theo `uiMode`); không màu Thu/Chi. Chuỗi Dart qua ARB (`vi`, `en`).

**Never:** ghi sổ hay gọi Firestore từ native; lưu số đã suy ra ngoài kho widget; chạy `flutter test integration_test`, `flutter drive`, bộ test đầy đủ, golden Linux ở lượt batch này.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Thành viên bình thường | Có Giao dịch trong Kỳ | Kho có dòng Kỳ, Thu, Chi, Còn lại; không tính Chuyển khoản nội bộ, ngoài Kỳ, đã xoá | — |
| Người xem | Vai trò Người xem | Cùng số | — |
| Khoá app bật | `enabled` | Không số nào trong kho; "Mở khoá để xem" | — |
| Đổi ngôn ngữ / chủ đề | Cài đặt đổi | Ghi lại; đổi thứ không liên quan thì không ghi | — |
| Chưa đăng nhập / không Hộ | auth null | Không ghi; kho do `clear` xoá | — |
| Kho trống hoặc hỏng | JSON lỗi | Widget hiện tên app, không crash | Đọc lỗi → coi như trống |

</intent-contract>

## Code Map

- `lib/domain/widgets/period_totals_widget_data.dart` (mới) -- dữ liệu kho, JSON, Dart thuần; dùng lại `QuickRecordWidgetPalette`.
- `lib/presentation/widgets/period_totals_widget_sync.dart` (mới) -- `periodTotalsWidgetData` và `PeriodTotalsWidgetSync`; dùng `incomeExpenseTotals`, `currentPeriod`, `appTodayProvider`, `appLockControllerProvider`; `widgetPalette` mở ra từ `quick_record_widget_sync.dart`.
- `lib/services/quick_record_surface.dart`, `lib/services/impl/widgets/method_channel_quick_record_surface.dart` -- thêm `writePeriodTotals`; `clear` xoá mọi kho. `lib/app/app.dart` -- nghe bộ đồng bộ.
- `android/.../PeriodTotalsWidgetProvider.kt` (mới, kèm `PeriodTotalsStore`), `MainActivity.kt` (kênh `writePeriodTotals`, `clear`), `res/layout/widget_period_totals.xml`, `res/xml/period_totals_widget_info.xml`, strings, `AndroidManifest.xml`.
- `lib/l10n/app_{vi,en}.arb` -- `widgetTotals*`. Tests: `test/domain/widgets/`, `test/presentation/widgets/period_totals_widget_sync_test.dart`, `test/services/impl/widgets/`.

## Tasks & Acceptance

**Execution:**
- Dữ liệu, bộ đồng bộ, cổng, ARB, widget Kotlin/XML/manifest như Code Map -- một nơi quyết định nội dung widget, native chỉ đọc.
- Test đơn vị theo ma trận I/O, qua cổng giả; `integration_test` không đổi (Android-only, kiểm tay).

**Acceptance Criteria:**
- Given widget S39 2×1 hoặc 4×1, when hiển thị, then Thu, Chi, Còn lại của Kỳ hiện tại kèm dòng Kỳ theo FR-25, chạm mở Home.
- Given khoá app bật, when xem widget, then không số tiền, chỉ "Mở khoá để xem".
- Given Giao dịch mới (kể cả từ máy khác), when sổ đổi, then app ghi lại kho và widget vẽ lại; bản web không có widget.

## Spec Change Log

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: ~30 findings from 3 layers (nhiều mục trùng; lớp intent-alignment bỏ qua vì ý định đã rõ) — high 0, medium 3, low 4, false 1, maybe-false 0; phần còn lại gộp hoặc bác
- findings:
  - `[medium]` `[patch]` 2×1 (~110dp) cắt số ba cột — thêm bố cục hẹp (< 180dp): ba dòng "Thu  số", bỏ dòng Kỳ; vẽ lại khi đổi kích thước (`onAppWidgetOptionsChanged`).
  - `[medium]` `[patch]` Thiếu test: sổ đổi từ máy khác, bật khoá lúc chạy, đăng xuất xoá kho; test khoá yếu (`'000'`) — thêm 3 test, đổi sang kiểm `"figures":null` và các số cụ thể.
  - `[low]` `[patch]` `figures` thiếu khoá bị hiện như rỗng — Kotlin kiểm `has` rồi rơi về tên app.
  - `[medium]` `[defer]` Qua nửa đêm khi app đóng widget chưa đổi Kỳ; Kotlin không có test tự động — `deferred`.
  - `[low]` `[reject]` Số cũ trong lúc sổ/Hộ đang nạp (Blind, Edge) — chỉ tạm thời, nạp xong ghi lại; khi hết Hộ/đăng xuất thì `clear` xoá.
  - `[false]` `[reject]` Sao lưu kho (Blind) — `data_extraction_rules` và `allowBackup=false` đã loại mọi sharedpref.
  - `[low]` `[reject]` Ghi lỗi không thử lại (Edge); `description` khi khoá; cổng gộp với `QuickRecordSurface`; so sánh JSON; dùng lại `bookRemaining`; công tắc ẩn số; lớp 4×1 riêng; test Kỳ/chủ đề — việc nhỏ hoặc ngoài ý định, thêm nhánh/tham số không đáng; không có công tắc ẩn số vì AC chỉ yêu cầu ẩn khi khoá app bật.
  - `[low]` `[reject]` Đăng xuất làm `_last` lệch (Gap) — `_last` được đặt null khi auth null hoặc hết Hộ, nên đăng nhập lại ghi lại.

## Auto Run Result

- Tóm tắt: widget Android tổng Kỳ (2×1, 4×1): kho riêng do app ghi (dòng Kỳ, Thu/Chi/Còn lại đã định dạng, màu chủ đề); số tính bằng `incomeExpenseTotals` như thẻ Kỳ ở Home; khoá app bật thì kho không có số, chỉ "Mở khoá để xem"; chạm mở Home qua cổng AD-28; đăng xuất xoá cả hai kho.
- Tệp đổi: `lib/domain/widgets/period_totals_widget_data.dart`, `lib/presentation/widgets/period_totals_widget_sync.dart`, `quick_record_widget_sync.dart` (`widgetPalette`), `lib/services/quick_record_surface.dart` và adapter MethodChannel, `lib/app/app.dart`, ARB vi/en, Android (`PeriodTotalsWidgetProvider.kt`, `MainActivity.kt`, layout, xml, strings, manifest), test tương ứng.
- Review: 3 bản vá, 1 mục hoãn, phần còn lại bị bác kèm lý do.
- Khuyến nghị review tiếp: `false`.
- Kiểm: `flutter analyze` sạch; `dart format` sạch; `check_imports` OK; `flutter test` test/domain/widgets, services/impl/widgets, presentation/widgets qua; Kotlin biên dịch được (`compileDevDebugKotlin`); `integration_test` deferred to epic QA.
- Rủi ro còn lại: Kotlin chưa chạy trên máy thật; xem `deferred`.

## Design Notes

- Dòng Kỳ và số đã định dạng sẵn ở Dart; kho giữ số tiền thật khi khoá tắt (widget phải hiện chúng), và không giữ gì khi khoá bật.
- Widget chỉ được vẽ lại khi app ghi kho hoặc theo `updatePeriodMillis`; qua nửa đêm khi app đóng thì chậm đến lần app chạy kế.

## Verification

**Commands:**
- `flutter analyze` -- expected: No issues found
- `dart format --output=none --set-exit-if-changed lib test` -- expected: không đổi
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test test/domain/widgets test/services/impl/widgets test/presentation/widgets` -- expected: pass
- `flutter test integration_test` (Android) và `flutter drive` (web) -- deferred to epic QA

**Manual checks (if no CLI):**
- Android thật: thêm widget 2×1 và 4×1; số khớp thẻ Kỳ ở Home; bật khoá app thì widget chỉ "Mở khoá để xem"; chạm mở Home; đăng xuất thì widget chỉ còn tên app; đổi chủ đề màu và chế độ tối.
