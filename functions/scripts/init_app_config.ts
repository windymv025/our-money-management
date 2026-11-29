// Command line for `ensureAppConfig` (Story 1.10): sets up
// `config/app.min_write_schema` in one environment and prints what it did
// (`created`, `updated` or `unchanged`).
//
//   npm --prefix functions run init-app-config -- --project demo-ourmoney
//   npm --prefix functions run init-app-config -- --project ourmoney-dev
//   npm --prefix functions run init-app-config -- --project ourmoney-prod --confirm-prod
//
// Only these three projects are accepted. `demo-ourmoney` runs on the
// Firestore Emulator only (FIRESTORE_EMULATOR_HOST must be set); the real
// projects refuse FIRESTORE_EMULATOR_HOST (it would silently write to the
// Emulator) and use Application Default Credentials
// (`gcloud auth application-default login`). `ourmoney-prod` holds the
// family's real data: it also needs `--confirm-prod`, and running it is an
// "Ask Vuong" action.
import { realpathSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

import { ensureAppConfig } from './app_config.ts';

/** The Emulator project. */
export const EMULATOR_PROJECT = 'demo-ourmoney';

/** The production project, which needs [CONFIRM_PROD_FLAG]. */
export const PROD_PROJECT = 'ourmoney-prod';

/** The projects the script runs on. */
export const ALLOWED_PROJECTS = [EMULATOR_PROJECT, 'ourmoney-dev', PROD_PROJECT] as const;

/** Flag that confirms a run on [PROD_PROJECT]. */
export const CONFIRM_PROD_FLAG = '--confirm-prod';

const USAGE = `Usage: init_app_config.ts --project <${ALLOWED_PROJECTS.join('|')}> [${CONFIRM_PROD_FLAG}]`;

/** The checked arguments, or why they are refused. */
export type InitArgs = { ok: true; projectId: string } | { ok: false; error: string };

/**
 * Checks the command line [argv] (without `node` and the script) against the
 * environment [env].
 */
export function parseInitArgs(argv: readonly string[], env: Readonly<Record<string, string | undefined>>): InitArgs {
  let projectId: string | undefined;
  let confirmProd = false;
  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i] ?? '';
    if (arg === CONFIRM_PROD_FLAG) {
      confirmProd = true;
    } else if (arg === '--project') {
      projectId = argv[++i];
    } else if (arg.startsWith('--project=')) {
      projectId = arg.slice('--project='.length);
    } else {
      return { ok: false, error: `Unknown argument "${arg}". ${USAGE}` };
    }
  }
  if (projectId === undefined || projectId === '') {
    return { ok: false, error: `No project. ${USAGE}` };
  }
  if (!(ALLOWED_PROJECTS as readonly string[]).includes(projectId)) {
    return { ok: false, error: `Project "${projectId}" is not allowed. ${USAGE}` };
  }
  const emulatorHost = env.FIRESTORE_EMULATOR_HOST;
  if (projectId === EMULATOR_PROJECT) {
    if (!emulatorHost) {
      return {
        ok: false,
        error: `${EMULATOR_PROJECT} runs on the Firestore Emulator only: set FIRESTORE_EMULATOR_HOST.`,
      };
    }
    return { ok: true, projectId };
  }
  if (emulatorHost) {
    return {
      ok: false,
      error: `FIRESTORE_EMULATOR_HOST is set, so ${projectId} would not be reached. Unset it first.`,
    };
  }
  if (projectId === PROD_PROJECT && !confirmProd) {
    return {
      ok: false,
      error: `${PROD_PROJECT} holds real data: add ${CONFIRM_PROD_FLAG} (an "Ask Vuong" action).`,
    };
  }
  return { ok: true, projectId };
}

/** Runs the command line; returns the exit code. */
export async function main(argv: readonly string[], env: Readonly<Record<string, string | undefined>>): Promise<number> {
  const args = parseInitArgs(argv, env);
  if (!args.ok) {
    console.error(args.error);
    return 2;
  }
  try {
    const app = initializeApp({ projectId: args.projectId }, 'init-app-config');
    const result = await ensureAppConfig(getFirestore(app));
    console.log(`${args.projectId} config/app.min_write_schema: ${result}`);
    return 0;
  } catch (error) {
    console.error(`${args.projectId}: could not set up config/app: ${String(error)}`);
    return 1;
  }
}

function isEntryPoint(): boolean {
  const script = process.argv[1];
  if (script === undefined) return false;
  try {
    return realpathSync(script) === realpathSync(fileURLToPath(import.meta.url));
  } catch {
    return false;
  }
}

if (isEntryPoint()) {
  process.exitCode = await main(process.argv.slice(2), process.env);
}
