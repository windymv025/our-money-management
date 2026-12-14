---
title: 'Story 15.4: Khách mời và Tiền mừng'
type: 'feature'
created: '2026-12-13'
baseline_revision: '5707962cd2e749d1fb71b9ded0821ebe74652f7c'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-15-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-15-3-gan-khoan-thu-chi-vao-dam-tiec.md'
  - '{project-root}/docs/riverpod-guide.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Domain, DTO và `LedgerWriter` đã có `EventGuest` (15.1) và S49 có tab Khách mời (15.2), nhưng tab chỉ là `empty-state`: không thêm, sửa, xoá, tìm, lọc, sắp xếp được Khách mời, không có S51, không có Tra cứu Khách mời ở S48 (FR-64, UX-DR456, UX-DR497, UX-DR500).

**Approach:** Thêm use case ghi Khách mời qua `LedgerWriter`, hàm thuần cho lọc/sắp xếp/tóm tắt/tra cứu/gợi ý, tab Khách mời thật ở S49, sheet S51 (Thêm nhanh), Tra cứu Khách mời ở S48 và chuỗi ARB `vi`/`en`.

## Boundaries & Constraints

**Always:**
- Đọc trước khi sửa: spine AD-3 đến AD-6, AD-12, AD-30; `docs/riverpod-guide.md` mục 9. Calm Layers, `Symbols.*_rounded`, ARB `vi`/`en` cho mọi chuỗi (tiền tố `eventsGuest*`, `eventsLookup*`, `eventsRelation*`).
- **Tab Khách mời:** dải tóm tắt (N Khách mời · M người dự · tổng Tiền mừng), ô tìm (tên, quan hệ, ghi chú; không phân biệt dấu và hoa thường), `filter-chip` Quan hệ và Có đến, sắp xếp Tên · Tiền mừng · Quan hệ · Mới thêm, danh sách `guest-row` cuộn ảo hoá; expanded là bảng có tiêu đề cột sắp xếp. Trống → `EmptyState`; lọc không còn gì → "không khớp" kèm nút bỏ lọc. Người xem và Người ghi tạm khoá: xem, tìm, lọc; không nút thêm, sửa, xoá.
- **S51:** họ tên (≤ 100, trống báo `field-error`), quan hệ (chip theo loại Đám tiệc: Bạn cô dâu, Bạn chú rể chỉ ở Cưới, Đám hỏi; cộng quan hệ Hộ đã dùng; "Khác…" gõ tên), Tiền mừng (số tiền ≥ 0, phím `000`), số người đi cùng 0–99, Có đến (Có · Không · Chưa rõ; mặc định Chưa rõ trước ngày tổ chức, Có từ ngày tổ chức), hình thức nhận (Tiền mặt · Chuyển khoản, chạm lại để bỏ), quà hiện vật (≤ 200, chú thích "Chỉ ghi chú, không tính vào Tiền mừng"), ghi chú. Ghi qua `LedgerWriter`, chạy offline.
- **Thêm nhanh:** "Lưu và thêm tiếp" giữ sheet mở, xoá các ô trừ quan hệ, tiêu điểm về Họ tên, đọc "Đã thêm <tên>". Họ tên gợi ý từ Khách mời các Đám tiệc khác của Hộ kèm "đã mừng … ở …"; trùng tên trong cùng Đám tiệc chỉ cảnh báo, vẫn lưu.
- **Hàng:** chạm mở S51 sửa; nhấn giữ (⋮ ở expanded) → Xoá = xoá mềm + snackbar Hoàn tác 5 giây. Quà hiện vật có icon `redeem` ở dòng 2 và không vào Tiền mừng, Thu, Tổng.
- **S48 Tra cứu Khách mời:** gõ tên → Khách mời khớp ở mọi Đám tiệc chưa xoá ("Tên · Quan hệ — mừng … ở … (ngày)", thêm "+ quà"); chạm mở S49 tab Khách mời lọc tên đó.
- **Riêng tư:** không log, analytics, báo lỗi mang họ tên, quan hệ, ghi chú, Tiền mừng; `toString` của các lớp mới không lộ; có test bộ lọc `ErrorReporter` với entity Khách mời.

**Never:**
- Không đổi Rules, DTO, `EventGuest` của 15.1; không Tổng quan/biểu đồ (15.5); không Excel (15.6); không Mừng vàng (16.5).
- Không `Icons.*`, không `double` tiền, không `updated_at`, không commit file sinh, không truy vấn Firestore riêng.
- Không chạy `flutter test` đầy đủ, `npm test` đầy đủ, `integration_test`/`flutter drive`, goldens Linux.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Thêm nhanh 3 | S51, "Lưu và thêm tiếp" ×2 rồi "Lưu" | 3 Khách mời, quan hệ giữ, ô khác xoá | — |
| Họ tên trống | Lưu | `field-error`, không ghi | — |
| Trùng tên | Tên đã có trong Đám tiệc | cảnh báo, vẫn lưu | — |
| Xoá | nhấn giữ → Xoá | xoá mềm, Hoàn tác 5 giây | — |
| Tra cứu | "nguyen van an" | khớp "Nguyễn Văn An" mọi Đám tiệc chưa xoá | — |
| Người xem | mở tab | xem, tìm, lọc; không thêm/sửa/xoá | — |
| Đám tiệc đã xoá | Khách mời của nó | ẩn ở tab, tra cứu, gợi ý | — |

</intent-contract>

## Code Map

- Domain mới: `lib/domain/events/guest_list.dart` (`GuestFilter`, `GuestSort`, `filterAndSortGuests`, `guestSummary`, `defaultGuestAttendance`, `hasGuestNamed`, `guestNameSuggestions`, `lookupGuests`, `fixedRelationsFor`), `guest_use_cases.dart` (`CreateGuest`, `UpdateGuest`, `DeleteGuest`, `RestoreGuest`); dùng `EventGuestChange` (`ledger_writer.dart` 661), `guestRelationSuggestions` (`event_suggestions.dart`).
- Provider: `lib/app/providers.dart` `eventGuestUseCases`; `presentation/events/events_providers.dart` `EventGuestFilterState`, `EventGuestSortState`, `eventGuestsView`, `GuestLookupQuery`, `guestLookupHits`.
- UI: `event_guests_tab.dart` (`EventGuestsSlivers`, `GuestControls`, `GuestRow`, `deleteGuestWithUndo`), `guest_sheet.dart` (S51), `guest_lookup.dart` (S48), `guest_labels.dart`; `event_detail_screen.dart` (tab thật, `_GuestQueryOpener`, `guestQuery`), `events_screen.dart` (hộp Tra cứu), `app/router.dart` (`eventDetail(id, guestQuery:)`).
- Test: `test/domain/events/guest_{list,use_cases}_test.dart`, `test/presentation/events/{event_guests_tab,guest_lookup}_test.dart` (+ goldens Windows), `test/services/report_scrubber_test.dart`, `integration_test/app_test.dart` (`_eventGuests`).

## Tasks & Acceptance

**Execution:**
- `lib/domain/events/guest_*.dart`, provider `eventGuestUseCases` -- AC 1–6
- `lib/presentation/events/**`, `router.dart` -- tab, S51, Tra cứu -- AC 1–6
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi mới
- `test/**`, `integration_test/app_test.dart` (luồng S49 trống → Thêm nhanh 3 → tìm → sắp xếp Tiền mừng → sửa Có đến → xoá + Hoàn tác → Tra cứu ở S48, `takeScreenshot` ở S51, danh sách, Tra cứu; chỉ `flutter analyze`), goldens Windows

**Acceptance Criteria:**
- Given S49 tab Khách mời, when mở, then dải tóm tắt, tìm, chip, sắp xếp, danh sách cuộn ảo hoá (1.000 Khách mời: chỉ dựng hàng trên màn hình; lọc/sắp xếp 1.000 < 500 ms trong unit test).
- Given S51, when điền và Lưu hoặc "Lưu và thêm tiếp", then ghi qua `LedgerWriter`; quan hệ giữ, tiêu điểm về Họ tên, đọc "Đã thêm".
- Given Khách mời có quà hiện vật, then chú thích, icon `redeem`, không vào tổng.
- Given một hàng, when chạm / nhấn giữ → Xoá, then sửa / xoá mềm + Hoàn tác 5 giây.
- Given S48 Tra cứu, when gõ tên, then khớp không phân biệt dấu ở Đám tiệc chưa xoá; chạm mở S49 lọc tên.
- Given Người xem, then không thêm, sửa, xoá.
- Given lỗi chứa Khách mời, then báo lỗi chỉ mang tên kiểu.

## Spec Change Log

## Review Triage Log

### 2026-12-13 — Review pass
- verdicts: 30 findings (blind 12, edge-case 10, verification-gap 4, intent-alignment descriptive; overlaps share a root) — high 0, medium 0, low 9, false 0, maybe-false 0; the rest low and rejected
- findings:
  - `[low]` `patch` Tapping a name suggestion in "Khác…" mode kept the typed relation text — the tap leaves other-relation mode; test added
  - `[low]` `patch` The edit form set the name text inside `build` and fired the name listener — the listener is detached while the form is filled
  - `[low]` `patch` A failed delete or a failed Hoàn tác was silent — both show the failure message; test added for delete
  - `[low]` `patch` The delete snackbar has an action and could stay up — `persist: false`, test that it goes after 5 s
  - `[low]` `patch` `_GuestQueryOpener` read the lookup name once — `didUpdateWidget` applies a new name
  - `[low]` `patch` No test of the default attendance (Có from the event day, also after quick add), of the filter surviving a tab switch, or of `toString` of the new classes — tests added
  - `[low]` `patch` `_resetForNext` took an unused relation argument — removed
  - `[low]` `reject` Guest name in the S49 route query — the app has no route observer, analytics screen event or breadcrumb of routes (searched `lib/`); the route only lives inside the app
  - `[low]` `reject` Sort by gift compares raw minor units across currencies; "Mới thêm" by UUID v7 order breaks for UUID v5 import rows — guests are written in the main currency here; imports are Story 15.6
  - `[low]` `reject` Long-press menu opens at the row, no focus ring on the sort chips, dead negative-gift branch, "000" on a decimal comma, no unsaved-changes guard, other-currency gifts left out of the strip (same as `eventTotals`), no English or dark golden, no locked-recorder test (same provider as the viewer), wall-clock 500 ms check, announcement not asserted (needs a platform-channel mock), lookup box only with events — cosmetic or by the story's ASSUMPTION; the fix adds guards or surface
  - intent-alignment: reading A (full vertical slice) implemented; the integration flow, the 1,000-guest feel on a mid-range Android and the Linux goldens are for epic QA / manual check



## Design Notes

- Tổng Tiền mừng của dải tóm tắt chỉ cộng Tiền mừng cùng Tiền chính, như `eventTotals`; quà hiện vật không bao giờ được cộng.
- Bộ lọc, sắp xếp và tab của S49 được giữ bằng `listenManual` khi S49 mở, nên đổi tab không mất bộ lọc.
- Tên Khách mời đi trong query `guest` của route S49 (chỉ trong app, không có route observer hay analytics ghi route).

## Verification

**Commands (chế độ batch, chỉ test của file đã đổi):**
- `dart run build_runner build`, `dart format`, `flutter analyze`, `dart run tool/check_imports.dart` -- sạch
- `flutter test test/domain/events test/presentation/events test/services/report_scrubber_test.dart`; goldens Windows bằng `--update-goldens` -- qua
- `flutter test integration_test` / `flutter drive` -- deferred to epic QA

## Auto Run Result

Status: done

**Summary:** S49 Khách mời tab (summary strip, search, Quan hệ and Có đến chips, sort, lazy `guest-row` list, sortable table on expanded), S51 guest sheet with quick add "Lưu và thêm tiếp", name suggestions from other events and duplicate warning, in-kind gift as a note with the caption and `redeem` icon, delete with a 5-second Hoàn tác, S48 Tra cứu Khách mời that opens S49 filtered, viewers read-only, guest use cases through `LedgerWriter`, ARB `vi`/`en`.

**Files:** `lib/domain/events/{guest_list,guest_use_cases}.dart`, `lib/presentation/events/{event_guests_tab,guest_sheet,guest_lookup,guest_labels}.dart`, edits in `events_providers`, `event_detail_screen` (tab, opener, budget row no longer overflows at 200% text), `events_screen`, `providers.dart`, `router.dart`, ARB; tests, Windows goldens, `integration_test/app_test.dart` (`_eventGuests`).

**Review:** 7 low patches applied, 0 deferred, rest rejected with reasons in the log. Follow-up review not recommended (patched: low 7, no high or medium).

**Verification:** `flutter analyze`, `dart format`, `check_imports` clean; `flutter test` on test/domain/events, test/presentation/events, test/services, test/l10n pass. 1,000 guests: unit test filters and sorts in under 500 ms and the widget test builds only the rows on screen; the feel on a mid-range Android is for a manual check. `integration_test` / `flutter drive`: deferred to epic QA.

**Residual risks:** `_eventGuests` flow never run (epic QA); no Linux goldens; the guest name travels in the S49 route query.
