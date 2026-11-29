// Registers the app shell service worker (sw.js) for this build and tells
// flutter_bootstrap.js when Flutter may start (Story 1.9, AD-18).
//
// `window.ourMoneyShellReady` is a Promise that never rejects:
// - No build id (`flutter run`, `flutter drive`) or no service worker
//   support: nothing is registered and it resolves at once.
// - A newer build was installed in the background during an earlier visit
//   (the registration has a waiting and an active worker): it asks the
//   waiting worker to take over and, once it controls this page, reloads
//   the page once, so this start runs the new build from start to end. The
//   Promise then never resolves (the page is going away). Without a
//   takeover within 3 seconds (another window is open), it resolves and the
//   old build runs.
// - Otherwise, or when registering fails or takes more than 3 seconds, it
//   resolves and the cached build runs; a new build installs in the
//   background and runs at the next start.
//
// After Flutter's first frame, the files the page loaded (CanvasKit, fonts,
// Firebase JS SDK) are sent to the active worker to be cached.
(function () {
  'use strict';

  var REGISTER_TIMEOUT_MS = 3000;
  var ACTIVATE_TIMEOUT_MS = 3000;
  var RELOAD_KEY_PREFIX = 'ourmoney.shell_reload.';

  function readSession(key) {
    try {
      return window.sessionStorage.getItem(key);
    } catch (_) {
      return null;
    }
  }

  function writeSession(key) {
    try {
      window.sessionStorage.setItem(key, '1');
    } catch (_) {
      // Private mode: the reload still happens, only without the guard.
    }
  }

  function loadedUrls() {
    try {
      return window.performance
        .getEntriesByType('resource')
        .map(function (entry) {
          return entry.name;
        });
    } catch (_) {
      return [];
    }
  }

  function reportLoadedUrls(container) {
    Promise.resolve(container.ready)
      .then(function (registration) {
        if (registration && registration.active) {
          registration.active.postMessage({
            type: 'cache-urls',
            urls: loadedUrls(),
          });
        }
      })
      .catch(function () {});
  }

  // The build id of a worker (the `v` of its script URL), or [fallback].
  function buildOf(worker, fallback) {
    try {
      return new URL(worker.scriptURL).searchParams.get('v') || fallback;
    } catch (_) {
      return fallback;
    }
  }

  // Resolves with true when the page is reloading into the new build.
  function activateWaiting(container, registration, build) {
    // Keyed on the waiting build, which can be older than this page's build
    // (two deploys since the last start): the next one still gets its turn.
    var key = RELOAD_KEY_PREFIX + buildOf(registration.waiting, build);
    // Already reloaded once for this build: never loop.
    if (readSession(key)) return Promise.resolve(false);
    return new Promise(function (resolve) {
      var done = false;
      var timer;
      function finish(reloading) {
        if (done) return;
        done = true;
        clearTimeout(timer);
        container.removeEventListener('controllerchange', onControllerChange);
        resolve(reloading);
      }
      function onControllerChange() {
        if (done) return;
        writeSession(key);
        try {
          window.location.reload();
        } catch (_) {
          finish(false);
          return;
        }
        finish(true);
      }
      timer = setTimeout(function () {
        finish(false);
      }, ACTIVATE_TIMEOUT_MS);
      container.addEventListener('controllerchange', onControllerChange);
      try {
        registration.waiting.postMessage({ type: 'activate-update' });
      } catch (_) {
        finish(false);
      }
    });
  }

  function shellReady() {
    var build = window.ourMoneyBuild;
    var container = window.navigator && window.navigator.serviceWorker;
    if (build === null || build === undefined || !container) {
      return Promise.resolve();
    }
    build = String(build);
    window.addEventListener('flutter-first-frame', function () {
      reportLoadedUrls(container);
    });
    return new Promise(function (resolve) {
      var settled = false;
      function start() {
        if (settled) return;
        settled = true;
        resolve();
      }
      var timer = setTimeout(start, REGISTER_TIMEOUT_MS);
      var registering;
      try {
        registering = container.register(
          'sw.js?v=' + encodeURIComponent(build),
          { updateViaCache: 'none' },
        );
      } catch (_) {
        clearTimeout(timer);
        start();
        return;
      }
      Promise.resolve(registering).then(
        function (registration) {
          // Too late: Flutter runs already, never switch builds under it.
          if (settled) return;
          clearTimeout(timer);
          if (registration && registration.waiting && registration.active) {
            activateWaiting(container, registration, build).then(
              function (reloading) {
                if (!reloading) start();
              },
            );
          } else {
            start();
          }
        },
        function () {
          clearTimeout(timer);
          start();
        },
      );
    });
  }

  var ready;
  try {
    ready = shellReady();
  } catch (_) {
    ready = Promise.resolve();
  }
  window.ourMoneyShellReady = ready;
})();
