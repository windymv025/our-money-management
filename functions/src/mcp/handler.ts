// The HTTP handler of the `mcp` endpoint (Story 14.2, AD-26): MCP Streamable
// HTTP without sessions, JSON answers. Every request is authenticated, its
// standing is checked again, its rate is counted, and only then does a fresh
// `McpServer` answer it. No CORS: browsers are not clients of this endpoint.
import type { IncomingMessage, ServerResponse } from 'node:http';

import type { Firestore } from 'firebase-admin/firestore';
import { StreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/streamableHttp.js';

import { authenticateMcpRequest, McpAuthError, type McpContext } from './auth.ts';
import { mcpLog } from './log.ts';
import { requestOrigin, resourceMetadataUrl } from './origin.ts';
import { takeRateLimitSlot } from './rate_limit.ts';
import { createMcpServer } from './server.ts';

/** A request whose JSON body the host may already have parsed. */
export type McpRequest = IncomingMessage & { body?: unknown };

/** What the handler needs from its host. */
export interface McpHandlerDeps {
  readonly db: Firestore;
  /** The token pepper, read from the secret at request time. */
  readonly pepper: () => string;
}

const CHALLENGE = 'Bearer realm="OurMoney MCP"';

function sendJson(res: ServerResponse, status: number, body: unknown, headers: Record<string, string> = {}): void {
  res.writeHead(status, { 'Content-Type': 'application/json', ...headers });
  res.end(JSON.stringify(body));
}

function rpcError(code: number, message: string): unknown {
  return { jsonrpc: '2.0', error: { code, message }, id: null };
}

function header(req: IncomingMessage, name: string): string | undefined {
  const value = req.headers[name];
  return Array.isArray(value) ? value[0] : value;
}

/** Answers one HTTP request of the `mcp` function. */
export async function handleMcpRequest(req: McpRequest, res: ServerResponse, deps: McpHandlerDeps): Promise<void> {
  const started = Date.now();
  const refuse = (result: 'unauthorized' | 'forbidden' | 'rate_limited', tokenId?: string): void => {
    mcpLog.write({
      severity: 'WARNING',
      message: 'mcp_request_refused',
      ...(tokenId === undefined ? {} : { token_id: tokenId }),
      result,
      duration_ms: Date.now() - started,
    });
  };

  // An unexpected error is logged without its message, which may hold data.
  const failed = (tokenId?: string): void => {
    mcpLog.write({
      severity: 'ERROR',
      message: 'mcp_request_refused',
      ...(tokenId === undefined ? {} : { token_id: tokenId }),
      result: 'error',
      duration_ms: Date.now() - started,
    });
    if (!res.headersSent) sendJson(res, 500, rpcError(-32603, 'Internal error.'));
    else res.end();
  };

  let ctx: McpContext;
  try {
    ctx = await authenticateMcpRequest(deps.db, header(req, 'authorization'), deps.pepper());
  } catch (error) {
    if (!(error instanceof McpAuthError)) {
      failed();
      return;
    }
    if (error.status === 401) {
      refuse('unauthorized');
      // The link to the resource metadata (RFC 9728) is how an OAuth client finds where to sign in.
      const origin = requestOrigin(req);
      const metadata = origin === undefined ? '' : `, resource_metadata="${resourceMetadataUrl(origin)}"`;
      const challenge =
        (header(req, 'authorization') === undefined ? CHALLENGE : `${CHALLENGE}, error="invalid_token"`) + metadata;
      sendJson(res, 401, rpcError(-32001, error.reason), { 'WWW-Authenticate': challenge });
    } else {
      refuse('forbidden', error.tokenId);
      sendJson(res, 403, rpcError(-32003, error.reason));
    }
    return;
  }

  if (req.method !== 'POST') {
    sendJson(res, 405, rpcError(-32000, 'Method not allowed.'), { Allow: 'POST' });
    return;
  }

  let allowed: boolean;
  try {
    allowed = await takeRateLimitSlot(deps.db, ctx.tokenId, ctx.rateLimitPerMinute, Date.now(), ctx.source);
  } catch {
    failed(ctx.tokenId);
    return;
  }
  if (!allowed) {
    refuse('rate_limited', ctx.tokenId);
    sendJson(res, 429, rpcError(-32029, 'Rate limit reached. Try again in a minute.'), { 'Retry-After': '60' });
    return;
  }

  let server: Awaited<ReturnType<typeof createMcpServer>>;
  try {
    server = await createMcpServer(deps.db, ctx);
  } catch {
    failed(ctx.tokenId);
    return;
  }
  const transport = new StreamableHTTPServerTransport({ enableJsonResponse: true });
  res.on('close', () => {
    void transport.close();
    void server.close();
  });
  try {
    await server.connect(transport);
    await transport.handleRequest(req, res, req.body);
  } catch {
    failed(ctx.tokenId);
  }
}
