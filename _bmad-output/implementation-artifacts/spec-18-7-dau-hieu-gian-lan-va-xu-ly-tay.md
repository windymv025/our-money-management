---
title: 'Dấu hiệu gian lận và xử lý tay (Story 18.7)'
type: 'feature'
created: '2026-12-16'
status: 'done'
baseline_revision: 'e9ca0062c0fc2cde04be831f2a573dfcd5d73ac7'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-18-context.md'
warnings: []
deferred: ['plan_mismatch chưa được nối vào Command nào: chưa có Command nào nhận Gói do client khai']
---

<intent-contract>

## Intent

**Problem:** Máy chủ chưa tự đánh dấu hành vi đáng ngờ quanh mã ưu đãi và hoàn tiền (chỉ `refund_after_use` của Story 18.2), và S60 chỉ là `empty-state`.

**Approach:** Luật thuần `functions/src/admin/fraud.ts` (đồng hồ truyền vào); `redeemCode` tạo `shared_device`, `redeem_burst`, `app_check_failures`; helper `raisePlanMismatch` cho `plan_mismatch`; Command `adminListFraudFlags`, `adminResolveFraudFlag`; S60 trong `presentation/admin`. Đúng epics.md "Story 18.7", AD-34.

## Boundaries & Constraints

**Always:** ngưỡng [ASSUMPTION]: 3 tài khoản/30 ngày/`device_hash` (biên 30 ngày tính), 5 lần/10 phút/`uid`, 3 lần App Check/24 giờ. Không tạo trùng khi đã có dấu `open` cùng `kind` và `uid`. `evidence` chỉ có số đếm và ID. Giải quyết: `status` `dismissed`|`resolved`, ghi chú bắt buộc 1–200 ký tự, `resolved_by`, `resolved_at`, `audit_log`; cần đăng nhập lại trong 15 phút.

**Never:** dấu nào tự thu hồi, tự khoá hay tự chặn; Linux goldens; chạy `integration_test` hay suite đầy đủ; deploy.

</intent-contract>

## Code Map

- `functions/src/admin/fraud.ts` (luật thuần, `parseResolveRequest`, `parseListRequest`); `functions/src/commands/fraud_flags.ts` (`readOpenFlagKinds`, `writeFraudFlags`, `raisePlanMismatch`); `admin_list_fraud_flags.ts`, `admin_resolve_fraud_flag.ts`; `redeem_code.ts` (đọc trước, ghi sau; mọi lần thử đều tính `redeem_burst`, chỉ lần đổi thành công tính `shared_device`); `index.ts`; `firestore.indexes.json` (`promo_redemptions` `device_hash`+`redeemed_at`, `fraud_flags` `status`+`created_at`). Rules `fraud_flags` đã chặn mọi client (`test/rules/admin.test.ts`).
- Flutter: `lib/domain/admin/admin_fraud.dart`, `AdminApi.listFraudFlags/resolveFraudFlag` + adapter + `FakeAdminApi`, `adminFraudFlagsProvider`, `lib/presentation/admin/admin_fraud_page.dart` (S60), ARB `adminFraud*` vi/en.
- Test: `functions/test/fraud_rules.test.ts`, `fraud_commands.test.ts` (Emulator); `test/domain/admin/admin_fraud_test.dart`, `test/presentation/admin/admin_fraud_test.dart` (+ golden Windows expanded sáng/tối); `integration_test/admin_fraud_test.dart`.

## Tasks & Acceptance

- [x] Functions: luật, hai Command, nối vào `redeemCode`, chỉ mục, test.
- [x] Flutter: domain, port, adapter, fake, S60, ARB, test, golden Windows, integration test (chỉ analyze).

**Acceptance:** theo AC của epics.md Story 18.7; test của các file đã đổi đạt; `flutter analyze`, `check_imports`, `dart format`, `npm --prefix functions run lint` và `build` sạch.

## Spec Change Log

## Design Notes

`redeemCode` đọc hết (lần thử theo `uid` và `device_hash` trong ngày, dấu đang mở, các lần đổi từ thiết bị) rồi mới ghi, vì transaction không đọc sau khi ghi. Lần thử bị `rate_limited` không ghi gì, nên không sinh dấu. `plan_mismatch`: hiện chưa Command nào nhận Gói client khai, nên chỉ có luật và helper đã test; nối vào Command đầu tiên có Gói do client khai.

## Verification

**Commands:**
- `node --test test/fraud_rules.test.ts test/fraud_commands.test.ts test/promo_commands.test.ts test/revenuecat_webhook.test.ts` (trong `functions/`), `npm --prefix functions run lint`, `npm --prefix functions run build`; `node --test --test-concurrency=1 admin.test.ts` trong `test/rules/` -- pass
- `flutter test test/domain/admin test/presentation/admin`, `flutter analyze`, `dart run tool/check_imports.dart`, `dart format` -- pass
- `integration_test` -- deferred to epic QA

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 0 findings — batch mode, no per-story reviewer subagents; the epic-level `/bmad-code-review` is the review pass. The parent re-read `redeem_code.ts`: all reads precede writes, no raw code or amount in flags, nothing revokes or blocks.

## Auto Run Result

Status: done

- Summary: pure fraud rules, flags raised by `redeemCode`, `adminListFraudFlags`, `adminResolveFraudFlag`, S60 with resolve dialog, ARB vi/en, Windows goldens.
- Verification: Functions fraud, promo and webhook tests 46 pass on the shared Emulator; Rules admin test 20 pass; lint and build pass; Flutter tests of `test/domain/admin` and `test/presentation/admin`, analyze, check_imports, format pass; `integration_test/admin_fraud_test.dart` analyzed only (deferred to epic QA).
- Residual risks: `plan_mismatch` has no Command wired (none receives a client Plan yet); indexes need a deploy to `dev` (the epic deploy step does it); thresholds are [ASSUMPTION].
- Follow-up review recommended: false.
