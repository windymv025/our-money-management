# Epic 13 Context: Tinh chỉnh theo thói quen

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Small tweaks that make OurMoney feel like the Money Manager the family already knows: user-chosen income/expense colours, the opening view of the Sổ (Book) tab, widget transparency on Android, and clearing note suggestions. Each is a per-user preference or per-user data action in Settings › Hiển thị. P1 ships only once this layer is complete.

## Stories

- Story 13.1: Chọn màu Thu và Chi
- Story 13.2: Chọn màn mở đầu của Sổ
- Story 13.3: Độ trong suốt widget
- Story 13.4: Xoá lịch sử gợi ý ghi chú

## Requirements & Constraints

- Income/expense colours are a choice from predefined pairs only, never a free colour picker. Each pair needs text tone at 4.5:1 and icon tone at 3:1 on both `surface` and `surface-container-lowest`, in light and dark, for every selectable theme. Income and expense may not share a pair. Preview shows `+5.000.000 ₫` / `−392.000 ₫` in both modes; "Khôi phục mặc định" resets. The concrete pairs are built and contrast-tested in Story 13.1.
- A colour change applies immediately everywhere `income`, `income-text`, `expense`, `expense-text` are used (Sổ, Home, reports, charts, `summary-strip`, day-header totals), with no reload. The `+`/`−` sign must always remain; never rely on colour alone. It is per user and does not change other members' colours.
- Opening view of the Sổ: Ngày (Day, default) or Lịch (Calendar). Applies only the first time the Sổ tab opens in a session; `view-switcher` starts on the chosen view. No effect on desktop (S14 has no view switcher).
- Widget transparency (Android only, hidden on web) affects both the quick-record and totals widgets; text and buttons must keep minimum contrast at every allowed level.
- Clear note suggestions: confirm dialog states that only the user's own suggestions are deleted, not notes on transactions. Deletes the user's `users/{uid}/note_suggestions`; other members' suggestions are untouched; the Ghi chú field in S11 starts suggesting again from notes used afterwards.
- UI strings go through ARB (vi, en); Android-only parts are hand-verified on a device.

## Technical Decisions

- Preferences live on `users/{uid}`, written by the client as a single field with merge, synced across the user's devices (same pattern as `theme_scheme` and `category_icon_style`). Rules accept only known values; unknown stored values fall back to the default in the app and are never deleted. Rules need tests for each new field.
- Colour tokens are resolved through the theme in `presentation/theme`, not hardcoded constants.
- Widget transparency must reach the native widget through the local widget store written by the app (see Epic 12), since widgets read only local data.
- Note suggestions are a per-user subcollection, not ledger data; deletion is a user-scoped data operation with a unit test.

## UX & Interaction Patterns

- New Settings rows use `settings-row` (Story 4.18): colours and opening view are "name / value" rows that open a selection sheet, under Cài đặt › Hiển thị (S34) next to light/dark.

## Cross-Story Dependencies

- 13.1 depends on the selectable themes (Story 1.11) for contrast tests and on Story 4.13 for `summary-strip` and day-header totals.
- 13.2 depends on the Sổ `view-switcher`.
- 13.3 depends on the Epic 12 quick-record and totals widgets (S38, S39) and their widget store.
- 13.4 depends on the existing note-suggestion feature in the record form (S11).
