---
title: 'Story 1.2b — Bộ test Security Rules, khuôn Command và cảnh báo'
type: 'feature'
created: '2026-11-28'
status: 'ready-for-dev'
route: 'auto'
baseline_commit: '60c308d9789f39693eebc50f225a3d3d07f3ff9a'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
  - '{project-root}/docs/firebase-environments.md'
warnings: ['multiple-goals']
deferred: []
---

<intent-contract>

## Intent

**Problem:** `firestore.rules`/`storage.rules` hiện chỉ là bản giữ chỗ từ chối hết, chưa có test; chưa có `functions/` nên Command nào (từ `recordConsent` ở 1.6) cũng chưa có khuôn; `prod` chưa có cảnh báo khi Command lỗi hay vượt chi phí (AD-5, AD-6, AD-17, NFR-4).

**Approach (đã chốt — xem "Quyết định (Vuong)"):** Rules mặc định từ chối, khai rõ `consents`, `audit_log`, `config/app` chỉ máy chủ ghi, có bộ test `test/rules/` (`@firebase/rules-unit-testing`, Emulator). `functions/` TypeScript Node 24 với khuôn `defineCommand` (kiểm đăng nhập, `server_updated_at`, một dòng `audit_log` đã lọc, log có cấu trúc, region `asia-southeast1`) và một Command mẫu chỉ dùng trong test. Chỉ chạy và test trên Emulator: P1 ở gói Spark, không deploy Functions; cảnh báo, ngân sách, service account và Secret Manager dời đến khi bật Blaze.

## Boundaries & Constraints

**Always:**
- Chạy test rules/functions chỉ trên Emulator `demo-ourmoney` (`npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney ...`), không chạm `dev`/`prod`.
- `audit_log` không chứa số tiền, ghi chú, tên Tài khoản tiền/Danh mục/Quỹ: khuôn nhận danh sách trắng trường (`command`, `uid`, `household_id?`, `target_ids`, `result`, `failure_code`, `server_time`), không nhận payload tự do; có test chứng minh.
- Mỗi rule có test, gồm test "chưa có rule → từ chối" cho đường dẫn bất kỳ.
- Không secret trong repo hay app. Khuôn chưa dùng `defineSecret` (Secret Manager cần Blaze); thêm khi bật Blaze và có Command cần secret.

**Never:**
- Không `firebase deploy`, không `gcloud`, không tạo/sửa IAM, Monitoring, Billing trên `dev`/`prod` trong phiên tự động.
- Không viết Command nghiệp vụ thật (`recordConsent` thuộc 1.6) và không trigger Firestore chứa nghiệp vụ.
- Không sửa `.github/` trong phiên tự động (bị chặn bởi `tool/automation/claude-settings.json`).
- Không viết cấu hình hay mã cần Blaze: không `infra/monitoring/`, không `defineSecret`, không khai service account runtime.
- Không tự bật/tắt Emulator: test rules/functions trong gate chạy trên Emulator do `run_epic.sh` bật sẵn (Firestore `127.0.0.1:8080`, Auth `127.0.0.1:9099`, Storage `127.0.0.1:9199`), qua biến môi trường `FIRESTORE_EMULATOR_HOST`, `FIREBASE_AUTH_EMULATOR_HOST`, `FIREBASE_STORAGE_EMULATOR_HOST`. Test Command dùng `firebase-functions-test` gọi handler trực tiếp trên Firestore Emulator, không cần Functions Emulator.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đọc/ghi đường dẫn chưa có rule | client đã/chưa đăng nhập | bị từ chối | `permission-denied` |
| Client ghi `consents`/`audit_log`/`config/app` | client đã đăng nhập | bị từ chối; Admin SDK ghi được | `permission-denied` |
| Storage đường dẫn bất kỳ | client đã/chưa đăng nhập | bị từ chối | `storage/unauthorized` |
| Gọi Command chưa đăng nhập | không có `auth` | không chạy handler, không ghi `audit_log` | `unauthenticated` |
| Gọi Command hợp lệ | đã đăng nhập | handler chạy; document ghi có `server_updated_at`; một dòng `audit_log` | N/A |
| Handler ném lỗi | dữ liệu sai / lỗi nội bộ | log có cấu trúc `severity=ERROR`, `command=<tên>`, không có payload; `audit_log` ghi `result=failed` | `HttpsError` đã ánh xạ, không lộ thông điệp nội bộ |
| Payload có số tiền/ghi chú | `{amount_minor, note}` | `audit_log` và log không chứa hai giá trị đó | N/A |

## Quyết định (Vuong, 2026-11-28)

- **P1 chạy trên gói Spark, không Blaze.** Blaze không bật được lúc này; mọi thứ cần Blaze dời đến khi bật được (dự kiến P2): deploy Cloud Functions, Secret Manager, service account runtime cho Command, Cloud Storage bucket, cảnh báo Cloud Monitoring (log-based metric, alert policy, kênh email) và ngân sách Cloud Billing.
- **Command vẫn theo spine (AD-5):** viết bằng TypeScript trong `functions/`, test trên Emulator, nhưng chưa deploy lên `dev`/`prod`. Trên `dev`/`prod` thật, tính năng gọi Command chưa chạy cho tới khi bật Blaze; app nhận `Failure` (Command chưa deploy).
- **Ngưỡng cảnh báo (ghi vào `docs/` để áp khi có Blaze):** Command lỗi ≥ 5 lần **và** tỉ lệ lỗi > 5% trong 10 phút; ngân sách `dev` 5 USD, `prod` 20 USD/tháng, báo 50/90/100%.
- **CI (`.github/`) làm tay sau khi story merge:** job `rules-test` và `functions` (lint, build, test trên Emulator), thêm `functions/**`, `test/rules/**`, `*.rules` vào bộ lọc đường dẫn. Deploy rules lên `dev` (deploy được trên Spark) cũng làm tay sau, cần thông tin xác thực do Vuong tạo. Story này không có AC về CI hay deploy.

</intent-contract>

## Code Map

- `firebase.json` -- đã có `firestore` (database `(default)`, `asia-southeast1`), `storage`, emulator Auth 9099/Firestore 8080/Functions 5001/Storage 9199; chưa có khối `functions` (cần `source: functions`, `runtime: nodejs24`, `predeploy` lint+build).
- `.firebaserc` -- `default` = `demo-ourmoney` (giữ nguyên để lệnh thiếu `--project` không chạm project thật), alias `dev`, `prod`, `emulator`.
- `firestore.rules`, `storage.rules` -- bản giữ chỗ `allow read, write: if false` (Story 1.2); thay bằng rules thật có chú thích AD-6.
- `firestore.indexes.json` -- giữ.
- `.github/workflows/ci.yml` -- job `check`, `osv-scanner`, `build-android`, `build-web`, `e2e-web` (đã dùng `emulators:exec` + Java 21), `web-preview`; action ghim SHA; `paths-ignore` cho docs. Không sửa trong story này (làm tay sau, xem Quyết định).
- `tool/automation/run_epic.sh` -- gate tự bật Emulator quanh automation test; phiên `claude -p` bị chặn `npx firebase:*` và `gcloud:*`, nên test rules/functions trong gate cũng phải chạy dưới Emulator do script bật.
- `docs/firebase-environments.md` -- project ID, ngân sách, checklist console; đã có mục "P1 on the Spark plan"; thêm ngưỡng cảnh báo để áp khi có Blaze.
- `AGENTS.md` -- dòng "`functions/` comes with Story 1.2b" và "Rules tests live in `test/rules/`"; cập nhật lệnh chạy test rules/functions.
- Spine AD-5 (dòng 108), AD-6 (dòng 130), AD-15 (dòng 256), AD-17 (dòng 286) trong `ARCHITECTURE-SPINE.md`.

## Tasks & Acceptance

**Execution:**
- `firestore.rules`, `storage.rules` -- mặc định từ chối; khai rõ `consents/{id}`, `audit_log/{id}`, `config/app` chỉ máy chủ ghi.
- `test/rules/package.json`, `test/rules/*.test.ts` -- `@firebase/rules-unit-testing` trên Emulator; đủ dòng ma trận về rules.
- `functions/` (`package.json` Node 24, `tsconfig.json`, ESLint, `src/command/define_command.ts`, `src/command/audit_log.ts`, `src/command/logger.ts`, `src/index.ts`) -- khuôn Command; `test/` có Command mẫu chỉ trong test, đủ dòng ma trận về Command.
- `firebase.json` -- khối `functions` (`source: functions`, `runtime: nodejs24`, `predeploy` lint+build) để dùng khi có Blaze.
- `docs/firebase-environments.md`, `AGENTS.md` -- ngưỡng cảnh báo (áp khi có Blaze), lệnh chạy test rules và functions trên Emulator.

**Acceptance Criteria:**
- Given Emulator đang chạy, when chạy `test/rules` và test `functions/`, then tất cả pass, gồm test từ chối mặc định và test `audit_log` không chứa số tiền/ghi chú.
- Given `functions/`, when chạy `npm --prefix functions run lint` và `run build`, then exit 0.
- Given ma trận I/O, when chạy test Command, then mỗi dòng về Command có test pass (chưa đăng nhập, hợp lệ, handler lỗi, payload có số tiền/ghi chú).

## Spec Change Log

- 2026-11-28: Vuong chốt P1 không Blaze. Bỏ deploy Functions, Secret Manager, service account, cảnh báo và ngân sách khỏi story (dời đến khi có Blaze); bỏ AC về CI/deploy (làm tay sau). Trạng thái `blocked` → `ready-for-dev`.

## Review Triage Log

## Verification

**Commands:**
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix test/rules test"` -- expected: pass
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: exit 0
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test"` -- expected: pass
- Các kiểm tra Flutter như CI (`dart format`, `flutter analyze`, `dart run tool/check_imports.dart`, `flutter test`) -- expected: không đổi, vẫn xanh

## Auto Run Result
