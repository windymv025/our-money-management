// Structured logs of the MCP endpoint (Story 14.2, NFR MCP, AD-15/AD-17): an
// entry can only carry the fields below. Never the token, an amount, a note,
// or the name of an account, category, fund or member.
import { write } from 'firebase-functions/logger';

/** Every field an MCP log entry may carry. */
export interface McpLogEntry {
  readonly severity: 'INFO' | 'WARNING' | 'ERROR';
  readonly message: 'mcp_tool_call' | 'mcp_request_refused';
  /** Present once a token was found. */
  readonly token_id?: string;
  readonly tool?: string;
  readonly row_count?: number;
  readonly result: 'ok' | 'error' | 'unauthorized' | 'forbidden' | 'rate_limited';
  readonly duration_ms: number;
}

/** Sink for MCP log entries; tests replace `write` to read them. */
export const mcpLog = {
  write(entry: McpLogEntry): void {
    write({ ...entry });
  },
};
