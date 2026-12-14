---
title: 'Story 15.2: Tạo, sửa và xem danh sách Đám tiệc'
type: 'feature'
created: '2026-12-13'
baseline_revision: '1f2b5930de65fefd02e9c6821f9e5d500b459235'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-15-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-15-1-du-lieu-dam-tiec-khach-moi-va-lien-ket-giao-dich.md'
  - '{project-root}/docs/riverpod-guide.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Story 15.1 đã có dữ liệu Đám tiệc nhưng chưa có màn hình nào: không đường vào từ hub "Hộ và Cài đặt", không danh sách, không form tạo/sửa, không màn chi tiết, không xoá/khôi phục (FR-62, UX-DR497–499).

**Approach:** Thêm mục "Đám tiệc" vào hub (`/household/events`) với S48 (danh sách hai nhóm), S49 (chi tiết, tab Tổng quan · Chi phí · Khách mời), S50 (form tạo/sửa, đánh dấu xong/mở lại, vùng nguy hiểm) và màn "Đám tiệc đã xoá" có Khôi phục trong 30 ngày; use case `Create/Update/Delete/RestoreEvent` ghi qua `LedgerWriter` (đã có `EventChange`), cộng chuỗi ARB `vi`/`en` và test.

## Boundaries & Constraints

**Always:**
- **Đọc trước khi sửa:** spine AD-3 đến AD-6, AD-12, AD-30; `docs/riverpod-guide.md` (mục 9 là checklist review). Calm Layers: `GroupedListSection`, `TonalButton`, `DangerZone`/`DangerTonalButton`, `EmptyState`, `FieldError`, `ConfirmDialog`, `RowTag`, `PendingSyncPill`; không `OutlinedButton`, không token màu mới, icon `Symbols.*_rounded`.
- **Hub:** `AppDestination.events` (`/household/events`) nằm giữa Cài đặt Hộ và Danh mục trong `householdHubItems`; mọi `switch` của `AppDestination` đủ nhánh; route S48 là con của `HubFrame`, S49 là route con `:eventId` của nó (toàn màn, quay lại, không bottom-nav; mở được từ nơi khác bằng đường dẫn này). S50 và "Đám tiệc đã xoá" là route gốc như `newRecurring`/`deletedMoneyAccounts`, bọc `FullScreenPage` + `WriteAccessGate`.
- **Use case** (`lib/domain/events/event_use_cases.dart`, Dart thuần, `Result<_, Failure>`, theo `day_note_use_cases.dart`): `CreateEvent` (id UUID v7, `validateEvent`), `UpdateEvent` (không ghi nếu không đổi; `NotFoundFailure` nếu mất hoặc đã xoá), `DeleteEvent` (`EventChange.delete`, một document), `RestoreEvent` (chỉ khi `deletedAt` còn trong 30 ngày — hàm `canRestoreEvent`/`eventRestoreDaysLeft` cạnh `restoreWindow` của `transactions/trash.dart`), `EventUseCases` gom; provider `eventUseCases` trong `lib/app/providers.dart`.
- **Danh sách (hàm thuần trong `domain/events/`, có test):** `liveEvents`, `deletedEvents` (còn khôi phục được, mới xoá trước), nhóm **Sắp tới** = `planned` và `(endsOn ?? startsOn)` chưa qua `today` (ngày gần nhất trước), nhóm **Đã qua / Đã xong** = còn lại (mới nhất trước); hàng của `planned` đã qua ghi "Đã qua", `done` ghi "Đã xong", sắp tới ghi "Sắp tới"/"Đang diễn ra" (`row-tag`). Ngày so theo `CalendarDay` của `appToday`, không đổi giờ.
- **Quyền:** `HouseholdPermission.recordTransactions`. Người xem và Người ghi tạm khoá: ẩn nút Tạo, mục Sửa, Xoá, Khôi phục và `onTap` mở form (ẩn, không mờ); vẫn xem S48, S49, "Đám tiệc đã xoá" chỉ-đọc (không có Khôi phục).
- **S48:** hai nhóm `GroupedListSection` trong danh sách lười (`SliverList.builder` hoặc tương đương), hàng `event-card` (icon loại, tên, "loại · ngày · địa điểm", `RowTag`, `PendingSyncPill` khi chưa lên máy chủ), khoá `events-row-<id>`; trống → `EmptyState` "Chưa có Đám tiệc nào." + "Tạo Đám tiệc" (chỉ khi được ghi); menu ⋮ có "Đám tiệc đã xoá" (Mẫu/Excel thuộc 15.6, không thêm). Không Tổng có dấu, không tra Khách mời (15.4, 15.5).
- **S50:** chip loại (Cưới, Đám hỏi, Sinh nhật, Đầy tháng/Thôi nôi, Tân gia, Tang lễ, Khác) và "Loại khác…" gõ tên (≤ 40; gợi ý từ `eventTypeSuggestions`); tên (≤ 80), ngày tổ chức, ngày kết thúc tuỳ chọn, địa điểm, dịch vụ nhận tiệc và liên hệ (`vendorNotes`), Ngân sách theo Tiền chính (`AmountInput`, Tiền chính của Hộ), các khoản dự kiến (tên, Danh mục Chi tuỳ chọn qua `showCategoryPicker`, số tiền; thêm/xoá hàng; tối đa 50), ghi chú, Lưu. Lỗi bằng `FieldError`: tên trống, ngày kết thúc trước ngày tổ chức, quá 50 khoản (thông điệp riêng, nút thêm khoản vẫn báo lỗi thay vì ẩn). Chế độ sửa thêm "Đánh dấu đã xong" / "Mở lại" (`TonalButton`) và nhóm "Vùng nguy hiểm" cuối form (`DangerZone`, "Xoá Đám tiệc") với `ConfirmDialog` "N Giao dịch đã gắn vẫn ở lại Sổ. Khôi phục được trong 30 ngày." (N đếm Giao dịch chưa xoá có `eventId`). Ghi offline được; thoát khi có thay đổi chưa lưu hỏi bỏ.
- **S49:** thanh trên quay lại + tên + ⋮ (Sửa — chỉ khi được ghi); đầu màn loại, ngày, trạng thái, địa điểm (chạm mở sheet đủ thông tin: dịch vụ, ghi chú); `primary-tabs` Tổng quan · Chi phí · Khách mời (trích `_PrimaryTabs` của `reports_screen.dart` thành widget dùng chung); Tổng quan hiện Ngân sách và các khoản dự kiến (không số "đã chi" — thuộc 15.5), hai tab kia hiện `EmptyState` (mô tả sẽ có ở story sau); expanded hai cột; Đám tiệc mất hoặc đã xoá → trạng thái "không còn" có nút quay lại.
- **Provider** (`lib/presentation/events/events_providers.dart`, `@riverpod`): dữ liệu dẫn xuất (nhóm, đã xoá, số Giao dịch gắn) tính trong provider, không trong `build`; hàng nhận dữ liệu qua constructor, không watch cả sổ; `.select`; `eventsProvider`/`event(id)` family theo id ổn định; test `ProviderContainer`.
- **Riêng tư và ngôn ngữ:** không log, analytics hay báo lỗi mang tên, địa điểm, số tiền; mọi chuỗi qua ARB `vi`/`en` (tiền tố `events*`, `navEvents`); test quét khoá ARB `events*` không chứa "lời, lỗ, lãi, profit, loss" (Quyết định 2 của epic); nhãn đọc màn hình đủ (tên, loại, ngày, trạng thái), vùng chạm ≥ 48, dùng được ở 360 px và chữ 200%.

**Never:**
- Không đổi domain/Rules/DTO của 15.1 (trừ thêm hàm thuần mới); không Command mới; không gắn Giao dịch vào Đám tiệc, `event-chip`, bộ lọc Sổ/Báo cáo (15.3); không Khách mời, tra Khách mời (15.4); không `eventTotals` trên màn, Tổng có dấu, biểu đồ (15.5); không Excel (15.6).
- Không `Icons.*`, không `double` cho tiền, không `updated_at`, không commit file sinh (`*.g.dart`, `*.freezed.dart`, `lib/l10n/gen/`), không truy vấn Firestore riêng (đọc qua `LedgerStore`).
- Không chạy `flutter test` đầy đủ, `npm test` đầy đủ, `integration_test`/`flutter drive`, goldens Linux (xem Verification).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Hộ chưa có Đám tiệc | Chủ hộ/Người ghi mở S48 | `EmptyState` + "Tạo Đám tiệc" | — |
| Người xem / Người ghi tạm khoá | Mở S48, S49 | Thấy danh sách và chi tiết; không nút tạo, sửa, xoá, khôi phục | Rules vẫn từ chối nếu ghi |
| Tạo hợp lệ (cả offline) | Loại, tên, ngày | Hàng ở nhóm Sắp tới (kèm `PendingSyncPill` nếu chờ), loại tự gõ gợi ý lần sau | — |
| Dữ liệu sai | Tên trống; kết thúc < tổ chức; 51 khoản | Không ghi; `FieldError` | `InvalidDataFailure` → thông điệp |
| Ngày đã qua | `planned`, ngày tổ chức < hôm nay | Nhóm Đã qua, nhãn "Đã qua" cho tới "Đánh dấu đã xong" | — |
| Đã xong | `done` (cả ngày chưa tới) | Nhóm Đã qua / Đã xong, nhãn "Đã xong", sửa được, "Mở lại" về `planned` | — |
| Xoá | Có 12 Giao dịch gắn | Dialog nêu 12; xoá mềm một document; biến khỏi S48, có trong "đã xoá"; Giao dịch giữ nguyên | — |
| Khôi phục | Xoá ≤ 30 ngày | Hiện lại ở S48 | Quá 30 ngày → không có nút / `InvalidDataFailure` |
| S49 mất | Id không có / đã xoá (kể cả bởi thiết bị khác) | Trạng thái "không còn" + quay lại | — |

</intent-contract>

## Code Map

- `lib/domain/events/{event,event_suggestions,event_totals}.dart` (15.1) -- `Event`, `validateEvent`, `eventTypeSuggestions`; `lib/domain/ledger/ledger_writer.dart` ≈ 600–660 `EventChange.create/update/delete/restore`; `LedgerSnapshot.events` (`ledger_rules.dart` ≈ 179) gồm cả bản đã xoá — lọc `deletedAt`.
- `lib/domain/day_notes/day_note_use_cases.dart` -- mẫu use case; `lib/domain/transactions/trash.dart` -- `restoreWindow`, `canRestore`, `restoreDaysLeft`; `transaction_use_cases.dart` ≈ 561 `RestoreTransaction`.
- `lib/app/providers.dart` ≈ 1190 `dayNoteUseCases` (mẫu `eventUseCases`), `ledgerWriterProvider`, `appTodayProvider` ≈ 558, `currentHouseholdProvider`; `lib/presentation/book/book_providers.dart` ≈ 776 `bookSnapshot`, 561 `isLedgerLoading`.
- Hub: `lib/presentation/shell/app_destination.dart` (enum + `label`, `emptyTitle`, `emptyBody`, `compactLabel`), `household/household_hub.dart` 14–22 `householdHubItems`, `shell/destination_page.dart` (`DestinationPage`, `HubLinkRow`), `lib/app/router.dart` 774–806 vòng con hub (+ `AppRoutes` statics, `appRoutes()` ≈ 562, mẫu `newRecurring` 421–435 / 649–658, `deletedMoneyAccounts` 205/600, route con `:id` của members 828–835).
- Mẫu giao diện: `recurring/recurring_screen.dart` (danh sách, quyền, `EmptyState`), `trash/trash_screen.dart` (`SliverList.builder`, khôi phục + snackbar), `accounts/deleted_accounts_screen.dart` (S28), `day_notes/day_note_form_screen.dart` và `recurring/recurring_form_screen.dart` (form, `WriteAccessGate`, `FullScreenPage`, `ConfirmDialog`, `failureMessage`), `record/record_fields.dart` (`RecordPickerField`), `record/record_pickers.dart` 348 `showCategoryPicker`, `amount/amount_input.dart` + `amount_input_controller.dart`, `reports/reports_screen.dart` 403–453 `_PrimaryTabs`, `book/transaction_row.dart` 45 `RowTag`, `sync/pending_sync_pill.dart`, `common/{grouped_list,tonal_button,danger_zone,empty_state,field_error,confirm_dialog}.dart`.
- ARB: `lib/l10n/app_vi.arb` (template) và `app_en.arb`, mỗi khoá có khối `@key`; `test/l10n/arb_keys_test.dart`. Test: `test/support/shell_harness.dart` `pumpShell`, `fake_household_repository.dart`, `ledger_fixtures.dart` `event(...)`, `ledger_seed.dart` `seedEvent`; mẫu `test/presentation/recurring/recurring_screen_test.dart`; goldens `goldens/windows/`. Integration: `integration_test/app_test.dart` (hàm riêng như `_recurring` ≈ 9872, gọi tuần tự ≈ 1122), `support/screenshots.dart` `takeScreenshot`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/events/event_use_cases.dart`, `event_list.dart` -- use case, cửa sổ khôi phục, nhóm/sắp xếp/nhãn trạng thái, đếm Giao dịch gắn -- AC 1, 3
- `lib/app/providers.dart`, `lib/presentation/events/events_providers.dart` -- `eventUseCases`, provider dẫn xuất -- AC 1
- `lib/presentation/shell/app_destination.dart`, `household/household_hub.dart`, `lib/app/router.dart` -- mục hub, route S48, S49, S50, đã xoá -- AC 1
- `lib/presentation/events/` (`events_screen.dart`, `event_detail_screen.dart`, `event_form_screen.dart`, `deleted_events_screen.dart`, widget `event-card`) và widget `primary-tabs` dùng chung (trích từ `reports_screen.dart`, Báo cáo đổi sang dùng) -- AC 1–5
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi `events*`, `navEvents`; test quét từ cấm -- AC 6
- `test/**`, `integration_test/app_test.dart` (hàm `_events`: ⚙ › Đám tiệc → S48 trống → tạo → nhóm Sắp tới → S49 → sửa → xoá → khôi phục; `takeScreenshot` ở S48 trống, S50, S49; chỉ `flutter analyze`, không chạy), goldens Windows của S48, S49, S50 (compact/expanded) -- mọi AC

**Acceptance Criteria:**
- Given hub "Hộ và Cài đặt", when mở "Đám tiệc", then S48 hiện hai nhóm đúng thứ tự và nhãn, hoặc `EmptyState` khi trống; Người xem và Người ghi tạm khoá không thấy nút tạo, sửa, xoá, khôi phục.
- Given S50, when điền hợp lệ và Lưu (kể cả offline), then Đám tiệc ghi qua `LedgerWriter` đúng một document và hiện ở S48; tên trống, kết thúc trước tổ chức, quá 50 khoản báo `FieldError` và không ghi.
- Given Đám tiệc `planned` đã qua ngày, when mở S48, then nhãn "Đã qua" cho tới khi "Đánh dấu đã xong"; Đám tiệc đã xong sửa và "Mở lại" được.
- Given chạm một hàng, when S49 mở, then thấy đầu màn, ba tab, Tổng quan hiện Ngân sách và khoản dự kiến, hai tab kia là `EmptyState`; expanded hai cột.
- Given S50 của Đám tiệc có sẵn, when "Xoá Đám tiệc" rồi xác nhận, then xoá mềm một document, biến khỏi S48, có ở "Đám tiệc đã xoá" và Khôi phục được ≤ 30 ngày; Giao dịch gắn không đổi.
- Given trình đọc màn hình, chữ 200%, 360 px, when dùng S48–S50, then nhãn đọc đủ, không cắt chữ, vùng chạm ≥ 48; ARB `events*` không chứa từ cấm.

## Spec Change Log

## Review Triage Log

### 2026-12-13 — Review pass
- verdicts: 29 findings (blind 11, edge-case 12, verification-gap 0, intent-alignment descriptive; overlaps share a root) — high 0, medium 0, low 3, false 4, maybe-false 0; the rest are low and rejected
- findings:
  - `[low]` `patch` Expanded S49 dropped left/right padding — fixed: `padding: padding`; goldens still pass
  - `[low]` `patch` Date picker `initialDate` outside 2000–2100 would assert — fixed: clamp to the range
  - `[low]` `reject` Viewer who deep-links to the form sees it with Save disabled and the lost-access band — same `WriteAccessGate` pattern as every other form; Rules refuse the write
  - `[low]` `reject` Lost update when another device edits while the form is open; stale `_initial` — last-write-wins is how every ledger form works (AD-12); no conflict UI exists
  - `[false]` `reject` `after == before` compares lists by identity — freezed `Event` and `EventBudgetItem` use deep collection equality; the no-change test passes
  - `[low]` `reject` `eventsLoading` shows empty on error or flips on refresh — same as `isLedgerLoading` elsewhere; the ledger stream emits data, not reloads
  - `[low]` `reject` Budget currency taken from the stored event, not the current main currency — the event keeps its own currency (validate requires one ISO currency); changing main currency later is out of this story
  - `[low]` `reject` Restore button stays until midnight after the 30-day edge — the use case refuses with `InvalidDataFailure`; the day provider ticks at midnight
  - `[low]` `reject` `canRestoreEvent` duplicates the rounding of `canRestore` and imports events from `trash.dart` — two small pure functions beside `restoreWindow`; a shared helper is cosmetic
  - `[low]` `reject` `_load` in `build`, `findChildIndexCallback` linear scan, `customTypes` name, unlabeled-item fallback label, `MergeSemantics` on the icon, delete only through Edit, no purge of expired events — cosmetic or by spec (delete lives in S50's danger zone; purge is not in scope)
  - `[low]` `reject` Role not checked inside the use cases — the screens hide actions and Rules enforce `canRecord()`, as for `DayNote`
  - `[false]` `reject` Other `AppDestination` switches may miss `events` — `flutter analyze` is clean, so every switch is exhaustive
  - `[false]` `reject` Event name leaks in logs — no logging of event fields is added
  - `[false]` `reject` Spec says main currency for budget — new events use it; only stored events keep theirs
  - intent-alignment: reading A (full vertical slice) implemented; the e2e covers owner, online, name and venue only — widget tests cover roles, form fields and mark done; no change needed

## Design Notes

- Trạng thái hiển thị suy ra (không lưu): `planned` + đã qua → "Đã qua"; chỉ `done` là trạng thái lưu. "Đã qua" tính theo `endsOn ?? startsOn` so với hôm nay.
- "Đang diễn ra": `startsOn ≤ hôm nay ≤ endsOn` vẫn thuộc nhóm Sắp tới.
- Tab Chi phí và Khách mời chỉ có chỗ giữ chỗ; 15.3 và 15.4 thay thế bằng nội dung thật mà không đổi route hay `primary-tabs`.

## Verification

**Commands (chế độ batch, chỉ test của file đã đổi):**
- `flutter pub get` và `dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`, `flutter analyze`, `dart run tool/check_imports.dart` -- expected: sạch
- `flutter test` trên từng file test thêm/sửa (`test/domain/events/`, `test/presentation/events/`, `test/app/`, `test/l10n/`, test của Báo cáo nếu đụng `_PrimaryTabs`, `test/presentation/shell/`) -- expected: qua; cập nhật goldens Windows bằng `flutter test --update-goldens <file>`
- `flutter test integration_test` / `flutter drive` -- deferred to epic QA

## Auto Run Result

Status: done

**Summary:** S48 (danh sách Đám tiệc, hub mục "Đám tiệc"), S49 (chi tiết, ba tab), S50 (form tạo/sửa, đánh dấu xong, vùng nguy hiểm) và "Đám tiệc đã xoá" (khôi phục ≤ 30 ngày); use case `Create/Update/Delete/RestoreEvent` qua `LedgerWriter`; ARB `vi`/`en`.

**Files:** `lib/domain/events/event_use_cases.dart`, `event_list.dart`; `lib/domain/transactions/trash.dart` (`canRestoreEvent`); `lib/app/providers.dart`, `router.dart`; `lib/presentation/events/*`; `lib/presentation/common/primary_tabs.dart` (trích từ Báo cáo); hub, `app_destination.dart`; ARB; tests (domain, provider, widget + goldens Windows, ARB, hub), `integration_test/app_test.dart` (`_events`).

**Review:** 2 patches applied (expanded S49 padding, date picker clamp), 0 deferred, rest rejected with reasons in the log. Follow-up review not recommended (no high, no medium).

**Verification:** `build_runner`, `flutter analyze`, `dart format`, `check_imports` sạch; `flutter test` trên `test/domain/events`, `test/presentation/events`, `common/primary_tabs`, `test/l10n`, `test/presentation/household`, `test/presentation/reports` qua (483). `integration_test` / `flutter drive`: deferred to epic QA.

**Residual risks:** `_events` integration test chưa từng chạy (epic QA); `GroupedRowsSliver` phẳng hơn `GroupedListSection` (không viền/bóng); số tiền khoản dự kiến dùng ô văn bản, chỉ Ngân sách dùng `AmountInput`; goldens Linux do epic QA tạo.
