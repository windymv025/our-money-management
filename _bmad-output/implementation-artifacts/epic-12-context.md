# Epic 12 Context: Nhắc ghi sổ, widget và khoá app

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Give users app lock (PIN or biometrics; PIN on web), a daily bookkeeping reminder (Android local, works offline; web best-effort), Android widgets (quick record, period totals), and quick-record entry points from outside the app (ongoing notification, Quick Settings tile, app-icon shortcuts on Android and the installed web app). All entry points only open the record form through one gate. Story 12.9 lets the product owner send announcements to all users via FCM topic push plus a Home banner driven by Remote Config. Completing the epic finishes the UJ-2 journey, including the unlock step on iPhone web.

## Stories

- Story 12.1: Khoá app bằng PIN hoặc sinh trắc
- Story 12.2: Nhắc ghi sổ hằng ngày trên Android
- Story 12.3: Nhắc ghi sổ trên bản web
- Story 12.4: Widget Android ghi nhanh
- Story 12.5: Widget Android tổng Kỳ
- Story 12.6: Thông báo ghi nhanh trên thanh thông báo Android
- Story 12.7: Ô Cài đặt nhanh "Ghi Chi" trên Android
- Story 12.8: Lối tắt ghi nhanh trên biểu tượng app (Android và bản web)
- Story 12.9: Thông báo chung từ OurMoney (đẩy và trong app)

## Requirements & Constraints

- App lock is a cover screen (S6), not encryption. PIN 4-6 digits; re-ask timeout selectable (including "only when leaving app"); biometrics optional (Android fingerprint, web WebAuthn where supported). Android uses `FLAG_SECURE` while lock is on. Forgot PIN means re-login and set a new PIN; unsynced local data is kept. Pin-pad is accessible (digit labels; announces "entered 3 of 6", never the digits). An open form survives lock/unlock.
- Reminders are per user and per device (`users/{uid}/devices/{deviceId}`), default off, for Owner and Recorder only. Android uses local scheduling (offline OK); web uses Web Push (best effort, may be late; needs iOS 16.4+ and install to home screen on iPhone, otherwise toggle disabled with explanation). Denied permission: toggle cannot be enabled, with explanatory text.
- Notification text follows the UI language and never carries amounts or account/fund names. Logout or leaving the household cancels local reminders, clears widget store, removes push token, unsubscribes topic.
- Widgets, notification, tile and shortcuts never write ledger data and read only locally stored data the user may see (no other people's private funds). Quick-record buttons follow `quick-record-button` styling (expense primary; income/transfer outlined), colors from the selected theme written to the widget store, no income/expense colors. Viewer gets no record buttons ("view only"). Template taps open a prefilled form, never save directly.
- Period-totals widget follows the totals rule (transfer exception counts as expense), excludes carry-over, and shows only "Mở khoá để xem" when app lock is on.
- Announcements: all roles receive; setting "Thông báo từ OurMoney" is per device, default on, push only (banner still shows). Never request notification permission at startup for announcements. Banner invalid values mean no banner (no crash, content-free warning via `ErrorReporter`); text is plain (no HTML/Markdown/autolinks); max lengths: title 60, body 160, CTA 24; `_en` empty falls back to `_vi`. One banner at a time, only on Home, never blocking; dismissed ids kept locally (last 20, not synced). Audience `all|free|paid` (`paid` shows nobody before P3).
- UI strings go through ARB (vi, en). Android-only parts are hand-verified on a real device (CI has no Android); record manual steps in each story's Verification.

## Technical Decisions

- Single quick-record gate (AD-28), built in Story 12.2 and reused by 12.4 and 12.6-12.8: one function in `lib/app/` allows only `/transaction/new/<expense|income|transfer>` with optional `template` and `source`; anything else goes to Home. The router `redirect` (`lib/app/router.dart`) is the only place applying gates: not signed in goes to S1, no consent to S2, no household to S3, Viewer or temporarily locked Recorder goes to Home plus snackbar. App lock is an S6 overlay on top of the form. Must work for cold start and background.
- Native surfaces show only fixed labels written by the app into a local store (shared with widget store) plus a "can record" flag (signed in, has household, recording role). Store is cleared on logout, leaving or removal from household, account deletion; the app then removes the notification and dynamic shortcuts.
- Quick-record notification: `flutter_local_notifications`, own low-importance ongoing channel "Ghi nhanh", not a foreground service. A Kotlin `BroadcastReceiver` (`BOOT_COMPLETED`, `MY_PACKAGE_REPLACED`) re-shows it using only the local store. Quick Settings tile: Kotlin `TileService`, explicit intent to `MainActivity` with `/transaction/new/expense?source=tile`, `unlockAndRun`. Shortcuts: `quick_actions` package, `type` is the location with `?source=shortcut`. Web manifest `shortcuts` use `?source=pwa`; service worker serves the app shell for those paths offline.
- Reminder sender: scheduled Command `sendDueReminders` (via `defineCommand`: sign-in check, `server_updated_at`, one filtered `audit_log` row, structured log); frequency is decided in Story 12.3.
- Announcements (AD-29): FCM topics `announcements_vi` / `announcements_en`, one per device, switched on language change; Android subscribes on device via `firebase_messaging` (add to stack if 12.3 has not; same FlutterFire line as `firebase_core` 5.2.0; only `lib/services/impl/` imports it). Web uses Command `setAnnouncementTopic` (`deviceId`, `enabled`, `language`) that reads the push token only from the caller's own device document, never from the client; web push token kept while reminders or announcements need it. No Command sends announcements; the owner composes in Firebase Console. Android channel `announcements` with manifest `default_notification_channel_id`; foreground messages re-shown locally. Banner keys come through `FeatureFlags` (Story 1.10) with packaged defaults in `featureFlagDefaults` and `remoteconfig.template.json` (kept equal by an existing test).
- Announcement route allow-list (one function in `lib/app/` next to the AD-28 one): `/home`, `/book`, `/reports`, `/accounts`, `/plan` with optional `offering=<id>` (`[A-Za-z0-9_-]{1,64}`); anything else goes to `/home`, then through `redirect`. `/plan` falls back to `/home` until the paid-plan screen exists. Never open external URLs; web `notificationclick` opens same-origin paths only. Plan read via the household plan port (always Free in P1-P2).
- Analytics (after consent) for announcements: `announcement_banner_shown`, `announcement_banner_dismissed`, `announcement_cta_tapped`, `announcement_push_opened`, with only `announcement_id`.
- Tests: unit tests with fake plugins/messaging/clock; Rules tests if the `devices` field list changes; Command tests on the Emulator with fake Admin messaging; no test calls real FCM, Remote Config or RevenueCat.

## UX & Interaction Patterns

- Settings opens from the "Hộ và Cài đặt" gear button; new rows (Bảo mật, Nhắc ghi sổ, Ghi nhanh, Thông báo) are `settings-row` items (Story 4.18). "Thông báo" group sits right after Ghi nhanh.
- Permission flow is shared: explanation first, then system dialog; on denial show reason plus "Mở cài đặt hệ thống", never re-ask automatically.
- `announcement-banner` on Home sits below the Period card and the AI suggestion banner, above "Ghi nhanh"; the quick-record buttons must stay on the first screen at 360 x 800, 100% font. Elements: `campaign` icon, title, body, optional CTA text button, dismiss ✕ labelled "Ẩn thông báo"; focus moves to the next section after dismiss. Expanded layout puts it in the left column.
- Widget sizes: quick record 4x1 (buttons only), 4x2 (with templates, max 4); totals 2x1, 4x1.

## Cross-Story Dependencies

- 12.2 builds the AD-28 gate and the shared notification permission flow used by 12.4, 12.6, 12.7, 12.8, 12.9.
- 12.3 relies on the web service worker (Story 1.9) and creates the device-document push token that 12.9 reuses; 12.1's app lock affects every entry point (S6 overlay).
- 12.9 depends on `FeatureFlags` (Story 1.10), Home layout order (Stories 4.11, 4.15), settings rows (4.18) and the plan port.
