// Sets or removes the custom claim `admin: true` of one user (Story 18.3,
// AD-34). It is the only way to give the claim: no Command and no screen does.
//
//   node tool/admin/set_admin_claim.ts --project dev --email someone@example.com
//   node tool/admin/set_admin_claim.ts --project dev --email someone@example.com --revoke
//
// Needs Application Default Credentials for the project
// (`gcloud auth application-default login`); `firebase-admin` resolves from
// `functions/node_modules` (`npm ci --prefix functions`).
//
// `--project` is `dev` or `prod` only. Running it on `prod` is an "Ask Vuong"
// action: never run it there without his go-ahead.
//
// The other claims of the user are kept, `--revoke` removes only `admin`, and
// one `audit_log` row `{command: 'setAdminClaim', actor: 'script', ...}` is
// written with IDs only (no email or free text). The user must sign in again,
// or refresh the ID token, for the change to show.
import { createRequire } from 'node:module';
import { pathToFileURL } from 'node:url';

/** The real project ID of each name `--project` accepts (`.firebaserc`). */
export const PROJECT_IDS: Readonly<Record<string, string>> = {
  dev: 'ourmoney-dev',
  prod: 'ourmoney-prod',
};

/** The part of the Admin Auth API the script uses. */
export interface ClaimAuth {
  getUserByEmail(email: string): Promise<{ uid: string; customClaims?: Record<string, unknown> | undefined }>;
  setCustomUserClaims(uid: string, claims: Record<string, unknown> | null): Promise<void>;
}

/** The part of Firestore the script uses: one document write. */
export interface AuditDb {
  collection(name: string): { doc(id: string): { create(data: Record<string, unknown>): Promise<unknown> } };
}

/** Checked arguments of the command line. */
export interface ClaimArgs {
  readonly project: string;
  readonly email: string;
  readonly revoke: boolean;
}

/** Parses `--project`, `--email` and `--revoke`; throws a readable error otherwise. */
export function parseArgs(argv: readonly string[]): ClaimArgs {
  let project: string | undefined;
  let email: string | undefined;
  let revoke = false;
  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i];
    if (arg === '--project') project = argv[++i];
    else if (arg === '--email') email = argv[++i];
    else if (arg === '--revoke') revoke = true;
    else throw new Error(`Unknown argument: ${arg}`);
  }
  if (project === undefined || email === undefined || email.trim() === '') {
    throw new Error('Usage: set_admin_claim.ts --project dev|prod --email <email> [--revoke]');
  }
  return { project, email: email.trim(), revoke };
}

/**
 * The project ID of [project] (`dev` or `prod`), or of an extra entry of
 * [extra] (tests pass the Emulator project). Anything else throws.
 */
export function resolveProjectId(project: string, extra: Readonly<Record<string, string>> = {}): string {
  const ids = { ...PROJECT_IDS, ...extra };
  const id = Object.hasOwn(ids, project) ? ids[project] : undefined;
  if (id === undefined) throw new Error(`Unknown project "${project}": use dev or prod.`);
  return id;
}

/** What [setAdminClaim] needs. */
export interface SetAdminClaimOptions {
  readonly auth: ClaimAuth;
  readonly db: AuditDb;
  readonly args: ClaimArgs;
  /** Extra names allowed for `--project`, for tests. */
  readonly extraProjects?: Readonly<Record<string, string>>;
  /** The value of `server_time`; `FieldValue.serverTimestamp()` in `main`. */
  readonly serverTime: () => unknown;
  /** Makes the ID of the audit row. */
  readonly newId: () => string;
}

/** What [setAdminClaim] did. */
export interface SetAdminClaimResult {
  readonly uid: string;
  readonly projectId: string;
  readonly admin: boolean;
}

/** Sets or removes the `admin` claim of the user with the email, and audits it. */
export async function setAdminClaim(options: SetAdminClaimOptions): Promise<SetAdminClaimResult> {
  const { auth, db, args } = options;
  const projectId = resolveProjectId(args.project, options.extraProjects);
  const user = await auth.getUserByEmail(args.email);
  const claims = { ...(user.customClaims ?? {}) };
  if (args.revoke) delete claims.admin;
  else claims.admin = true;
  await auth.setCustomUserClaims(user.uid, claims);
  await db
    .collection('audit_log')
    .doc(options.newId())
    .create({
      command: 'setAdminClaim',
      actor: 'script',
      action: args.revoke ? 'revoke' : 'grant',
      target_ids: [user.uid],
      result: 'succeeded',
      failure_code: null,
      server_time: options.serverTime(),
    });
  return { uid: user.uid, projectId, admin: !args.revoke };
}

async function main(): Promise<void> {
  const args = parseArgs(process.argv.slice(2));
  const projectId = resolveProjectId(args.project);
  // firebase-admin is installed in functions/, not next to this script.
  const require = createRequire(new URL('../../functions/package.json', import.meta.url));
  const { initializeApp, applicationDefault } = require('firebase-admin/app');
  const { getAuth } = require('firebase-admin/auth');
  const { getFirestore, FieldValue } = require('firebase-admin/firestore');
  const { v7: uuidv7 } = require('uuid');
  const app = initializeApp({ projectId, credential: applicationDefault() });
  const result = await setAdminClaim({
    auth: getAuth(app),
    db: getFirestore(app),
    args,
    serverTime: () => FieldValue.serverTimestamp(),
    newId: () => uuidv7(),
  });
  console.log(`${result.admin ? 'Granted' : 'Revoked'} admin on ${result.projectId} for uid ${result.uid}.`);
}

if (process.argv[1] !== undefined && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch((error: unknown) => {
    console.error(error instanceof Error ? error.message : error);
    process.exitCode = 1;
  });
}
