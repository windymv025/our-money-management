// The MCP server of one request (Story 14.2, AD-26): created fresh for every
// call, so nothing is kept between requests. The tools it lists follow the
// caller's role, read again for this request: the read tools are open to
// every active member (FR-5 `read_book`); the `propose_*` tools of Story 14.3
// will be added only for a role that may record.
import type { Firestore } from 'firebase-admin/firestore';
import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import type { CallToolResult } from '@modelcontextprotocol/sdk/types.js';
import { z } from 'zod';

import type { McpContext } from './auth.ts';
import { mcpLog } from './log.ts';
import { listAccounts, listCategories, listTransactions, McpToolInputError } from './read_tools.ts';

/** Name and version the server reports to a client. */
const SERVER_INFO = { name: 'ourmoney', version: '1.0.0' } as const;

function ok(payload: unknown): CallToolResult {
  return { content: [{ type: 'text', text: JSON.stringify(payload) }] };
}

function failure(message: string): CallToolResult {
  return { isError: true, content: [{ type: 'text', text: message }] };
}

/**
 * Runs [run] as the tool [tool], logs one entry (token, tool, rows, result,
 * duration) and turns a bad argument into an error result. Any other error
 * is logged and answered without its message, which may hold data.
 */
async function logged(
  ctx: McpContext,
  tool: string,
  run: () => Promise<{ rows: number; payload: unknown }>,
): Promise<CallToolResult> {
  const started = Date.now();
  try {
    const { rows, payload } = await run();
    mcpLog.write({
      severity: 'INFO',
      message: 'mcp_tool_call',
      token_id: ctx.tokenId,
      tool,
      row_count: rows,
      result: 'ok',
      duration_ms: Date.now() - started,
    });
    return ok(payload);
  } catch (error) {
    const input = error instanceof McpToolInputError;
    mcpLog.write({
      severity: input ? 'WARNING' : 'ERROR',
      message: 'mcp_tool_call',
      token_id: ctx.tokenId,
      tool,
      result: 'error',
      duration_ms: Date.now() - started,
    });
    return failure(input ? error.message : 'The tool failed. Try again later.');
  }
}

/** The server for one request of [ctx]. */
export function createMcpServer(db: Firestore, ctx: McpContext): McpServer {
  const server = new McpServer(SERVER_INFO);

  server.registerTool(
    'list_accounts',
    {
      description:
        'Lists the money accounts and funds you can use: the shared ones and your own private funds. ' +
        'Gives IDs, names, types and currencies (hidden ones are flagged hidden), never balances.',
      annotations: { readOnlyHint: true },
    },
    () =>
      logged(ctx, 'list_accounts', async () => {
        const accounts = await listAccounts(db, ctx);
        return { rows: accounts.length, payload: { accounts } };
      }),
  );

  server.registerTool(
    'list_categories',
    {
      description:
        'Lists the categories that are not hidden, two levels (parent_id is null for a top-level one), with IDs.',
      annotations: { readOnlyHint: true },
    },
    () =>
      logged(ctx, 'list_categories', async () => {
        const categories = await listCategories(db, ctx);
        return { rows: categories.length, payload: { categories } };
      }),
  );

  server.registerTool(
    'list_transactions',
    {
      description:
        'Lists transactions of the shared book and your own private zone by date (occurred_on, YYYY-MM-DD), ' +
        'at most 366 days per call and 500 rows per page. Amounts are integers in the currency minor unit. ' +
        'Pass next_cursor back as cursor for the next page.',
      inputSchema: {
        from: z.string().describe('First day, YYYY-MM-DD.'),
        to: z.string().describe('Last day, YYYY-MM-DD, at most 366 days after from.'),
        cursor: z.string().optional().describe('next_cursor of the previous page.'),
        filter: z
          .object({
            kind: z.enum(['income', 'expense', 'transfer']).optional(),
            account_id: z.string().optional(),
            category_id: z.string().optional(),
          })
          .optional(),
      },
      annotations: { readOnlyHint: true },
    },
    (args) =>
      logged(ctx, 'list_transactions', async () => {
        const page = await listTransactions(db, ctx, args);
        return { rows: page.transactions.length, payload: page };
      }),
  );

  return server;
}
