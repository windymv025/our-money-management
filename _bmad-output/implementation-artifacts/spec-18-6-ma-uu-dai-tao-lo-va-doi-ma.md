---
title: 'Mã ưu đãi: tạo lô và đổi mã (Story 18.6)'
type: 'feature'
created: '2026-12-16'
status: 'done'
baseline_revision: '978811dfbee9e59aa2ed8fcf20c13ec37aa27d5e'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-18-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Chủ sản phẩm chưa tạo được mã Premium cho một đợt khuyến mãi, và người dùng chưa nhập mã trong app: S59 chỉ là `empty-state`, S55 chưa có hàng "Nhập mã ưu đãi", chưa có Command `adminCreatePromoBatch`, `adminListPromoBatches`, `adminSetPromoDisabled`, `redeemCode`.

**Approach:** Bốn Command và code thuần sinh/chuẩn hoá/HMAC mã; S59 (tạo lô, mã hiện một lần + CSV, xem lô, tắt lô/mã) và sheet "Nhập mã ưu đãi" ở S55 (ẩn trên iOS). Đúng epics.md "Story 18.6" và spine AD-33/AD-34; mọi chi tiết dưới đây là hợp đồng giữa phần Functions và phần Flutter.

## Boundaries & Constraints

**Always:**
- Mã gốc không bao giờ được lưu, ghi log hay vào `audit_log`; chỉ HMAC-SHA256 (hex, 64 ký tự) với Secret Manager `PROMO_CODE_PEPPER` (`defineSecret`, đưa vào `secrets` của Command). Mã dạng `PREFIX-XXXX-XXXX-XXXX`, 12 ký tự Crockford base32 (`0123456789ABCDEFGHJKMNPQRSTVWXYZ`) = 60 bit, mỗi ký tự là `randomBytes` byte `& 31`. Chuẩn hoá = chữ hoa, bỏ khoảng trắng và `-`; hợp lệ khi khớp `^[A-Z]{2,8}[0-9A-HJKMNP-TV-Z]{12}$`, nếu không thì `invalid`. ID tài liệu `promo_codes/{code_hmac}`.
- Mã chỉ trả về một lần, trong phản hồi `adminCreatePromoBatch`.
- Mọi Command ghi qua `defineCommand`. Command admin: `requireAdmin: true`; tạo lô và tắt: thêm `requireRecentAuthMinutes: 15`. `audit_log` có `target` (batch_id hoặc uid) và `reason`, không có mã.
- Thêm vào `defineCommand` tuỳ chọn `appCheckInHandler: true`: hàm onCall dùng `enforceAppCheck: false` và context có `appCheckValid: boolean` (`request.app !== undefined`); các Command khác không đổi. `redeemCode` dùng nó (trên Emulator `demo-*` thì `appCheckValid` coi là true, theo `appCheckEnforced()`).
- Không Command nào đọc sổ, tên Hộ hay vùng riêng. UI qua ARB `vi`/`en`; compact và expanded; `presentation/admin` không truy vấn Firestore; chuỗi lỗi đổi mã là câu cố định, không câu nào lộ mã khác tồn tại.
- Tiền tố, số mã, thời hạn, hạn đổi, lượt dùng: kiểm lại ở máy chủ; lý do bắt buộc 1–200 ký tự (tái dùng `reasonOf`, `exactObject` trong `functions/src/admin/users.ts`).

**Never:** lưu hay log mã gốc; thu hồi Premium đã đổi khi tắt lô hay mã; Linux goldens; chạy `integration_test` hay suite đầy đủ; deploy; chạm `prod`; hiện hàng "Nhập mã ưu đãi" hay link ngoài đổi mã trên iOS (App Store 3.1.1).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected | Error Handling |
|---|---|---|---|
| Tạo lô | prefix `TET`, 2 mã, `month_3`, `redeem_by` `2027-01-31`, `max_uses` 1, lý do | tạo `promo_batches/{uuid v7}` và 2 `promo_codes/{hmac}`; trả `{batch_id, codes: [..2 mã gốc]}`; `audit_log` không có mã | — |
| Tạo lô sai | không claim; `count` 0 hoặc 10.001; prefix 1 hay 9 ký tự, chữ thường, có số; thời hạn lạ; `redeem_by` không thật hoặc đã qua; `max_uses` 0 hay > 1000; lý do trống/> 200 | không ghi gì | `permission-denied`; `invalid-argument`; `auth_time` cũ: `unauthenticated` `reauth` |
| Xem lô | admin | `adminListPromoBatches({batch_id})`: tối đa 50 lô mới nhất, mỗi lô có `redeemed` (số lần đổi); nếu `batch_id` khác null thì thêm tối đa 100 lần đổi mới nhất `{email, redeemed_at}` | `batch_id` lạ: `not-found` |
| Tắt | `adminSetPromoDisabled({batch_id, code: null, reason})` hoặc `({batch_id: null, code, reason})` | đặt `disabled_at`; mã đã đổi trước đó không bị thu hồi | cả hai hoặc không cái nào: `invalid-argument`; không thấy: `not-found`; đã tắt: không đổi, vẫn trả `{}` |
| Đổi mã đúng | mã còn hạn, lượt, chưa tắt | một transaction: `uses`+1, `promo_batches.redeemed`+1, tạo `promo_redemptions/{uuid}` và `entitlements` nguồn `promo` (`tier: premium`, `expires_at` = bây giờ + số tháng của lô, `promo_batch_id`), tự áp (đúng một Hộ đủ điều kiện, hoặc `household_id` đủ điều kiện), tính lại `server/plan`; trả `{applied_household_id: string\|null, months}` | — |
| Đổi mã, lỗi | mã sai định dạng hay không có, lô/mã đã tắt | `invalid` | `failed-precondition` với `details: {kind}` |
| | `redeem_by` đã qua (hết ngày giờ Việt Nam) | `expired` | |
| | `uses >= max_uses` | `used_up` | |
| | người gọi đã có lần đổi trong lô | `already_redeemed` | |
| | `admin_user_meta/{uid}.redeem_blocked` | `blocked` | |
| | 5 lần/giờ theo uid, 10 lần/ngày theo `device_hash` (kể cả lần thất bại, không kể lần bị `rate_limited`) | `rate_limited` | |
| | App Check thiếu/sai | ghi một `promo_attempts` loại `app_check_failed`, từ chối | `permission-denied`, `details: {kind: 'app_check'}` |
| Đổi song song | hai người, mã còn 1 lượt | đúng một người thành công, người kia `used_up` | — |
| iOS | S55 trên iOS | không có hàng "Nhập mã ưu đãi" | — |

</intent-contract>

## Code Map

**Functions** (`functions/`)
- `src/command/define_command.ts` -- thêm `appCheckInHandler`; mẫu Command admin: `src/commands/admin_grant_plan.ts` (tự áp qua `readEligibleHouseholds`/`touchHousehold`/`writePlanChange`, tạo nguồn), `admin_set_redeem_blocked.ts`, `admin_get_stats.ts`; `src/admin/users.ts` (`exactObject`, `reasonOf`, `invalidUserRequest`, `addMonths`); `src/commands/request_checks.ts`; `src/plan/entitlement_apply.ts`, `recompute_household_plan.ts` (`ENTITLEMENTS_COLLECTION`); `refuse()` giữ ghi (đếm lần thất bại).
- Mới: `src/promo/codes.ts` (hàm thuần: `generateCode(prefix, random)`, `normalizeCode`, `isWellFormedCode`, `hmacCode(pepper, normalized)`, `deviceHashOf(pepper, deviceId)` = HMAC của `device:` + id, `parseCreateBatchRequest`, `parseRedeemRequest` `{code: string ≤ 64, device_id: UUID v7, household_id: UUID v7|null}`, `redeemByDeadline(day)` = hết ngày Việt Nam, `rateLimitDecision`); Command `admin_create_promo_batch.ts` (ghi batch trong transaction, ghi các `promo_codes` bằng `afterCommit` + `BulkWriter` với `create`, `server_updated_at` tự đặt, mã sinh trong handler và trả trong kết quả; `timeoutSeconds` 300), `admin_list_promo_batches.ts` (email qua `getAuth().getUsers`), `admin_set_promo_disabled.ts`, `redeem_code.ts` (`PROMO_CODE_PEPPER`); export trong `src/index.ts`. Hằng: `PROMO_BATCHES_COLLECTION`, `PROMO_CODES_COLLECTION`, `PROMO_REDEMPTIONS_COLLECTION`, `PROMO_ATTEMPTS_COLLECTION` = `promo_attempts`.
- `promo_batches/{id}`: `prefix`, `code_count`, `months` (1|3|12), `redeem_by` (`YYYY-MM-DD`), `max_uses`, `redeemed`, `created_by`, `created_at`, `disabled_at`. `promo_codes/{hmac}`: `batch_id`, `uses`, `max_uses`, `disabled_at`, `created_at`. `promo_redemptions/{id}`: `uid`, `batch_id`, `code_hmac`, `device_hash`, `redeemed_at`, `entitlement_id`. `promo_attempts/{id}`: `uid`, `device_hash`, `kind` (`redeem`|`app_check_failed`), `at` (Story 18.7 đọc để đếm; chỉ máy chủ ghi).
- `firestore.rules` -- thêm `match /promo_attempts/{id} { allow read, write: if false; }`; `test/rules/` -- test cho `promo_attempts` (và giữ test `promo_*` đã có) ; `firestore.indexes.json` -- `promo_attempts` (`uid` ↑, `at` ↓), (`device_hash` ↑, `at` ↓), `promo_redemptions` (`uid` ↑, `batch_id` ↑), `promo_redemptions` (`batch_id` ↑, `redeemed_at` ↓), `promo_batches` (`created_at` ↓ nếu cần).
- Test: `functions/test/promo_codes.test.ts` (thuần: định dạng, không trùng trong 10.000, chuẩn hoá, HMAC ổn định, hạn đổi, giới hạn), `functions/test/promo_commands.test.ts` (Emulator: mẫu `admin_users.test.ts`, `support/members.ts`; tạo lô, `audit_log` không chứa mã, từng lỗi đổi mã, giới hạn tần suất với đồng hồ giả, hai lần đổi song song một mã 1 lượt, App Check thiếu bị đếm). Secret trong test: Command đọc `PROMO_CODE_PEPPER.value()`; test đặt `process.env.PROMO_CODE_PEPPER`.

**Flutter**
- Domain: `lib/domain/admin/admin_promo.dart` (mới: `AdminPromoBatchInput`, `AdminPromoBatch`, `AdminPromoRedemption`, `AdminCreatedBatch{batchId, codes}`, `fromMap`), `lib/domain/plan/promo_redeem.dart` (mới: `RedeemFailure` {invalid, expired, usedUp, alreadyRedeemed, blocked, rateLimited, networkRequired, unknown}, `RedeemOutcome{appliedHouseholdId, months}`, `normalizePromoCode(String)` chữ hoa, bỏ khoảng trắng và `-`).
- Port: `lib/services/admin_api.dart` (+ `NoAdminApi`) thêm `createPromoBatch`, `listPromoBatches({batchId})`, `setPromoDisabled({batchId, code, reason})`; adapter `lib/services/impl/admin/functions_admin_api.dart`; `lib/domain/plan/plan_ports.dart` `PlanEntitlementsRepository.redeemCode({code, deviceId, householdId})` → `Result<RedeemOutcome, RedeemFailure>`; `lib/data/firestore/firestore_plan_entitlements_repository.dart` (callable `redeemCode`, đọc `details.kind`; offline → `networkRequired`), `lib/data/memory/` (fake memory repo trong `providers.dart` hiện tại: thêm phương thức), `test/support/fake_admin_api.dart`.
- UI: `lib/presentation/admin/admin_pages.dart` (`AdminPromoPage` thay `_AdminComingPage`, đặt trong file mới `admin_promo_page.dart`, export giữ key `adminPromoPageKey`), `admin_providers.dart` (provider danh sách lô; `.g.dart` sinh lại, không commit), `admin_reason_dialog.dart`/`admin_reauth.dart` (`runAdminWithReauth`) cho tạo và tắt; `lib/presentation/plan/plan_screen.dart` (+ file mới `redeem_code_sheet.dart`; `PickerSheetFrame`; deviceId qua `deviceIdStoreProvider`; ẩn hàng khi `!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS`; offline nút "Cần mạng" bằng `isOnlineProvider`); CSV: mã hoá bằng `lib/domain/import_export/csv_encoder.dart`, tải xuống theo cách `lib/presentation/import_export/export_sheet.dart` đang lưu/tải file (dùng lại, không thêm gói); thành công: tên Hộ lấy từ `householdChoicesProvider` theo `appliedHouseholdId`.
- Chuỗi vi (en tương ứng): thành công "Đã nhận Premium {months} tháng cho Hộ {tên}" / "Chọn Hộ để áp" (khi `appliedHouseholdId` null); `invalid` "Mã không đúng"; `expired` "Mã đã hết hạn"; `used_up` "Mã đã dùng hết lượt"; `already_redeemed` "Bạn đã dùng một mã của đợt này"; `blocked` "Tài khoản này không đổi được mã"; `rate_limited` "Bạn thử quá nhiều lần. Thử lại sau 1 giờ"; offline "Cần mạng"; S59: "Mã chỉ hiện một lần", "Tải CSV", "Tạo lô", "Tắt lô", "Tắt mã".
- Test: `test/domain/plan/promo_redeem_test.dart`, `test/domain/admin/admin_promo_test.dart`, `test/presentation/plan/redeem_code_sheet_test.dart` (mọi câu lỗi, offline, chuẩn hoá đầu vào, iOS không có hàng), `test/presentation/admin/admin_promo_test.dart` (tạo, mã hiện một lần, tắt, reauth); golden sheet đổi mã compact và S59 expanded, sáng và tối (chỉ Windows); `integration_test/admin_promo_test.dart` (chỉ `flutter analyze`; luồng: admin tạo lô 2 mã `takeScreenshot` → người dùng đổi mã thứ nhất ở S55 → "Đã nhận Premium", S23 có "Premium · Mã ưu đãi" `takeScreenshot` → mã thứ hai cùng lô "Bạn đã dùng một mã của đợt này"; dùng fake/in-memory nếu Emulator thật quá nặng, như `integration_test/admin_users_test.dart`).

## Tasks & Acceptance

**Execution:**
- Functions: `defineCommand` + `promo/codes.ts` + 4 Command + `index.ts` + `firestore.rules` + `firestore.indexes.json` + test Rules + test Functions theo ma trận.
- Flutter: domain, port + adapter + fake, UI S59 và sheet đổi mã, ARB, test, golden Windows, integration test (analyze).

**Acceptance Criteria:**
- Given ma trận và các AC của epics.md Story 18.6, when chạy test của các file đã đổi, then đạt; `flutter analyze`, `dart run tool/check_imports.dart`, `dart format`, `npm --prefix functions run lint` và `build` sạch.

## Spec Change Log

## Design Notes

Mã `promo_codes` ghi ở `afterCommit` (BulkWriter) vì một lô tới 10.000 mã quá lớn cho một transaction và cho `audit_log` (mỗi ghi thêm một ID vào dòng audit); lô và dòng audit nằm trong transaction. Nếu ghi mã lỗi, lô còn đó và admin tắt nó. Giới hạn tần suất đếm `promo_attempts` bằng truy vấn trong transaction (có `limit` đủ lớn; đây không phải truy vấn sổ). `device_hash` tính ở máy chủ từ `device_id` (HMAC với cùng pepper, tiền tố `device:`); `audit_log` của `redeemCode` chỉ có ID.

## Verification

**Commands:**
- `node --test test/promo_*.test.ts` (trong `functions/`), `npm --prefix functions run lint`, `npm --prefix functions run build`; `node --test --test-concurrency=1 promo.test.ts` trong `test/rules/` -- pass
- `flutter test` các file đã đổi, `flutter analyze`, `dart run tool/check_imports.dart`, `dart format` -- pass
- `integration_test` -- deferred to epic QA

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 0 findings — high 0, medium 0, low 0, false 0, maybe-false 0
- findings:
  - Batch mode: no per-story reviewer subagents; the parent read `redeem_code.ts` (App Check counted, rate limit, one transaction, fixed error kinds, no raw code stored or audited) and found no defect. The epic-level `/bmad-code-review` is the review pass.

## Auto Run Result

Status: done

- Summary: Commands `adminCreatePromoBatch` (codes written in `afterCommit` with BulkWriter), `adminListPromoBatches`, `adminSetPromoDisabled`, `redeemCode` (`appCheckInHandler` option added to `defineCommand`); pure `promo/codes.ts`; `promo_attempts` (Rules deny, indexes); `AdminApi` and `PlanEntitlementsRepository.redeemCode`; S59 promo page (codes shown once, CSV, disable) and the "Nhập mã ưu đãi" sheet in S55 (hidden on iOS); ARB `vi`/`en`; Windows goldens.
- Verification: `promo_codes` and `promo_commands` tests 26 pass on the shared Emulator; Rules tests `promo` and `admin` pass; Functions lint and build pass; Flutter tests of changed areas, `flutter analyze`, `check_imports`, `dart format` pass; `integration_test/admin_promo_test.dart` analyzed only (deferred to epic QA).
- Residual risks: `PROMO_CODE_PEPPER` must exist in Secret Manager on `dev` before deploy (manual step, not done here); `promo_attempts` is never pruned (Story 18.7 reads it); a failed `afterCommit` code write leaves a batch without codes (admin disables it); S59 "Đã đổi x/y" uses `code_count × max_uses`; the integration test uses in-memory stand-ins, not the real Commands.
- Follow-up review recommended: false.
