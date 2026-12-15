// The HTTP entry of the `mcp` function with OAuth (Story 14.5): the SDK's
// `mcpAuthRouter` answers the discovery documents (RFC 9728, RFC 8414),
// `/register`, `/authorize`, `/token` and `/revoke`; every other request goes
// to the MCP handler as before. The router is built per origin, because the
// issuer is the host the request came to (the `*.run.app` URL, or
// `localhost` on the Emulator), and kept for the next request.
import type { IncomingMessage, ServerResponse } from 'node:http';

import express, { type Express } from 'express';
import { mcpAuthRouter } from '@modelcontextprotocol/sdk/server/auth/router.js';

import { MCP_SCOPES } from '../commands/mcp_token_store.ts';
import { handleMcpRequest, type McpHandlerDeps, type McpRequest } from './handler.ts';
import { FirestoreOAuthProvider } from './oauth_provider.ts';
import { requestOrigin } from './origin.ts';

/** Origins kept at once; a host the function was never reached at is not expected, so the cache only guards against a flood. */
const MAX_CACHED_ORIGINS = 16;

/** What the host passes besides the MCP handler's own needs. */
export interface HttpDeps extends McpHandlerDeps {
  /** Turns off the SDK's per-address rate limits of the OAuth endpoints; for tests, which make far more calls than a client would. */
  readonly oauthRateLimit?: false;
}

const apps = new Map<string, Express>();

function appFor(origin: string, deps: HttpDeps): Express {
  const cached = apps.get(origin);
  if (cached !== undefined) return cached;
  const app = express();
  // Cloud Run puts the client's address in `X-Forwarded-For`; the SDK's rate limits count by it.
  app.set('trust proxy', 1);
  app.disable('x-powered-by');
  app.use(
    mcpAuthRouter({
      provider: new FirestoreOAuthProvider(deps),
      issuerUrl: new URL(origin),
      scopesSupported: [...MCP_SCOPES],
      resourceName: 'OurMoney',
      ...(deps.oauthRateLimit === false
        ? {
            authorizationOptions: { rateLimit: false as const },
            clientRegistrationOptions: { rateLimit: false as const },
            revocationOptions: { rateLimit: false as const },
            tokenOptions: { rateLimit: false as const },
          }
        : {}),
    }),
  );
  app.use((req, res) => handleMcpRequest(req as McpRequest, res, deps));
  if (apps.size >= MAX_CACHED_ORIGINS) apps.clear();
  apps.set(origin, app);
  return app;
}

/** Answers one HTTP request of the `mcp` function: OAuth endpoints and discovery, or MCP. Resolves when the response is closed. */
export function handleHttpRequest(req: IncomingMessage, res: ServerResponse, deps: HttpDeps): Promise<void> {
  const origin = requestOrigin(req);
  if (origin === undefined) {
    res.writeHead(400, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: 'invalid_request', error_description: 'The host is not valid.' }));
    return Promise.resolve();
  }
  const app = appFor(origin, deps);
  // The Functions host has already read and parsed the body; tell the Express body parsers not to read it again.
  if ((req as { body?: unknown }).body !== undefined) (req as { _body?: boolean })._body = true;
  return new Promise((resolve) => {
    res.once('close', resolve);
    app(req as express.Request, res as express.Response);
  });
}
