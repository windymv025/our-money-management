---
title: 'Story 1.2b — Bộ test Security Rules, khuôn Command và cảnh báo'
type: 'feature'
created: '2026-11-28'
status: 'done'
route: 'auto'
baseline_commit: '60c308d9789f39693eebc50f225a3d3d07f3ff9a'
baseline_revision: '7fdb6c1cdc280c5230fdd854bb65ca4923c11505'
review_loop_iteration: 0
followup_review_recommended: true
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

## Verification

**Commands:**
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix test/rules test"` -- expected: pass
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: exit 0
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test"` -- expected: pass
- Các kiểm tra Flutter như CI (`dart format`, `flutter analyze`, `dart run tool/check_imports.dart`, `flutter test`) -- expected: không đổi, vẫn xanh

## Auto Run Result

**Tóm tắt:** Rules Firestore/Storage mặc định từ chối; `config/app`, `consents`, `audit_log` chỉ máy chủ đọc/ghi. Có bộ test `test/rules/` (43 test, Emulator). `functions/` (TypeScript, Node 24) có khuôn `defineCommand`: kiểm đăng nhập, App Check, một transaction tự thêm `server_updated_at`, một dòng `audit_log` theo danh sách trắng trường, log có cấu trúc không chứa payload, ánh xạ lỗi sang `HttpsError`, region `asia-southeast1`. Các Command mẫu chỉ nằm trong test (17 test). Ngưỡng cảnh báo và ngân sách đã ghi vào docs, áp dụng khi bật Blaze. Không deploy gì.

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
