// The `mcp` HTTP function (Story 14.2, AD-26): the MCP endpoint for external
// AI. It is not a Command: it does not go through `defineCommand` and has no
// App Check (an outside client has no token for it); all its checks are in
// `src/mcp/`, tested on the Firestore Emulator. Since Story 14.5 it also
// serves the OAuth endpoints for claude.ai (`src/mcp/oauth_app.ts`).
import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { onRequest } from 'firebase-functions/https';

import { COMMAND_REGION } from '../command/define_command.ts';
import { handleHttpRequest } from '../mcp/oauth_app.ts';
import { MCP_TOKEN_PEPPER } from './mcp_token_store.ts';

export const mcp = onRequest({ region: COMMAND_REGION, secrets: [MCP_TOKEN_PEPPER], cors: false }, async (req, res) => {
  if (getApps().length === 0) initializeApp();
  await handleHttpRequest(req, res, { db: getFirestore(), pepper: () => MCP_TOKEN_PEPPER.value() });
});
