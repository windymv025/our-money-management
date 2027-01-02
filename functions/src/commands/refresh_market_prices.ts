// `refreshMarketPrices` (Story 16.3, FR-68, AD-5, AD-31): the scheduled
// function that fetches gold prices and exchange rates from public sources
// and writes the shared snapshot `market_prices/latest`. The app never calls
// those sources itself. The work is in `../market-prices/refresh.ts`.
//
// Runs every hour from 07:00 to 22:00 Vietnam time. It reads no household
// data and writes no `audit_log` row (it is not an action of a user); one
// structured log entry per run says what each source did.
import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';

import { COMMAND_REGION } from '../command/define_command.ts';
import { omitsJob } from '../command/scheduled_jobs.ts';
import { runRefresh } from '../market-prices/refresh.ts';

/** Every hour on the hour from 07:00 to 22:00 (App Engine cron syntax, Vietnam time). */
export const MARKET_PRICES_SCHEDULE = '0 7-22 * * *';

/** The projects where a source whose terms of use are not checked may run (never `prod`). */
const UNVERIFIED_SOURCE_PROJECTS: readonly string[] = ['ourmoney-dev', 'demo-ourmoney'];

/** Whether the project may run sources whose terms of use are not checked: only `dev` and the Emulator, so an unknown project never does. */
export function allowsUnverifiedSources(projectId: string | undefined): boolean {
  return projectId !== undefined && UNVERIFIED_SOURCE_PROJECTS.includes(projectId);
}

/** The scheduled function; export it from `src/index.ts` to deploy it. */
export const refreshMarketPrices = onSchedule(
  {
    schedule: MARKET_PRICES_SCHEDULE,
    omit: omitsJob('refreshMarketPrices', process.env['GCLOUD_PROJECT']),
    timeZone: 'Asia/Ho_Chi_Minh',
    region: COMMAND_REGION,
    retryCount: 0,
    timeoutSeconds: 120,
  },
  async () => {
    const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ?? initializeApp();
    await runRefresh({
      db: getFirestore(app),
      fetchFn: fetch,
      now: new Date(),
      allowUnverified: allowsUnverifiedSources(process.env['GCLOUD_PROJECT']),
    });
  },
);
