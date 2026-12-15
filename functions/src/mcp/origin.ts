// The origin the `mcp` function is reached at (Story 14.5): the issuer of its
// OAuth metadata and the base of the `resource_metadata` link in a 401. It
// comes from the request's host: `https`, except `localhost` and `127.0.0.1`
// (the Emulator and local tests), which are `http`.
import type { IncomingMessage } from 'node:http';

const HOST = /^(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)*[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?::\d{1,5})?$/i;

function firstHeader(req: IncomingMessage, name: string): string | undefined {
  const value = req.headers[name];
  const first = Array.isArray(value) ? value[0] : value;
  return first?.split(',')[0]?.trim();
}

/** The origin (`https://host`) of [req], or `undefined` when its host is missing or odd. */
export function requestOrigin(req: IncomingMessage): string | undefined {
  const host = firstHeader(req, 'x-forwarded-host') ?? firstHeader(req, 'host');
  if (host === undefined || host.length > 255 || !HOST.test(host)) return undefined;
  const hostname = host.replace(/:\d+$/, '').toLowerCase();
  const loopback = hostname === 'localhost' || hostname === '127.0.0.1';
  return `${loopback ? 'http' : 'https'}://${host.toLowerCase()}`;
}

/** Where a client finds the protected resource metadata (RFC 9728) of the endpoint at [origin]. */
export function resourceMetadataUrl(origin: string): string {
  return `${origin}/.well-known/oauth-protected-resource`;
}
