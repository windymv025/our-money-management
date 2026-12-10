---
title: 'Story 12.7: Ô Cài đặt nhanh "Ghi Chi" trên Android'
type: 'feature'
created: '2026-12-10'
status: 'done'
baseline_revision: 'd23c382cb57c6188654566baf0232adea6fc19fc'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-12-context.md'
warnings: []
deferred:
  - summary: >-
      Phần Kotlin của ô (`QuickTileService`, `QuickTileStore`, `requestAddTile` trong `MainActivity`) không có test tự động; khoá JSON giữa Dart và Kotlin và `DEFAULT_LOCATION` chỉ được giữ đồng bộ bằng tay.
    evidence: |-
      Repo không có bộ test Kotlin; kho widget và kho thông báo cùng khoảng trống. Cần kiểm tay hoặc `--android-qa`.
    location: >-
      android/app/src/main/kotlin/com/ourmoney/app/QuickTileService.kt
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Người dùng Android muốn kéo bảng Cài đặt nhanh xuống và chạm một lần là mở form ghi Chi.

**Approach:** Kotlin `QuickTileService` ("Ghi Chi") đọc kho riêng trên máy (nhãn đã dịch, dòng "Chỉ xem", cờ "được ghi") do app ghi, và mở `MainActivity` với location `/transaction/new/expense?source=tile` qua `unlockAndRun`. Dòng "Thêm ô vào Cài đặt nhanh" ở Cài đặt › Ghi nhanh gọi `requestAddTileService` (Android 13+), máy cũ hơn hiện hướng dẫn thêm tay.

## Boundaries & Constraints

**Always:**
- Ô là nút hành động: luôn `STATE_INACTIVE`, không bao giờ bật. Cờ "được ghi" tắt thì dòng phụ "Chỉ xem" (Android 10+) nhưng chạm vẫn mở app, để cổng AD-28 và `redirect` đưa về đúng màn.
- Mã Kotlin không đọc, không ghi dữ liệu sổ; kho chỉ có nhãn, "Chỉ xem", cờ và location. Không số tiền, ghi chú, tên.
- App ghi kho mỗi khi đăng nhập, Hộ, Vai trò hay ngôn ngữ đổi; đăng xuất, rời Hộ hoặc xoá tài khoản xoá kho cùng kho widget.
- Chuỗi qua ARB (`vi`, `en`); chỉ Android (`isSupported`); dòng thêm ô chỉ hiện cho Chủ hộ và Người ghi.

**Never:** bộ chọn loại cho ô (chỉ một ô "Ghi Chi"); ghi sổ từ Kotlin; chạy `flutter test integration_test`, `flutter drive`, bộ test đầy đủ, golden Linux ở lượt batch này.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Được ghi | Đăng nhập, có Hộ, Chủ hộ hoặc Người ghi | Kho: `can_record` true, nhãn theo ngôn ngữ | — |
| Không được ghi | Người xem hoặc Người ghi tạm khoá | `can_record` false; ô có dòng "Chỉ xem", chạm vẫn mở app | — |
| Đăng xuất / hết Hộ | Kho đang có | Kho bị xoá cùng kho widget; ô hiện nhãn và "Chỉ xem" mặc định | Lỗi xoá không chặn |
| Thêm ô | Android 13+ | `requestAddTileService`; hộp thoại hệ thống | Lỗi hay từ chối: không hiện hướng dẫn lặp lại |
| Thêm ô | Android dưới 13 | Hộp thoại hướng dẫn thêm tay | — |

</intent-contract>

## Code Map

- `lib/domain/quick_tile/quick_tile_data.dart` (mới) -- nhãn, "Chỉ xem", cờ, location; JSON.
- `lib/services/quick_record_surface.dart` -- thêm `writeTile`, `requestAddTile` (kết quả `QuickTileAddOutcome`); `lib/services/impl/widgets/method_channel_quick_record_surface.dart`; `test/support/fake_quick_record_surface.dart`.
- `lib/app/quick_record_location.dart` -- `tileRecordLocation`.
- `lib/presentation/widgets/quick_record_widget_sync.dart` -- ghi kho ô cùng chỗ với kho widget (`quickTileData`); `clear()` đã gọi khi đăng xuất/hết Hộ.
- `lib/presentation/quick_tile/quick_tile_section.dart` (mới) + `settings_screen.dart` -- dòng "Thêm ô vào Cài đặt nhanh".
- Android: `QuickTileService.kt` (mới, cả `QuickTileStore`), `MainActivity.kt` (kênh `quick_record`: `writeTile`, `requestAddTile`, `clear`), `AndroidManifest.xml`, `res/drawable/ic_tile_record.xml`, `res/values*/strings.xml`.
- `lib/l10n/app_{vi,en}.arb` -- `quickTile*`. Tests: `test/domain/quick_tile/`, `test/presentation/widgets/quick_record_widget_sync_test.dart`, `test/presentation/quick_tile/`, `test/services/impl/widgets/`.

## Tasks & Acceptance

**Execution:**
- Domain, cổng, adapter, Kotlin, manifest, ARB, bộ đồng bộ và dòng Cài đặt như Code Map.
- Test đơn vị: kho ô theo đăng nhập và Vai trò, xoá khi đăng xuất, nội dung không dữ liệu sổ, location qua cổng AD-28; widget test cho dòng Cài đặt (Android 13+ và hướng dẫn tay).

**Acceptance Criteria:**
- Given ô khai trong manifest, when thêm từ bảng sửa hay từ Cài đặt, then ô hiện, không bật.
- Given chạm ô (khoá màn hình hay không), when app mở, then location `/transaction/new/expense?source=tile` qua cổng AD-28; Kotlin không ghi sổ.
- Given chưa đăng nhập, chưa có Hộ, Người xem hoặc Người ghi tạm khoá, when ô hiện, then dòng "Chỉ xem"; chạm vẫn mở app.
- Given đăng xuất, rời Hộ, xoá tài khoản, when dọn máy, then kho ô bị xoá.

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 20 findings — high 0, medium 1, low 5, false 4, maybe-false 0 (10 more rejected as pre-existing pattern or not caused by this change)
- findings:
  - `[medium]` `defer` Kotlin tile không có test tự động, khoá JSON và `DEFAULT_LOCATION` không có gì ràng buộc — repo không có bộ test Kotlin, cùng khoảng trống ở Story 12.4-12.6; ghi vào `deferred`.
  - `[low]` `reject` nhãn ô lệch ngôn ngữ app sau khi kho bị xoá hoặc khi đổi ngôn ngữ hệ thống lúc app đóng — cùng loại khoảng trống đã hoãn ở Story 12.6; app ghi lại khi mở.
  - `[low]` `reject` chạm đúp dòng Cài đặt gọi `requestAddTileService` hai lần — lần hai chỉ trả lỗi, không hỏng gì.
  - `[low]` `reject` Android 7-9 không có dòng phụ "Chỉ xem" — `setSubtitle` chỉ có từ Android 10, đúng AC.
  - `[low]` `reject` `==` của `QuickTileData` mã hoá JSON — cùng cách với `QuickRecordWidgetData`, dữ liệu nhỏ.
  - `[low]` `reject` `DEFAULT_LOCATION` lặp với `tileRecordLocation` — chỉ dùng khi kho trống, cổng AD-28 chặn mọi giá trị sai.
  - `[false]` `reject` vị trí kho "tin tưởng" không kiểm — mọi location vào app đều qua `allowedQuickRecordLocation`.
  - `[false]` `reject` icon trắng hiện xấu trong hộp thoại thêm ô — ô hệ thống bắt buộc icon trắng đơn sắc.
  - `[false]` `reject` không có phản hồi sau khi thêm — hộp thoại hệ thống là phản hồi.
  - `[false]` `reject` "Add expense" lệch "Ghi Chi" — trùng chữ `quickRecordExpense` đang dùng trong app.
  - Các mục còn lại (trả lời kênh hai lần, `getSystemService` null, mất kết quả khi activity huỷ, trùng chuỗi ARB và Android, hướng dẫn OEM, thiếu golden) bị bác: đã nằm trong `try/catch` hoặc không gây hại thực.

## Spec Change Log

## Auto Run Result

- Tóm tắt: ô Cài đặt nhanh "Ghi Chi" (Kotlin `QuickTileService`) mở `MainActivity` với `/transaction/new/expense?source=tile` qua `unlockAndRun` (Android 14+ dùng `PendingIntent`); kho `quick_tile` (nhãn, "Chỉ xem", cờ được ghi, location) do `QuickRecordWidgetSync` ghi mỗi khi đăng nhập, Hộ, Vai trò hay ngôn ngữ đổi và bị `clear()` xoá cùng kho widget; dòng "Thêm ô vào Cài đặt nhanh" ở Cài đặt gọi `requestAddTileService` (Android 13+) hoặc hiện hướng dẫn thêm tay.
- Tệp đổi: `lib/domain/quick_tile/`, `lib/services/quick_record_surface.dart` và adapter MethodChannel, `quick_record_widget_sync.dart`, `lib/presentation/quick_tile/`, `settings_screen.dart`, `quick_record_location.dart`, ARB vi/en, Android (`QuickTileService.kt`, `MainActivity.kt`, manifest, `ic_tile_record.xml`, strings), test và fake tương ứng.
- Review: 0 bản vá, 1 mục hoãn, phần còn lại bị bác kèm lý do (xem Review Triage Log).
- Khuyến nghị review tiếp: `false`.
- Kiểm: `flutter analyze` sạch; `dart format` sạch; `check_imports` OK; `flutter test` test/domain/quick_tile, presentation/quick_tile, presentation/widgets, services/impl/widgets, presentation/settings, presentation/quick_notification qua; `integration_test` deferred to epic QA; Kotlin chưa biên dịch ở lượt này; kiểm tay trên máy Android thật chưa làm.
- Rủi ro còn lại: Kotlin chưa chạy trên máy thật; xem `deferred`.

## Design Notes

- AC nói ô "không dùng được" nhưng "chạm vẫn mở app"; ô `STATE_UNAVAILABLE` không nhận chạm, nên dùng `STATE_INACTIVE` kèm dòng phụ "Chỉ xem".
- Kho ô là kho riêng (`quick_tile`) chứ không dùng kho widget, vì nhãn ô là "Ghi Chi" và ô cần cờ cả khi Mẫu chưa nạp.

## Verification

**Commands:**
- `flutter analyze`; `dart format --output=none --set-exit-if-changed lib test`; `dart run tool/check_imports.dart`
- `flutter test test/domain/quick_tile test/presentation/quick_tile test/presentation/widgets test/services/impl/widgets test/presentation/settings` -- expected: pass
- `flutter test integration_test` (Android) và `flutter drive` (web) -- deferred to epic QA

**Manual (máy Android thật, chưa làm ở lượt không người):** thêm ô bằng cả hai cách; chạm khi màn hình khoá và mở; khoá app bật; Người xem; Android 13 và 14+.
