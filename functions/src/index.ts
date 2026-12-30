// Entry point of the Cloud Functions codebase: exports every Command (AD-5).
// Each Command is written with `defineCommand` (src/command/define_command.ts)
// in its own file under `src/commands/`.
//
// Deployed to `dev` and `prod` by hand (`--only functions`, an "Ask Vuong"
// action); tests run on the Firebase Emulator only
// (docs/firebase-environments.md).
export { adminCreatePromoBatch } from './commands/admin_create_promo_batch.ts';
export { adminGetSession } from './commands/admin_get_session.ts';
export { adminGetStats } from './commands/admin_get_stats.ts';
export { adminGetUser } from './commands/admin_get_user.ts';
export { adminGrantPlan } from './commands/admin_grant_plan.ts';
export { adminListFraudFlags } from './commands/admin_list_fraud_flags.ts';
export { adminListPromoBatches } from './commands/admin_list_promo_batches.ts';
export { adminResolveFraudFlag } from './commands/admin_resolve_fraud_flag.ts';
export { adminRevokeEntitlement } from './commands/admin_revoke_entitlement.ts';
export { adminSearchUsers } from './commands/admin_search_users.ts';
export { adminSetPromoDisabled } from './commands/admin_set_promo_disabled.ts';
export { adminSetRedeemBlocked } from './commands/admin_set_redeem_blocked.ts';
export { adminSetUserDisabled } from './commands/admin_set_user_disabled.ts';
export { aggregateAdminStats } from './commands/aggregate_admin_stats.ts';
export { applyEntitlement } from './commands/apply_entitlement.ts';
export { changeRole } from './commands/change_role.ts';
export { createHousehold } from './commands/create_household.ts';
export { deleteAccount } from './commands/delete_account.ts';
export { deleteHousehold } from './commands/delete_household.ts';
export { expireEntitlements } from './commands/expire_entitlements.ts';
export { expireProposals } from './commands/expire_proposals.ts';
export { leaveHousehold } from './commands/leave_household.ts';
export { approveMcpAuthorization, cleanupMcpOAuth, describeMcpAuthorization } from './commands/mcp_authorization.ts';
export { createMcpToken, listMcpTokens, revokeMcpToken } from './commands/mcp_tokens.ts';
export { mcp } from './commands/mcp.ts';
export { moveAccountToPrivate } from './commands/move_account_to_private.ts';
export { purgeAccount } from './commands/purge_account.ts';
export { purgeNutritionProfile } from './commands/purge_nutrition_profile.ts';
export { recordConsent } from './commands/record_consent.ts';
export { redeemCode } from './commands/redeem_code.ts';
export { redeemInvite } from './commands/redeem_invite.ts';
export { refreshMarketPrices } from './commands/refresh_market_prices.ts';
export { removeMember } from './commands/remove_member.ts';
export { revenueCatWebhook } from './commands/revenuecat_webhook.ts';
export { sendDueReminders } from './commands/send_due_reminders.ts';
export { setAnnouncementTopic } from './commands/set_announcement_topic.ts';
export { transferOwnership } from './commands/transfer_ownership.ts';
