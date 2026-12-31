// OurMoney app shell service worker (Story 1.9, AD-18).
//
// One cache per build, `ourmoney-shell-<build id>`. The build id comes from
// the `v` query parameter that sw_client.js puts on this script's URL
// (`flutter build web` makes a new id on every build).
//
// - install: caches the app shell. The required files must all load, or the
//   new build is not installed and the old one keeps running; the optional
//   ones (fonts, icons, and every URL the earlier build had cached) are
//   best effort. No skipWaiting here: a new build waits until the page asks
//   for it (`activate-update`) at the next start, before Flutter runs.
// - activate: deletes the caches of other builds (except a newer one still
//   installing or waiting), then controls open pages.
// - fetch: page loads go to the network first (so index.html always knows
//   the newest build id) and fall back to the cached shell when offline or
//   slow. The app's own files and the immutable CDN files come from the
//   cache first. The static privacy policy (`/privacy`, `/privacy/...`,
//   Story 5.5) is never answered with the shell: the browser loads it.
//   Everything else (Firestore, Auth, App Check, Sentry, ...) is left to the
//   browser.
// - message: `cache-urls` adds the files the page loaded (CanvasKit, fonts,
//   Firebase JS SDK); `activate-update` activates a waiting build, but only
//   when no other window would end up running a mix of two builds.
'use strict';

/** Prefix of every app shell cache; other caches are never touched. */
const CACHE_PREFIX = 'ourmoney-shell-';

/** Files the shell cannot start without, relative to this script. */
const REQUIRED_URLS = [
  './',
  'flutter_bootstrap.js',
  'sw_client.js',
  'main.dart.js',
  'manifest.json',
  'assets/AssetManifest.bin.json',
  'assets/FontManifest.json',
];

/**
 * What a browser on Chromium runs instead of main.dart.js (`flutter build
 * web --wasm`): without these files a new build would not start offline.
 * Other browsers run main.dart.js.
 */
const WASM_URLS = [
  'main.dart.mjs',
  'main.dart.wasm',
  'canvaskit/skwasm.js',
  'canvaskit/skwasm.wasm',
];

/** Whether this browser is on Chromium, which Flutter gives the Wasm build. */
function runsWasm() {
  return /\bChrome\//.test((self.navigator || {}).userAgent || '');
}

/** Other files worth having offline, relative to this script. */
const OPTIONAL_URLS = ['favicon.png', 'icons/apple-touch-icon.png'];

/** Cross-origin files that never change under one URL, so they are cached. */
const IMMUTABLE_CDN_PREFIXES = [
  'https://www.gstatic.com/firebasejs/',
  'https://fonts.gstatic.com/',
];

/** How long a page load waits for the network before using the cache. */
const NAVIGATION_TIMEOUT_MS = 3000;

/**
 * How long a best-effort fetch may take. A fetch that hangs would keep this
 * worker busy, and Chrome holds back a waiting build until the active one
 * is idle.
 */
const OPTIONAL_FETCH_TIMEOUT_MS = 10000;

/** At most this many URLs are taken from one `cache-urls` message. */
const MAX_REPORTED_URLS = 500;

/** The build id in the `v` parameter of a worker script URL. */
function versionOf(scriptUrl) {
  return new URL(scriptUrl).searchParams.get('v') || 'unversioned';
}

const VERSION = versionOf(self.location.href);
const CACHE_NAME = CACHE_PREFIX + VERSION;
const SHELL_URL = resolveUrl('./');
const WORKER_PATH = new URL('sw.js', self.location.href).pathname;
const TIMED_OUT = Symbol('timed out');

/** Path of the static privacy policy page, which is not the app. */
const PRIVACY_PATH = new URL('privacy', self.location.href).pathname;

/** Whether [pathname] is the privacy policy page or below it. */
function isPrivacyPage(pathname) {
  return pathname === PRIVACY_PATH || pathname.startsWith(PRIVACY_PATH + '/');
}

/** [path] resolved against this script's URL. */
function resolveUrl(path) {
  return new URL(path, self.location.href).href;
}

function isImmutableCdn(href) {
  return IMMUTABLE_CDN_PREFIXES.some((prefix) => href.startsWith(prefix));
}

/**
 * Whether the URL may be served from and stored in the shell cache: this
 * origin (except `/__/` and this script) or an immutable CDN.
 */
function isCacheable(href) {
  let url;
  try {
    url = new URL(href);
  } catch (_) {
    return false;
  }
  if (url.origin === self.location.origin) {
    return (
      (url.protocol === 'https:' || url.protocol === 'http:') &&
      !url.pathname.startsWith('/__/') &&
      url.pathname !== WORKER_PATH
    );
  }
  return isImmutableCdn(url.href);
}

/** Whether a response for [href] may be stored. */
function isStorable(href, response) {
  if (!response) return false;
  if (response.ok) return true;
  return isImmutableCdn(href) && response.type === 'opaque';
}

/**
 * The response without its redirect flag: a redirected response cannot
 * answer a page load.
 */
async function storableCopy(response) {
  if (!response.redirected) return response;
  return new Response(await response.blob(), {
    status: response.status,
    statusText: response.statusText,
    headers: response.headers,
  });
}

/** Fetches a CDN file with CORS when the CDN allows it, opaque otherwise. */
async function fetchCdn(url) {
  try {
    return await fetch(url, { mode: 'cors', credentials: 'omit' });
  } catch (_) {
    return fetch(url, { mode: 'no-cors', credentials: 'omit' });
  }
}

/** [promise], or a rejection after OPTIONAL_FETCH_TIMEOUT_MS. */
function withTimeout(promise) {
  let timer;
  const timeout = new Promise((_, reject) => {
    timer = setTimeout(
      () => reject(new Error('timed out')),
      OPTIONAL_FETCH_TIMEOUT_MS,
    );
  });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(timer));
}

/**
 * Adds [url] to [cache] unless it is there already or may not be cached.
 * Never throws. [init] is used for files of this origin.
 */
async function addIfMissing(cache, url, init) {
  try {
    if (!isCacheable(url)) return;
    if (await cache.match(url)) return;
    const response = await withTimeout(
      isImmutableCdn(url) ? fetchCdn(url) : fetch(url, init),
    );
    if (isStorable(url, response)) {
      await cache.put(url, await storableCopy(response));
    }
  } catch (_) {
    // Optional: a file that does not load now is fetched when needed.
  }
}

/** The JSON of [path] in [cache], or null. */
async function cachedJson(cache, path) {
  try {
    const response = await cache.match(resolveUrl(path));
    if (!response) return null;
    return await response.clone().json();
  } catch (_) {
    // A missing file can come back as index.html (single-page fallback).
    return null;
  }
}

/** The font files listed in the cached `FontManifest.json`. */
async function fontUrls(cache) {
  const manifest = await cachedJson(cache, 'assets/FontManifest.json');
  if (!Array.isArray(manifest)) return [];
  const urls = [];
  for (const family of manifest) {
    const fonts = family && Array.isArray(family.fonts) ? family.fonts : [];
    for (const font of fonts) {
      if (font && typeof font.asset === 'string') {
        urls.push(resolveUrl('assets/' + font.asset));
      }
    }
  }
  return urls;
}

/** The icons listed in the cached `manifest.json`. */
async function iconUrls(cache) {
  const manifest = await cachedJson(cache, 'manifest.json');
  if (!manifest || !Array.isArray(manifest.icons)) return [];
  const base = resolveUrl('manifest.json');
  const urls = [];
  for (const icon of manifest.icons) {
    if (!icon || typeof icon.src !== 'string') continue;
    try {
      urls.push(new URL(icon.src, base).href);
    } catch (_) {
      // Not a URL: skipped.
    }
  }
  return urls;
}

/**
 * Best-effort files: fonts, icons, and what the other builds' caches hold.
 * Files of this origin are fetched again (a new build may change them);
 * immutable CDN files are copied from the old cache.
 */
async function cacheOptional(cache) {
  const urls = new Set(OPTIONAL_URLS.map(resolveUrl));
  for (const url of await fontUrls(cache)) urls.add(url);
  for (const url of await iconUrls(cache)) urls.add(url);
  for (const name of await caches.keys()) {
    if (!name.startsWith(CACHE_PREFIX) || name === CACHE_NAME) continue;
    try {
      const old = await caches.open(name);
      for (const request of await old.keys()) {
        if (!isCacheable(request.url)) continue;
        if (!isImmutableCdn(request.url)) {
          urls.add(request.url);
          continue;
        }
        if (await cache.match(request.url)) continue;
        const response = await old.match(request);
        if (response) await cache.put(request.url, response);
      }
    } catch (_) {
      // Another build's cache that cannot be read: skipped.
    }
  }
  await Promise.all(
    // Revalidated, not downloaded again: an unchanged file (CanvasKit) is a
    // cheap 304.
    [...urls].map((url) => addIfMissing(cache, url, { cache: 'no-cache' })),
  );
}

async function installShell() {
  // A stale index.html can register the build that is already active: its
  // install would refetch into the live cache (mixing builds) and replace a
  // newer waiting build. Fail it, so both stay as they are.
  const active = self.registration && self.registration.active;
  if (active && versionOf(active.scriptURL) === VERSION) {
    throw new Error(`build ${VERSION} is already active`);
  }
  const cache = await caches.open(CACHE_NAME);
  await Promise.all(
    [...REQUIRED_URLS, ...(runsWasm() ? WASM_URLS : [])].map(async (path) => {
      const url = resolveUrl(path);
      const response = await fetch(url, { cache: 'reload' });
      if (!response || !response.ok) {
        throw new Error(
          `${path} did not load (${response ? response.status : 'no response'})`,
        );
      }
      await cache.put(url, await storableCopy(response));
    }),
  );
  await cacheOptional(cache);
}

async function activateShell() {
  // A newer build may be installing (or waiting) already: its cache is kept,
  // or it would go live with an empty cache and fail offline.
  const keep = new Set([CACHE_NAME]);
  const registration = self.registration || {};
  for (const worker of [registration.installing, registration.waiting]) {
    if (worker) keep.add(CACHE_PREFIX + versionOf(worker.scriptURL));
  }
  const names = await caches.keys();
  await Promise.all(
    names
      .filter((name) => name.startsWith(CACHE_PREFIX) && !keep.has(name))
      .map((name) => caches.delete(name)),
  );
  await self.clients.claim();
}

async function cachedShell() {
  try {
    const cache = await caches.open(CACHE_NAME);
    return (await cache.match(SHELL_URL)) || null;
  } catch (_) {
    return null;
  }
}

/**
 * Network first, so index.html carries the newest build id; the cached
 * shell when the network fails or takes longer than
 * NAVIGATION_TIMEOUT_MS. The network answer is not stored.
 */
async function handleNavigation(request) {
  const network = fetch(request);
  // Handled below; avoids an unhandled rejection when the timer wins.
  network.catch(() => {});
  let timer;
  const timeout = new Promise((resolve) => {
    timer = setTimeout(() => resolve(TIMED_OUT), NAVIGATION_TIMEOUT_MS);
  });
  try {
    const winner = await Promise.race([network, timeout]);
    if (winner !== TIMED_OUT) {
      // A host error: the cached shell does better.
      if (winner.status >= 500) return (await cachedShell()) || winner;
      return winner;
    }
  } catch (_) {
    return (await cachedShell()) || Response.error();
  } finally {
    clearTimeout(timer);
  }
  const cached = await cachedShell();
  if (cached) return cached;
  try {
    return await network;
  } catch (_) {
    return Response.error();
  }
}

/**
 * Cache first; a missing file is fetched and stored when it may be. An
 * opaque entry cannot answer a CORS request, so it counts as missing then.
 */
async function handleCacheFirst(event, request) {
  const cache = await caches.open(CACHE_NAME);
  const cached = await cache.match(request);
  if (cached && !(cached.type === 'opaque' && request.mode === 'cors')) {
    return cached;
  }
  let response;
  try {
    response = await fetch(request);
  } catch (_) {
    return Response.error();
  }
  if (isStorable(request.url, response)) {
    event.waitUntil(cache.put(request, response.clone()).catch(() => {}));
  }
  return response;
}

/** Adds the URLs the page reported, when they may be cached. */
async function cacheReportedUrls(urls) {
  if (!Array.isArray(urls)) return;
  const cache = await caches.open(CACHE_NAME);
  const unique = new Set(
    urls
      .filter((url) => typeof url === 'string')
      .slice(0, MAX_REPORTED_URLS),
  );
  await Promise.all([...unique].map((url) => addIfMissing(cache, url)));
}

/**
 * Activates this (waiting) build only when at most one window is open, so
 * no other window keeps running the old build against the new cache.
 */
async function activateUpdate() {
  const windows = await self.clients.matchAll({
    type: 'window',
    includeUncontrolled: true,
  });
  if (windows.length <= 1) await self.skipWaiting();
}

self.addEventListener('install', (event) => {
  event.waitUntil(installShell());
});

self.addEventListener('activate', (event) => {
  event.waitUntil(activateShell());
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  // The page asks the host which build is the newest (sw_client.js).
  if (request.cache === 'no-store') return;
  const pathname = new URL(request.url).pathname;
  if (pathname.startsWith('/__/')) return;
  // The policy page goes to the network as it is, never to the app shell.
  if (isPrivacyPage(pathname)) return;
  if (request.mode === 'navigate') {
    event.respondWith(handleNavigation(request));
    return;
  }
  if (!isCacheable(request.url)) return;
  event.respondWith(handleCacheFirst(event, request));
});

self.addEventListener('message', (event) => {
  const data = event.data;
  if (!data || typeof data !== 'object') return;
  if (data.type === 'cache-urls') {
    event.waitUntil(cacheReportedUrls(data.urls));
  } else if (data.type === 'activate-update') {
    event.waitUntil(activateUpdate());
  }
});
