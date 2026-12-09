# Epic 11 Context: Thao tác sổ nâng cao (Advanced Ledger Operations)

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Owners and Recorders get faster, safer ledger housekeeping: copy a transaction, select many and edit or delete them in one go, attach notes to a day, attach receipt photos (even offline, uploaded later), and do all ledger and record-form work from the keyboard on desktop web for statement reconciliation.

## Stories

- Story 11.1: Sao chép Giao dịch
- Story 11.2: Chọn nhiều và sửa hàng loạt
- Story 11.3: Ghi chú theo ngày
- Story 11.4: Ảnh hoá đơn
- Story 11.5: Thao tác bàn phím trên máy tính

## Requirements & Constraints

- Only Owner and Recorder copy, bulk-edit, create day notes or attach photos; Viewers do not get these actions but can see day notes and photos of transactions they may see. Rules need tests for day notes.
- Copy: both "keep original date" and "use today" open the record form pre-filled and unsaved; the saved copy is an independent transaction created by the copier. It never carries photos, edit history, recurring link or installment. If the source is a transfer to/from another member's private fund, the copy leaves that private side blank so the copier picks their own account.
- Bulk edit: selectable by long-press, menu "Chọn", or a screen-reader action; "select all results" covers rows not yet scrolled to when searching/filtering. Rows with another member's private-fund transfers are disabled but focusable, with a spoken reason. Pickers offer only valid values (category matches type; account only ones the editor can see, applies only to income/expense). Confirmation states "change N, skip M (reason)"; delete moves to trash (restorable 30 days). Each changed transaction gets an edit-history entry; delete is soft. Bulk edit over 100 transactions requires network; offline shows the offline pill and a snackbar reports the result.
- Day notes: many per day, date + text + optional colour (six, each labelled, plus "no colour"); stored in `day_notes`, writable offline; included in search, in the export file, and in the post-import to-do link.
- Photos: compressed before upload; attaching never blocks an offline save; pending shows "Chờ tải", failure shows "Chưa tải được" with per-photo retry while the transaction stays saved; full-screen viewer with prev/next, "Ảnh 2 trên 5", save to device, close.
- Keyboard (expanded web): defined Tab order, single tab stop into the table with arrow/Home/End/PageUp/PageDown, Space toggles selection, Enter opens detail pane, Esc clears selection; filter popover and chips are keyboard-operable; Enter saves (Ctrl/Cmd+Enter in every field); `N` opens new transaction, `/` focuses search; shortcut list in user menu; focused elements scroll clear of sticky regions.
- UI strings only through ARB (vi, en); tests per feature as in AGENTS.md.

## Technical Decisions

- All writes go from a use case through `LedgerWriter` (copy and bulk edit included); it picks the zone, sets the `pf:` alias, adds write fields, and splits batches within Rules lookup limits.
- A copy is marked with `origin: copy` (never a new `kind`; `kind` stays income/expense/transfer). Tags are a string array on the transaction.
- Photos are companion docs `attachments/{id}` (`transaction_id`, `status: pending_upload | uploaded`, path) in the same zone as the transaction and written in the same batch. The upload service runs as a background task, uploads to a zone-specific Storage path (`households/{hid}/attachments/...` or `households/{hid}/private/{membership_id}/attachments/...`) and updates only the attachment doc, never the transaction doc. Storage Rules check membership with at most 2 Firestore doc reads per rule; tests run on the Emulator.
- A transaction that moves zone (Story 6.5) carries photos via `pending_move`: copy the file to the destination zone, then delete the old one.
- Bulk edit over 100 transactions needs network; each edit-history entry uses the batch `write_id` protocol; delete is soft (`deleted_at`).
- Private-fund data is readable by that membership only; never expose it in bulk selection or copy.
- Group by `occurred_on`; no derived values stored.

## UX & Interaction Patterns

- Selection mode: `batch-action-bar` "Đã chọn N" with Đổi ngày · Ghi chú · Tài khoản tiền · Danh mục · Tag · Xoá (compact: replaces bottom nav, two rows); exit by ✕, Back or Esc. On compact/medium the checkbox sits at row start inside the `day-group` block (replacing the category icon, min height 56), selected row uses `surface-container`; day headings are not selectable and do not open the record form in selection mode. On desktop an always-visible checkbox column.
- "Chọn tất cả kết quả" sits next to the "N Giao dịch khớp" line of `summary-strip` (compact) or the strip above the table (expanded).
- Day notes: `day-note-card` directly under the day heading inside the `day-group` block; Calendar shows a note icon in the cell; a Notes view is added to `view-switcher` (newest first, tap opens the edit screen S15). Entry points are the calendar day menu and the Notes "Tạo" button, not the day heading (a heading tap records a transaction).
- Photos: `photo-thumb` row in the record form (S11) chip "Ảnh" with per-photo remove; S12 shows thumbnails with status labels.
- Components: `batch-action-bar`, `checkbox`, `day-note-card`, `photo-thumb`, `input-chip`, `book-table`, `record-form-panel`.

## Cross-Story Dependencies

- Builds on the Book screens and record form from Epic 4 (Stories 4.11-4.14, 4.19: heading record, compact layout, search/filter, sidebar); 11.2 needs the `summary-strip` and `day-group` layout from 4.13; 11.5 re-verifies the Story 4.14 header order and adds the skip link.
- 11.2 and 11.3 use the search from Story 4.5; 11.3 also extends export (Epic 5) and the post-import to-do (Story 9.3).
- 11.4 depends on zone-change handling in Story 6.5 and on the background sync/upload service (AD-21).
- 11.5 covers the selection model of 11.2 (Space, Esc, Shift+Tab to the action bar) and filters from 4.14.
