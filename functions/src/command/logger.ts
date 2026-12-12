// Structured logs of the Commands (AD-17), filtered by AD-15: an entry can
// only carry the fields below, never the request data, amounts, notes or the
// names of accounts, categories or funds.
import { write } from 'firebase-functions/logger';

/** What happened to one Command call. */
export type CommandEvent =
  | 'command_succeeded'
  | 'command_failed'
  | 'command_rejected'
  | 'audit_log_failed';

/** Every field a Command log entry may carry. */
export interface CommandLogEntry {
  readonly severity: 'INFO' | 'WARNING' | 'ERROR';
  readonly message: CommandEvent;
  /** Name of the Command, for example `recordConsent`. */
  readonly command: string;
  readonly uid?: string;
  /** The `HttpsError` code returned to the caller. */
  readonly failure_code?: string;
  /** Class name of the error thrown inside the Command. */
  readonly error_type?: string;
  /** Stack frames of that error, without its message. */
  readonly stack?: string;
  readonly duration_ms?: number;
  /** Scheduled Commands (`sendDueReminders`): how many sends succeeded and failed in one run. */
  readonly sent_count?: number;
  readonly failed_count?: number;
  /** `expireProposals`: how many proposals one run set to `expired`. */
  readonly expired_count?: number;
  /** `cleanupMcpOAuth`: how many OAuth records one run deleted. */
  readonly deleted_count?: number;
}

/**
 * Sink for Command log entries. Cloud Logging reads the JSON line that
 * `firebase-functions/logger` prints; tests replace `write` to read entries.
 */
export const commandLog = {
  write(entry: CommandLogEntry): void {
    write({ ...entry });
  },
};

/**
 * Returns only the `at ...` frames of [error]'s stack. The stack starts with
 * `${name}: ${message}`, which may hold user data over several lines (even
 * lines starting with `at `), so those header lines are dropped first.
 */
export function stackFrames(error: unknown): string | undefined {
  if (!(error instanceof Error) || error.stack === undefined) return undefined;
  const headerLines = 1 + (error.message.match(/\n/g)?.length ?? 0);
  const frames = error.stack
    .split('\n')
    .slice(headerLines)
    .map((line) => line.trim())
    .filter((line) => line.startsWith('at '));
  return frames.length === 0 ? undefined : frames.join('\n');
}
