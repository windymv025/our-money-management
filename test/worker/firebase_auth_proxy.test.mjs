// Tests of worker/firebase_auth_proxy.js. Run: node --test test/worker/
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { afterEach, beforeEach, test } from 'node:test';

const source = readFileSync(
  new URL('../../worker/firebase_auth_proxy.js', import.meta.url),
  'utf8',
);
const { default: worker } = await import(
  `data:text/javascript;base64,${Buffer.from(source).toString('base64')}`
);

const APP = 'https://ourmoney.example';
const env = {
  FIREBASE_AUTH_HOST: 'project.firebaseapp.example',
  ASSETS: { fetch: async () => new Response('app') },
};
const realFetch = globalThis.fetch;
let calls;

beforeEach(() => {
  calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url: String(url), ...init });
    return new Response('helper', {
      headers: { 'content-type': 'text/html', 'set-cookie': 'a=b' },
    });
  };
});
afterEach(() => {
  globalThis.fetch = realFetch;
});

test('the sign-in pages come from Firebase, with the query', async () => {
  const response = await worker.fetch(
    new Request(`${APP}/__/auth/handler?code=1&state=x%2Fy`),
    env,
  );

  assert.equal(await response.text(), 'helper');
  assert.equal(response.headers.get('content-type'), 'text/html');
  assert.equal(
    calls[0].url,
    'https://project.firebaseapp.example/__/auth/handler?code=1&state=x%2Fy',
  );
});

test('cookies and credentials go neither way', async () => {
  const response = await worker.fetch(
    new Request(`${APP}/__/auth/iframe`, {
      headers: { authorization: 'Bearer x', cookie: 'c=1', accept: 'text/html' },
    }),
    env,
  );

  assert.deepEqual([...calls[0].headers.keys()], ['accept']);
  assert.equal(response.headers.get('set-cookie'), null);
});

test('a POST keeps its body; other methods are refused', async () => {
  await worker.fetch(
    new Request(`${APP}/__/auth/handler`, { method: 'POST', body: 'code=1' }),
    env,
  );
  assert.equal(Buffer.from(calls[0].body).toString(), 'code=1');

  const refused = await worker.fetch(
    new Request(`${APP}/__/auth/handler`, { method: 'DELETE' }),
    env,
  );
  assert.equal(refused.status, 405);
  assert.equal(calls.length, 1);
});

test('every other path is the app, and no path changes the host', async () => {
  for (const path of ['/', '/sign-in', '/__/other', '/__/auth/../../x']) {
    const response = await worker.fetch(new Request(APP + path), env);
    assert.equal(await response.text(), 'app', path);
  }
  assert.equal(calls.length, 0);

  await worker.fetch(new Request(`${APP}/__/auth///evil.example/x`), env);
  assert.equal(new URL(calls[0].url).host, 'project.firebaseapp.example');
});
