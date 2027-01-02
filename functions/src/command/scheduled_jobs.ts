// Cloud Scheduler bills every job per month, paused or not, so `dev` has none
// (docs/firebase-environments.md).

const PROJECTS_WITHOUT_JOBS: readonly string[] = ['ourmoney-dev'];

/** Whether a scheduled function is left out of the deploy to this project. */
export function omitsJob(projectId: string | undefined): boolean {
  return projectId !== undefined && PROJECTS_WITHOUT_JOBS.includes(projectId);
}
