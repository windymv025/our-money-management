---
title: 'Dấu ngày dùng và thống kê cho trang quản trị (Story 18.4)'
type: 'feature'
created: '2026-12-16'
status: 'done'
baseline_revision: 'bbd78670d2b7b9e56806c9b5b068d0cde8f4903a'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-18-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Chủ sản phẩm không biết app có được dùng thật không: app chưa ghi dấu ngày dùng, chưa có job tổng hợp, `adminGetStats` chưa có và màn S56 mới là `empty-state`.

**Approach:** App ghi dấu ngày dùng không nội dung (cờ Remote Config `usage_markers_enabled`, hàm thuần `shouldWriteUsageMarker`); job `aggregateAdminStats` ghi `admin_stats_daily`; Command `adminGetStats` trả số liệu; S56 hiện ô số, biểu đồ, nhóm số liệu và link GA4.

## Boundaries & Constraints

**Always:** đúng epics.md "Story 18.4" và spine AD-34 (mọi AC ràng buộc); ngày theo giờ Việt Nam (UTC+7, không DST) ở app và job; dấu không có số tiền hay nội dung; `presentation/admin` không truy vấn Firestore; chuỗi UI qua ARB `vi`/`en`; compact và expanded; chỉ token DESIGN.md sẵn có (`admin-stat-tile` đã có); Dart chỉ `lib/data/` và `lib/services/impl/` import Firebase; `usage_markers_enabled` mặc định `false` (cả `feature_flags.dart` và `remoteconfig.template.json`); job idempotent.

**Never:** suy ngày dùng từ dữ liệu sổ; gửi dấu sang Analytics; tự đo thời lượng hay gọi GA4; Linux goldens; chạy `integration_test` hay suite đầy đủ; deploy; chạm `prod`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected | Error Handling |
|---|---|---|---|
| Ngày mới, cờ bật | foreground, hôm nay VN khác ngày đã ghi trên máy | ghi `last_active_on` + `activity/{YYYY-MM}` (`days`, `platforms` arrayUnion) một lần | offline: ghi khi có mạng |
| Cùng ngày / cờ tắt / chưa đăng nhập | | không ghi | — |
| Máy ở múi giờ khác, 00:00 VN | | đổi ngày theo VN | — |
| Ghi sổ lần đầu trong ngày | tín hiệu "đã ghi" của `LedgerWriter` | thêm ngày vào `recorded_days`; lần sau trong ngày không ghi; tối đa 2 lần ghi dấu mỗi người mỗi ngày; ghi offline 23:59 vào đúng ngày đó | — |
| Rules | người khác ghi; `last_active_on` lệch quá 1 ngày; ngày ngoài 1–31; platform lạ; trường lạ | từ chối | — |
| Bucket | số ngày 0, 1, 2, 7, 8, 20, 21, 30 | 0 không vào nhóm; 1 · 2–7 · 8–20 · 21+ | — |
| Job chạy lại cùng ngày | | cùng kết quả | — |
| `adminGetStats` | không claim; khoảng quá 90 ngày | `permission-denied`; cắt còn 90 ngày cuối | — |
| S56 | có số / chưa có số liệu | ô + biểu đồ / `empty-state` | lỗi: thông báo lỗi |

</intent-contract>

## Code Map

- `functions/src/commands/expire_entitlements.ts` -- mẫu job `onSchedule` (`timeZone: 'Asia/Ho_Chi_Minh'`, `COMMAND_REGION`, `commandLog`, `getApps`); `functions/src/commands/admin_get_session.ts` -- mẫu Command quản trị (`requireAdmin`, `setAdminAudit`); `functions/src/index.ts` -- export
- `functions/src/admin/stats.ts` (mới) -- hàm thuần: ngày VN, bucket, stickiness, gom `activity` thành số liệu; `functions/src/commands/aggregate_admin_stats.ts` (mới) -- job; `functions/src/commands/admin_get_stats.ts` (mới)
- `functions/src/plan/` -- `premium_by_source`: đếm nguồn `entitlements` đang hiệu lực (dùng quy tắc "đang hiệu lực" của `effectivePlan`)
- `firestore.rules` (`match /users/{uid}`, `settingKeys`; sub-collection `activity`) + `test/rules/` (mới `activity.test.ts`, theo `admin.test.ts` và `emulator.ts`) -- thêm `last_active_on` vào khoá được ghi; `activity/{YYYY-MM}` chỉ chủ ghi, không ai đọc thẳng từ client
- `lib/services/feature_flags.dart`, `remoteconfig.template.json` -- khoá `usage_markers_enabled` (mẫu `plan_source_enabled`); provider mẫu `planSourceEnabled` trong `lib/app/providers.dart`
- `lib/domain/admin/` -- `usage_marker.dart` (`shouldWriteUsageMarker`, `vietnamDay(DateTime)`), `admin_stats.dart` (model); port `UsageMarkerStore` (ngày đã ghi trên máy, số lần ghi dấu trong ngày) và `UsageMarkerRepository` (ghi Firestore)
- `lib/data/device/` (mẫu `shared_preferences_ads_state_store.dart`) -- store trên máy; `lib/data/firestore/` -- repository ghi `users/{uid}` và `activity/{YYYY-MM}` bằng `FieldValue.arrayUnion`
- `lib/domain/ledger/ledger_writer.dart` (`LedgerWriter`), `ledger_store.dart:998` (`OptimisticLedgerWriter`), `lib/app/providers.dart` (`ledgerWriterProvider`) -- tín hiệu "đã ghi": bọc `LedgerWriter` bằng decorator phát tín hiệu không nội dung khi `write` trả `Ok`; không đổi hợp đồng `write`
- `lib/presentation/applock/app_lock_gate.dart` -- mẫu `WidgetsBindingObserver` (`resumed`); bộ ghi dấu chạy lúc khởi động và khi `resumed`, chỉ khi đã đăng nhập
- `lib/services/admin_api.dart`, `lib/services/impl/admin/functions_admin_api.dart`, `lib/domain/admin/admin_failure.dart` -- thêm `getStats(from, to)` (Ok/Err `AdminFailure`; reauth qua `admin_reauth.dart`); `NoAdminApi` trả `Err`
- `lib/presentation/admin/admin_pages.dart` (`AdminOverviewPage`), `admin_providers.dart` (+ `.g.dart` sinh lại) -- S56; widget mới `admin_stat_tile.dart`; `lib/presentation/common/empty_state.dart`; khung biểu đồ có dạng bảng: tìm widget `chart-frame` sẵn có ở `lib/presentation/reports/` hoặc `accounts/net_worth_chart`
- DESIGN.md `admin-stat-tile` (`_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md`, dòng ~1318 và ~2138); mẫu test `test/presentation/common/calm_layers_design_md_test.dart`
- `integration_test/admin_shell_test.dart` -- mẫu cho `integration_test/admin_overview_test.dart` (`AdminApi` giả, `takeScreenshot`); chỉ `flutter analyze`
- Link GA4: hằng theo flavor lúc build (`lib/app/flavor.dart` `currentFlavor()`), mở tab mới (dùng cách mở link sẵn có trong repo)

## Tasks & Acceptance

**Execution:**
- `functions/src/admin/stats.ts` + `functions/test/admin_stats.test.ts` -- hàm thuần, đồng hồ giả (biên bucket 1, 2, 7, 8, 20, 21, 30; chuyển tháng; người không hoạt động)
- `functions/src/commands/aggregate_admin_stats.ts` + test Emulator -- 01:00 VN cho hôm qua; `admin_stats_daily/{d}` đủ trường AD-34; `admin_user_meta/{uid}`; xoá `activity` quá 13 tháng; seed 20 người dùng; chạy lại ra cùng kết quả
- `functions/src/commands/admin_get_stats.ts` + test -- `requireAdmin`, không reauth (chỉ đọc), cắt 90 ngày, `setAdminAudit`; export trong `index.ts`
- `firestore.rules` + `test/rules/activity.test.ts` -- theo ma trận Rules
- Dart: cờ, domain, store, repository, decorator `LedgerWriter`, bộ ghi dấu, provider và gắn vào app; unit test với đồng hồ giả
- `lib/services/admin_api.dart` + adapter + fake -- `getStats`
- S56 + `admin_stat_tile` + ARB `vi`/`en` -- ô (Người dùng, Hộ, Người dùng mới hôm qua, DAU, WAU, MAU, DAU/MAU, Người ghi sổ hôm qua), biểu đồ người dùng mới 30 ngày trong khung có dạng bảng, nhóm số ngày dùng, nhóm số ngày ghi sổ, nền tảng, Premium theo nguồn, dòng "Số liệu đến hết ngày <d>, cập nhật lúc 01:00", thẻ "Thời lượng sử dụng" chỉ có câu và link GA4; trống thì `empty-state`; lưới 2 cột (compact) / 4 cột (expanded)
- Tests UI -- widget test S56 (có số, trống, 200%, semantics), test design-md `admin-stat-tile`, golden S56 expanded sáng và tối (`flutter test --update-goldens <file>`, chỉ Windows), `integration_test/admin_overview_test.dart`

**Acceptance Criteria:**
- Given ma trận trên và các AC của epics.md Story 18.4, when chạy test của các file đã đổi, then đạt; `flutter analyze` và `dart run tool/check_imports.dart` sạch.

## Spec Change Log

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 0 findings — high 0, medium 0, low 0, false 0, maybe-false 0
- findings:
  - Batch mode: no per-story reviewer subagents; the parent read the Rules diff (`last_active_on` window, `activity` owner-only write, no client read/delete) and the `aggregateAdminStats` job (counts via `count()`, `set` writes so a rerun is idempotent, no ledger reads) and found no defect. The epic-level `/bmad-code-review` is the review pass.

## Verification

**Commands:**
- `node --test test/admin_stats.test.ts test/aggregate_admin_stats.test.ts test/admin_get_stats.test.ts` (trong `functions/`), `npm --prefix functions run lint`, `npm --prefix functions run build` -- pass
- `node --test --test-concurrency=1 activity.test.ts` (trong `test/rules/`) -- pass
- `flutter test` các file đã đổi, `flutter analyze`, `dart run tool/check_imports.dart`, `dart format` -- pass
- `integration_test` -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: usage markers (flag `usage_markers_enabled`, `shouldWriteUsageMarker`, recorder, `SignalingLedgerWriter` signal, gate on start/resume), Rules for `last_active_on` and `users/{uid}/activity`, pure `functions/src/admin/stats.ts`, job `aggregateAdminStats`, Command `adminGetStats`, `AdminApi.getStats`, S56 overview with `admin-stat-tile`, GA4 link card, ARB `vi`/`en`, Windows goldens.
- Verification: Functions tests `admin_stats`, `aggregate_admin_stats`, `admin_get_stats` pass, lint and build pass; Rules `activity.test.ts`, `firestore.test.ts`, `admin.test.ts` pass; Dart tests of changed areas, `flutter analyze`, `check_imports`, `dart format` pass; `integration_test/admin_overview_test.dart` analyzed only (deferred to epic QA).
- Residual risks: signups counted from Admin Auth `listUsers` (users docs have no `created_at`), a full user scan per night; GA4 links come from `--dart-define=GA4_URL_DEV/PROD` and fall back to the GA home page until Vuong supplies the property URLs; no Emulator-backed test of `FirestoreUsageMarkerRepository` (covered by Rules tests).
- Follow-up review recommended: false.
