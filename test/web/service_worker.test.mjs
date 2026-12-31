// Tests of web/sw.js, the app shell service worker (Story 1.9).
//
// Run with `node --test test/web/service_worker.test.mjs` (no packages):
// the worker runs in a `node:vm` context with fake `self`, `caches`,
// `fetch`, `clients` and timers. test/web/web_shell_test.dart runs it as
// part of `flutter test`.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import vm from 'node:vm';

const source = readFileSync(new URL('../../web/sw.js', import.meta.url), 'utf8');
const clientSource = readFileSync(new URL('../../web/sw_client.js', import.meta.url), 'utf8');

const ORIGIN = 'https://ourmoney.example';
const at = (path) => `${ORIGIN}/${path}`;

const REQUIRED = [
  './',
  'flutter_bootstrap.js',
  'sw_client.js',
  'main.dart.js',
  'manifest.json',
  'assets/AssetManifest.bin.json',
  'assets/FontManifest.json',
].map((path) => (path === './' ? `${ORIGIN}/` : at(path)));

const FIREBASE_JS = 'https://www.gstatic.com/firebasejs/12.0.0/firebase-app.js';
const GOOGLE_FONT = 'https://fonts.gstatic.com/s/roboto/v1/roboto.woff2';

const FONT_MANIFEST = JSON.stringify([
  {
    family: 'PlusJakartaSans',
    fonts: [{ asset: 'assets/fonts/PlusJakartaSans-Regular.ttf' }],
  },
  { family: 'MaterialIcons', fonts: [{ asset: 'fonts/MaterialIcons-Regular.otf' }] },
]);

const WEB_MANIFEST = JSON.stringify({
  icons: [{ src: 'icons/Icon-192.png' }, { src: 'icons/Icon-maskable-512.png' }],
});

/** A response like the browser's, enough for the worker. */
function response(body = '', { status = 200, type = 'basic', redirected = false } = {}) {
  return {
    body,
    status,
    statusText: '',
    type,
    redirected,
    headers: {},
    ok: status >= 200 && status < 300,
    clone() {
      return response(body, { status, type, redirected });
    },
    async json() {
      return JSON.parse(body);
    },
    async blob() {
      return body;
    },
  };
}

const opaque = () => response('', { status: 0, type: 'opaque' });

function keyOf(request) {
  return typeof request === 'string' ? request : request.url;
}

class FakeCache {
  constructor() {
    this.entries = new Map();
  }
  async match(request) {
    const found = this.entries.get(keyOf(request));
    return found ? found.clone() : undefined;
  }
  async put(request, value) {
    this.entries.set(keyOf(request), value);
  }
  async keys() {
    return [...this.entries.keys()].map((url) => ({ url }));
  }
  urls() {
    return [...this.entries.keys()].sort();
  }
}

class FakeCacheStorage {
  constructor() {
    this.byName = new Map();
  }
  async open(name) {
    if (!this.byName.has(name)) this.byName.set(name, new FakeCache());
    return this.byName.get(name);
  }
  async keys() {
    return [...this.byName.keys()];
  }
  async delete(name) {
    return this.byName.delete(name);
  }
  names() {
    return [...this.byName.keys()].sort();
  }
}

/**
 * Loads web/sw.js as `sw.js<query>`. [routes] maps a URL to a response, an
 * Error (the fetch rejects), 'hang' (never answers) or a function of the
 * fetch options returning one of those. Unknown URLs answer 404.
 */
function loadWorker({
  query = '?v=B',
  routes = {},
  windows = 1,
  activeScript = null,
  installingScript = null,
  waitingScript = null,
  userAgent = 'Mozilla/5.0 (iPhone) Safari/604.1',
} = {}) {
  const listeners = {};
  const fetches = [];
  const timers = [];
  const caches = new FakeCacheStorage();
  const state = { claimed: false, skippedWaiting: false };
  const context = {
    URL,
    Symbol,
    Promise,
    caches,
    console,
    navigator: { userAgent },
    location: new URL(`${ORIGIN}/sw.js${query}`),
    registration: {
      active: activeScript ? { scriptURL: activeScript } : null,
      installing: installingScript ? { scriptURL: installingScript } : null,
      waiting: waitingScript ? { scriptURL: waitingScript } : null,
    },
    clients: {
      async claim() {
        state.claimed = true;
      },
      async matchAll(options) {
        state.matchAllOptions = options;
        return Array.from({ length: windows }, () => ({}));
      },
    },
    async skipWaiting() {
      state.skippedWaiting = true;
    },
    addEventListener(type, listener) {
      listeners[type] = listener;
    },
    setTimeout(fn, ms) {
      timers.push({ fn, ms, cleared: false });
      return timers.length;
    },
    clearTimeout(id) {
      if (id && timers[id - 1]) timers[id - 1].cleared = true;
    },
    Response: class {
      constructor(body, init = {}) {
        return response(body, { status: init.status ?? 200 });
      }
      static error() {
        return { type: 'error', status: 0, ok: false };
      }
    },
    fetch(input, init) {
      const url = keyOf(input);
      fetches.push({ url, init });
      let answer = Object.hasOwn(routes, url) ? routes[url] : response('', { status: 404 });
      if (typeof answer === 'function') answer = answer(init);
      if (answer === 'hang') return new Promise(() => {});
      if (answer instanceof Error) return Promise.reject(answer);
      return Promise.resolve(answer);
    },
  };
  context.self = context;
  vm.createContext(context);
  vm.runInContext(source, context, { filename: 'sw.js' });

  /** Dispatches an event; returns its waitUntil and respondWith promises. */
  function dispatch(type, fields = {}) {
    const waits = [];
    let responded = null;
    const event = {
      ...fields,
      waitUntil(promise) {
        waits.push(promise);
      },
      respondWith(promise) {
        responded = promise;
      },
    };
    listeners[type](event);
    return {
      responded: () => responded,
      done: async () => {
        const answer = responded ? await responded : null;
        // waitUntil may be called while the response is produced.
        await Promise.all(waits);
        return answer;
      },
    };
  }

  return {
    caches,
    fetches,
    timers,
    state,
    dispatch,
    fetchedUrls: () => fetches.map((f) => f.url),
    fireTimers(ms) {
      for (const timer of timers) {
        if (timer.ms === ms && !timer.cleared) {
          timer.cleared = true;
          timer.fn();
        }
      }
    },
    install: () => dispatch('install').done(),
    activate: () => dispatch('activate').done(),
    request: (url, { method = 'GET', mode = 'cors', cache = 'default' } = {}) =>
      dispatch('fetch', { request: { url, method, mode, cache } }),
    message: (data) => dispatch('message', { data }).done(),
  };
}

/** Routes in which every required file and the manifests load. */
function shellRoutes(extra = {}) {
  const routes = {};
  for (const url of REQUIRED) routes[url] = response(`body of ${url}`);
  routes[at('assets/FontManifest.json')] = response(FONT_MANIFEST);
  routes[at('manifest.json')] = response(WEB_MANIFEST);
  return { ...routes, ...extra };
}

const tick = () => new Promise((resolve) => setImmediate(resolve));

test('first install: the required files are fetched past the HTTP cache, '
  + 'then fonts, icons and the favicon; no skipWaiting', async () => {
  const optional = [
    at('assets/assets/fonts/PlusJakartaSans-Regular.ttf'),
    at('assets/fonts/MaterialIcons-Regular.otf'),
    at('icons/Icon-192.png'),
    at('icons/Icon-maskable-512.png'),
    at('favicon.png'),
    at('icons/apple-touch-icon.png'),
  ];
  const worker = loadWorker({
    routes: shellRoutes(Object.fromEntries(optional.map((url) => [url, response('x')]))),
  });

  await worker.install();

  assert.deepEqual(worker.caches.names(), ['ourmoney-shell-B']);
  const cache = await worker.caches.open('ourmoney-shell-B');
  assert.deepEqual(cache.urls(), [...REQUIRED, ...optional].sort());
  for (const url of REQUIRED) {
    const call = worker.fetches.find((f) => f.url === url);
    assert.equal(call.init.cache, 'reload', url);
  }
  assert.equal(worker.state.skippedWaiting, false);
});

test('optional files that fail are skipped; the install still succeeds', async () => {
  const worker = loadWorker({
    routes: shellRoutes({
      [at('favicon.png')]: new Error('offline'),
      [at('icons/Icon-192.png')]: response('', { status: 500 }),
    }),
  });

  await worker.install();

  const cache = await worker.caches.open('ourmoney-shell-B');
  assert.deepEqual(cache.urls(), [...REQUIRED].sort());
});

for (const [name, failure] of [
  ['rejects', new Error('offline')],
  ['answers 404', response('', { status: 404 })],
]) {
  test(`when a required file ${name}, the install fails and the old build `
    + 'stays as it was', async () => {
    const worker = loadWorker({
      routes: shellRoutes({ [at('main.dart.js')]: failure }),
    });
    const old = await worker.caches.open('ourmoney-shell-A');
    await old.put(at('main.dart.js'), response('old build'));

    await assert.rejects(worker.install());

    assert.equal((await old.match(at('main.dart.js'))).body, 'old build');
    assert.deepEqual(old.urls(), [at('main.dart.js')]);
    assert.equal(worker.state.skippedWaiting, false);
  });
}

const CHROME = 'Mozilla/5.0 (Linux; Android 16) Chrome/143.0.0.0 Mobile Safari/537.36';
const WASM = ['main.dart.mjs', 'main.dart.wasm', 'canvaskit/skwasm.js', 'canvaskit/skwasm.wasm']
  .map(at);

test('on Chromium the WebAssembly build is part of the shell', async () => {
  const routes = shellRoutes();
  for (const url of WASM) routes[url] = response(`body of ${url}`);
  const worker = loadWorker({ routes, userAgent: CHROME });

  await worker.install();

  const urls = (await worker.caches.open('ourmoney-shell-B')).urls();
  for (const url of WASM) assert.ok(urls.includes(url), url);
});

test('on Chromium the install fails without the WebAssembly build', async () => {
  const worker = loadWorker({ routes: shellRoutes(), userAgent: CHROME });

  await assert.rejects(worker.install());
});

test('a font or web manifest that is not JSON (single-page fallback) does '
  + 'not break the install', async () => {
  const worker = loadWorker({
    routes: shellRoutes({
      [at('assets/FontManifest.json')]: response('<!DOCTYPE html>'),
      [at('manifest.json')]: response('<!DOCTYPE html>'),
    }),
  });

  await worker.install();

  const cache = await worker.caches.open('ourmoney-shell-B');
  assert.deepEqual(cache.urls(), [...REQUIRED].sort());
});

test('a new build fetches again what the old build cached from this origin, '
  + 'copies the CDN files, and leaves other caches alone', async () => {
  const canvasKit = at('canvaskit/canvaskit.wasm');
  const worker = loadWorker({
    routes: shellRoutes({ [canvasKit]: response('new canvaskit') }),
  });
  const old = await worker.caches.open('ourmoney-shell-A');
  await old.put(at('main.dart.js'), response('old build'));
  await old.put(canvasKit, response('old canvaskit'));
  await old.put(FIREBASE_JS, opaque());
  const other = await worker.caches.open('someone-else');
  await other.put(at('other.txt'), response('other'));

  await worker.install();

  const cache = await worker.caches.open('ourmoney-shell-B');
  assert.equal((await cache.match(at('main.dart.js'))).body, `body of ${at('main.dart.js')}`);
  assert.equal((await cache.match(canvasKit)).body, 'new canvaskit');
  // Revalidated (a cheap 304 when unchanged), not downloaded again.
  assert.equal(worker.fetches.find((f) => f.url === canvasKit).init.cache, 'no-cache');
  assert.equal((await cache.match(FIREBASE_JS)).type, 'opaque');
  assert.ok(!worker.fetchedUrls().includes(FIREBASE_JS), 'CDN file copied, not fetched');
  assert.ok(!worker.fetchedUrls().includes(at('other.txt')));
  assert.deepEqual(worker.caches.names(), ['ourmoney-shell-A', 'ourmoney-shell-B', 'someone-else']);
});

test('activate deletes the other builds\' caches only, then controls the '
  + 'open pages', async () => {
  const worker = loadWorker();
  for (const name of ['ourmoney-shell-A', 'ourmoney-shell-B', 'ourmoney-shell-unversioned', 'flutter-app-cache', 'someone-else']) {
    await worker.caches.open(name);
  }

  await worker.activate();

  assert.deepEqual(worker.caches.names(), ['flutter-app-cache', 'ourmoney-shell-B', 'someone-else']);
  assert.equal(worker.state.claimed, true);
});

test('activate keeps the cache of a newer build that is still installing '
  + 'or waiting (two deploys since the last start)', async () => {
  for (const [field, build] of [['installingScript', 'C'], ['waitingScript', 'D']]) {
    const worker = loadWorker({ [field]: `${ORIGIN}/sw.js?v=${build}` });
    for (const name of ['ourmoney-shell-A', 'ourmoney-shell-B', `ourmoney-shell-${build}`]) {
      await worker.caches.open(name);
    }

    await worker.activate();

    assert.deepEqual(worker.caches.names(), ['ourmoney-shell-B', `ourmoney-shell-${build}`]);
  }
});

test('without a version the cache is ourmoney-shell-unversioned', async () => {
  const worker = loadWorker({ query: '', routes: shellRoutes() });

  await worker.install();

  assert.deepEqual(worker.caches.names(), ['ourmoney-shell-unversioned']);
});

test('a page load online gets the network answer, which is not stored', async () => {
  const fresh = response('new index');
  const worker = loadWorker({ routes: { [`${ORIGIN}/home`]: fresh } });
  const cache = await worker.caches.open('ourmoney-shell-B');
  await cache.put(`${ORIGIN}/`, response('cached index'));

  const answer = await worker.request(`${ORIGIN}/home`, { mode: 'navigate' }).done();

  assert.equal(answer.body, 'new index');
  assert.deepEqual(cache.urls(), [`${ORIGIN}/`]);
});

test('a page load offline gets the cached shell', async () => {
  const worker = loadWorker({ routes: { [`${ORIGIN}/reports`]: new TypeError('offline') } });
  const cache = await worker.caches.open('ourmoney-shell-B');
  await cache.put(`${ORIGIN}/`, response('cached index'));

  const answer = await worker.request(`${ORIGIN}/reports`, { mode: 'navigate' }).done();

  assert.equal(answer.body, 'cached index');
});

test('the URLs of the manifest shortcuts offline get the cached shell', async () => {
  for (const path of [
    '/transaction/new/expense?source=pwa',
    '/transaction/new/income?source=pwa',
  ]) {
    const worker = loadWorker({ routes: { [`${ORIGIN}${path}`]: new TypeError('offline') } });
    const cache = await worker.caches.open('ourmoney-shell-B');
    await cache.put(`${ORIGIN}/`, response('cached index'));

    const answer = await worker.request(`${ORIGIN}${path}`, { mode: 'navigate' }).done();

    assert.equal(answer.body, 'cached index');
  }
});

test('a page load that takes more than 3 s gets the cached shell', async () => {
  const worker = loadWorker({ routes: { [`${ORIGIN}/`]: 'hang' } });
  const cache = await worker.caches.open('ourmoney-shell-B');
  await cache.put(`${ORIGIN}/`, response('cached index'));

  const pending = worker.request(`${ORIGIN}/`, { mode: 'navigate' }).done();
  await tick();
  assert.ok(worker.timers.some((t) => t.ms === 3000));
  worker.fireTimers(3000);

  assert.equal((await pending).body, 'cached index');
});

test('a page load the host answers with a 5xx gets the cached shell', async () => {
  const worker = loadWorker({ routes: { [`${ORIGIN}/`]: response('down', { status: 503 }) } });
  const cache = await worker.caches.open('ourmoney-shell-B');
  await cache.put(`${ORIGIN}/`, response('cached index'));

  const answer = await worker.request(`${ORIGIN}/`, { mode: 'navigate' }).done();

  assert.equal(answer.body, 'cached index');
});

test('a 5xx page load without a cached shell gets the 5xx', async () => {
  const worker = loadWorker({ routes: { [`${ORIGIN}/`]: response('down', { status: 502 }) } });

  const answer = await worker.request(`${ORIGIN}/`, { mode: 'navigate' }).done();

  assert.equal(answer.status, 502);
});

test('the question which build is the newest goes to the host', () => {
  const worker = loadWorker();

  const event = worker.request(at(''), { cache: 'no-store' });

  assert.equal(event.responded(), null);
  assert.deepEqual(worker.fetches, []);
});

test('a page load of /__/ is left to the browser', () => {
  const worker = loadWorker();

  const event = worker.request(at('__/auth/handler?x=1'), { mode: 'navigate' });

  assert.equal(event.responded(), null);
  assert.deepEqual(worker.fetches, []);
});

test('a page load of the privacy policy (/privacy, /privacy/) is left to '
  + 'the browser, never the shell, even offline', async () => {
  const worker = loadWorker({ routes: { [at('privacy/')]: new TypeError('offline') } });
  const cache = await worker.caches.open('ourmoney-shell-B');
  await cache.put(`${ORIGIN}/`, response('cached index'));

  for (const path of ['privacy', 'privacy/', 'privacy/index.html']) {
    const event = worker.request(at(path), { mode: 'navigate' });
    assert.equal(event.responded(), null, path);
  }
  assert.deepEqual(worker.fetches, []);
});

test('a page whose path only starts like the policy is still the app', async () => {
  const worker = loadWorker({ routes: { [at('privacy-old')]: new TypeError('offline') } });
  const cache = await worker.caches.open('ourmoney-shell-B');
  await cache.put(`${ORIGIN}/`, response('cached index'));

  const answer = await worker.request(at('privacy-old'), { mode: 'navigate' }).done();

  assert.equal(answer.body, 'cached index');
});

test('a redirected shell is stored without the redirect, so it can answer '
  + 'an offline page load', async () => {
  const worker = loadWorker({
    routes: shellRoutes({ [`${ORIGIN}/`]: response('index', { redirected: true }) }),
  });

  await worker.install();

  const cache = await worker.caches.open('ourmoney-shell-B');
  const stored = await cache.match(`${ORIGIN}/`);
  assert.equal(stored.redirected, false);
  assert.equal(stored.body, 'index');
  const offline = loadWorker({ routes: { [`${ORIGIN}/home`]: new TypeError('offline') } });
  const offlineCache = await offline.caches.open('ourmoney-shell-B');
  await offlineCache.put(`${ORIGIN}/`, stored);
  const answer = await offline.request(`${ORIGIN}/home`, { mode: 'navigate' }).done();
  assert.equal(answer.body, 'index');
  assert.equal(answer.redirected, false);
});

test('installing the build that is already active fails and touches nothing',
  async () => {
    const worker = loadWorker({
      activeScript: `${ORIGIN}/sw.js?v=B`,
      routes: shellRoutes(),
    });
    const live = await worker.caches.open('ourmoney-shell-B');
    await live.put(at('main.dart.js'), response('live build'));

    await assert.rejects(worker.install());

    assert.deepEqual(worker.fetches, []);
    assert.equal((await live.match(at('main.dart.js'))).body, 'live build');
    assert.equal(worker.state.skippedWaiting, false);
  });

test('installing a new build while another build is active works', async () => {
  const worker = loadWorker({
    activeScript: `${ORIGIN}/sw.js?v=A`,
    routes: shellRoutes(),
  });

  await worker.install();

  assert.deepEqual((await worker.caches.open('ourmoney-shell-B')).urls(), [...REQUIRED].sort());
});

test('a page load that takes more than 3 s without a cached shell waits '
  + 'for the network', async () => {
  let answer;
  const late = new Promise((resolve) => {
    answer = resolve;
  });
  const worker = loadWorker({ routes: { [`${ORIGIN}/`]: () => late } });

  const pending = worker.request(`${ORIGIN}/`, { mode: 'navigate' }).done();
  await tick();
  worker.fireTimers(3000);
  await tick();
  answer(response('late index'));

  assert.equal((await pending).body, 'late index');
});

test('a page load offline without a cached shell is a network error', async () => {
  const worker = loadWorker({ routes: { [`${ORIGIN}/`]: new TypeError('offline') } });

  const answer = await worker.request(`${ORIGIN}/`, { mode: 'navigate' }).done();

  assert.equal(answer.type, 'error');
});

test('files of this origin come from the cache first', async () => {
  const worker = loadWorker();
  const cache = await worker.caches.open('ourmoney-shell-B');
  await cache.put(at('main.dart.js'), response('cached build'));

  const answer = await worker.request(at('main.dart.js')).done();

  assert.equal(answer.body, 'cached build');
  assert.deepEqual(worker.fetches, []);
});

test('a missing file is fetched and stored when the answer is ok', async () => {
  const font = at('assets/fonts/x.ttf');
  const worker = loadWorker({
    routes: { [font]: response('font'), [at('nope.js')]: response('', { status: 404 }) },
  });

  assert.equal((await worker.request(font).done()).body, 'font');
  assert.equal((await worker.request(at('nope.js')).done()).status, 404);

  const cache = await worker.caches.open('ourmoney-shell-B');
  assert.deepEqual(cache.urls(), [font]);
});

test('an immutable CDN file is cached even when opaque', async () => {
  const worker = loadWorker({ routes: { [FIREBASE_JS]: opaque(), [GOOGLE_FONT]: response('font') } });

  await worker.request(FIREBASE_JS, { mode: 'no-cors' }).done();
  await worker.request(GOOGLE_FONT).done();

  const cache = await worker.caches.open('ourmoney-shell-B');
  assert.deepEqual(cache.urls(), [GOOGLE_FONT, FIREBASE_JS].sort());
  assert.equal(
    (await worker.request(FIREBASE_JS, { mode: 'no-cors' }).done()).type,
    'opaque',
  );
  assert.equal(worker.fetches.length, 2);
});

test('a cached opaque CDN file cannot answer a CORS request: it is fetched '
  + 'again and replaced', async () => {
  const worker = loadWorker({ routes: { [FIREBASE_JS]: response('firebase', { type: 'cors' }) } });
  const cache = await worker.caches.open('ourmoney-shell-B');
  await cache.put(FIREBASE_JS, opaque());

  const answer = await worker.request(FIREBASE_JS, { mode: 'cors' }).done();

  assert.equal(answer.type, 'cors');
  assert.equal(answer.body, 'firebase');
  assert.equal((await cache.match(FIREBASE_JS)).type, 'cors');
  assert.deepEqual(worker.fetchedUrls(), [FIREBASE_JS]);
});

test('a cached opaque CDN file and a CORS request offline: a network error', async () => {
  const worker = loadWorker({ routes: { [FIREBASE_JS]: new TypeError('offline') } });
  const cache = await worker.caches.open('ourmoney-shell-B');
  await cache.put(FIREBASE_JS, opaque());

  const answer = await worker.request(FIREBASE_JS, { mode: 'cors' }).done();

  assert.equal(answer.type, 'error');
  assert.equal((await cache.match(FIREBASE_JS)).type, 'opaque');
});

test('an opaque answer from this origin is not stored', async () => {
  const worker = loadWorker({ routes: { [at('x.js')]: opaque() } });

  await worker.request(at('x.js')).done();

  assert.deepEqual((await worker.caches.open('ourmoney-shell-B')).urls(), []);
});

test('a cached file the network cannot fetch is a network error', async () => {
  const worker = loadWorker({ routes: { [at('x.js')]: new TypeError('offline') } });

  const answer = await worker.request(at('x.js')).done();

  assert.equal(answer.type, 'error');
});

for (const [name, url, method] of [
  ['a POST', at('x.js'), 'POST'],
  ['Firestore', 'https://firestore.googleapis.com/google.firestore.v1.Firestore/Listen', 'GET'],
  ['Auth', 'https://identitytoolkit.googleapis.com/v1/accounts:lookup', 'GET'],
  ['App Check', 'https://content-firebaseappcheck.googleapis.com/v1/x', 'GET'],
  ['Sentry', 'https://o1.ingest.sentry.io/api/1/envelope/', 'GET'],
  ['another gstatic path', 'https://www.gstatic.com/recaptcha/x.js', 'GET'],
  ['/__/auth/', at('__/auth/handler'), 'GET'],
  ['/__/firebase/', at('__/firebase/init.json'), 'GET'],
  ['the worker itself', at('sw.js?v=C'), 'GET'],
]) {
  test(`${name} is left to the browser`, async () => {
    const worker = loadWorker();

    const event = worker.request(url, { method });

    assert.equal(event.responded(), null);
    assert.deepEqual(worker.fetches, []);
  });
}

test('a POST page load is left to the browser', () => {
  const worker = loadWorker();

  const event = worker.request(`${ORIGIN}/`, { method: 'POST', mode: 'navigate' });

  assert.equal(event.responded(), null);
});

test('cache-urls adds the valid URLs that are missing and skips the rest', async () => {
  const canvasKit = at('canvaskit/canvaskit.js');
  const worker = loadWorker({
    routes: {
      [canvasKit]: response('canvaskit'),
      [FIREBASE_JS]: response('firebase', { type: 'cors' }),
      [GOOGLE_FONT]: new TypeError('offline'),
    },
  });
  const cache = await worker.caches.open('ourmoney-shell-B');
  await cache.put(at('main.dart.js'), response('cached build'));

  await worker.message({
    type: 'cache-urls',
    urls: [
      at('main.dart.js'),
      canvasKit,
      canvasKit,
      FIREBASE_JS,
      GOOGLE_FONT,
      'https://firestore.googleapis.com/v1/x',
      at('__/auth/iframe'),
      'data:text/plain,x',
      'not a url',
      42,
    ],
  });

  assert.deepEqual(cache.urls(), [canvasKit, FIREBASE_JS, at('main.dart.js')].sort());
  assert.deepEqual(worker.fetchedUrls().sort(), [canvasKit, FIREBASE_JS, GOOGLE_FONT, GOOGLE_FONT].sort());
  assert.equal((await cache.match(at('main.dart.js'))).body, 'cached build');
});

test('a best-effort fetch that hangs gives up after 10 s, so the worker '
  + 'does not stay busy', async () => {
  const canvasKit = at('canvaskit/canvaskit.js');
  const worker = loadWorker({
    routes: { [canvasKit]: 'hang', [at('icons/Icon-192.png')]: response('icon') },
  });

  const done = worker.message({
    type: 'cache-urls',
    urls: [canvasKit, at('icons/Icon-192.png')],
  });
  await tick();
  worker.fireTimers(10000);
  await done;

  const cache = await worker.caches.open('ourmoney-shell-B');
  assert.deepEqual(cache.urls(), [at('icons/Icon-192.png')]);
});

test('a CDN file that refuses CORS is cached opaque', async () => {
  const worker = loadWorker({
    routes: {
      [FIREBASE_JS]: (init) => (init.mode === 'cors' ? new TypeError('cors') : opaque()),
    },
  });

  await worker.message({ type: 'cache-urls', urls: [FIREBASE_JS] });

  const cache = await worker.caches.open('ourmoney-shell-B');
  assert.equal((await cache.match(FIREBASE_JS)).type, 'opaque');
});

test('activate-update takes over when this is the only window', async () => {
  const worker = loadWorker({ windows: 1 });

  await worker.message({ type: 'activate-update' });

  assert.equal(worker.state.skippedWaiting, true);
  // Compared as JSON: the options object comes from the worker's realm.
  assert.equal(
    JSON.stringify(worker.state.matchAllOptions),
    JSON.stringify({ type: 'window', includeUncontrolled: true }),
  );
});

test('activate-update waits while another window is open', async () => {
  const worker = loadWorker({ windows: 2 });

  await worker.message({ type: 'activate-update' });

  assert.equal(worker.state.skippedWaiting, false);
});

test('unknown messages are ignored', async () => {
  const worker = loadWorker();

  await worker.message(null);
  await worker.message('activate-update');
  await worker.message({ type: 'something-else' });
  await worker.message({ type: 'cache-urls', urls: 'not a list' });

  assert.equal(worker.state.skippedWaiting, false);
  assert.deepEqual(worker.fetches, []);
});

test('the page script and the worker agree: the registered URL names the '
  + 'build and its cache, and both messages work', async () => {
  const canvasKit = at('canvaskit/chromium/canvaskit.wasm');
  let worker = null;
  let registered = null;
  // Posts from the page reach the real worker, copied as postMessage does.
  const bridge = {
    postMessage(message) {
      bridge.done = worker.message(JSON.parse(JSON.stringify(message)));
    },
  };
  let resolveReady;
  const ready = new Promise((resolve) => {
    resolveReady = resolve;
  });
  const windowListeners = {};
  const page = {
    Promise,
    String,
    encodeURIComponent,
    navigator: {
      serviceWorker: {
        ready,
        register(url, options) {
          registered = { url, options: JSON.parse(JSON.stringify(options)) };
          const script = new URL(url, `${ORIGIN}/`);
          worker = loadWorker({
            query: script.search,
            routes: { [canvasKit]: response('canvaskit') },
          });
          assert.equal(script.href, `${ORIGIN}/sw.js${script.search}`);
          // A waiting build next to the active one: the page asks it to take over.
          return Promise.resolve({ waiting: bridge, active: {} });
        },
        addEventListener() {},
        removeEventListener() {},
      },
    },
    sessionStorage: { getItem: () => null, setItem() {} },
    performance: { getEntriesByType: () => [{ name: canvasKit }] },
    location: { reload() {} },
    document: { visibilityState: 'visible', addEventListener() {} },
    setInterval() {},
    addEventListener(type, listener) {
      windowListeners[type] = listener;
    },
    setTimeout: () => 0,
    clearTimeout() {},
  };
  page.window = page;
  vm.createContext(page);
  vm.runInContext('window.ourMoneyBuild = "4242" /* note */;', page);
  vm.runInContext(clientSource, page, { filename: 'sw_client.js' });
  await tick();

  assert.deepEqual(registered.options, { updateViaCache: 'none' });
  await bridge.done;
  assert.equal(worker.state.skippedWaiting, true);

  windowListeners['flutter-first-frame']();
  resolveReady({ active: bridge });
  await tick();
  await bridge.done;

  assert.deepEqual(worker.caches.names(), ['ourmoney-shell-4242']);
  const cache = await worker.caches.open('ourmoney-shell-4242');
  assert.deepEqual(cache.urls(), [canvasKit]);
});
