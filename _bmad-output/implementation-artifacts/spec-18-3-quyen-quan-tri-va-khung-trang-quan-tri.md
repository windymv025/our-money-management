---
title: 'Quyền quản trị và khung trang quản trị (Story 18.3)'
type: 'feature'
created: '2026-12-16'
status: 'done'
baseline_revision: '8c563023c278a0bd081b8b6883b3b0898448f08b'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-18-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Không có cách an toàn để người vận hành vào một trang quản trị: chưa có claim `admin`, `defineCommand` không kiểm quyền quản trị, Rules chưa khoá các collection quản trị, app web chưa có `/admin`.

**Approach:** Script đặt claim `admin`; `defineCommand` thêm `requireAdmin` và `requireRecentAuthMinutes` (audit có `actor_uid`, `action`, `target`, `reason`); Rules khoá mọi collection quản trị; web có `/admin` ngoài shell của Hộ với cổng router, port `AdminApi` và khung trang (các màn 18.4–18.7 là `empty-state`).

## Boundaries & Constraints

**Always:** claim chỉ đặt bằng script (project `dev`|`prod`; `prod` là việc "Ask Vuong"); `presentation/admin` không truy vấn Firestore; không Command quản trị đọc sổ hay tên Hộ; chuỗi UI qua ARB `vi`/`en`; compact và expanded; claim đọc từ ID token đã làm mới.

**Never:** Command hay màn cấp claim; đường xoá `audit_log`; `/admin` trên Android; chạy script trên `prod`; chạy test integration/automation ở đây (deferred to epic QA).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected | Error |
|---|---|---|---|
| Admin gọi Command | `admin === true` | chạy, audit có `actor_uid`, `action`, `target`, `reason` | — |
| Không claim / `admin: "true"` | token khác | `permission-denied` | audit `failed` |
| `auth_time` 14 / 16 phút, `requireRecentAuthMinutes: 15` | | 14 chạy; 16 `unauthenticated` lý do `reauth` | |
| Web, có claim | mở `/admin` | khung trang | — |
| Không claim hoặc Android | `/admin` | `/home` | — |

</intent-contract>

## Code Map

- `functions/src/command/define_command.ts`, `audit_log.ts` -- thêm `requireAdmin`, `requireRecentAuthMinutes`, `setAdminAudit`; audit row admin
- `functions/src/commands/admin_get_session.ts`, `functions/src/index.ts` -- Command quản trị đầu tiên (`adminGetSession`)
- `tool/admin/set_admin_claim.ts` (+ `tool/admin/package.json` không cần: dùng `functions/node_modules`) -- script claim
- `firestore.rules`, `test/rules/firestore.test.ts` -- khoá collection quản trị
- `lib/services/admin_api.dart`, `lib/services/impl/admin/` -- port và adapter callable + claim
- `lib/domain/admin/` -- `AdminFailure`, cổng `adminGate`
- `lib/app/router.dart`, `lib/app/providers.dart` -- cổng `/admin`, routes
- `lib/presentation/admin/` -- khung trang, màn trống, hộp thoại `reauth`
- `lib/presentation/shell/app_sidebar_nav.dart`, `lib/presentation/settings/settings_screen.dart` -- lối vào

### Investigation notes (read before coding)

- Story text: `_bmad-output/planning-artifacts/epics.md` "Story 18.3" (all ACs binding); spine AD-34 and AD-5/AD-6.
- `defineCommand` already writes `audit_log` rows via `auditLogDocument` (fields `command`, `uid`, `target_ids`, `result`, `failure_code`, `server_time`). For admin Commands add `actor_uid`, `action` (= command name), `target`, `reason` (short text ≤200 chars, validated) via a `setAdminAudit({target, reason})` on the context; keep every existing row unchanged. `requireAdmin` check runs before the transaction/handler (token `admin === true` strictly; also App Check as today); failure is `permission-denied` and the failed audit row is written by the existing catch path. `requireRecentAuthMinutes` compares `auth.token.auth_time` (seconds) with now; too old → `HttpsError('unauthenticated', ..., {reason:'reauth'})`. Add the details to the error so the client can read `details.reason`.
- Add Command `adminGetSession` (requireAdmin, no reauth, no data read): returns `{admin: true}`; it is what the shell calls so `AdminApi` has a real Command, and what the reauth retry test uses.
- Rules: `firestore.rules` already denies `audit_log`; add explicit `allow read, write: if false` for `admin_stats_daily`, `admin_user_meta`, `fraud_flags`, `promo_batches`, `promo_codes`, `promo_redemptions`, `revenuecat_events` (check which exist; `entitlements` stays as is). Rules tests (`test/rules/`, new file `admin.test.ts` following `gold.test.ts` / `emulator.ts` helpers): each collection read+write denied for an authed user and for a token with claim `admin: true`; admin reading a `transactions` doc of a household they do not belong to is denied; `audit_log` delete denied.
- Script `tool/admin/set_admin_claim.ts`: Node 24 runs TS directly (`node tool/admin/set_admin_claim.ts --project dev --email x`); put the logic in an exported function (args parsing, project allowlist `dev`/`prod` — map to the real project ids used in `.firebaserc`, merge claims keeping others, `--revoke` removes only `admin`, audit row `{command:'setAdminClaim', actor:'script', ...}` in `audit_log` without free text) and run `main()` only when invoked directly. Header comment says running on `prod` is an "Ask Vuong" action. Test in `functions/test/` against the Auth + Firestore Emulators (project `demo-ourmoney`, allow the demo project in the function under test via an injected allowlist). `firebase-admin` resolves from `functions/node_modules`.
- Client gate: `authRedirect` in `lib/app/router.dart` gets a new `bool? isAdmin` (null = not known yet → splash wait, like `canRecord`) and `bool adminEnabled` (web only: `kIsWeb`); path `/admin` or below without claim or on Android → `AppRoutes.home`. Listen to a new `adminClaimProvider` (refreshes the ID token when `/admin` opens). Extend `test/app/auth_redirect_test.dart`.
- Port `lib/services/admin_api.dart`: `Future<bool> hasAdminClaim({bool refresh})`, `Future<Result<AdminSession, AdminFailure>> getSession()`; `AdminFailure` in `lib/domain/admin/` with a `reauth` kind. Adapter `lib/services/impl/admin/functions_admin_api.dart` over `FirebaseFunctions.instanceFor(region: functionsRegion)` (see `functions_announcement_topic_command.dart`) and `FirebaseAuth`. Provider in `lib/app/providers.dart`; fakes for tests.
- Reauth: helper in `presentation/admin/` — on `AdminFailure.reauth` open `RecentSignInConfirmDialog` (`lib/presentation/auth/recent_sign_in_dialog.dart`) then retry once; unit/widget test it.
- UI: routes `/admin`, `/admin/users`, `/admin/promo`, `/admin/fraud` in a `ShellRoute` outside the household shell; `AdminShell` has top bar "Quản trị OurMoney", env chip from `currentFlavor()` (`dev` neutral, `prod` `error-container`), "Về app" button (`context.go(AppRoutes.home)`), navigation Tổng quan · Người dùng · Mã ưu đãi · Dấu hiệu gian lận (rail/side list expanded, tabs/bottom list compact), each page an `EmptyState` ("Sẽ có ở bản sau"). Entry: last sidebar item in `app_sidebar_nav.dart` (new optional `onAdmin` callback, wired in `app_shell.dart`) and last row of S34 `settings_screen.dart` (key `settings-admin`), both only when web and claim. Icons `Symbols.admin_panel_settings_rounded`. Use existing theme tokens only (no new DESIGN.md tokens). Keys: `admin-entry-sidebar`, `admin-entry-settings`, `admin-env-chip`, `admin-back-to-app`.
- Tests: widget test for the shell (claim/no claim via gate, compact, expanded, 200% text, semantics), golden expanded light and dark (`flutter test --update-goldens` on that file only, Windows), `integration_test/admin_shell_test.dart` (web, Emulator, fake `AdminApi`; analyze only, do not run). Follow `test/presentation/plan/plan_screen_test.dart` for the pump helpers.

## Tasks & Acceptance

**Execution:**
- Functions: `requireAdmin`/`requireRecentAuthMinutes`, `adminGetSession`, test
- Script claim + test với Auth Emulator
- Rules + test
- Dart: port, adapter, router gate, shell, entries, ARB, tests, golden, integration_test

**Acceptance Criteria:**
- Given các I/O ở trên, khi chạy, thì đúng kết quả; Rules từ chối mọi truy cập trực tiếp kể cả claim `admin`.

## Verification

**Commands:**
- `node --test test/define_command_admin.test.ts` (functions), `node --test --test-concurrency=1 admin.test.ts` (rules), `flutter test` các file đã đổi, `flutter analyze` -- pass
- `integration_test` -- deferred to epic QA

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 0 findings — high 0, medium 0, low 0, false 0, maybe-false 0
- findings:
  - Batch mode: no per-story reviewer subagents; the parent read the `defineCommand`/audit-log/script diff (admin check before the transaction, strict `=== true`, `auth_time` seconds, reason ≤200, safe-ID target) and found no defect. The epic-level `/bmad-code-review` is the review pass.

## Auto Run Result

Status: done

- Summary: `requireAdmin` / `requireRecentAuthMinutes` in `defineCommand` with admin audit fields, `adminGetSession`, `tool/admin/set_admin_claim.ts`, Rules lockdown for admin collections, web-only `/admin` shell with router gate, `AdminApi` port and callable adapter, entries in sidebar and S34, ARB strings.
- Verification: functions tests (`define_command_admin`, `set_admin_claim`, `define_command`) and lint pass; rules `admin.test.ts` passes; Dart tests of changed areas, `flutter analyze`, `check_imports` pass; Windows goldens updated; `integration_test/admin_shell_test.dart` analyzed only (deferred to epic QA).
- Residual risks: the claim is read once per sign-in (a claim granted mid-session shows after reload); router provider itself is covered through `authRedirect` unit tests.
- Follow-up review recommended: false.
