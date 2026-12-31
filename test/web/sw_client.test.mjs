// Tests of web/sw_client.js, which registers the service worker and tells
// flutter_bootstrap.js when Flutter may start (Story 1.9).
//
// Run with `node --test test/web/sw_client.test.mjs` (no packages): the
// script runs in a `node:vm` context with a fake `window`, `navigator`,
// `sessionStorage`, `performance` and timers. test/web/web_shell_test.dart
// runs it as part of `flutter test`.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import vm from 'node:vm';

const source = readFileSync(new URL('../../web/sw_client.js', import.meta.url), 'utf8');

const PENDING = Symbol('pending');
const flush = () => new Promise((resolve) => setImmediate(resolve));

/** Whether [promise] has resolved, after letting pending work run. */
async function state(promise) {
  await flush();
  return Promise.race([promise.then(() => 'resolved'), flush().then(() => PENDING)]);
}

function fakeWorker(scriptURL, state = 'activated') {
  const messages = [];
  const listeners = new Set();
  return {
    scriptURL,
    state,
    messages,
    postMessage(message) {
      // Copied out of the script's realm, as postMessage would.
      messages.push(JSON.parse(JSON.stringify(message)));
    },
    addEventListener(type, listener) {
      if (type === 'statechange') listeners.add(listener);
    },
    removeEventListener(type, listener) {
      if (type === 'statechange') listeners.delete(listener);
    },
    /** Moves the worker to [next] and fires `statechange`. */
    setState(next) {
      this.state = next;
      for (const listener of [...listeners]) listener();
    },
    stateListeners: () => listeners.size,
  };
}

/**
 * Runs web/sw_client.js. [register] is the registration the browser gives
 * (`{waiting, active}`), an Error (register rejects), 'hang' (never
 * answers) or a function returning one of those.
 */
function loadClient({
  build = '"4242" /* note */',
  serviceWorker = true,
  register = {},
  session = {},
  sessionThrows = false,
  latestBuild = null,
  resources = [],
} = {}) {
  const timers = [];
  const windowListeners = {};
  const containerListeners = {};
  const registerCalls = [];
  const reloads = [];
  const store = new Map(Object.entries(session));
  let resolveReady;
  const ready = new Promise((resolve) => {
    resolveReady = resolve;
  });
  const container = {
    ready,
    register(url, options) {
      registerCalls.push({ url, options: JSON.parse(JSON.stringify(options)) });
      const answer = typeof register === 'function' ? register() : register;
      if (answer === 'hang') return new Promise(() => {});
      if (answer instanceof Error) return Promise.reject(answer);
      return Promise.resolve(answer);
    },
    addEventListener(type, listener) {
      (containerListeners[type] ??= new Set()).add(listener);
    },
    removeEventListener(type, listener) {
      containerListeners[type]?.delete(listener);
    },
  };
  const events = [];
  const fetches = [];
  let now = 0;
  let onVisibility = () => {};
  const context = {
    Promise,
    URL,
    Event: class {
      constructor(type) {
        this.type = type;
      }
    },
    Date: { now: () => now },
    document: {
      visibilityState: 'visible',
      addEventListener(type, listener) {
        if (type === 'visibilitychange') onVisibility = listener;
      },
    },
    setInterval() {},
    dispatchEvent(event) {
      events.push(event.type);
    },
    async fetch(url, options) {
      fetches.push({ url, cache: options.cache });
      if (latestBuild === null) throw new Error('offline');
      return {
        ok: true,
        text: async () => `window.ourMoneyBuild = "${latestBuild}" /* note */;`,
      };
    },
    navigator: serviceWorker ? { serviceWorker: container } : {},
    sessionStorage: {
      getItem(key) {
        if (sessionThrows) throw new Error('SecurityError');
        return store.has(key) ? store.get(key) : null;
      },
      setItem(key, value) {
        if (sessionThrows) throw new Error('SecurityError');
        store.set(key, value);
      },
      removeItem(key) {
        if (sessionThrows) throw new Error('SecurityError');
        store.delete(key);
      },
    },
    performance: {
      getEntriesByType(type) {
        return type === 'resource' ? resources.map((name) => ({ name })) : [];
      },
    },
    location: {
      reload() {
        reloads.push(true);
      },
    },
    addEventListener(type, listener) {
      windowListeners[type] = listener;
    },
    setTimeout(fn, ms) {
      timers.push({ fn, ms, cleared: false });
      return timers.length;
    },
    clearTimeout(id) {
      if (id && timers[id - 1]) timers[id - 1].cleared = true;
    },
    encodeURIComponent,
    String,
  };
  context.window = context;
  vm.createContext(context);
  // As index.html does after `flutter build web` puts the build id in.
  vm.runInContext(`window.ourMoneyBuild = ${build};`, context);
  vm.runInContext(source, context, { filename: 'sw_client.js' });
  return {
    ready: context.ourMoneyShellReady,
    update: () => context.ourMoneyUpdate(),
    hasUpdate: () => typeof context.ourMoneyUpdate === 'function',
    events,
    fetches,
    updateReady: () => context.ourMoneyUpdateReady === true,
    /** Brings the app back to the front after [ms]. */
    show(ms) {
      now += ms;
      onVisibility();
    },
    registerCalls,
    reloads,
    store,
    timers,
    resolveReady,
    fireTimers(ms) {
      for (const timer of timers) {
        if (timer.ms === ms && !timer.cleared) {
          timer.cleared = true;
          timer.fn();
        }
      }
    },
    controllerChange() {
      for (const listener of containerListeners.controllerchange ?? []) listener();
    },
    controllerListeners: () => containerListeners.controllerchange?.size ?? 0,
    firstFrame() {
      windowListeners['flutter-first-frame']?.();
    },
    hasFirstFrameListener: () => 'flutter-first-frame' in windowListeners,
  };
}

test('without a build id (flutter run, flutter drive) nothing is registered '
  + 'and Flutter starts at once', async () => {
  const client = loadClient({ build: 'null /* note */' });

  assert.equal(await state(client.ready), 'resolved');
  assert.deepEqual(client.registerCalls, []);
  assert.equal(client.hasFirstFrameListener(), false);
});

test('without service worker support Flutter starts at once', async () => {
  const client = loadClient({ serviceWorker: false });

  assert.equal(await state(client.ready), 'resolved');
});

test('first visit: registers sw.js for this build and Flutter starts', async () => {
  const client = loadClient({ register: { installing: fakeWorker() } });

  assert.equal(await state(client.ready), 'resolved');
  assert.deepEqual(client.registerCalls, [
    { url: 'sw.js?v=4242', options: { updateViaCache: 'none' } },
  ]);
  assert.deepEqual(client.reloads, []);
});

test('a build already active: Flutter starts without a reload', async () => {
  const client = loadClient({ register: { active: fakeWorker() } });

  assert.equal(await state(client.ready), 'resolved');
  assert.deepEqual(client.reloads, []);
});

test('a waiting new build takes over: the page reloads once and Flutter '
  + 'does not start on the old build', async () => {
  const waiting = fakeWorker();
  const client = loadClient({ register: { waiting, active: fakeWorker() } });

  await flush();
  assert.deepEqual(waiting.messages, [{ type: 'activate-update' }]);
  assert.equal(await state(client.ready), PENDING);

  client.controllerChange();

  assert.deepEqual(client.reloads, [true]);
  assert.equal(client.store.get('ourmoney.shell_reload.4242'), '1');
  assert.equal(client.controllerListeners(), 0);
  assert.equal(await state(client.ready), PENDING);
  // A second controllerchange does not reload again.
  client.controllerChange();
  assert.deepEqual(client.reloads, [true]);
});

test('a waiting build older than the page (two deploys since the last '
  + 'start): the reload guard names the waiting build, so the newest one '
  + 'still takes over after the reload', async () => {
  const older = fakeWorker('https://ourmoney.example/sw.js?v=4141');
  const client = loadClient({ register: { waiting: older, active: fakeWorker() } });
  await flush();

  client.controllerChange();

  assert.deepEqual(client.reloads, [true]);
  assert.equal(client.store.get('ourmoney.shell_reload.4141'), '1');
  assert.equal(client.store.has('ourmoney.shell_reload.4242'), false);

  // After the reload, this page's build is the one waiting: it takes over too.
  const newest = fakeWorker('https://ourmoney.example/sw.js?v=4242');
  loadClient({
    register: { waiting: newest, active: fakeWorker() },
    session: Object.fromEntries(client.store),
  });
  await flush();
  assert.deepEqual(newest.messages, [{ type: 'activate-update' }]);
});

test('no takeover within 3 s (another window is open): the old build runs', async () => {
  const waiting = fakeWorker();
  const client = loadClient({ register: { waiting, active: fakeWorker() } });
  await flush();

  client.fireTimers(3000);

  assert.equal(await state(client.ready), 'resolved');
  assert.deepEqual(client.reloads, []);
  assert.equal(client.controllerListeners(), 0);
});

test('after one reload for this build it never reloads again', async () => {
  const waiting = fakeWorker();
  const client = loadClient({
    register: { waiting, active: fakeWorker() },
    session: { 'ourmoney.shell_reload.4242': '1' },
  });

  assert.equal(await state(client.ready), 'resolved');
  assert.deepEqual(waiting.messages, []);
  assert.deepEqual(client.reloads, []);
});

test('without sessionStorage (private mode) the takeover still works', async () => {
  const client = loadClient({
    register: { waiting: fakeWorker(), active: fakeWorker() },
    sessionThrows: true,
  });
  await flush();

  client.controllerChange();

  assert.deepEqual(client.reloads, [true]);
  assert.equal(await state(client.ready), PENDING);
});

test('a waiting worker without an active one (first install) is not pushed', async () => {
  const waiting = fakeWorker();
  const client = loadClient({ register: { waiting } });

  assert.equal(await state(client.ready), 'resolved');
  assert.deepEqual(waiting.messages, []);
});

test('when register fails, Flutter starts', async () => {
  const client = loadClient({ register: new Error('SecurityError') });

  assert.equal(await state(client.ready), 'resolved');
});

test('when register throws, Flutter starts', async () => {
  const client = loadClient({
    register: () => {
      throw new Error('not allowed');
    },
  });

  assert.equal(await state(client.ready), 'resolved');
});

test('when register takes more than 3 s, Flutter starts, and a late '
  + 'waiting build is not activated under it', async () => {
  let answer;
  const late = new Promise((resolve) => {
    answer = resolve;
  });
  const waiting = fakeWorker();
  const client = loadClient({ register: () => late });
  assert.equal(await state(client.ready), PENDING);

  client.fireTimers(3000);
  assert.equal(await state(client.ready), 'resolved');

  answer({ waiting, active: fakeWorker() });
  await flush();
  assert.deepEqual(waiting.messages, []);
  assert.deepEqual(client.reloads, []);
});

test('after the first frame the loaded files go to the active worker', async () => {
  const active = fakeWorker();
  const resources = [
    'https://ourmoney.example/canvaskit/canvaskit.wasm',
    'https://www.gstatic.com/firebasejs/12.0.0/firebase-app.js',
  ];
  const client = loadClient({ register: { active }, resources });
  await state(client.ready);

  client.firstFrame();
  client.resolveReady({ active });
  await flush();

  assert.deepEqual(active.messages, [{ type: 'cache-urls', urls: resources }]);
});

test('the first frame before any active worker sends nothing', async () => {
  const installing = fakeWorker();
  const client = loadClient({ register: { installing } });
  await state(client.ready);

  client.firstFrame();
  client.resolveReady({ installing, active: null });
  await flush();

  assert.deepEqual(installing.messages, []);
});

// The S7 button on web (Story 1.10): window.ourMoneyUpdate() and the next
// page load it asks for.

const UPDATE_KEY = 'ourmoney.update_requested';

test('ourMoneyUpdate exists without a build id: it marks the next load and '
  + 'reloads', async () => {
  const client = loadClient({ build: 'null /* note */' });

  assert.equal(client.hasUpdate(), true);
  client.update();

  assert.deepEqual(client.reloads, [true]);
  assert.equal(client.store.get(UPDATE_KEY), '1');
});

test('ourMoneyUpdate exists without service worker support', async () => {
  const client = loadClient({ serviceWorker: false });

  client.update();

  assert.deepEqual(client.reloads, [true]);
  assert.equal(client.store.get(UPDATE_KEY), '1');
});

test('ourMoneyUpdate without sessionStorage (private mode) still reloads', async () => {
  const client = loadClient({ sessionThrows: true });

  client.update();

  assert.deepEqual(client.reloads, [true]);
});

test('the update mark is removed as soon as it is read, so it counts for one '
  + 'load only', async () => {
  for (const options of [
    { build: 'null /* note */' },
    { register: { active: fakeWorker() } },
  ]) {
    const client = loadClient({ ...options, session: { [UPDATE_KEY]: '1' } });

    assert.equal(await state(client.ready), 'resolved');
    assert.equal(client.store.has(UPDATE_KEY), false);
  }
});

test('asked for an update with a waiting build: it takes over even after an '
  + 'earlier reload for that build', async () => {
  const waiting = fakeWorker();
  const client = loadClient({
    register: { waiting, active: fakeWorker() },
    session: { [UPDATE_KEY]: '1', 'ourmoney.shell_reload.4242': '1' },
  });
  await flush();

  assert.deepEqual(waiting.messages, [{ type: 'activate-update' }]);
  assert.equal(await state(client.ready), PENDING);
  client.controllerChange();

  assert.deepEqual(client.reloads, [true]);
  assert.equal(client.store.has(UPDATE_KEY), false);
  assert.equal(await state(client.ready), PENDING);
});

test('asked for an update while the new build installs: waits for it, then '
  + 'it takes over', async () => {
  const installing = fakeWorker('https://ourmoney.example/sw.js?v=4242', 'installing');
  const registration = { installing, active: fakeWorker() };
  const client = loadClient({ register: registration, session: { [UPDATE_KEY]: '1' } });
  await flush();

  // Flutter does not start on the old build while the new one installs,
  // and the 3 s register timer no longer applies.
  client.fireTimers(3000);
  assert.equal(await state(client.ready), PENDING);
  assert.equal(client.timers.some((t) => t.ms === 15000 && !t.cleared), true);

  registration.waiting = installing;
  registration.installing = null;
  installing.setState('installed');
  await flush();

  assert.deepEqual(installing.messages, [{ type: 'activate-update' }]);
  assert.equal(installing.stateListeners(), 0);
  client.controllerChange();
  assert.deepEqual(client.reloads, [true]);
  assert.equal(await state(client.ready), PENDING);
});

test('asked for an update, the new build installs past 15 s: the old build '
  + 'runs', async () => {
  const installing = fakeWorker(undefined, 'installing');
  const client = loadClient({
    register: { installing, active: fakeWorker() },
    session: { [UPDATE_KEY]: '1' },
  });
  await flush();
  assert.equal(await state(client.ready), PENDING);

  client.fireTimers(15000);

  assert.equal(await state(client.ready), 'resolved');
  assert.deepEqual(installing.messages, []);
  assert.deepEqual(client.reloads, []);
  // Only the announcement of the new build still waits for it.
  assert.equal(installing.stateListeners(), 1);
});

test('asked for an update, the new build fails to install: the old build runs', async () => {
  const installing = fakeWorker(undefined, 'installing');
  const client = loadClient({
    register: { installing, active: fakeWorker() },
    session: { [UPDATE_KEY]: '1' },
  });
  await flush();

  installing.setState('redundant');

  assert.equal(await state(client.ready), 'resolved');
  assert.deepEqual(installing.messages, []);
  assert.deepEqual(client.reloads, []);
});

test('without the update mark, a build installing in the background does not '
  + 'hold up the start', async () => {
  const installing = fakeWorker(undefined, 'installing');
  const client = loadClient({ register: { installing, active: fakeWorker() } });

  assert.equal(await state(client.ready), 'resolved');
  // Only the announcement of the new build waits for it.
  assert.equal(installing.stateListeners(), 1);
  assert.deepEqual(client.reloads, []);
});

test('asked for an update, register answers after 3 s but within 15 s: the '
  + 'start still waits for it and the new build takes over', async () => {
  let answer;
  const late = new Promise((resolve) => {
    answer = resolve;
  });
  const client = loadClient({ register: () => late, session: { [UPDATE_KEY]: '1' } });
  await flush();

  // No 3 s register timer: only the 15 s one.
  assert.equal(client.timers.some((t) => t.ms === 3000), false);
  client.fireTimers(3000);
  assert.equal(await state(client.ready), PENDING);

  const waiting = fakeWorker();
  answer({ waiting, active: fakeWorker() });
  await flush();

  assert.deepEqual(waiting.messages, [{ type: 'activate-update' }]);
  client.controllerChange();
  assert.deepEqual(client.reloads, [true]);
  assert.equal(await state(client.ready), PENDING);
});

test('a new build that finishes installing while the old one runs is '
  + 'announced once', async () => {
  const active = fakeWorker('https://app.test/sw.js?v=1');
  const next = fakeWorker('https://app.test/sw.js?v=4242', 'installing');
  const registration = { active, installing: next, waiting: null };
  const client = loadClient({ register: registration });
  assert.equal(await state(client.ready), 'resolved');
  assert.equal(client.updateReady(), false);
  registration.installing = null;
  registration.waiting = next;
  next.setState('installed');
  await flush();
  assert.equal(client.updateReady(), true);
  assert.deepEqual(client.events, ['ourmoney-update-ready']);
  assert.equal(client.reloads.length, 0);
});

test('the first install is not announced as an update', async () => {
  const worker = fakeWorker('https://app.test/sw.js?v=4242', 'installing');
  const client = loadClient({ register: { active: null, installing: worker } });
  await client.ready;
  worker.setState('installed');
  await flush();
  assert.equal(client.updateReady(), false);
});

test('shown again after 5 minutes, the app installs and announces a newer '
  + 'build', async () => {
  const active = fakeWorker('https://app.test/sw.js?v=4242');
  const registration = { active, installing: null, waiting: null };
  const client = loadClient({ register: registration, latestBuild: '5000' });
  await client.ready;
  client.firstFrame();
  client.resolveReady(registration);
  client.show(60 * 1000);
  await flush();
  assert.equal(client.fetches.length, 0);
  registration.waiting = fakeWorker('https://app.test/sw.js?v=5000', 'installed');
  client.show(5 * 60 * 1000);
  await flush();
  await flush();
  assert.deepEqual(client.fetches, [{ url: './', cache: 'no-store' }]);
  assert.equal(client.registerCalls.at(-1).url, 'sw.js?v=5000');
  assert.equal(client.updateReady(), true);
});

test('shown again on the newest build or offline: nothing happens', async () => {
  for (const latestBuild of ['4242', null]) {
    const registration = { active: fakeWorker('https://app.test/sw.js?v=4242') };
    const client = loadClient({ register: registration, latestBuild });
    await client.ready;
    client.firstFrame();
    client.resolveReady(registration);
    client.show(10 * 60 * 1000);
    await flush();
    await flush();
    assert.equal(client.fetches.length, 1);
    assert.equal(client.registerCalls.length, 1);
    assert.equal(client.updateReady(), false);
  }
});
