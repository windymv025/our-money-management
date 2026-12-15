// The MCP server of one request (Story 14.2, AD-26): created fresh for every
// call, so nothing is kept between requests. The tools it lists follow the
// caller's role, read again for this request: the read tools are open to
// every active member (FR-5 `read_book`); the `propose_*` tools
// are added only for a role that may record (Story 14.3).
import type { Firestore } from 'firebase-admin/firestore';
import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import type { CallToolResult } from '@modelcontextprotocol/sdk/types.js';
import { z } from 'zod';

import { hasPermission } from '../command/household_access.ts';
import type { McpContext } from './auth.ts';
import { mcpLog } from './log.ts';
import { proposeDelete, proposeEdit, proposeTransaction, UNSUPPORTED_FIELDS } from './propose_tools.ts';
import { proposeMealPlan } from '../nutrition/propose_meal_plan.ts';
import { listFoods, listMealPlan, listMealProfiles, nutritionAiEnabled } from '../nutrition/nutrition_tools.ts';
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
export async function createMcpServer(db: Firestore, ctx: McpContext): Promise<McpServer> {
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

  // The Ăn uống tools only exist while the household turned the module and its AI tools on (AD-36).
  // A failed read leaves them out, so the ledger tools keep working.
  const nutrition = await nutritionAiEnabled(db, ctx).catch(() => {
    mcpLog.write({
      severity: 'WARNING',
      message: 'mcp_tool_call',
      token_id: ctx.tokenId,
      tool: 'nutrition_flags',
      result: 'error',
      duration_ms: 0,
    });
    return false;
  });
  if (nutrition) registerNutritionTools(server, db, ctx);

  if (ctx.canPropose && hasPermission(ctx.access, 'record_transactions')) {
    registerProposeTools(server, db, ctx);
    if (nutrition) registerMealPlanProposal(server, db, ctx);
  }

  return server;
}

/** The read tools of Ăn uống (Story 23.1): open to every role, like the ledger read tools. */
function registerNutritionTools(server: McpServer, db: Firestore, ctx: McpContext): void {
  server.registerTool(
    'list_foods',
    {
      description:
        'Lists the household foods (meals module) that are not deleted: ID, name, short name, unit, grams per unit, ' +
        'kcal, protein, carb and fat per 100 g, group, favorite and how it is bought (cook or ready_made).',
      annotations: { readOnlyHint: true },
    },
    () =>
      logged(ctx, 'list_foods', async () => {
        const foods = await listFoods(db, ctx);
        return { rows: foods.length, payload: { foods } };
      }),
  );

  server.registerTool(
    'list_meal_profiles',
    {
      description:
        'Lists the meal profiles that are not deleted: ID, display name, the typed fields and the computed targets ' +
        '(minimum kcal, TDEE, daily and weekly kcal target, protein, fat and carb grams, expected date, assessment).',
      annotations: { readOnlyHint: true },
    },
    () =>
      logged(ctx, 'list_meal_profiles', async () => {
        const profiles = await listMealProfiles(db, ctx);
        return { rows: profiles.length, payload: { profiles } };
      }),
  );

  server.registerTool(
    'list_meal_plan',
    {
      description:
        'Lists the planned meal items by day (occurred_on, YYYY-MM-DD), at most 31 days and 2000 items per call, ' +
        'with status, unplanned flag and kcal and protein worked out. Leave profile_id out for every profile.',
      inputSchema: {
        profile_id: z.string().optional().describe('ID from list_meal_profiles.'),
        from: z.string().describe('First day, YYYY-MM-DD.'),
        to: z.string().describe('Last day, YYYY-MM-DD, at most 31 days from the first.'),
      },
      annotations: { readOnlyHint: true },
    },
    (args) =>
      logged(ctx, 'list_meal_plan', async () => {
        const plan = await listMealPlan(db, ctx, args);
        return { rows: plan.items.length, payload: plan };
      }),
  );
}

/** Shapes for the inputs a proposal does not support yet, so they are refused, not dropped. */
const unsupportedShape = Object.fromEntries(
  UNSUPPORTED_FIELDS.map((name) => [name, z.unknown().optional().describe('Not supported in this version.')]),
);

const PROPOSAL_NOTE =
  'This only creates a proposal; nothing is written to the book until the member confirms it in the OurMoney app.';

const fieldShapes = {
  amount: z.number().describe('Integer in the currency minor unit, not zero.'),
  account_id: z.string().describe('ID from list_accounts.'),
  to_account_id: z.string().describe('Destination ID from list_accounts (transfer only).'),
  category_id: z.string().describe('ID from list_categories, of the same kind (income or expense).'),
  occurred_on: z.string().describe('Day, YYYY-MM-DD.'),
  time: z.string().describe('Time of day, HH:MM (24 hours).'),
  note: z.string().describe('Note, at most 1000 characters.'),
};

/** The `propose_*` tools: they create proposals and write nothing else (AD-26). */
function registerProposeTools(server: McpServer, db: Firestore, ctx: McpContext): void {
  server.registerTool(
    'propose_transaction',
    {
      description:
        'Proposes a new income, expense or transfer (same currency, no category on a transfer). ' +
        'Transfer fees, installments, recurring rules, splits, photos and balance adjustments are not supported yet. ' +
        PROPOSAL_NOTE,
      inputSchema: {
        kind: z.string().describe('income, expense or transfer.'),
        ...fieldShapes,
        to_account_id: fieldShapes.to_account_id.optional(),
        category_id: fieldShapes.category_id.optional(),
        time: fieldShapes.time.optional(),
        note: fieldShapes.note.optional(),
        ...unsupportedShape,
      },
    },
    (args) => logged(ctx, 'propose_transaction', async () => ({ rows: 1, payload: await proposeTransaction(db, ctx, args) })),
  );

  server.registerTool(
    'propose_edit',
    {
      description:
        'Proposes changes to an existing transaction (target_id from list_transactions). ' +
        'Only the fields in changes are changed. ' +
        PROPOSAL_NOTE,
      inputSchema: {
        target_id: z.string().describe('ID of the transaction.'),
        changes: z.object({
          amount: fieldShapes.amount.optional(),
          account_id: fieldShapes.account_id.optional(),
          to_account_id: fieldShapes.to_account_id.optional(),
          category_id: fieldShapes.category_id.nullable().optional(),
          occurred_on: fieldShapes.occurred_on.optional(),
          time: fieldShapes.time.nullable().optional(),
          note: fieldShapes.note.optional(),
          ...unsupportedShape,
        }),
      },
    },
    ({ target_id: targetId, changes }) =>
      logged(ctx, 'propose_edit', async () => ({ rows: 1, payload: await proposeEdit(db, ctx, targetId, changes) })),
  );

  server.registerTool(
    'propose_delete',
    {
      description: `Proposes deleting a transaction (target_id from list_transactions). ${PROPOSAL_NOTE}`,
      inputSchema: { target_id: z.string().describe('ID of the transaction.') },
    },
    ({ target_id: targetId }) =>
      logged(ctx, 'propose_delete', async () => ({ rows: 1, payload: await proposeDelete(db, ctx, targetId) })),
  );
}

/** `propose_meal_plan` (Story 23.2): only with the Ăn uống flags on and the right to propose. */
function registerMealPlanProposal(server: McpServer, db: Firestore, ctx: McpContext): void {
  server.registerTool(
    'propose_meal_plan',
    {
      description:
        'Proposes a meal plan of 1 to 7 different days (from today to 30 days ahead, Vietnam time, at most 60 items) ' +
        'for one profile. Use IDs from list_meal_profiles and list_foods. mode add keeps the days as they are and adds ' +
        'the items; mode replace replaces the planned items of those days. quantity is in the unit of the food. ' +
        'Answers with the kcal of each day next to the daily target. ' +
        PROPOSAL_NOTE,
      inputSchema: {
        profile_id: z.string().describe('ID from list_meal_profiles.'),
        mode: z.enum(['add', 'replace']).describe('add or replace.'),
        items: z
          .array(
            z.object({
              occurred_on: z.string().describe('Day, YYYY-MM-DD.'),
              meal: z.enum(['breakfast', 'lunch', 'snack', 'dinner']),
              food_id: z.string().describe('ID from list_foods.'),
              quantity: z.number().describe('Above 0, at most 10000, in the unit of the food.'),
              cooking: z.string().optional().describe('How it is cooked, at most 80 characters.'),
              note: z.string().optional().describe('Note, at most 500 characters.'),
            }),
          )
          .describe('The meal items, at most 60.'),
        note: z.string().optional().describe('A note for the member, at most 500 characters.'),
      },
    },
    (args) =>
      logged(ctx, 'propose_meal_plan', async () => ({
        rows: args.items.length,
        payload: await proposeMealPlan(db, ctx, args),
      })),
  );
}
