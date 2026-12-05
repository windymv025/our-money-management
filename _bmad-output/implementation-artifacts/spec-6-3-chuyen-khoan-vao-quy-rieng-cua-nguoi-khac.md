---
title: 'Story 6.3: Chuyển khoản vào Quỹ riêng của người khác'
type: 'feature'
created: '2026-12-05'
baseline_revision: '13dc0ed70d5da5180464bf1e7bd38ae9149d2b08'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-6-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Lớp ghi đã lưu được Chuyển khoản tới `pf:{m}` của người khác, nhưng chưa có đường nào tạo ra nó. S11 không có nhóm "Quỹ riêng của Thành viên khác", `TransferDraft` chỉ nhận ID tài khoản, và app không đọc được `membership_id`/`accepts_private_transfers` của người khác. Máy của chủ Quỹ không ghim khoản đến (`PinIncomingPrivateTransfers`), chưa có `repin`, và `transfer_side` chưa có `to_amount`/`to_fx_to_main`. Mọi người đều thấy nhãn chung "Quỹ riêng của Thành viên khác", không có tên. Rules không kiểm `accepts_private_transfers`, và chỉ cho người tạo sửa, trong khi PRD FR-13 cho chủ Quỹ "ghi, sửa, xoá mọi Giao dịch có Quỹ riêng của mình".

**Approach:**
- Đọc thêm trường Quỹ riêng của Thành viên. `TransferDraft` nhận Đích là `AccountRef`, và S11 có thêm nhóm Đích mới.
- Nhãn "Quỹ riêng của <tên>" và badge ở Sổ, S12 và Lịch sử sửa.
- Thao tác ghi mới `TransferSideChange` (`create`/`repin`), đi qua planner, memory, outbox và Rules.
- Use case `PinIncomingPrivateTransfers` chạy như tác vụ nền (`BackgroundTaskRunner`), và use case `RepinTransfer` gắn vào S12.
- Rules mở cho chủ Quỹ sửa, xoá, khôi phục; kiểm `accepts_private_transfers`; cho phép `repin`.

## Boundaries & Constraints

**Always:**
- **Thành viên (domain + data):**
  - `HouseholdMember` (`household_member.dart`) thêm `String? membershipId`, `bool acceptsPrivateTransfers` (mặc định `false`) và `String? privateReceivingCurrency`.
  - `memberFromData` (`firestore_members_repository.dart`) đọc ba trường `membership_id`, `accepts_private_transfers`, `private_receiving_currency`. Sai kiểu thì bỏ qua trường đó, như các trường tuỳ chọn khác.
  - File mới `lib/domain/household/private_fund_targets.dart`:
    - `PrivateFundTarget {membershipId, uid, displayName?, currency?}`.
    - `privateFundTargets(members, {required String? ownMembershipId})` lấy Thành viên `active`, `acceptsPrivateTransfers`, có `membershipId` khác `ownMembershipId`. Một hàng mỗi người, xếp như `membersForDisplay`.
- **Nhãn:**
  - `BookLabels` thêm tham số tuỳ chọn `Map<String, String?>? fundOwnerNames` (tên theo `membership_id`, mọi trạng thái).
  - `accountName(PrivateFundOf(m))` = `bookPrivateFundOf(name)` khi có tên. Ngược lại vẫn là `bookOthersPrivateFund`.
  - Câu đọc của phía đó dùng `bookPrivateFundOfSpoken(name)`: "Quỹ riêng của {name}, ẩn tên Quỹ và số dư".
  - Provider mới `fundOwnerNamesProvider` (cạnh `memberNamesProvider`) được truyền ở mọi chỗ dựng `BookLabels` đang hiện Giao dịch: row, table, detail, summary, trash, filter bar, sync review, reports.
  - Dòng Sổ (`transaction_row`), dòng bảng và S12 có phía `PrivateFundOf` thì hiện `PrivateFundBadge` (pill khoá "Quỹ riêng", không chạm được).
- **S11 (`record_form_screen.dart`, `record_pickers.dart`):**
  - `showAccountPicker`/`AccountPickerSheet` thêm `List<PrivateFundTarget> memberFunds = const []`. Khi không rỗng, sheet có nhóm cuối `recordMemberFundsSection` ("Quỹ riêng của Thành viên khác"). Mỗi người một `PickerRow`:
    - key `account-picker-member-<membershipId>`, icon khoá trang trí;
    - nhãn `bookPrivateFundOf(name)`, phụ đề `recordMemberFundSubtitle` ("Ẩn tên Quỹ và Số dư"), không có số dư;
    - câu đọc `recordMemberFundSpoken(name)` ("Quỹ riêng của {name}, tiền vào Quỹ nhận mặc định của {name}");
    - trả về chuỗi do `memberFundChoice(membershipId)` dựng, giải bằng `memberFundOf(choice)` (cùng kiểu `createAccountChoice`).
  - Chỉ `_pickToAccount` của tab Chuyển khoản ở chế độ tạo mới truyền `memberFunds` (`privateFundTargets` của người đăng nhập). Nguồn, Thu/Chi, Mẫu và định kỳ không truyền.
  - Form giữ `_toMemberFund` (membershipId), loại trừ với `_toAccountId`. Ô Đích hiện `bookPrivateFundOf(name)` kèm khoá.
  - Khi `_toMemberFund != null`, ⇄ tắt, tooltip và nhãn đọc là `recordSwapMemberFund`.
  - `_reason` báo `recordTransferSameCurrency` khi `currency` của target có giá trị và khác tiền tệ Nguồn.
  - Lưu offline được. Draft mang `to: AccountRef.privateFundOf(m)`.
  - **Sửa:**
    - `_initializeEdit` đặt `_toMemberFund` khi `to` là `PrivateFundOf(m)` của người khác.
    - Ô Đích khoá: không mở bộ chọn, ⇄ tắt, nhãn đọc kèm `recordToMemberFundLocked`.
    - Nguồn vẫn đổi được theo `keepsZone`. Use case nhận lại đúng `PrivateFundOf(m)` cũ.
- **Use case:**
  - `TransferDraft.toAccountId: String` đổi thành `to: AccountRef` (sửa 3 chỗ dựng). Nguồn vẫn là `fromAccountId`.
  - `RecordTransfer` nhận `to` là `Owned` (như cũ) hoặc `PrivateFundOf(m)`. `PrivateFundOf` cần `m != scope.membershipId` (ngược lại `InvalidDataFailure`), Nguồn là tài khoản thật, và bỏ kiểm tiền tệ phía Đích.
  - `UpdateTransfer`: khi `before.to` là `PrivateFundOf(m)` thì `draft.to` phải bằng đúng nó (ngược lại `InvalidDataFailure`), và gọi `keepsZone` với `toAccountId: null`.
- **Ghim và đổi Quỹ (domain, file mới `lib/domain/transactions/private_transfer_pins.dart`):**
  - Port (`ledger_writer.dart`):
    - `TransferSidePin {transactionId, side: FundSide.source|dest, fundId, Money? toAmount, String? toFxToMain, createdBy, createdAt}`.
    - `TransferSideChange` (`create(pin)`, `repin(before, after)`), là một `LedgerChange` mới.
  - `LedgerSnapshot` thêm `Map<String, TransferSidePin> transferSides` (mặc định rỗng). Feed và memory source điền từ `privateTransferSides`.
  - `pinFor(transfer, fund, side, mainCurrency)`:
    - Cùng tiền tệ thì chỉ có `fundId`.
    - Khác tiền tệ, chỉ cho phía `dest`: khi `fund.currency == mainCurrency` và tỷ giá của tiền tệ Chuyển khoản biết được (`transfer.fxToMain` hợp lệ), thì `toAmount = convertMoney(amount, rate: fxToMain, toCurrency: main)`, `toFxToMain = "1"`.
    - Còn lại trả `InvalidDataFailure`. Tỷ giá Tiền tệ phụ đến ở Story 7.8.
  - `PinIncomingPrivateTransfers.call()` trên `store.current`, `scope.membershipId`, Tiền chính:
    - **Cần ghim (`create`):** Transfer chưa xoá có `to == PrivateFundOf(của mình)` và không có `transferSides[id]`. Ghim vào `receivingFundOf(snapshot)`.
    - **Cần `repin`:** Transfer chưa xoá, phía `dest` có `transferSides[id]`, Quỹ đó đã xoá (`deletedAt != null`), và `editedAt` muộn hơn `deletedAt` của Quỹ (Chuyển khoản được khôi phục hoặc sửa sau khi Quỹ bị xoá). `repin` sang Quỹ nhận mặc định nếu đó là Quỹ khác.
    - Không có Quỹ nhận mặc định, hoặc `pinFor` lỗi: bỏ qua khoản đó (lần chạy sau thử lại). Không log tên hay số tiền.
    - Ghi mọi pin trong một lần `write` (mỗi pin một `LedgerOperation`). Nhớ ID đã ghim trong phiên để không ghi lại khi store chưa kịp cập nhật.
    - Đổi mặc định sau đó không động tới khoản đã ghim.
  - `PrivateTransferPinner` (theo khuôn `NoteSuggestionHarvester`):
    - nghe `store.watch()`, debounce;
    - `runner.run('pin-private-transfers', needs: {sharedTransactions, privateAccounts, privateTransferSides, privateZone}, task: …)`;
    - chạy lại khi `skipped` hay có thay đổi giữa chừng; có `dispose()`.
  - Provider keepAlive `privateTransferPinnerProvider` cạnh `noteSuggestionHarvesterProvider`, được `app.dart` `listen` như harvester. Trả `null` khi chưa có Hộ, scope hay membership.
  - `RepinTransfer(transactionId, fundId)`:
    - Transfer chưa xoá, đúng một phía là Quỹ riêng của mình (`isOwnPrivate`) và có `transferSides[id]` cho phía đó.
    - `fundId` là Quỹ riêng của mình, còn sống, không lưu trữ, khác Quỹ hiện tại, và `pinFor` Ok.
    - Ghi `TransferSideChange.repin(before, after)`, giữ `createdBy`/`createdAt` của `before`.
    - Lỗi trả `InvalidDataFailure`. `repinCandidates(snapshot, tx, mainCurrency)` cho UI dùng.
  - `canChangeTransaction` giữ nguyên. Nó đã đúng trên các phía đã giải: chủ Quỹ thấy `Owned`; khoản chưa ghim hiện `PrivateFundOf(của mình)` nên bị chặn tới khi ghim.
- **Data:**
  - `TransferSideDto`: thêm `to_amount` (int), `to_currency`, `to_fx_to_main` (tuỳ chọn, giống `TransactionDto`).
  - `ledger_feed.dart`:
    - giữ toàn bộ side (không chỉ `fundId`) và xuất `transferSides`;
    - khi giải `pf:{me}` ở phía `dest` mà side có `to_amount`, đặt `toAmount`/`toFxToMain` cho Transfer (chỉ khi Transfer chưa có).
  - **Planner** (`ledger_write_plan.dart`):
    - `TransferSideChange` ghi `private/{writer}/transfer_sides/{txId}` với `write_op` `create` hoặc `repin`. Bản `repin` giữ `id`, `side`, `created_by`, `created_at` của `before`.
    - `fundId` phải là Quỹ riêng của người ghi trong `accountLookup`. Quỹ của người khác hoặc tài khoản chung thì `PermissionDeniedFailure`; không có thì `NotFoundFailure`.
    - Cost là `baseDocumentLookups` + 1 (`existsAfter` Quỹ). `_supported` nhận `repin` chỉ cho `TransferSideChange`.
    - Phía `_OtherFundSide` tốn **2** lookup (`memberships` + `members`).
  - `LedgerStore.applyBatches`/optimistic: `TransferSideChange` cập nhật `transferSides` và thay phía `pin.side` của Transfer bằng `Owned(fundId)`, kèm `toAmount`/`toFxToMain` cho `dest`.
  - **Outbox** (`outbox_entry.dart` …): mã hoá và giải `TransferSideChange`. Dấu xác nhận: `create` khi document tồn tại; `repin` khi document mang đúng `write_id`.
  - **Memory** (`memory_ledger_writer.dart` `_allows`): `transfer_sides` nhận `create` khi document chưa có, và `repin` khi đã có (giữ `side`/`created_*`). Mọi thao tác khác trên side bị từ chối.
- **Rules** (`firestore.rules`, giao cho subagent `firebase:firestore-rules-author`; không chạy được thì subagent triển khai viết đúng đặc tả):
  - `validDest`: `pf:{m}` của người khác cần `memberships/{m}.status == 'active'` **và** `members/{memberships/{m}.uid}.accepts_private_transfers == true`. Cập nhật chú thích cost.
  - `creatorIfFundAlias` → `creatorOrFundHolder()`: không có `pf:` thì qua; ngược lại qua khi `resource.data.created_by == auth.uid`, **hoặc** `pf:{myMember().membership_id}` là một phía của `resource.data` và vẫn là phía đó trong `request.resource.data` (chủ Quỹ, FR-13). Áp cho update, xoá mềm và khôi phục như hiện nay.
  - `transfer_sides`:
    - Chỉ cho các key đã biết.
    - `create` cần `existsAfter(private/{m}/accounts/{fund_id})`; `to_amount` là int > 0, `to_currency`/`to_fx_to_main` là string, ba trường cùng có hoặc cùng không.
    - `update` chỉ khi `write_op == 'repin'`, `canWriteZone`, `stampedWrite`, các trường bất biến và `side` không đổi, `edited_at` mới hơn hoặc là lần gửi lại (như các update khác), và cùng kiểm `fund_id`/`to_*` như `create`.
    - `delete`: `false`.
- **S12 (`transaction_detail.dart`):**
  - Khi `!canChange` và có phía `PrivateFundOf(m)`:
    - `m` là của người khác: dòng lý do `transactionDetailPrivateFundReason(name)` ("Giao dịch có Quỹ riêng của {name} — chỉ {name} hoặc người tạo sửa được"), key `transaction-detail-private-reason`. Lấy phía Đích trước, rồi tới Nguồn.
    - `m` là của mình (chưa ghim): `transactionDetailPinPending`.
  - Chủ Quỹ thấy thêm nút `transaction-detail-repin` (`transactionDetailRepin`, "Đổi Quỹ riêng") khi `repinCandidates` không rỗng. Nút mở `showAccountPicker` với `offers` là các ứng viên đó, rồi gọi `repinTransfer`.
- Mọi chuỗi mới đi qua ARB `vi`/`en` có `@key`. Log, analytics và báo lỗi không có tên Quỹ, tên người hay số tiền. Màn hình không tự ghép đường dẫn.

**Never:**
- Không lộ tên Quỹ hay Số dư của người khác. Không thêm `pf:` cho Thu/Chi. Không nới đọc vùng riêng cho Chủ hộ.
- Không làm đổi vùng `move_out`/`move_in` (6.5), rà kín báo cáo và file xuất (6.4), hay xoá vùng (6.6).
- Không thêm tỷ giá Tiền tệ phụ (7.8). Không cho Chuyển khoản khác tiền tệ ngoài nhánh `pinFor` ở trên.
- Không cho ai ngoài chủ Quỹ ghi `transfer_sides`. Không ghi Lịch sử sửa cho `repin`.
- Không sửa `.github/`. Không chạy test trên `dev`/`prod`. Không deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Bộ chọn Đích | Minh ở S11 Chuyển khoản; Lan `active`, `accepts=true`; Bin `accepts=false` | nhóm cuối có đúng 1 hàng "Quỹ riêng của Lan", không có Số dư; Nguồn và Thu/Chi không có nhóm này | — |
| Ghi tới Lan | Techcombank → Quỹ riêng của Lan, 200.000, offline | sổ chung `to_account_id = pf:{mLan}`, không có `transfer_side`; dòng "Techcombank → Quỹ riêng của Lan" kèm badge; Techcombank −200.000 | — |
| Ghim | máy Lan đã đồng bộ, Quỹ nhận mặc định A | `private/{mLan}/transfer_sides/{id}` `{side: dest, fund_id: A}`; Lan thấy A, Số dư A +200.000 | không có mặc định: bỏ qua, thử lại sau |
| Đổi mặc định sau ghim | Lan đổi mặc định sang B | khoản cũ vẫn ở A | — |
| Khác tiền tệ | Chuyển khoản USD (`fx_to_main` "25000"), A bằng VND (Tiền chính) | side có `to_amount` = 25.000×amount VND, `to_fx_to_main` "1" | Quỹ không phải Tiền chính: bỏ qua |
| Repin | Lan ở S12 chọn B | side update `write_op: repin`, `fund_id: B`; A −, B + | người khác ghi side: Rules từ chối |
| Quyền ở S12 | Chủ hộ xem | không Sửa/Xoá, có dòng lý do có tên Lan | Rules từ chối update của Chủ hộ |
| Người tạo sửa | Minh sửa số tiền | Đích khoá ở "Quỹ riêng của Lan", ⇄ tắt; update qua | đổi Đích: use case `InvalidDataFailure` |
| Chủ Quỹ sửa/xoá | Lan sửa ghi chú hoặc xoá khoản Minh chuyển | Rules nhận (`creatorOrFundHolder`) | — |
| Không nhận | Lan `accepts=false` hoặc membership `left` | Rules từ chối tạo tới `pf:{mLan}` | — |
| Khôi phục khi Quỹ đã xoá | A bị xoá; Minh khôi phục khoản sau đó | máy Lan `repin` sang mặc định hiện tại | — |
| Lịch sử sửa | Chủ hộ mở Lịch sử sửa | mọi phiên bản ghi "Quỹ riêng của Lan" | — |

</intent-contract>

## Code Map

- **Writer:**
  - `lib/domain/ledger/ledger_writer.dart`: `WriteOp.repin` (26); sealed `LedgerChange` (62) với 6 kiểu, `PrivateZoneChange` (355) là khuôn; `LedgerOperation` (398); `write` (449).
  - `lib/data/firestore/ledger_writer/ledger_write_plan.dart`:
    - `_supported` (269-274, kiểm ở ~253); cost `baseDocumentLookups` (~328), `_lookupsOf` (612-615).
    - `_place` (567-600), `_resolveSide` (617-636; `PrivateFundOf(own)` → InvalidData ~630).
    - `_writeTransaction` ghi side cùng batch (714-734); `_Placement.keepsZoneOf` (993-1004).
    - `_validCompanions` (210-247); giới hạn 20/10 (21-24).
  - `lib/data/firestore/ledger_writer/transfer_side_dto.dart`: enum `TransferSide`, `TransferSideFields.all` (38-45), `fromMap`, `toMap`.
  - `transaction_dto.dart`: khuôn `to_amount`/`to_currency`/`to_fx_to_main` (52-60, 151-156, 195).
- **Đọc:**
  - `lib/data/firestore/sync/ledger_feed.dart`: `_sideFunds`, `privateTransferSides` trong `_read` (399-409), `_forget` (509-512), `_sharedResolver` (540-553), `_publish`. Server-synced ở `apply` (256-262).
  - `lib/domain/ledger/ledger_store.dart`:
    - `LedgerChannel` (19-60), `LedgerSourceState` (109; `serverSyncedChannels` 190), `serverSynced` (351-359);
    - `applyBatches` (285-346), `OptimisticLedgerWriter` (569).
  - `lib/domain/ledger/ledger_rules.dart`: `LedgerSnapshot` (18; `privateZone` 59), `balanceContribution` (184; Đích `toAmount ?? amount` 209-211).
  - `lib/data/memory/memory_ledger_source.dart`: kiểm cách nó giải `pf:` và side; phải xuất `transferSides` như feed.
- **Outbox:** `lib/data/firestore/outbox/outbox_entry.dart` (mã hoá các change, `marksOf` 461-489), `firestore_outbox_server.dart` `readMarks` (48-74), `ledger_outbox.dart` `transactionsOf` (1010-1014), `lib/data/memory/memory_outbox_server.dart`.
- **Memory:** `lib/data/memory/memory_ledger_writer.dart` `_allows` (194-327; `transfer_sides` ~223, create-only ~250), `_existingOps` (350-354).
- **Rules:** `firestore.rules`:
  - `isFundAlias` (525), `validSource` (541), `validDest` (549-555), `validSharedRefs` (561-572), `creatorIfFundAlias` (592-595; dùng ở transactions update ~834);
  - `members` self-fields (302-333), `memberships` (338-342);
  - vùng riêng: `holdsZone`/`canWriteZone` (897/902), `transfer_sides` (1042-1051);
  - chú thích cost (~394-412).
- **Tests Rules:** `test/rules/ledger.test.ts`:
  - role table `create-own-transfer-side` (660-673);
  - "transfers of a private fund with the shared book (Story 6.2)" (1053);
  - "a transfer side is create only" (1506-1515), sẽ đổi thành repin được;
  - AD-4 refs (1835; t9/t10 ~1850 cần seed `accepts_private_transfers: true`);
  - "only the creator updates…" (1883), phải thêm ca chủ Quỹ.
  - Seed `members`: xem `roles.ts`, `seedZones`.
- **Use case:**
  - `lib/domain/transactions/transfer_use_cases.dart`: `TransferDraft` (41-77), `_sideAccount` (114), `_checkDraft` (127-159), `RecordTransfer` (207-258; `AccountRef.owned` 229-230), `UpdateTransfer` (278-353), `_keptOrOwned` (356).
  - `transaction_use_cases.dart`: `canChangeTransaction` (425), `TransactionUseCases` (~435; thêm `repinTransfer`).
  - `transaction_zone.dart`: `isOwnPrivate` (19), `keepsZone` (39-73; `PrivateFundOf` cần draft `null` 57-59).
  - `lib/domain/accounts/private_funds.dart`: `receivingFundOf` (26), `receivingCandidates` (41).
  - `lib/domain/money/fx.dart`: `convertMoney`, `isValidRate`.
  - Tiền chính: `CurrentHousehold.mainCurrency` (`household.dart` ~197).
- **Tác vụ nền:**
  - `lib/domain/sync/background_tasks.dart`: `BackgroundTaskRunner.run` (72-85).
  - Khuôn `lib/domain/transactions/note_suggestion_harvester.dart`.
  - Providers `lib/app/providers.dart`: `ledgerScopeProvider` (~830), `backgroundTaskRunnerProvider` (1029), `noteSuggestionHarvester` (1073).
  - `lib/app/app.dart:92` (`listen`).
- **Thành viên:** `lib/domain/household/household_member.dart` (7-44), `firestore_members_repository.dart` `memberFromData` (255-266), `members_providers.dart` `householdMembersProvider` (24), `lib/presentation/book/book_providers.dart` `memberNamesProvider` (714-728), `test/support/fake_members_repository.dart` (`testMembers` ~21-40).
- **Giao diện:**
  - `record_pickers.dart`: `createAccountChoice` (51), `PickerRow` (137-276), `showAccountPicker` (574-602), `AccountPickerSheet.build` (661-785).
  - `record_form_screen.dart`:
    - state `_accountId`/`_toAccountId` (167/170), `_Values` (144-154);
    - `_initializeEdit` (485-542), `_setToAccount` (678), `_pickToAccount` (775-806);
    - `_reason` (882-922), `_save` (924-1023; `TransferDraft` 973-984);
    - `swapKeepsZone` (1186), ⇄ (1274-1280), ô Đích (1282-1293).
  - `book_labels.dart`: `accountName` (65-69), `spokenSentence` (~160-191). 9 chỗ dựng `BookLabels` (grep `BookLabels(`).
  - `lib/presentation/accounts/private_fund_badge.dart` (`PrivateFundBadge` 29).
  - `transaction_row.dart` (meta 272, title 291, tags 76-88), `book_table.dart` (752), `transaction_detail.dart` (labels 300, `canChange` 317-323, sides 352-359, actions 456-485), `edit_history_section.dart` `_valueOf` (185-222).
  - ARB `lib/l10n/app_{vi,en}.arb` (`bookOthersPrivateFund` ~2574, `privateFundBadge`).
- **Test có sẵn:**
  - `test/presentation/book/transaction_detail_test.dart` (186, 215), `transaction_row_test.dart` (372), `book_table_test.dart` (478), `edit_history_section_test.dart`, `book_labels_test.dart`;
  - `test/presentation/record/{record_pickers_test,record_edit_test,record_transfer_test}.dart`;
  - `test/support/{ledger_seed,book_harness,record_harness}.dart`;
  - `test/contract/ledger_writer_contract.dart` (413-437);
  - `test/data/firestore/ledger_writer/ledger_write_plan_test.dart` (repin ~200, keepsZone 152-177), `test/data/firestore/sync/ledger_feed_test.dart` (231), `test/domain/sync/background_tasks_test.dart`, `test/domain/transactions/note_suggestion_harvester_test.dart`.
- **e2e:** `integration_test/app_test.dart`: `_funds` (2977-3247; Story 6.2 bước 3144-3211), `_addSyncMember` (7541; REST tạo membership và member), `_readFieldsWhere`.

## Tasks & Acceptance

**Execution:**
- **Thành viên:** `household_member.dart`, `firestore_members_repository.dart`, `private_fund_targets.dart` (mới), `fake_members_repository.dart`. Ba trường mới và `privateFundTargets`.
- **Port:** `ledger_writer.dart` (`FundSide`, `TransferSidePin`, `TransferSideChange`), `ledger_rules.dart` (`LedgerSnapshot.transferSides`).
- **Domain ghim:** `private_transfer_pins.dart` (mới): `pinFor`, `PinIncomingPrivateTransfers`, `RepinTransfer`, `repinCandidates`, `PrivateTransferPinner`.
- **Use case:** `transfer_use_cases.dart` (`TransferDraft.to`, Record/Update với `PrivateFundOf`), `transaction_use_cases.dart` (`repinTransfer` trong `TransactionUseCases`).
- **Data:**
  - `transfer_side_dto.dart`, `ledger_write_plan.dart` (`TransferSideChange`, cost 2 cho `_OtherFundSide`);
  - `ledger_feed.dart`, `memory_ledger_source.dart` (`transferSides`, `to_*`);
  - `ledger_store.dart` (overlay);
  - outbox (`outbox_entry.dart` và server liên quan);
  - `memory_ledger_writer.dart`.
- **Wiring:** `lib/app/providers.dart` (`privateTransferPinnerProvider`), `lib/app/app.dart` (listen), `book_providers.dart` (`fundOwnerNamesProvider`). Chạy `dart run build_runner build`.
- **Rules:** `firestore.rules` qua subagent `firebase:firestore-rules-author`. Thêm vào `test/rules/ledger.test.ts`:
  - Tới `pf:` khi `accepts=false` bị từ chối, `accepts=true` thì qua.
  - Chủ Quỹ update, xoá mềm và khôi phục khoản người khác tạo thì qua. Chủ hộ thì bị từ chối.
  - Side: `repin` của chủ vùng qua; đổi `side` hay `created_by` bị từ chối; `fund_id` không tồn tại bị từ chối; `write_op` khác `repin` bị từ chối; key lạ bị từ chối; `to_*` thiếu một trường bị từ chối.
  - Người khác ghi side vào vùng của Lan bị từ chối.
  - Sửa các seed cũ cho đúng luật `accepts` mới.
- **Giao diện:**
  - `record_pickers.dart` (`memberFunds`, `memberFundChoice`/`memberFundOf`), `record_form_screen.dart` (state, ⇄, `_reason`, `_save`, sửa).
  - `book_labels.dart` và 9 chỗ dựng; badge ở `transaction_row.dart`, `book_table.dart`, `transaction_detail.dart`.
  - S12: lý do và nút repin.
- **ARB:** `app_vi.arb`, `app_en.arb`: `bookPrivateFundOf`, `bookPrivateFundOfSpoken`, `recordMemberFundsSection`, `recordMemberFundSubtitle`, `recordMemberFundSpoken`, `recordSwapMemberFund`, `recordToMemberFundLocked`, `transactionDetailPrivateFundReason`, `transactionDetailPinPending`, `transactionDetailRepin`. Rồi `flutter pub get`.
- **Test Dart:**
  - `privateFundTargets`, `memberFromData`.
  - `pinFor` (cùng và khác tiền tệ, bỏ qua). `PinIncomingPrivateTransfers` trên memory backend:
    - ghim vào mặc định;
    - không có mặc định thì bỏ qua;
    - đổi mặc định không động khoản cũ;
    - khoản khôi phục sau khi Quỹ bị xoá được `repin`;
    - không ghim lại khoản đã ghim.
  - `RepinTransfer` và `repinCandidates`. Lấy `PrivateTransferPinner` theo test harvester (chờ `serverSynced`, khoá).
  - `RecordTransfer`/`UpdateTransfer` với `PrivateFundOf` (gồm `m` của mình thì lỗi, đổi Đích thì lỗi).
  - Planner (đường dẫn, `write_op`, cost, Quỹ người khác thì `PermissionDenied`, cost 2 cho `_OtherFundSide`). Feed (`transferSides`, `to_amount` vào Transfer). DTO, overlay, mã hoá outbox, memory `_allows`.
  - Contract test: Chuyển khoản tới Lan rồi ghim trên máy Lan (memory, hai scope) thì Số dư Quỹ của Lan tăng.
  - Widget:
    - bộ chọn có nhóm và hàng đúng, Nguồn và Thu/Chi không có;
    - S11 lưu tới Lan, ⇄ tắt có lý do; sửa thì Đích khoá;
    - dòng Sổ có nhãn tên và badge;
    - S12: Chủ hộ có lý do, không có hành động; người tạo có Sửa/Xoá; chủ Quỹ có repin và đổi được; khoản chưa ghim có `transactionDetailPinPending`;
    - Lịch sử sửa ghi "Quỹ riêng của Lan";
    - `BookLabels` có tên và không có tên.
- **e2e:** `integration_test/app_test.dart`, trong `_funds` trước bước xoá Quỹ riêng:
  - REST thêm Thành viên "Lan" (mở rộng `_addSyncMember` với `accepts_private_transfers: true`, `private_receiving_currency` = Tiền chính, `display_name`).
  - Ghi qua S11 Chuyển khoản từ Tài khoản tiền chung tới hàng `account-picker-member-<m>`.
  - Dòng Sổ hiện "Quỹ riêng của Lan". REST thấy `to_account_id == pf:{m}` ở sổ chung.
  - `takeScreenshot('18f-transfer-to-member-fund')`. Chỉ kiểm bằng `flutter analyze`.

**Acceptance Criteria:**
- Given S11 tab Chuyển khoản, when mở bộ chọn Đích, then có nhóm cuối "Quỹ riêng của Thành viên khác", mỗi Thành viên `active` + `accepts_private_transfers` (khác mình) một hàng "Quỹ riêng của <tên>" kèm khoá và "Ẩn tên Quỹ và Số dư", không có Số dư. Nguồn, Thu/Chi và Mẫu không có nhóm này. Chọn rồi thì ⇄ tắt và đọc lý do.
- Given lưu Chuyển khoản tới "Quỹ riêng của Lan" (kể cả offline), when ghi, then sổ chung có Đích `pf:{m của Lan}`, dòng Sổ "Techcombank → Quỹ riêng của Lan" kèm badge, và Số dư Techcombank giảm.
- Given máy Lan có snapshot máy chủ của các kênh cần, when `PinIncomingPrivateTransfers` chạy dưới khoá một-máy, then nó ghi `transfer_side` vào Quỹ nhận mặc định lúc ghim (khác tiền tệ thì có `to_amount`/`to_fx_to_main`), Lan thấy tên Quỹ thật và Số dư Quỹ tăng. Đổi mặc định sau đó không chuyển khoản cũ. Chỉ Lan đổi Quỹ được, bằng `repin` (Rules từ chối người khác).
- Given S12 của Chuyển khoản chạm Quỹ riêng của Lan, when người khác xem, then người tạo có Sửa/Xoá (Đích khoá); Chủ hộ và người khác chỉ xem, có dòng lý do có tên Lan; Lan có đủ hành động, kể cả đổi Quỹ. Lịch sử sửa ghi "Quỹ riêng của Lan" ở mọi phiên bản.
- Given Lan `accepts_private_transfers = false` hoặc membership không `active`, when ai đó ghi Chuyển khoản tới `pf:{m}`, then Rules từ chối và Lan không có trong bộ chọn.

## Spec Change Log

## Review Triage Log

### 2026-12-05 — Review pass
- verdicts: 44 findings — high 0, medium 3, low 37, false 4, maybe-false 0
- Các nhóm được vá (tự vá; subagent triển khai không được gọi lại vì chạy nền, không chờ đồng bộ được):
  - **P1:** mỗi pin một lần `write`. Pin bị từ chối không giữ các pin khác lại, và lần chạy sau thử lại.
  - **P2:** Người xem bị bỏ khỏi `privateFundTargets`. `privateTransferPinnerProvider` là `null` khi không có `manageOwnPrivateFunds`.
  - **P3:** nháp có Đích là Quỹ riêng của người khác được giữ khi danh sách Thành viên chưa tải xong.
  - **P4:** Rules chỉ nhận `to_*` trên side `dest`.
  - **P5:** dòng lý do ở S12 ẩn khi tên Thành viên chưa tải xong.
  - **P6:** câu en của `transactionDetailPrivateFundReason` và doc của `pinFor`.
  - **P7:** `pinFor` từ chối số tiền quy đổi làm tròn về 0.
  - **P8:** `account_form_screen` truyền `fundOwnerNames`.
  - **P9:** test wiring của `privateTransferPinnerProvider`.
  - **P10:** test repin phía Nguồn, test planner cho pin khác tiền tệ, test nhánh `_again` của pinner, và test Lan sửa/xoá qua use case.
- findings:
  - **Blind:**
    - `[low]` `[reject]` `to_amount` cũ sau khi người tạo sửa số tiền hoặc tiền tệ. Không tới được: mọi Tài khoản tiền dùng Tiền chính (form khoá tiền tệ), nên không có pin khác tiền tệ cho tới Story 7.8.
    - `[low]` `[reject]` Khoản không ghim được thì kẹt mãi. Không tới được vì cùng lý do: `private_receiving_currency` luôn được publish cùng `accepts`, và tiền tệ chỉ có Tiền chính.
    - `[low]` `[patch]` (P1) `_written` ghi sau khi ghi cục bộ; một batch gộp nhiều pin bị từ chối cả cụm. Đã đổi sang mỗi pin một lần ghi, có test `writes each pin on its own`. Pin trùng từ máy thứ hai được `_afterRefusal` coi là `taken`, vì document đã có.
    - `[medium]` `[patch]` (P2) Người xem, hoặc Thành viên bị khoá ghi, vẫn hiện làm Đích; máy họ ghim bị Rules từ chối mỗi phiên. Đã lọc vai trò trong `privateFundTargets` và chặn pinner bằng `manageOwnPrivateFunds`, có test.
    - `[low]` `[patch]` (P3) Khôi phục nháp làm mất Đích Quỹ riêng khi Thành viên chưa tải xong. Đã vá, có 2 test ở nhóm `draft`.
    - `[low]` `[patch]` (P4) Rules `transfer_sides` không gắn với Giao dịch hay trạng thái Quỹ. Phần `to_*` trên `source` đã vá, có test. Phần còn lại bị bác: chỉ client tự chế làm được, và chỉ trong vùng của chính họ.
    - `[low]` `[reject]` Memory server không kiểm danh sách key, Quỹ tồn tại và bộ ba `to_*`. Đây là test double; Rules thật có test trên Emulator. Thêm kiểm là thêm độ phức tạp.
    - `[low]` `[patch]` (P5) Dòng lý do ở S12 hiện "Thành viên cũ" khi tên đang tải. Đã vá (ẩn tới khi tải xong). Phần "Người ghi bị khoá vẫn thấy lý do Quỹ riêng" bị bác: hiếm, và câu vẫn đúng với Người xem.
    - `[low]` `[reject]` Khoản đến chưa ghim hiện "Quỹ riêng của Lan" (ngôi thứ ba) kèm badge trên máy Lan. Chỉ kéo dài vài giây trước khi ghim; sửa cần nhãn mới.
    - `[low]` `[reject]` Thiếu automation test cho ghim, repin, chủ Quỹ sửa, và vài ca Rules. Batch mode: bước QA của epic sinh e2e. Lõi Rules đã có test.
    - `[low]` `[reject]` `fundOwnerNamesProvider` mở thêm một listener. SDK dùng chung watch cho cùng query. Map cần mọi trạng thái, nên không lấy được từ `householdMembersProvider` (chỉ active).
    - `[low]` `[reject]` Lịch sử sửa không có số tiền nhận. Không tới được (khác tiền tệ).
    - `[low]` `[reject]` Nút repin không chặn bấm đôi, không báo thành công, và `selectedId` thừa. Bấm đôi chỉ cho hai repin hợp lệ nối nhau. Overlay cập nhật ngay nên người dùng thấy kết quả.
    - `[low]` `[patch]` (P6) Câu chữ. Câu en "its creator" mơ hồ, và doc `pinFor` sai về `createdAt`: đã sửa. Phần viết hoa "Số dư"/"số dư" là false: cả hai lấy nguyên văn từ UX.
  - **Edge:**
    - `[low]` `[patch]` (P7) Quy đổi làm tròn về 0 làm planner từ chối. Đã vá trong `pinFor`, có test.
    - `[low]` `[patch]` (P1) Một pin lỗi chặn cả lần ghi. Đã vá.
    - `[low]` `[reject]` `to_amount` cũ sau khi sửa. Trùng dòng Blind; không tới được.
    - `[low]` `[reject]` Chuyển khoản của chính mình tới trước side, rồi ghim trùng. Lần ghi bị từ chối được `_afterRefusal` coi là `taken` vì document đã có; overlay tự dọn khi đồng bộ.
    - `[medium]` `[patch]` (P2) Pinner của Thành viên bị khoá ghi hoặc không còn là Chủ hộ/Người ghi. Đã vá.
    - `[low]` `[reject]` Chủ Quỹ không sửa được khoản đã ghim khác tiền tệ. Không tới được.
    - `[low]` `[patch]` (P3) Nháp khôi phục trước khi Thành viên tải xong. Đã vá.
    - `[low]` `[reject]` Thành viên đã chọn thôi nhận rồi mới lưu: Rules từ chối và lần ghi vào danh sách "Không đồng bộ được". Đây là đường từ chối đã thiết kế; hiếm.
    - `[low]` `[reject]` Người tạo sửa khoản có Đích `PrivateFundOf(của mình)` chưa giải. Chỉ thoáng qua giữa hai listener.
    - `[low]` `[reject]` Dòng "đang chờ xếp" hiện mãi khi không có Quỹ nhận mặc định. Câu vẫn đúng; hiếm, vì không có mặc định thì `accepts = false`.
    - `[low]` `[patch]` (P5) Tên đang tải hiện "Thành viên cũ". Đã vá.
    - `[low]` `[patch]` (P4) Rules nhận `to_*` trên side `source`. Đã vá, có test.
    - `[false]` `[reject]` (claim) Quỹ không ở Tiền chính thì không bao giờ được ghim. Đây là thiết kế của spec (Design Notes), và không tới được cho tới 7.8.
    - `[low]` `[patch]` (P8, claim) `account_form_screen` không truyền `fundOwnerNames`. Đã vá, và giữ provider ở trạng thái đã tải.
  - **Verification gap:**
    - `[medium]` `[patch]` (P9) Wiring của pinner chưa có test. Đã thêm test ở `ledger_providers_test`: ghim thật với membership của scope; đổi Hộ thì có instance mới; Người xem và đăng xuất thì `null`.
    - `[low]` `[patch]` (P10) Repin phía Nguồn chưa có test. Đã thêm (overlay đổi `from` ngay, Số dư hai Quỹ đúng).
    - `[low]` `[patch]` (P10) Pin khác tiền tệ qua planner chưa có test. Đã thêm ca dương.
    - `[low]` `[patch]` (P10) Nhánh `_again` chưa được tách test. Đã thêm test fakeAsync với writer giữ.
    - `[low]` `[patch]` (P3) Nháp có Đích Quỹ riêng chưa có test. Đã thêm.
    - `[low]` `[reject]` Snackbar lỗi repin chưa có test. Cần một race hẹp mới tới được; đường thành công đã có test.
    - `[low]` `[patch]` (P1) Hai máy cùng ghim thì sinh batch bị từ chối. Đã vá cùng P1.
    - `[low]` `[patch]` (P3) Nháp khôi phục khi Thành viên chưa tải. Trùng; đã vá.
  - **Intent:**
    - `[false]` `[reject]` Thời điểm ghim ("tại lúc lưu"). Máy Lan không thể biết mặc định lúc Minh lưu, nên ghim lúc đồng bộ là cách đọc duy nhất làm được; AC cũng ghi "Quỹ thật được xác định khi đồng bộ".
    - `[low]` `[patch]` (P10) Lan sửa/xoá khoản của Minh chưa chạy qua đường client. Đã thêm test use case trên memory backend.
    - `[false]` `[reject]` C2 (`accepts` thay cho "có Quỹ riêng"). Client và Rules nhất quán; 6.1 publish cờ này theo Quỹ nhận mặc định.
    - `[false]` `[reject]` S11 chặn tạo khoản khác tiền tệ. Chủ ý đến Epic 7; nhánh khác tiền tệ của ghim chỉ là dự phòng.
    - `[low]` `[reject]` Chưa kiểm Lịch sử sửa lưu alias ở mọi phiên bản. Planner đã đặt alias cho `before`/`after` từ 6.2 (AD-4), có test planner.
    - `[low]` `[reject]` Nhãn khi thiếu tên không đồng nhất ("Thành viên khác" và "Thành viên cũ"). Chỉ thẩm mỹ; Thành viên xoá tài khoản có `display_name` "Thành viên cũ" (6.6).
    - `[low]` `[reject]` Chưa kiểm ⇄ tắt vẫn nhận tiêu điểm. Cùng khuôn `RecordSwapButton` của 6.2.
    - `[low]` `[reject]` Automation test chỉ phía người gửi, và contract test một scope. Ca hai máy có ở `private_transfer_pins_test` (memory, hai scope, Số dư); e2e của epic do bước QA làm.

### 2026-12-05 — Review pass (follow-up)
- verdicts: 44 findings — high 0, medium 1, low 33, false 10, maybe-false 0
- Vá (tự vá; subagent triển khai của step-03 thuộc phiên trước, không gọi lại được):
  - **P11:** nút "Đổi Quỹ riêng" ở S12 không còn cần `canChange`, chỉ cần quyền ghi. Chủ Quỹ đổi được khoản đi từ Quỹ riêng của người khác vào Quỹ của mình.
  - **P12:** test overlay của side nhường cho side đồng bộ có cùng `write_id` nhưng Quỹ khác.
  - **P13:** test dòng lý do ở S12 cho Thành viên đã rời Hộ.
  - **P14:** harness Emulator của contract writer seed `members/` của Thành viên kia có `accepts_private_transfers`.
- findings:
  - **Blind:**
    - `[low]` `[reject]` `to_amount` cũ sau khi sửa — carried: không tới được trước Story 7.8 (mọi Tài khoản tiền dùng Tiền chính).
    - `[low]` `[reject]` Khoản không ghim được thì kẹt mãi, S12 hứa ghim — carried: không tới được (receiving currency luôn được publish cùng `accepts`, chỉ có Tiền chính).
    - `[low]` `[reject]` Client và Rules khác nhau về người nhận (Người ghi bị khoá vẫn được chọn, Rules nhận Người xem) — khoản tới người bị khoá được ghim ngay khi mở khoá; Người xem không bật được `accepts` (cần `manageOwnPrivateFunds`). Sửa phải thêm kiểm vai trò vào Rules và trường `write_locked` vào `HouseholdMember`.
    - `[false]` `[reject]` Rules cho chủ Quỹ sửa số tiền và Nguồn chung — đúng ý định: PRD FR-13 cho chủ Quỹ "ghi, sửa, xoá mọi Giao dịch có Quỹ riêng của mình", spec ghi `creatorOrFundHolder` chỉ giữ alias cùng phía.
    - `[low]` `[reject]` Chủ Quỹ không sửa được khoản khác tiền tệ đã ghim — carried: không tới được.
    - `[low]` `[reject]` Form và `pinFor` khác luật tiền tệ, `currency == null` cho mọi tiền tệ — carried: không tới được trước 7.8.
    - `[low]` `[reject]` Lưu không kiểm lại Thành viên đã chọn — carried (Rules từ chối, vào "Không đồng bộ được"). Phần "`_scope` null thì không loại chính mình" là false: form chỉ dựng khi `_scope` có giá trị (`record_form_screen.dart` build, nhánh `_scope == null` hiện vòng xoay).
    - `[low]` `[reject]` Writer nhận pin Rules không xét (Quỹ lưu trữ, tiền tệ, Giao dịch tồn tại) — carried (P4): chỉ client tự chế, trong vùng của chính họ.
    - `[low]` `[reject]` Lịch sử sửa không có số tiền nhận (carried, không tới được); S12 Nguồn/Đích dùng `accountName` thay `spokenAccountName` — thật nhưng nhỏ: ô vẫn đọc "Quỹ riêng của Lan"; sửa cần thêm tham số đọc riêng cho `_DetailField`.
    - `[low]` `[reject]` Thành viên không tên hiện hai kiểu — carried: chỉ thẩm mỹ.
    - `[low]` `[reject]` Dòng lý do S12 sai cho Người xem/người bị khoá — carried (P5).
    - `[low]` `[reject]` `fundOwnerNamesProvider` mở thêm listener — carried.
    - `[low]` `[reject]` Pinner: `_written` không thử lại khi máy chủ từ chối, lần chạy `failed` không tự hẹn lại, quét mọi Giao dịch — hiếm (từ chối chỉ khi bị khoá hay Quỹ bị xoá giữa chừng; phiên sau thử lại), lần chạy kế đến với thay đổi sổ kế tiếp; quét trong bộ nhớ, cỡ sổ gia đình.
    - `[low]` `[reject]` Automation chỉ phía người gửi — carried: batch mode, bước QA của epic.
    - `[false]` `[reject]` Điều kiện ⇄ thừa — không thừa: vế `toMemberFund != null` tránh gọi `_keepsZone` với Nguồn `null` khi Đích là Quỹ của người khác; tooltip vẫn xét `toMemberFund` trước.
    - `[false]` `[reject]` Viết hoa "Số dư"/"số dư" — carried: cả hai lấy nguyên văn từ UX.
  - **Edge:**
    - `[low]` `[reject]` Khoản không ghim được vì tiền tệ — carried.
    - `[low]` `[reject]` Thành viên thôi nhận khi đang có nháp — carried.
    - `[low]` `[reject]` `private_receiving_currency` null — trùng Blind; không tới được.
    - `[low]` `[reject]` Rời rồi vào lại Hộ: `pf:` cũ hiện "Thành viên khác" — hiếm; sửa cần thêm listener `memberships`.
    - `[low]` `[reject]` Người xem/bị khoá thấy "đang chờ xếp" mãi — carried (P5).
    - `[low]` `[reject]` Lý do S12 sai cho Người xem — carried.
    - `[low]` `[reject]` `_written` sau từ chối của máy chủ — trùng Blind; hiếm.
    - `[false]` `[reject]` Quỹ đã ghim bị xoá hẳn khỏi snapshot — Tài khoản tiền chỉ xoá mềm (`AccountChange.delete` đặt `deletedAt`); xoá hẳn chỉ khi xoá cả vùng (6.6) hay cả Hộ, lúc đó `transfer_sides` mất theo.
    - `[low]` `[reject]` Bộ chọn Đích mất nút "Tạo Tài khoản tiền" khi có nhóm Quỹ của người khác — có chủ ý: đã có Đích hợp lệ nên câu "Cần thêm Tài khoản tiền khác" sẽ sai; vẫn tạo được ở màn Tài khoản tiền.
    - `[low]` `[reject]` Picker và ô Đích khác nhau khi không có tên — carried.
    - `[low]` `[reject]` Chủ Quỹ không sửa được khoản khác tiền tệ — carried.
    - `[low]` `[patch]` (P11) Khoản từ Quỹ riêng của A vào Quỹ của Lan: trên máy Lan `canChangeTransaction` sai vì phía `PrivateFundOf(A)`, nên S12 ẩn cả "Đổi Quỹ riêng". Đã đổi điều kiện nút repin sang `canRecord` (spec không gắn repin với `canChange`), có test S12 mới. Sửa/Xoá cho Lan ở ca này vẫn tắt: `canChangeTransaction` giữ nguyên theo spec, và Nguồn là alias người khác nên không dựng được `TransferDraft`; hiếm, sửa cần thêm nhánh.
    - `[false]` `[reject]` Quỹ khác Tiền chính không bao giờ nhận — carried: thiết kế (Design Notes).
  - **Verification gap:**
    - `[low]` `[reject]` Listener của pinner ở `app.dart` không có test chạy app thật — carried: trùng dòng "Thiếu automation test cho ghim"; batch mode, bước QA của epic.
    - `[low]` `[patch]` (P12) Test overlay side không chứng minh overlay được bỏ. Đã thêm test `ledger_store_test` "once the synced side has the write_id of the pin, the synced fund shows": side đồng bộ `G` với `w1` thắng pin `F` ghi tại máy.
    - `[low]` `[patch]` (P13) Dòng lý do S12 cho Thành viên đã rời chưa có test. Đã thêm test với `pf:m-gone`, mong `transactionDetailPrivateFundReason(bookFormerMember)`.
    - `[medium]` `[patch]` (P14) Contract writer trên Emulator sẽ fail ở ca "a transfer into another member's fund uses their alias": `takesPrivateTransfers` đọc `members/{uid}` mà harness không seed. Đã seed `members/other-<m>` (`editor`, `active`, `accepts_private_transfers: true`) trong `_EmulatorHarness._seed()`; kiểm bằng `flutter analyze` (batch mode).
  - **Intent:**
    - `[low]` `[reject]` Ghim mỗi pin một lần `write` thay vì một lần cho tất cả — chủ ý từ P1 của lượt trước: một pin bị từ chối không giữ các pin khác.
    - `[false]` `[reject]` S11 chặn khác tiền tệ — carried.
    - `[low]` `[reject]` UI bỏ Người xem, Rules nhận — trùng Blind; không tới được.
    - `[false]` `[reject]` Pinner chặn bằng `manageOwnPrivateFunds` — vá P2 của lượt trước, không phải lỗi: Rules từ chối ghi vùng của họ.
    - `[false]` `[reject]` `RepinTransfer` nhận cả phía Nguồn — spec ghi "đúng một phía là Quỹ riêng của mình", gồm cả Nguồn.
    - `[false]` `[reject]` Badge chỉ cho phía `PrivateFundOf` — đúng chữ của spec.
    - `[low]` `[patch]` (P11) Nút repin cần `canChange`, spec không yêu cầu — cùng gốc với Edge P11; đã vá.
    - `[false]` `[reject]` Khác biệt nhỏ (chữ ký `RepinTransfer`, `isCurrency`, `null` coi như vắng, nháp giữ Đích) — tinh chỉnh, không làm sai dòng nào của bảng I/O.
    - `[low]` `[reject]` Memory backend không mô phỏng `creatorOrFundHolder` — carried.
    - `[low]` `[reject]` Automation chỉ phía người gửi — carried.
    - `[low]` `[patch]` (P13) `fundOwnerNames` cho Thành viên cũ chưa có test — cùng gốc Verification P13; đã vá.

## Design Notes

- **Chủ Quỹ sửa được khoản người khác chuyển vào:** PRD FR-13 ("Chủ Quỹ ghi, sửa, xoá mọi Giao dịch có Quỹ riêng của mình") và UX-DR335 thắng câu "chỉ người tạo" của spine AD-3 (thứ tự ưu tiên ở AGENTS.md). Vì vậy Rules mở thêm cho người giữ alias, còn `canChangeTransaction` không đổi: trên máy Lan, phía của Lan đã giải thành `Owned`.
- **Vì sao snapshot mang `transferSides`:** `repin` phải giữ `created_by`/`created_at` của side (bất biến theo AD-12), và ghim cần biết khoản nào chưa có side. Snapshot chỉ chứa side của chính người đăng nhập, nên không lộ gì.
- **Khác tiền tệ:** Story 7.8 mới có tỷ giá Tiền tệ phụ. Hiện mọi Tài khoản tiền dùng Tiền chính (form khoá tiền tệ), nên nhánh khác tiền tệ chỉ là dự phòng. Nhánh này chỉ quy đổi khi Quỹ ở Tiền chính, qua `convertMoney`, và bỏ qua các trường hợp còn lại (khoản vẫn chưa ghim, không ghi sai số).
- **Khôi phục sau khi Quỹ bị xoá:** chỉ `repin` khi `editedAt` của Chuyển khoản muộn hơn `deletedAt` của Quỹ. Khoản cũ của Quỹ đã xoá vẫn ẩn theo Quỹ, giống mọi Tài khoản tiền đã xoá.

## Verification

**Commands:**
- `dart run build_runner build` -- expected: không lỗi
- `flutter pub get` -- expected: sinh lại `lib/l10n/gen/`
- `dart format --output=none --set-exit-if-changed <các file .dart đã đổi>` -- expected: không đổi file
- `flutter analyze` -- expected: No issues found
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test test/domain/household test/domain/transactions test/domain/ledger test/domain/sync test/data test/contract test/presentation/record test/presentation/book test/presentation/trash test/presentation/household test/l10n test/app` cộng mọi file test khác đã đổi -- expected: qua
- trong `test/rules/`: `npx tsc --noEmit` rồi `node --test --test-concurrency=1 ledger.test.ts` (và `firestore.test.ts` nếu đổi) với Emulator đang chạy -- expected: qua
- `flutter test --update-goldens <file test có golden đã đổi>` -- chỉ golden Windows, chỉ khi golden đổi
- `flutter test` (full), `npm --prefix functions test`, `npm --prefix test/rules test` -- deferred: script batch chạy ngay sau phiên
- `flutter test integration_test --flavor dev` (Android) -- deferred to epic QA (batch mode: chỉ kiểm bằng `flutter analyze`)

## Auto Run Result

Status: done

**Tóm tắt:**
- **S11:** Đích của Chuyển khoản mới có nhóm cuối "Quỹ riêng của Thành viên khác", mỗi Chủ hộ hoặc Người ghi đang `active` và nhận chuyển khoản một hàng. Hàng có khoá, dòng "Ẩn tên Quỹ và Số dư", không có Số dư. Khi đã chọn:
  - ⇄ tắt, có lý do;
  - lưu offline được, và nháp giữ lựa chọn;
  - khi sửa, Đích khoá.
- **Ghi:** `TransferDraft.to` là `AccountRef`, nên `RecordTransfer` ghi được `pf:{m}` của người khác.
- **Ghim và đổi Quỹ:**
  - Máy chủ Quỹ chạy `PinIncomingPrivateTransfers` (tác vụ nền `PrivateTransferPinner`, sau snapshot máy chủ, dưới khoá một-máy). Nó ghi `transfer_side` vào Quỹ nhận mặc định, mỗi pin một lần ghi, có `to_amount`/`to_fx_to_main` khi khác tiền tệ (chỉ Quỹ ở Tiền chính).
  - Khoản được khôi phục sau khi Quỹ bị xoá thì được `repin`.
  - Chủ Quỹ đổi Quỹ bằng "Đổi Quỹ riêng" ở S12 (`RepinTransfer`).
- **Nhãn:** "Quỹ riêng của <tên>" kèm badge ở Sổ, bảng, S12 và Lịch sử sửa. S12 có dòng lý do cho người không sửa được, và dòng "đang chờ xếp" cho khoản chưa ghim.
- **Rules:**
  - `validDest` cần membership `active` và `accepts_private_transfers`.
  - `creatorOrFundHolder` cho chủ Quỹ sửa, xoá và khôi phục (PRD FR-13).
  - `transfer_sides` có `repin`, giới hạn key, kiểm Quỹ tồn tại, và nhận `to_*` chỉ trên phía Đích.

**File đã đổi:**
- `firestore.rules`: `takesPrivateTransfers`, `creatorOrFundHolder`, Rules `transfer_sides` (create/repin), chú thích cost.
- **Domain:**
  - `lib/domain/household/{household_member,private_fund_targets}.dart`: trường Quỹ riêng của Thành viên, danh sách Đích.
  - `lib/domain/ledger/{ledger_writer,ledger_rules,ledger_store}.dart`: `FundSide`, `TransferSidePin`, `TransferSideChange`, `LedgerSnapshot.transferSides`, overlay.
  - `lib/domain/transactions/private_transfer_pins.dart` (mới): `pinFor`, ghim, repin, pinner.
  - `lib/domain/transactions/{transfer_use_cases,transaction_use_cases}.dart`: `TransferDraft.to`, `repinTransfer`.
- **Data:**
  - `lib/data/firestore/ledger_writer/{ledger_write_plan,transfer_side_dto}.dart`: ghi side, cost.
  - `lib/data/firestore/sync/ledger_feed.dart`: xuất side, số tiền nhận.
  - `lib/data/firestore/outbox/outbox_entry.dart`: dấu xác nhận.
  - `lib/data/firestore/firestore_members_repository.dart`: đọc trường Thành viên.
  - `lib/data/memory/memory_ledger_writer.dart`: repin.
- **App:** `lib/app/{providers,app}.dart`: `privateTransferPinnerProvider` (chỉ khi có `manageOwnPrivateFunds`), `TransactionUseCases` với membership.
- **Giao diện:**
  - `lib/presentation/record/{record_form_screen,record_pickers,record_fields}.dart`: nhóm Đích, khoá, ⇄, nháp.
  - `lib/presentation/book/{book_labels,book_providers,transaction_detail,transaction_row,book_table,book_summary,book_filter_bar}.dart`: nhãn, badge, S12.
  - `reports_screen`, `sync_review_screen`, `trash_screen`, `account_form_screen`: `fundOwnerNames`.
- `lib/l10n/app_{vi,en}.arb`: 10 chuỗi mới.
- **Test:**
  - Domain: `private_transfer_pins_test` và `private_fund_targets_test` (mới), store, use case.
  - Data: planner, DTO, feed, outbox, members repository, contract.
  - App: `ledger_providers_test` (pinner).
  - Presentation: pickers, S11 tạo/sửa/nháp, row, table, S12, Lịch sử sửa, labels.
  - Rules: `ledger.test.ts`.
  - Golden Windows: `record_to_picker.png`.
- `integration_test/app_test.dart`: bước `18f-transfer-to-member-fund` trong `_funds` (chỉ kiểm bằng `flutter analyze`).

**Review:** 44 phát hiện: 0 high, 3 medium, 37 low, 4 false.
- **Đã vá:** 10 nhóm.
  - 2 nhóm medium:
    - P2: Người xem hoặc người bị khoá ghi không là Đích, và không chạy pinner.
    - P9: test wiring pinner.
  - 8 nhóm low: P1 mỗi pin một lần ghi; P3 nháp; P4 Rules `to_*`; P5 dòng lý do; P6 câu chữ; P7 làm tròn về 0; P8 nhãn ở form Tài khoản tiền; P10 test.
- **Hoãn:** 0.
- **Bác bỏ:** 18 low và 4 false, lý do từng dòng ở triage log. Phần lớn là các nhánh khác tiền tệ không tới được trước Story 7.8, và khoản đến chưa ghim chỉ hiện thoáng qua.

**Đề xuất review tiếp:** `true` (lượt đầu, đã vá 2 nhóm medium; vá theo mức: 0 high, 2 medium, 8 low). Rủi ro cụ thể chưa kiểm chứng:
- Ghim trên Firestore thật với hai máy của cùng chủ Quỹ. Lần ghi trùng dựa vào `_afterRefusal` để coi là `taken`; mới chỉ chứng minh bằng đọc code và memory backend.
- `creatorOrFundHolder` mới chạy trên Emulator; chưa chạy với Rules đã deploy.
- Bước e2e `18f` chưa chạy.

**Kiểm chứng (sau vá):**
- `flutter pub get`, `dart run build_runner build`: ok.
- `dart format --set-exit-if-changed` trên các file `.dart` đã đổi: 0 file đổi.
- `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test test/domain/household test/domain/transactions test/domain/ledger test/domain/sync test/contract test/app test/l10n`: 623 qua.
- `flutter test test/data test/presentation/record test/presentation/book test/presentation/trash test/presentation/household`: 1172 qua.
- `flutter test test/presentation/reports test/presentation/sync test/presentation/home test/presentation/accounts test/presentation/templates`: 364 qua.
- Trong `test/rules/`: `npx tsc --noEmit` ok; `node --test --test-concurrency=1 ledger.test.ts`: 155/155 qua (Emulator đang chạy).
- Matrix audit: mọi dòng của bảng I/O có test đã chạy và qua (`private_transfer_pins_test`, `private_fund_targets_test`, `record_transfer_test`, `record_edit_test`, `transaction_detail_test`, `transaction_row_test`, `edit_history_section_test`, `ledger.test.ts`).
- Golden: chỉ cập nhật Windows `record_to_picker.png`.
- Deferred: full `flutter test`, `npm --prefix functions test`, `npm --prefix test/rules test` (script batch chạy sau phiên); `flutter test integration_test --flavor dev` (deferred to epic QA).

**Rủi ro còn lại:**
- Subagent `firebase:firestore-rules-author` không khởi chạy được (không có tool); Rules do subagent triển khai viết theo spec và có `ledger.test.ts` phủ.
- Golden Linux `record_to_picker.png` cần sinh lại ở bước QA của epic.
- Nhánh khác tiền tệ chỉ được test ở mức unit. Story 7.8 cần xem lại `to_amount` khi người tạo sửa số tiền.
- Bước e2e để lại một Chuyển khoản 30.000 từ Quỹ chung; các bước sau tính kỳ vọng từ sổ, nhưng mới chỉ biết chắc khi QA chạy.

### Lượt review tiếp theo (2026-12-05)

**Thay đổi:**
- `lib/presentation/book/transaction_detail.dart`: "Đổi Quỹ riêng" chỉ cần quyền ghi, không cần `canChange`. Chủ Quỹ đổi được khoản đi từ Quỹ riêng của người khác vào Quỹ của mình; Sửa/Xoá ở ca đó vẫn tắt.
- `integration_test/ledger_writer_contract_test.dart`: seed `members/` của Thành viên kia có `accepts_private_transfers: true`, để ca Chuyển khoản tới alias của họ qua Rules mới trên Emulator.
- `test/support/ledger_seed.dart`: `seedTransaction` nhận `pf:` ở cả phía Nguồn.
- Test mới: `transaction_detail_test` (Thành viên đã rời; Quỹ người khác → Quỹ mình có repin, không Sửa/Xoá), `ledger_store_test` (side đồng bộ thắng pin cục bộ cùng `write_id`).

**Review:** 44 phát hiện: 0 high, 1 medium, 33 low, 10 false.
- **Đã vá:** 4 nhóm — 1 medium (P14 seed contract Emulator), 3 low (P11 repin, P12, P13 test).
- **Hoãn:** 0.
- **Bác bỏ:** 28 low và 10 false, lý do từng dòng ở triage log (đa số carried từ lượt trước).

**Đề xuất review tiếp:** `false` (lượt follow-up, không vá high; vá theo mức: 0 high, 1 medium, 3 low).

**Kiểm chứng (sau vá):**
- `dart format --set-exit-if-changed` trên 5 file đã đổi: 0 file đổi.
- `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test test/domain/ledger test/domain/transactions test/contract test/presentation/book test/presentation/record test/data/firestore/sync`: 653 qua.
- Không đổi ARB, codegen hay Rules: không chạy lại `flutter pub get`, `build_runner`, test Rules.
- Deferred: full `flutter test`, `npm --prefix functions test`, `npm --prefix test/rules test` (script batch chạy sau phiên); `integration_test/ledger_writer_contract_test.dart` và `flutter test integration_test --flavor dev` (deferred to epic QA).

**Rủi ro còn lại (thêm):**
- Seed mới của contract Emulator mới chỉ qua `flutter analyze`; bước QA của epic chạy nó.
- Chủ Quỹ không Sửa/Xoá được khoản đi từ Quỹ riêng của người khác vào Quỹ của mình (chỉ đổi Quỹ được), dù Rules cho phép.
