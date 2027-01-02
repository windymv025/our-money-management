// Cloud Scheduler bills every job per month, paused or not, so `dev` has none
// and `prod` only the ones in use (docs/firebase-environments.md).

const PROJECTS_WITHOUT_JOBS: readonly string[] = ['ourmoney-dev'];

/** Jobs nobody uses yet; take a name out to deploy it to `prod` again. */
const UNUSED_JOBS: readonly string[] = ['cleanupMcpOAuth', 'expireProposals', 'sendDueReminders'];

/** Whether a scheduled function is left out of the deploy to this project. */
export function omitsJob(job: string, projectId: string | undefined): boolean {
  if (projectId === undefined) return false;
  if (PROJECTS_WITHOUT_JOBS.includes(projectId)) return true;
  return projectId === 'ourmoney-prod' && UNUSED_JOBS.includes(job);
}
