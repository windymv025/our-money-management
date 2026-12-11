---
title: 'Story 12.4: Widget Android ghi nhanh'
type: 'feature'
created: '2026-12-10'
status: 'done'
baseline_revision: '84f1b97c0b273db25c35fccff535964fcee1d7d8'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-12-context.md'
warnings: []
deferred:
  - summary: >-
      Widget hiện tên Mẫu ở màn hình chính cả khi khoá app bật, và kho còn lại đến lần app chạy kế khi phiên bị thu hồi lúc app đóng.
    evidence: |-
      Spec chỉ yêu cầu form mở sau khi mở khoá; chưa có quyết định về việc ẩn tên Mẫu khi khoá bật (Story 12.5 ẩn số tiền). Kho là SharedPreferences thường, không có dấu người dùng để native kiểm.
    location: >-
      lib/presentation/widgets/quick_record_widget_sync.dart
    severity: medium (unverified)
  - summary: >-
      Phần Kotlin (provider, kênh MainActivity, tô màu, hàng Mẫu theo chiều cao) không có test tự động; `flutter build apk` cũng đang vướng compileSdk 36 so với androidx.core 1.19.
    evidence: |-
      Chỉ biên dịch được Kotlin và gộp tài nguyên; chưa chạy trên máy. Cần kiểm tay hoặc `--android-qa`.
    location: >-
      android/app/src/main/kotlin/com/ourmoney/app/QuickRecordWidgetProvider.kt
    severity: medium

---

<intent-contract>

## Intent

**Problem:** Người dùng Android muốn ghi một khoản ngay từ màn hình chính, không phải tìm app; Story 12.2 đã có cổng AD-28 nhưng chưa có bề mặt nào ngoài thông báo nhắc dùng nó.

**Approach:** Một widget Android (Kotlin `AppWidgetProvider`) chỉ đọc một kho cục bộ do app ghi (nhãn, cờ "được ghi", tối đa 4 Mẫu, màu của chủ đề đang chọn cho sáng và tối); chạm nút gửi location AD-28 (`/transaction/new/<kind>[?template=<id>]&source=widget`) cho `MainActivity`, rồi Dart đưa vào cùng `allowedQuickRecordLocation` và router `redirect` như thông báo nhắc.

## Boundaries & Constraints

**Always:**
- Widget 4×1: ba nút Chi, Thu, Chuyển khoản; 4×2: thêm hàng tối đa 4 Mẫu (đầu danh sách `liveTemplates`, cùng thứ tự S31 và Home). Mỗi nút có nhãn đọc ("Ghi Chi", "Ghi Thu", "Ghi Chuyển khoản"); Mẫu có nhãn "Ghi theo Mẫu <tên>".
- Chi là nút chính (nền `primary`, chữ `on-primary`); Thu và Chuyển khoản là nút phụ viền `outline`, chữ `primary`. Màu do app ghi vào kho từ chủ đề màu đang chọn (cả sáng và tối, native chọn theo `uiMode`); mã native không có màu cố định cho nút và không dùng màu Thu/Chi.
- Kho chỉ chứa dữ liệu người dùng được xem (Mẫu của `LedgerStore` của họ, không có Quỹ riêng của người khác) và chuỗi theo ngôn ngữ giao diện; không số tiền. Native chỉ đọc kho và mở `MainActivity`; không bao giờ ghi sổ.
- Người xem hay Người ghi tạm khoá (không `recordTransactions`): không nút ghi, chỉ tên app và "Chỉ xem". Đăng xuất, rời Hộ, không còn Hộ: xoá kho (widget chỉ còn tên app, chạm mở app).
- Chạm Mẫu mở S11 điền sẵn qua `?template=`; không lưu thẳng. Khoá app bật: form mở sau khi mở khoá (lớp S6 sẵn có, Story 12.1).
- Chuỗi chỉ qua ARB (`vi`, `en`) cho phần Dart; chỉ `lib/services/impl/` dùng MethodChannel; `domain/` là Dart thuần.

**Never:** ghi sổ hay gọi Firestore từ native; tự đặt màu cố định cho nút trong Kotlin/XML (trừ mặt nạ trắng để tô màu); widget tổng Kỳ (Story 12.5); thông báo, ô Cài đặt nhanh, lối tắt (12.6-12.8); chạy `flutter test integration_test`/`flutter drive`/bộ test đầy đủ/golden Linux ở lượt batch này.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Chạm Chi/Thu/Chuyển khoản | Có quyền ghi | `MainActivity` nhận location, Dart gate, S11 đúng tab | Location lạ → Home |
| Chạm Mẫu | Mẫu có số tiền | S11 điền sẵn, Lưu bật; không lưu từ widget | Mẫu đã xoá → S11 trống theo luồng `?template=` sẵn có |
| Người xem / tạm khoá | Không `recordTransactions` | Kho `canRecord=false`: tên app + "Chỉ xem" | — |
| Đăng xuất / rời Hộ | Có kho | Kho bị xoá, widget chỉ còn tên app | Xoá lỗi không chặn đăng xuất |
| Quá 4 Mẫu / Mẫu đã xoá | 6 Mẫu, 1 xoá | 4 Mẫu đầu còn sống, theo thứ tự S31 | — |
| Kho trống hoặc hỏng | Chưa đăng nhập, JSON lỗi | Widget hiện tên app, không crash | Phân tích lỗi → coi như trống |
| App khởi động lạnh từ widget | Intent có location | `takeLaunchLocation` trả location một lần | — |

</intent-contract>

## Code Map

- `lib/app/quick_record_entry.dart` -- máy chủ lối vào ghi nhanh (12.2): nghe thêm `taps`/`takeLaunchLocation` của bề mặt ngoài app, cùng `allowedQuickRecordLocation`; `lib/app/quick_record_location.dart` -- hằng `source` mới `widget`, hàm dựng location.
- `lib/domain/widgets/quick_record_widget_data.dart` (mới) -- dữ liệu kho (Dart thuần), chọn tối đa 4 Mẫu, JSON.
- `lib/services/quick_record_surface.dart` (mới, cổng + bản không làm gì) và `lib/services/impl/widgets/method_channel_quick_record_surface.dart` (mới) -- ghi/xoá kho, `taps`, `takeLaunchLocation`.
- `lib/presentation/widgets/quick_record_widget_sync.dart` (mới) -- bộ đồng bộ kho: nghe đăng nhập, Hộ/vai trò, Mẫu, ngôn ngữ, chủ đề; `lib/app/app.dart` (listen), `lib/app/providers.dart` (provider), `lib/app/bootstrap.dart` (override Android).
- `lib/presentation/auth/sign_out_controller.dart` -- xoá kho sau khi đăng xuất thành công.
- `lib/presentation/theme/color_themes.dart` (`colorSchemeFor`), `lib/presentation/theme/app_colors.dart` -- nguồn màu `primary`, `on-primary`, `outline`, `surface`.
- `android/app/src/main/kotlin/com/ourmoney/app/{MainActivity,QuickRecordWidgetProvider}.kt`, `res/layout/widget_quick_record.xml`, `res/xml/quick_record_widget_info.xml`, `res/drawable/widget_*`, `res/values{,-en}/strings.xml`, `AndroidManifest.xml`.
- `lib/l10n/app_{vi,en}.arb` -- nhãn widget; tests: `test/domain/widgets/`, `test/services/impl/widgets/`, `test/presentation/widgets/`, `test/app/quick_record_entry_test.dart`, `test/presentation/auth/`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/widgets/quick_record_widget_data.dart` -- dữ liệu kho, chọn Mẫu, JSON -- một nơi quyết định nội dung widget.
- `lib/services/quick_record_surface.dart`, `lib/services/impl/widgets/*` -- cổng và adapter MethodChannel -- native chỉ đọc kho.
- `lib/presentation/widgets/quick_record_widget_sync.dart`, `app.dart`, `providers.dart`, `bootstrap.dart`, `sign_out_controller.dart`, ARB -- đồng bộ và xoá kho -- AD-15.
- `lib/app/quick_record_entry.dart`, `quick_record_location.dart` -- nhận location từ widget qua cổng AD-28.
- Android (Kotlin, layout, manifest, strings) -- widget 4×1/4×2, PendingIntent tới `MainActivity`, kênh `com.ourmoney.app/quick_record`.
- Tests -- unit theo ma trận I/O, qua kênh giả; `integration_test` không đổi (Android-only, kiểm tay).

**Acceptance Criteria:**
- Given widget trên màn hình chính, when chạm Chi, Thu hoặc Chuyển khoản, then S11 mở đúng tab qua cổng AD-28; nút có nhãn đọc, Chi `primary`, hai nút kia viền `outline`, màu từ chủ đề trong kho.
- Given tối đa 4 Mẫu, when chạm một Mẫu, then S11 mở điền sẵn, không lưu thẳng.
- Given native, when chạy, then chỉ đọc kho và mở form; kho không có Quỹ riêng của người khác.
- Given khoá app bật, Người xem, đăng xuất, when xem hoặc chạm widget, then form sau mở khoá, Người xem "Chỉ xem", đăng xuất xoá kho.

## Spec Change Log

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: ~34 findings from 4 layers (nhiều mục trùng) — high 0, medium 3, low 3, false 6, maybe-false 3; phần còn lại gộp hoặc bác
- findings:
  - `[medium]` `[defer]` Tên Mẫu hiện khi khoá app bật; kho còn khi phiên bị thu hồi lúc app đóng (Blind, Edge) — `deferred`.
  - `[medium]` `[defer]` Kotlin không có test tự động (Gap, Intent, Blind) — `deferred`, kiểm tay/`--android-qa`.
  - `[low]` `[patch]` Nút cao tối thiểu 40dp dưới mức chạm 48dp (Blind) — đổi `minHeight` thành 48dp.
  - `[medium]` `[patch]` Không test ghi lại khi đổi chủ đề/ngôn ngữ, và nhánh không ghi lại (Gap) — thêm hai test; khẳng định "không số tiền" đổi sang kiểm khoá `amount`/`minor` (Blind).
  - `[low]` `[reject]` Tap rơi nếu Dart chưa nghe (Edge) — app đã chạy thì root widget đã nghe; lúc khởi động lạnh dùng `takeLaunchLocation`.
  - `[false]` `[reject]` Cuộc đua đăng xuất ghi lại kho (Blind) — khi auth về null, bộ đồng bộ xoá kho lần nữa, kết quả cuối là rỗng.
  - `[false]` `[reject]` Người xem đổi sang Người ghi chờ sổ nạp thì kẹt "Chỉ xem" (Edge) — chỉ chờ đến khi sổ nạp xong, ngắn; nhánh không ghi được ghi ngay không cần sổ.
  - `[false]` `[reject]` Kho lẫn Hộ khác khi đổi Hộ (Edge, Gap) — `ledgerStateProvider` dựng lại theo Hộ; không thấy đường tới.
  - `[false]` `[reject]` Widget bỏ qua chủ đề sáng/tối ép trong app (Blind, Edge) — AC ghi rõ "sáng/tối theo hệ thống".
  - `[low]` `[reject]` Màu cố định cho thông điệp khi kho trống (Edge, Intent) — AC chỉ cấm màu cố định cho nút; thông điệp không có nút.
  - `[low]` `[reject]` Hiệu năng dựng lại mỗi lần sổ đổi, JSON so sánh (Blind); thử lại ghi hỏng; `getIdentifier`; không log; phiên bản JSON; `_taps` không đóng; không previewLayout; nhân bản layout; khôi phục tiến trình; test `takeLaunchLocation` qua kênh gốc; test xoá khi đăng xuất do bộ điều khiển — việc nhỏ, không thấy trong dùng thường hoặc sửa thêm nhánh/tham số không đáng; xoá kho vẫn được bộ đồng bộ bảo đảm.
  - `[low]` `[reject]` Người dùng không chọn được Mẫu (Blind, Intent) — Design Notes đã nêu cách hiểu (4 Mẫu đầu theo S31), không phát hiện khác.

## Auto Run Result

- Tóm tắt: widget Android ghi nhanh (4×1 ba nút, 4×2 thêm tối đa 4 Mẫu), kho widget do app ghi (nhãn, cờ được ghi, Mẫu, màu chủ đề sáng/tối), chạm gửi location AD-28 `source=widget` qua `MainActivity` vào cổng 12.2; Người xem/tạm khoá chỉ "Chỉ xem"; đăng xuất, rời Hộ xoá kho.
- Tệp đổi: `lib/domain/widgets/`, `lib/services/quick_record_surface.dart`, `lib/services/impl/widgets/`, `lib/presentation/widgets/quick_record_widget_sync.dart`, `lib/app/{quick_record_entry,quick_record_location,app,providers,bootstrap}.dart`, `sign_out_controller.dart`, ARB vi/en, Android (Kotlin provider, `MainActivity`, layout, drawable, xml, strings, manifest), test tương ứng.
- Review: 2 bản vá (1 medium, 1 low), 2 mục hoãn, phần còn lại bị bác kèm lý do.
- Khuyến nghị review tiếp: `false`.
- Kiểm: `flutter analyze` sạch; `dart format` sạch trên các tệp đổi; `check_imports` OK; `flutter test` test/domain/widgets, services/impl/widgets, presentation/{widgets,auth,reminders}, app qua; Kotlin biên dịch và gộp tài nguyên được (`flutter build apk` vướng compileSdk 36, có từ trước); `integration_test` deferred to epic QA.
- Rủi ro còn lại: xem `deferred`; cần kiểm tay trên Android thật.

## Design Notes

- "Người dùng chọn hiện tối đa 4 Mẫu": hiện 4 Mẫu đầu theo thứ tự S31 (người dùng đổi thứ tự ở đó); không thêm màn chọn riêng.
- Native chọn bảng màu sáng/tối theo `uiMode` lúc vẽ; widget vẽ lại khi app ghi kho hoặc theo `updatePeriodMillis` (đổi chế độ tối khi app đóng có thể chậm đến lần vẽ kế).
- Kho: `SharedPreferences` `quick_record_widget`, khoá `data` (JSON). Mặt nạ trắng của hình bo góc được tô bằng `setColorFilter` từ màu trong kho.

## Verification

**Commands:**
- `flutter analyze` -- expected: No issues found
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: không đổi
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test` các tệp test đã đổi -- expected: pass
- `flutter test integration_test` (Android) và `flutter drive` (web) -- deferred to epic QA

**Manual checks (if no CLI):**
- Android thật: thêm widget 4×1 và 4×2; chạm từng nút mở S11 đúng tab, khoá app bật thì S6 trước; Mẫu mở form điền sẵn; Người xem thấy "Chỉ xem"; đăng xuất thì widget chỉ còn tên app; đổi chủ đề màu và chế độ tối thì màu nút đổi theo.
