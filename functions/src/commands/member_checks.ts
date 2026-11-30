// Refusals shared by the member Commands (`changeRole`, `transferOwnership`,
// `removeMember`, `leaveHousehold`). Each has a fixed message, so no request
// data, uid or name goes back into an error.
import { HttpsError } from 'firebase-functions/https';

/** The target of a member Command is the caller, or a role it cannot change. */
export function cannotChangeMember(): HttpsError {
  return new HttpsError('failed-precondition', 'This member cannot be changed.');
}

/** The target of a member Command is not an active member. */
export function memberNotFound(): HttpsError {
  return new HttpsError('not-found', 'Member not found.');
}

/**
 * The owner tried to leave: ownership must move first (`transferOwnership`);
 * an owner alone deletes the household instead (Epic 5).
 */
export function ownerCannotLeave(): HttpsError {
  return new HttpsError('failed-precondition', 'The owner cannot leave the household.');
}
