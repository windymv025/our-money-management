---
title: 'Story 1.2b — Bộ test Security Rules, khuôn Command và cảnh báo'
type: 'feature'
created: '2026-11-28'
status: 'done'
route: 'auto'
baseline_commit: '60c308d9789f39693eebc50f225a3d3d07f3ff9a'
baseline_revision: '7fdb6c1cdc280c5230fdd854bb65ca4923c11505'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
  - '{project-root}/docs/firebase-environments.md'
warnings: ['multiple-goals']
deferred:
  - summary: >-
      Test rules (test/rules) và Command (functions/) chưa chạy tự động ở CI lẫn gate trước PR của run_epic.sh, và osv-scanner chưa quét hai package-lock.json mới.
    evidence: |-
      ci.yml job check chỉ chạy dart format, flutter analyze, check_imports, flutter test. Prompt gate ở tool/automation/run_epic.sh (pre_pr_gate) chỉ chạy "every check from AGENTS.md that CI runs" cộng automation test Android, và không có npm ci cho functions/ hay test/rules/. Một story sau có thể nới rules hoặc bỏ dấu server_updated_at mà CI và gate vẫn xanh. Phiên tự động bị cấm sửa .github/** và tool/automation/** (tool/automation/claude-settings.json); Vuong đã quyết định thêm job rules-test/functions và bộ lọc đường dẫn bằng tay. Cần: job CI (npm ci, lint, build, test trên Emulator), cập nhật prompt gate, thêm lockfile vào osv-scanner.
    location: >-
      .github/workflows/ci.yml; tool/automation/run_epic.sh (pre_pr_gate)
    severity: medium
  - summary: >-
      Khối functions mới trong firebase.json làm emulators:exec/emulators:start (CI e2e-web, gate run_epic.sh) bật cả Functions Emulator trên functions/ chưa npm ci/build.
    evidence: |-
      functions/lib/ và node_modules/ bị gitignore; CI e2e-web và start_emulator của run_epic.sh không chạy --only. Implementer đã thử: Emulator vẫn khởi động, Functions Emulator chỉ ghi log lỗi, nên hại là nhiễu log và thời gian khởi động. Sửa bằng --only auth,firestore,storage hoặc build functions trước, nằm ở .github/ và tool/automation/ (bị chặn với phiên tự động).
    location: >-
      firebase.json (functions); .github/workflows/ci.yml (e2e-web); tool/automation/run_epic.sh:273
    severity: low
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

### 2026-11-28 — Review pass
- verdicts: 38 findings — high 0, medium 13, low 21, false 4, maybe-false 0
- findings:
  - `[medium]` `[patch]` (blind) `stackFrames` giữ mọi dòng bắt đầu bằng `at `, nên thông điệp nhiều dòng (vd. "…\nat the pharmacy 125000") lọt ghi chú/số tiền vào log `command_failed` — bỏ các dòng tiêu đề (1 + số `\n` trong `error.message`) trước khi lọc frame; thêm test thông điệp nhiều dòng.
  - `[medium]` `[patch]` (blind) `writes.set` với `mergeFields` bỏ mất `server_updated_at` (Firestore chỉ ghi trường liệt kê) — tự thêm `server_updated_at` vào `mergeFields`.
  - `[low]` `[patch]` (blind) handler nhận `ctx.db` thô, ghi qua đó bỏ qua transaction, dấu `server_updated_at` và `target_ids` — chặn hẳn cần bọc mọi ref (không tầm thường); sửa nhỏ nhất: chú thích `db` chỉ để tạo tham chiếu, mọi đọc/ghi qua `writes`.
  - `[low]` `[reject]` (blind) ID không khớp `SAFE_ID` (uid lạ, `householdId` tự do) làm Command lỗi `internal` và không có dòng audit thất bại — chỉ xảy ra khi Command có lỗi lập trình (ID theo quy ước là UUID, uid Firebase là chữ số), và lỗi đó bị báo to (`audit_log_failed`); sửa cần thêm nhánh.
  - `[medium]` `[patch]` (blind) khuôn `onCall` thiếu App Check dù spine AD-6 (dòng 142) bắt buộc cho Functions — thêm `enforceAppCheck: true`; phần `maxInstances`/`timeoutSeconds` bị bác vì P1 không deploy Functions.
  - `[low]` `[patch]` (blind) docs nói `defineCommand` "ghi một dòng log" nhưng còn `command_rejected` và `audit_log_failed` — sửa câu chữ trong `docs/firebase-environments.md`; phần lọc metric cảnh báo theo `failure_code` giữ nguyên theo quyết định ngưỡng của Vuong (chỉ áp khi có Blaze).
  - `[medium]` `[defer]` (blind) test rules/functions không chạy ở CI lẫn gate `run_epic.sh` (prompt gate chỉ chạy kiểm tra "CI chạy"), và `osv-scanner` chưa quét hai `package-lock.json` — sửa nằm ở `.github/` và `tool/automation/`, phiên tự động bị chặn; Vuong đã quyết định làm CI bằng tay.
  - `[low]` `[defer]` (blind) khối `functions` mới trong `firebase.json` khiến `emulators:exec`/`emulators:start` (CI `e2e-web`, gate) bật cả Functions Emulator trên mã chưa `npm ci`/build — chỉ gây log lỗi (implementer đã thử: Emulator vẫn chạy), sửa (`--only auth,firestore,storage` hoặc build trước) nằm ở `.github/`/`tool/automation/`.
  - `[low]` `[patch]` (blind) script `typecheck` của `test/rules` không ai chạy, Node chỉ bỏ kiểu chứ không kiểm — cho script `test` chạy `tsc --noEmit` trước.
  - `[medium]` `[patch]` (blind) `CommandWrites.set`/`update`/`delete`, nhánh `audit_log_failed` không có test (Command mẫu chỉ dùng `create`) — thêm Command chỉ-trong-test và test tương ứng.
  - `[low]` `[patch]` (blind) không test đường dẫn con dưới các match đã mở (`consents/c1/sub/x`…) — thêm vào `UNMATCHED_DOCUMENTS`; phần "đếm `audit_log` toàn cục flaky khi chạy song song" không xảy ra vì hai bộ test chạy tuần tự (`&&`).
  - `[low]` `[reject]` (blind) quy tắc xác ghi trước khi xoá cứng (AD-5) mới chỉ là chú thích, chưa có helper `tombstone` — chưa Command xoá nào tồn tại; thêm helper là thêm bề mặt công khai.
  - `[medium]` `[patch]` (edge) lọt dữ liệu qua stack nhiều dòng — cùng gốc với dòng `stackFrames` ở trên.
  - `[medium]` `[patch]` (edge) `mergeFields` bỏ dấu — cùng gốc với dòng `mergeFields` ở trên.
  - `[low]` `[patch]` (edge) ghi qua `context.db` — cùng gốc với dòng `ctx.db` ở trên.
  - `[low]` `[reject]` (edge) uid/householdId không khớp `SAFE_ID` → mọi lần gọi lỗi, không có dòng audit — cùng gốc với dòng `SAFE_ID` bị bác ở trên.
  - `[low]` `[reject]` (edge) handler ghi doc ID có `.`/khoảng trắng/>128 ký tự bị rollback ở bước audit — quy ước bắt buộc ID là UUID; lỗi báo to; sửa cần thêm nhánh.
  - `[low]` `[reject]` (edge) commit đã áp nhưng client nhận DEADLINE_EXCEEDED → dòng audit thất bại trùng ID, caller thấy `internal` — rất hiếm (lỗi mạng nội bộ GCP), sửa cần thêm nhánh đọc lại.
  - `[low]` `[reject]` (edge) ALREADY_EXISTS/ABORTED của Firestore ánh xạ thành `internal` — Command tự kiểm tồn tại trước khi `create` (như mẫu); sửa thêm nhánh ánh xạ mã gRPC.
  - `[false]` `[reject]` (edge) `firestore()` ném lỗi trước `try` khi chỉ có app có tên — không ai khởi tạo app có tên: `define_command.ts` và test chỉ dùng app mặc định.
  - `[low]` `[reject]` (edge) `get` consent chưa tồn tại bị từ chối (`resource == null`) — không còn áp dụng sau khi đóng quyền đọc client (dòng intent bên dưới); quyền đọc consent thuộc Story 1.6.
  - `[low]` `[reject]` (edge) biến môi trường host Emulator không có `:` làm hỏng phân tích — Firebase luôn đặt dạng `host:port`; sửa là thêm guard.
  - `[low]` `[defer]` (edge) Functions Emulator nạp mã chưa build — cùng gốc với dòng `firebase.json` hoãn ở trên.
  - `[medium]` `[patch]` (edge) nhận định "mọi lần ghi đều có `server_updated_at`" sai với `mergeFields`/`db` — cùng gốc với dòng `mergeFields`.
  - `[low]` `[reject]` (edge) nhận định "một dòng `audit_log` mỗi lần gọi" sai khi ID không hợp lệ — cùng gốc với dòng `SAFE_ID` bị bác.
  - `[medium]` `[patch]` (edge) nhận định "log không có dữ liệu yêu cầu" bị vượt qua bằng thông điệp nhiều dòng — cùng gốc với dòng `stackFrames`.
  - `[medium]` `[defer]` (verification-gap) rules và Command test không chạy ở CI hay gate trước PR — cùng gốc với dòng CI/gate hoãn ở trên; `tool/automation/**` và `.github/**` nằm trong danh sách cấm sửa của phiên tự động (`tool/automation/claude-settings.json`).
  - `[medium]` `[patch]` (verification-gap) dấu `server_updated_at`/`target_ids` của `set`/`update`/`delete` chưa test — cùng gốc với dòng thiếu test `CommandWrites`.
  - `[medium]` `[patch]` (verification-gap) nhánh `audit_log_failed` chưa test — cùng gốc với dòng thiếu test `CommandWrites`.
  - `[low]` `[patch]` (verification-gap) `typecheck` của `test/rules` không chạy — cùng gốc với dòng `typecheck` ở trên.
  - `[low]` `[patch]` (intent) rules mở quyền đọc client cho `config/app` và `consents` mà intent lẫn spine không yêu cầu (spine dòng 407: `config/app` để Rules đọc qua `get()`) — đóng cả ba đường dẫn với client, sửa test và docs.
  - `[low]` `[patch]` (intent) `server_updated_at` chỉ được đảm bảo qua `writes`, `ctx.db` lách được — cùng gốc với dòng `ctx.db`.
  - `[low]` `[reject]` (intent) bộ lọc ID của audit chỉ là heuristic (`setHouseholdId('987654321')` lọt) — cần Command cố ý đưa số tiền vào trường ID; cùng gốc với dòng `SAFE_ID` bị bác.
  - `[false]` `[reject]` (intent) test chỉ mock `commandLog.write`, không kiểm log thật — khuôn chỉ log qua `commandLog.write` → `logger.write({...entry})`; `onCall` của firebase-functions chỉ tự log lỗi không phải `HttpsError`, mà khuôn luôn ném `HttpsError`.
  - `[false]` `[reject]` (intent) thông điệp `HttpsError` do Command đặt tới tay caller — đó là thông điệp công khai có chủ ý, và caller chính là người gửi payload; "thông điệp nội bộ" đã được thay bằng `internal` cố định, có test.
  - `[medium]` `[defer]` (intent) gate không chạy test rules/functions và không `npm ci` hai gói — cùng gốc với dòng CI/gate hoãn ở trên.
  - `[low]` `[patch]` (intent) `firebase deploy` trơn giờ nhắm cả Functions (cần Blaze), docs chưa nói `--only` — ghi lệnh deploy rules tay dùng `--only firestore:rules`.
  - `[false]` `[reject]` (intent) test Storage dùng `assertFails` không riêng `storage/unauthorized` — `assertFails` của `@firebase/rules-unit-testing` chỉ chấp nhận lỗi quyền (`permission-denied`/`unauthorized`); các điểm nhỏ còn lại chỉ là nhận xét khớp intent.

### 2026-11-28 — Review pass (follow-up)
- verdicts: 35 findings — high 0, medium 6, low 23, false 6, maybe-false 0
- findings:
  - `[low]` `[patch]` (blind) rules đóng quyền đọc `config/app` với client, trong khi spine dòng 334 cho máy đọc `config/app.min_write_schema` để phân loại lý do bị từ chối (outbox) — mở `allow read: if request.auth != null` cho `config/app`, ghi vẫn `if false`; test: đã đăng nhập đọc được, chưa đăng nhập bị từ chối; sửa chú thích rules và docs. `consents`, `audit_log` vẫn đóng.
  - `[medium]` `[defer]` (blind) carried — test rules/functions không chạy ở CI (cùng dòng CI/gate đã hoãn ở lượt trước).
  - `[medium]` `[defer]` (blind) carried — gate `run_epic.sh` không chạy test rules/functions (cùng dòng hoãn ở lượt trước).
  - `[low]` `[defer]` (blind) carried — khối `functions` trong `firebase.json` làm Functions Emulator nạp mã chưa build (cùng dòng hoãn ở lượt trước).
  - `[low]` `[reject]` (blind) mọi lỗi, kể cả `HttpsError` mong đợi (`invalid-argument`…), log `severity=ERROR` `command_failed` nên cảnh báo sau này sẽ nhiễu — ma trận I/O của spec yêu cầu `severity=ERROR` khi handler ném lỗi; cảnh báo chỉ có khi bật Blaze (lượt trước đã giữ quyết định lọc metric); sửa cần thêm nhánh.
  - `[medium]` `[patch]` (blind) `enforceAppCheck: true` không có test nào chạm tới — thêm test `call without an App Check token` gọi `recordSample` qua handler HTTP của `onCall` (POST đúng giao thức callable, không header App Check): kiểm 401 `UNAUTHENTICATED`, handler không chạy, không dòng audit, không log `command_rejected` (khuôn chưa chạy). Đã thử đột biến `enforceAppCheck: false`: test này fail (17 pass, 1 fail), rồi khôi phục.
  - `[low]` `[reject]` (blind) test để lại dữ liệu trong Emulator dùng chung, có thể lọt sang automation test; `auditRowCount()` đếm toàn collection — ID seed (`alice`, `h1`, `test_samples/<uuid>`) không trùng dữ liệu app tạo bằng UUID v7; automation test hiện chỉ đọc `config/app` khi chưa đăng nhập; phần đếm toàn cục giữ lý do bác ở lượt trước (hai bộ test chạy tuần tự); xoá sạch Emulator cũng có thể xoá dữ liệu của lượt chạy khác.
  - `[low]` `[reject]` (blind) `CommandWrites.get` chỉ đọc một document, không có query trong transaction — chưa Command nào cần; Command đầu tiên cần query sẽ mở rộng `CommandWrites` (bề mặt công khai mới).
  - `[low]` `[reject]` (blind) carried — xoá cứng hai bước (tombstone) chỉ là chú thích, chưa có helper (cùng dòng bác ở lượt trước).
  - `[low]` `[reject]` (blind) audit chỉ ghi ID trơn, mất collection/vùng — intent khai danh sách trắng là `target_ids`; ID là UUID v7 duy nhất toàn cục; ít khi gặp trong dùng thường ngày.
  - `[low]` `[reject]` (blind) caller đã đăng nhập có thể tạo dòng `audit_log` thất bại không giới hạn — cần caller đã đăng nhập và qua App Check; P1 không deploy Functions; giới hạn tần suất là thêm cơ chế mới.
  - `[low]` `[reject]` (blind) chưa test transaction retry và `create` trên document đã tồn tại — phần `create` cùng gốc dòng bác ánh xạ ALREADY_EXISTS ở lượt trước (Command tự kiểm tồn tại trước, như mẫu); ép tranh chấp transaction trên Emulator là thêm hạ tầng test cho hai dòng `reset()`.
  - `[low]` `[reject]` (blind) `stackFrames` tính số dòng tiêu đề từ `error.message` hiện tại, nếu thư viện rút ngắn message sau khi tạo lỗi thì dòng cũ bắt đầu bằng `at ` có thể lọt — cần message gốc chứa dữ liệu người dùng và bị thư viện thay ngắn hơn; lỗi Firestore/gRPC không mang dữ liệu người dùng; rất khó gặp.
  - `[low]` `[reject]` (edge) carried — uid có ký tự ngoài `SAFE_ID` làm Command lỗi `internal` (cùng dòng bác `SAFE_ID` ở lượt trước).
  - `[low]` `[reject]` (edge) carried — handler ghi doc ID không phải UUID bị rollback ở bước audit (cùng dòng bác ở lượt trước).
  - `[low]` `[reject]` (edge) carried — `setHouseholdId` nhận giá trị không phải ID (cùng gốc `SAFE_ID` bị bác; nhánh này có test `audit row that cannot be built`).
  - `[low]` `[reject]` (edge) carried — commit đã áp nhưng `runTransaction` vẫn reject (cùng dòng DEADLINE_EXCEEDED bị bác ở lượt trước); `commandLog.write` chỉ in ra console, không ném.
  - `[low]` `[reject]` (edge) `HttpsError` mong đợi vẫn log `ERROR` — cùng gốc với dòng severity bị bác ở trên.
  - `[false]` `[reject]` (edge) `mergeFields` đã có `server_updated_at` (trùng) hoặc rỗng làm SDK từ chối — `DocumentMask.removeFromSortedArray` (`@google-cloud/firestore/build/src/document.js:662-676`) xoá mọi đường dẫn trùng, nên trùng không lỗi; danh sách rỗng chỉ ghi dấu thời gian, hợp lệ.
  - `[low]` `[reject]` (edge) hai document cùng ID ở hai collection chỉ cho một `target_ids` — cùng gốc với dòng ID trơn bị bác ở trên.
  - `[low]` `[reject]` (edge) `stackFrames` với message bị sửa sau khi tạo lỗi — cùng gốc với dòng `stackFrames` bị bác ở trên.
  - `[low]` `[reject]` (edge) carried — biến môi trường host Emulator không có `:` (cùng dòng bác ở lượt trước).
  - `[low]` `[reject]` (edge) dịch vụ khác nghe ở cổng Firestore Emulator làm `requireFirestoreEmulator` qua mặt — test sau đó vẫn fail rõ ràng; thêm nhận diện phản hồi là thêm guard.
  - `[medium]` `[patch]` (verification-gap) `enforceAppCheck` chưa có test — cùng gốc với dòng App Check ở trên; đã thêm test qua handler HTTP.
  - `[medium]` `[defer]` (verification-gap) carried — test rules/Command không chạy trong đường kiểm tra tự động nào (cùng dòng CI/gate hoãn ở lượt trước).
  - `[low]` `[reject]` (verification-gap) mọi test đều mock `commandLog.write`, thân hàm thật (`logger.write`) không được kiểm — mã hiện đúng (`write({ ...entry })`); metric cảnh báo chỉ có khi bật Blaze; test chặn `process.stderr` là thêm hạ tầng test; ít khi gặp.
  - `[low]` `[patch]` (intent) rules đóng cả quyền đọc của client, chặt hơn intent ("chỉ máy chủ ghi") — cùng gốc với dòng `config/app` ở trên: mở đọc cho `config/app` theo spine; `consents` giữ đóng vì spine không yêu cầu client đọc (quyền đọc consent thuộc Story 1.6).
  - `[medium]` `[patch]` (intent) App Check chỉ được chứng minh ở tầng handler, không ở tầng callable — cùng gốc với dòng App Check ở trên.
  - `[low]` `[patch]` (intent) carried — `server_updated_at`/danh sách trắng chỉ đúng khi handler ghi qua `writes`, `ctx.db` lách được (đã vá bằng chú thích ở lượt trước, không vá lại).
  - `[low]` `[reject]` (intent) log được kiểm qua mock, không qua dòng JSON thật — cùng gốc với dòng `commandLog.write` bị bác ở trên.
  - `[false]` `[reject]` (intent) "Admin SDK ghi được" chỉ chứng minh qua context tắt rules — Admin SDK bỏ qua rules là hành vi nền tảng; ghi thật bằng `firebase-admin` lên `audit_log` đã có trong test functions.
  - `[false]` `[reject]` (intent) "đường dẫn bất kỳ" chỉ test danh sách cố định — Firestore từ chối mọi đường dẫn không `match` nào cho phép; danh sách phủ nhiều độ sâu và cả collection con dưới các match đã khai.
  - `[false]` `[reject]` (intent) khối `functions` trong `firebase.json` là cấu hình cần Blaze — Tasks của spec yêu cầu khối này; danh sách Never chỉ cấm `infra/monitoring/`, `defineSecret`, service account; bản thân `functions/` là yêu cầu của intent.
  - `[false]` `[reject]` (intent) ba Command mẫu thay vì một — cả ba chỉ nằm trong test, `src/index.ts` không export gì; đúng ý "chỉ dùng trong test".
  - `[false]` `[reject]` (intent) app chưa có `Failure` "Command chưa deploy" — chưa có đường gọi Command nào trong app; Quyết định mô tả hành vi của các tính năng sau.

## Verification

**Commands:**
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix test/rules test"` -- expected: pass
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: exit 0
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test"` -- expected: pass
- Các kiểm tra Flutter như CI (`dart format`, `flutter analyze`, `dart run tool/check_imports.dart`, `flutter test`) -- expected: không đổi, vẫn xanh

## Auto Run Result

**Tóm tắt:** Rules Firestore/Storage mặc định từ chối; `config/app`, `consents`, `audit_log` chỉ máy chủ ghi; client đã đăng nhập chỉ đọc được `config/app` (spine dòng 334). Có bộ test `test/rules/` (43 test, Emulator). `functions/` (TypeScript, Node 24) có khuôn `defineCommand`: kiểm đăng nhập, App Check, một transaction tự thêm `server_updated_at`, một dòng `audit_log` theo danh sách trắng trường, log có cấu trúc không chứa payload, ánh xạ lỗi sang `HttpsError`, region `asia-southeast1`. Các Command mẫu chỉ nằm trong test (17 test). Ngưỡng cảnh báo và ngân sách đã ghi vào docs, áp dụng khi bật Blaze. Không deploy gì.

**File thay đổi:**
- `firestore.rules`, `storage.rules`: mặc định từ chối, ba đường dẫn chỉ máy chủ, chú thích AD-6.
- `test/rules/` (`package.json`, `tsconfig.json`, `emulator.ts`, `firestore.test.ts`, `storage.test.ts`, lockfile): test rules trên Emulator; `test` chạy `tsc --noEmit` trước.
- `functions/` (`package.json`, lockfile, `tsconfig*.json`, `eslint.config.js`, `src/index.ts`, `src/command/{define_command,audit_log,logger}.ts`, `test/**`): khuôn Command và test.
- `firebase.json`: khối `functions` (`nodejs24`, predeploy lint + build, bỏ `test`).
- `docs/firebase-environments.md`: rules, Command, lệnh test, cách xử lý Java/Emulator trên Windows, ngưỡng cảnh báo và ngân sách khi có Blaze, deploy rules tay dùng `--only firestore:rules`.
- `AGENTS.md`: lệnh cài và chạy test rules/functions.
- `.gitignore` (`node_modules/` ở mọi nơi), `analysis_options.yaml` (loại trừ `functions/**`, `test/rules/**`).

**Kết quả review:** 38 phát hiện: 0 high, 13 medium, 21 low, 4 false.
- Đã vá 10 nhóm. Medium: stack nhiều dòng làm lộ dữ liệu; `mergeFields` làm mất dấu; thiếu `enforceAppCheck`; thiếu test cho `set`/`update`/`delete`/`audit_log_failed`. Low: chú thích `ctx.db`; câu chữ docs về log; `typecheck` của test rules; test đường dẫn con; đóng quyền đọc client; `--only firestore:rules`.
- Hoãn 2 nhóm (xem `deferred`): CI/gate chưa chạy test rules và functions, osv-scanner chưa quét lockfile (medium); Functions Emulator nạp mã chưa build trong CI/gate (low). Cả hai cần sửa `.github/` hoặc `tool/automation/`, việc phiên tự động không được làm.
- Bác: `SAFE_ID` với uid hoặc household lạ (4 dòng, cần Command có lỗi lập trình, lỗi đã báo to); helper xác ghi (chưa có Command xoá); doc ID không phải UUID; commit mơ hồ khi DEADLINE_EXCEEDED; ánh xạ ALREADY_EXISTS/ABORTED; `get` consent chưa tồn tại (không còn áp dụng sau khi đóng quyền đọc); host Emulator không có `:`. False: app Firebase có tên; log thật khác mock; thông điệp `HttpsError`; `assertFails` của Storage. Lý do từng dòng ở Review Triage Log.

**Đề xuất review tiếp theo: `true`.** Lượt đầu đã vá 4 nhóm medium, 0 high. Rủi ro chưa kiểm được: `enforceAppCheck: true` không có test nào chạm tới, vì `firebase-functions-test` gọi thẳng handler, bỏ qua tầng HTTP của `onCall`. Story 1.6, khi app gọi `recordConsent` qua Functions Emulator, phải kiểm việc chặn lời gọi thiếu App Check token và việc nhận debug token.

**Kiểm chứng (sau khi vá):**
- `npm --prefix functions run lint`, `npm --prefix functions run build`: exit 0.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"`: functions 17/17, rules 43/43 (gồm `tsc --noEmit`), không test nào bị bỏ qua. Máy này cần `JAVA_TOOL_OPTIONS=-Djdk.net.unixdomain.tmpdir=<thư mục không tồn tại>` để Firestore Emulator khởi động được.
- `dart format`, `flutter analyze`, `dart run tool/check_imports.dart`: sạch. `flutter test`: 109 pass.
- Ma trận I/O: mỗi dòng có test đã chạy và pass.

**Rủi ro còn lại:**
- Trên máy này Firestore Emulator không khởi động nếu thiếu `JAVA_TOOL_OPTIONS`. `run_epic.sh` không đặt biến này, nên gate có thể hỏng ở bước bật Emulator.
- Gate và CI chưa chạy test rules và functions (đã hoãn, cần làm tay).
- `firebase-functions-test` 3.5.0 cần override `firebase-admin` 14.5.1. `npm audit` còn 2 cảnh báo moderate (`ts-deepmerge`, chỉ dùng trong test).
- Khi chạy, implementer từng lỡ chạy lại `npm ci` do lỗi backtick trong shell, không có thay đổi nào ngoài ý muốn. Còn một file socket rỗng ngoài repo, ở `%TEMP%\ourmoney-uds`.

### Lượt review tiếp theo (follow-up, 2026-11-28)

**Tóm tắt:** Bốn lớp review chạy lại trên toàn bộ thay đổi kể từ `7fdb6c1cdc280c5230fdd854bb65ca4923c11505` (không gồm hai `package-lock.json` sinh tự động và chính spec). Vá 2 nhóm, không hoãn thêm mục nào, không đổi mã nguồn của khuôn Command.

**File thay đổi trong lượt này:**
- `functions/test/define_command.test.ts`: test `call without an App Check token` gọi Command qua handler HTTP của `onCall` (giả lập request/response tối thiểu), chứng minh `enforceAppCheck` chặn lời gọi trước khi khuôn chạy.
- `firestore.rules`: `config/app` cho client đã đăng nhập đọc (outbox đọc `min_write_schema`, spine dòng 334); ghi vẫn chỉ máy chủ.
- `test/rules/firestore.test.ts`: test đọc `config/app` (đã đăng nhập được, chưa đăng nhập bị từ chối) thay cho test "client không đọc được".
- `docs/firebase-environments.md`: mô tả quyền đọc mới của `config/app`.

**Kết quả review:** 35 phát hiện: 0 high, 6 medium, 23 low, 6 false.
- Đã vá: App Check chưa có test (medium; blind, verification-gap, intent); quyền đọc `config/app` lệch spine (low; blind, intent).
- Hoãn: không có mục mới; các dòng CI/gate và Functions Emulator là `carried` từ lượt trước, đã có trong `deferred`.
- Bác (lý do từng dòng ở Review Triage Log): severity `ERROR` cho `HttpsError` mong đợi (spec yêu cầu `ERROR`, cảnh báo chỉ có khi bật Blaze); dữ liệu test còn lại trong Emulator; `CommandWrites` chưa có query; audit chỉ ghi ID trơn (2 dòng); audit thất bại không giới hạn; chưa test retry/`create` trùng; `stackFrames` khi message bị sửa sau (2 dòng); dịch vụ lạ ở cổng Emulator; log thật bị mock (2 dòng); các dòng `carried` (`SAFE_ID`, tombstone, DEADLINE_EXCEEDED, host không có `:`). False: `mergeFields` trùng/rỗng; Admin SDK qua context tắt rules; "đường dẫn bất kỳ"; khối `functions` trong `firebase.json`; ba Command mẫu; `Failure` phía app.

**Đề xuất review tiếp theo: `false`.** Lượt follow-up chỉ vá 1 nhóm medium và 1 nhóm low, không có high, nên công việc đã hội tụ. Rủi ro App Check mà lượt trước nêu nay đã có test, và đã thử đột biến để chắc test bắt được lỗi.

**Kiểm chứng (sau khi vá):**
- `npm --prefix functions run lint`, `npm --prefix functions run build`: exit 0.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney --only auth,firestore,storage "npm --prefix functions test && npm --prefix test/rules test"`: functions 18/18, rules 43/43, không test nào bị bỏ qua (cần `JAVA_TOOL_OPTIONS=-Djdk.net.unixdomain.tmpdir=<thư mục không tồn tại>` trên máy này).
- Đột biến `enforceAppCheck: false`: test App Check fail (17 pass, 1 fail); đã khôi phục, `git diff functions/src` rỗng.
- `dart format` (0 file đổi), `flutter analyze` (không lỗi), `dart run tool/check_imports.dart` (OK), `flutter test` (109 pass, 1 skip có sẵn).

**Rủi ro còn lại:**
- Các rủi ro của lượt trước vẫn còn (CI/gate chưa chạy test rules và functions; `JAVA_TOOL_OPTIONS` cho Emulator trên máy này).
- Test App Check dựng request/response giả theo cách `firebase-functions` 7.4.0 đọc chúng (`header()`, `status().send()`, sự kiện `finish`); nâng phiên bản `firebase-functions` có thể phải chỉnh lại hàm `callOverHttp`.
- Chú thích trong `integration_test/app_test.dart` vẫn gọi rules là "placeholder"; hành vi test không đổi vì nó đọc `config/app` khi chưa đăng nhập, vẫn bị từ chối.
