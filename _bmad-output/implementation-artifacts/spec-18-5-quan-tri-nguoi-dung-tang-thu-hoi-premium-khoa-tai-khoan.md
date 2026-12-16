---
title: 'Quản trị người dùng: tặng, thu hồi Premium, khoá tài khoản (Story 18.5)'
type: 'feature'
created: '2026-12-16'
status: 'done'
baseline_revision: '53b7a891d6d9e267f579c6aecebcc3073b75e59f'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-18-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Trang quản trị chưa cho chủ sản phẩm tìm người dùng, tặng hay thu hồi Premium, khoá tài khoản hay chặn đổi mã: S57 và S58 chỉ là `empty-state`, chưa có Command nào.

**Approach:** Sáu Command `admin*` (`requireAdmin`; các lệnh đổi dữ liệu thêm `requireRecentAuthMinutes: 15`), cổng `AdminApi` mở rộng, S57 (tìm) và S58 (chi tiết, hành động trong hộp thoại lý do, đăng nhập lại một lần).

## Boundaries & Constraints

**Always:** đúng epics.md "Story 18.5" và spine AD-33/AD-34; không Command nào đọc collection sổ, tên Hộ hay vùng riêng (chỉ `users`, Admin Auth, `admin_user_meta`, `entitlements`, `fraud_flags`, `audit_log`, và `members` để lấy vai trò/số Thành viên theo ID Hộ); lý do bắt buộc, 1–200 ký tự; `audit_log` có `actor_uid`, `action`, `target` (uid người bị tác động), `reason`; thay đổi nguồn Gói tính lại `server/plan` cùng transaction (`touchHousehold`/`writePlanChange`); `redeem_blocked` nằm trên `admin_user_meta/{uid}` (job `aggregateAdminStats` phải ghi `merge` để không xoá cờ); chuỗi UI qua ARB `vi`/`en`; compact và expanded; `presentation/admin` không truy vấn Firestore; URL Play Console và RevenueCat là hằng theo flavor lúc build.

**Never:** xoá dữ liệu; thu hồi nguồn `store`; cho admin khoá chính mình; ghi email hay văn bản tự do ngoài `reason` vào `audit_log`; Linux goldens; chạy `integration_test` hay suite đầy đủ; deploy; chạm `prod`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected | Error Handling |
|---|---|---|---|
| Tìm | email < 3 ký tự | — | `invalid-argument` |
| Tìm | `abc` | khớp đầy đủ hoặc tiền tố email (không phân biệt hoa thường), tối đa 20 | rỗng nếu không có |
| Chi tiết | uid lạ | — | `not-found` |
| Tặng | 1/3/12 tháng hoặc trọn đời + lý do | nguồn `grant` (`expires_at` null nếu trọn đời), tự áp nếu đúng một Hộ đủ điều kiện, `server/plan` tính lại | lý do trống/quá 200, thời hạn lạ: `invalid-argument`; không claim: `permission-denied`; `auth_time` cũ: `unauthenticated` `reauth` |
| Thu hồi | nguồn `grant`/`promo` đang hiệu lực | `revoked_at`, `revoked_by`, `reason`; Hộ về nguồn còn lại hay Miễn phí | `store`: `failed-precondition`; đã thu hồi: `failed-precondition`; lạ: `not-found` |
| Khoá | uid khác | Auth `disabled`, thu hồi refresh token khi khoá; mở khoá bỏ cờ | uid của chính mình: `failed-precondition`; uid lạ: `not-found` |
| Chặn đổi mã | blocked true/false | cờ `redeem_blocked` trên `admin_user_meta/{uid}` (merge) | như trên |

</intent-contract>

## Code Map

- `functions/src/commands/admin_get_stats.ts`, `admin_get_session.ts` -- mẫu Command quản trị (`requireAdmin`, `setAdminAudit`, `parse` với `hasExactKeys`); `functions/src/command/define_command.ts` -- `requireRecentAuthMinutes`, `afterCommit`; `functions/src/command/audit_log.ts` -- `target` phải là ID an toàn
- `functions/src/plan/entitlement_apply.ts` (`readEligibleHouseholds`, `touchHousehold`, `writePlanChange`, `emptyPlanChange`), `recompute_household_plan.ts` (`planRowOf`, `ENTITLEMENTS_COLLECTION`), `commands/apply_entitlement.ts` -- mẫu áp nguồn; `commands/revenuecat_webhook.ts` -- mẫu tạo/thu hồi nguồn (`revoked_by`, `reason`) và `FRAUD_FLAGS_COLLECTION`
- `functions/src/commands/aggregate_admin_stats.ts` -- `ADMIN_USER_META_COLLECTION`; đổi `batch.set` sang `{merge: true}`
- `functions/src/admin/users.ts` (mới) -- hàm thuần: kiểm tra yêu cầu, thời hạn → `expires_at`, so khớp tiền tố; Commands mới `admin_search_users.ts`, `admin_get_user.ts`, `admin_grant_plan.ts`, `admin_revoke_entitlement.ts`, `admin_set_user_disabled.ts`, `admin_set_redeem_blocked.ts`; export trong `functions/src/index.ts`
- `firestore.indexes.json` -- `audit_log` (`target` ↑, `server_time` ↓) cho 20 dòng gần nhất
- `functions/test/` -- mẫu `admin_get_stats.test.ts`, `support/members.ts`; Auth Emulator qua `FIREBASE_AUTH_EMULATOR_HOST` (`test/support/emulator.ts`)
- `lib/services/admin_api.dart`, `lib/services/impl/admin/functions_admin_api.dart` (`adminFailureOf`), `lib/domain/admin/admin_failure.dart` (thêm `notFound`, `failedPrecondition`, `invalid`), `lib/domain/admin/admin_user.dart` (mới, model + `fromMap`)
- `lib/presentation/admin/admin_pages.dart` (`AdminUsersPage` placeholder), `admin_reauth.dart` (`runAdminWithReauth`), `admin_providers.dart` (+ `.g.dart` sinh lại), `lib/presentation/settings/settings_row.dart`, `lib/presentation/common/confirm_dialog.dart`, `grouped_list.dart`; trang mới `admin_users_page.dart` (S57), `admin_user_page.dart` (S58)
- `lib/app/router.dart` -- thêm `AppRoutes.adminUser = '/admin/users/:uid'` trong ShellRoute quản trị; `lib/app/flavor.dart` (`ga4LinkOf`) -- mẫu hằng URL theo flavor cho `playConsoleLinkOf`, `revenueCatLinkOf`
- `test/support/fake_admin_api.dart`, `test/presentation/admin/admin_overview_test.dart`, `integration_test/admin_overview_test.dart` -- mẫu test/fake

## Tasks & Acceptance

**Execution:**
- `functions/src/admin/users.ts` + 6 Command + `index.ts` + `firestore.indexes.json` + job `merge` -- theo ma trận
- `functions/test/admin_*.test.ts` -- Emulator (Auth + Firestore): không claim, `auth_time` cũ, đối tượng lạ, lý do trống, thu hồi `store`, tự khoá, `audit_log` đúng, Gói tính lại, không đọc collection sổ
- Dart: model, `AdminApi` + adapter + `NoAdminApi` + fake, hằng URL theo flavor, provider, S57, S58 (nguồn Gói, hành động, hộp thoại lý do, đăng nhập lại), route, ARB `vi`/`en`
- Test UI: widget test S57 và S58 (mỗi trạng thái nguồn, hành động, hộp thoại lý do, đăng nhập lại), golden S58 expanded sáng và tối (chỉ Windows), `integration_test/admin_users_test.dart` (chỉ `flutter analyze`)

**Acceptance Criteria:**
- Given ma trận và các AC của epics.md Story 18.5, when chạy test của các file đã đổi, then đạt; `flutter analyze`, `dart run tool/check_imports.dart`, `dart format` sạch.

## Spec Change Log

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 0 findings — high 0, medium 0, low 0, false 0, maybe-false 0
- findings:
  - Batch mode: no per-story reviewer subagents; the parent read the grant, revoke and lock Commands (store refused, self-lock refused, plan recomputed in the same transaction, Auth change in `afterCommit`) and found no defect. The epic-level `/bmad-code-review` is the review pass.

## Design Notes

Tìm theo tiền tố: Admin Auth không có tìm tiền tố, nên Command đi `listUsers` theo trang và lọc email chữ thường, dừng khi đủ 20; chỉ admin gọi, đủ cho quy mô gia đình. `audit_log.target` luôn là uid người bị tác động (kể cả khi thu hồi), ID nguồn nằm trong `target_ids`.

## Verification

**Commands:**
- `node --test test/admin_*.test.ts` (trong `functions/`), `npm --prefix functions run lint`, `npm --prefix functions run build` -- pass
- `flutter test` các file đã đổi, `flutter analyze`, `dart run tool/check_imports.dart`, `dart format` -- pass
- `integration_test` -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: six admin Commands (`adminSearchUsers`, `adminGetUser`, `adminGrantPlan`, `adminRevokeEntitlement`, `adminSetUserDisabled`, `adminSetRedeemBlocked`), `aggregateAdminStats` now merges `admin_user_meta`, audit_log index, `AdminApi` extended, S57 user search and S58 user detail with reason dialogs and re-login retry, per-flavor Play Console and RevenueCat links, ARB `vi`/`en`, Windows goldens for S58.
- Verification: `functions/test/admin_users.test.ts` 16 pass on the shared Emulators; Functions lint and build pass; Flutter tests of changed areas, `flutter analyze`, `check_imports`, `dart format` pass; `integration_test/admin_users_test.dart` analyzed only (deferred to epic QA).
- Residual risks: the integration test uses a stateful fake `AdminApi`, not the real Commands on the Emulator, and does not check S23 for the test user (epic QA may wire the real API); user search scans Admin Auth `listUsers`; Auth lock runs in `afterCommit`, so an Auth failure after commit leaves a `succeeded` audit row; view rows are audited with `target: users`.
- Follow-up review recommended: false.
