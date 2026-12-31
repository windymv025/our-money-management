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
//
// `window.ourMoneyUpdate()` (Story 1.10, the S7 button on web) always
// exists, with or without a build id or service worker support: it marks
// the next page load as asked for by the user (`sessionStorage`
// `ourmoney.update_requested`) and reloads the page. That load reads the
// mark and removes it at once, then waits up to 15 seconds (not 3) for
// the registration, so a slow connection does not use up the mark on the
// old build, and:
// - a waiting new build takes over as above, even if this tab reloaded for
//   that build before;
// - a new build still installing (the reload is what registered it, as
//   `sw.js?v=<new build id>`) is waited for, up to 15 seconds, then takes
//   over the same way; if it fails or takes longer, the old build runs;
// - otherwise the start goes on as above.
//
// While the app runs, `window.ourMoneyUpdateReady` turns true, and the
// event `ourmoney-update-ready` fires, once a build other than the running
// one is installed and waiting: the app then offers "Cập nhật". An
// installed app that is only brought back to the front loads no page, so
// each time it is shown, and every 30 minutes, at most once in 5 minutes,
// the newest build id is read from index.html and that build is installed.
(function () {
  'use strict';

  var REGISTER_TIMEOUT_MS = 3000;
  var ACTIVATE_TIMEOUT_MS = 3000;
  var INSTALL_TIMEOUT_MS = 15000;
  var CHECK_INTERVAL_MS = 30 * 60 * 1000;
  var CHECK_THROTTLE_MS = 5 * 60 * 1000;
  var RELOAD_KEY_PREFIX = 'ourmoney.shell_reload.';
  var UPDATE_KEY = 'ourmoney.update_requested';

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

  // Reads [key] and removes it, so it counts for one page load only.
  function takeSession(key) {
    var value = readSession(key);
    try {
      window.sessionStorage.removeItem(key);
    } catch (_) {
      // Private mode: nothing was stored either.
    }
    return value;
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
  // [requested]: the user asked for the update (S7), so the reload guard
  // below does not apply.
  function activateWaiting(container, registration, build, requested) {
    if (!registration.waiting) return Promise.resolve(false);
    // Keyed on the waiting build, which can be older than this page's build
    // (two deploys since the last start): the next one still gets its turn.
    var key = RELOAD_KEY_PREFIX + buildOf(registration.waiting, build);
    // Already reloaded once for this build: never loop.
    if (!requested && readSession(key)) return Promise.resolve(false);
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

  // Resolves with true once [worker] is installed (waiting), false when it
  // fails (redundant) or takes longer than [timeoutMs] (0: no limit).
  function whenInstalled(worker, timeoutMs) {
    return new Promise(function (resolve) {
      var done = false;
      var timer;
      function finish(installed) {
        if (done) return;
        done = true;
        clearTimeout(timer);
        try {
          worker.removeEventListener('statechange', onStateChange);
        } catch (_) {
          // Nothing to remove.
        }
        resolve(installed);
      }
      function onStateChange() {
        if (worker.state === 'installed') finish(true);
        else if (worker.state === 'redundant') finish(false);
      }
      if (timeoutMs) {
        timer = setTimeout(function () {
          finish(false);
        }, timeoutMs);
      }
      try {
        worker.addEventListener('statechange', onStateChange);
      } catch (_) {
        finish(false);
        return;
      }
      onStateChange();
    });
  }

  // Tells the app once a build other than the active one is waiting.
  function announceWhenReady(registration) {
    if (!registration || !registration.active) return;
    if (registration.waiting) {
      if (window.ourMoneyUpdateReady) return;
      window.ourMoneyUpdateReady = true;
      try {
        window.dispatchEvent(new Event('ourmoney-update-ready'));
      } catch (_) {
        // The start must go on; the app still reads the flag.
      }
    } else if (registration.installing) {
      whenInstalled(registration.installing, 0).then(function (installed) {
        if (installed && registration.waiting) announceWhenReady(registration);
      });
    }
  }

  // Looks for a newer build each time the app is shown and every 30 minutes.
  function watchForUpdates(container) {
    var lastCheck = Date.now();
    function check() {
      if (window.ourMoneyUpdateReady) return;
      if (document.visibilityState !== 'visible') return;
      if (Date.now() - lastCheck < CHECK_THROTTLE_MS) return;
      lastCheck = Date.now();
      Promise.all([fetch('./', { cache: 'no-store' }), container.ready])
        .then(function (results) {
          if (!results[0].ok) return null;
          return results[0].text().then(function (html) {
            var match = /ourMoneyBuild\s*=\s*"([^"]+)"/.exec(html);
            var active = results[1].active;
            if (!match || !active || buildOf(active) === match[1]) return null;
            return container
              .register('sw.js?v=' + encodeURIComponent(match[1]), {
                updateViaCache: 'none',
              })
              .then(announceWhenReady);
          });
        })
        .catch(function () {
          // Offline or the host failed: the next check tries again.
        });
    }
    document.addEventListener('visibilitychange', check);
    setInterval(check, CHECK_INTERVAL_MS);
  }

  function shellReady() {
    var requested = takeSession(UPDATE_KEY) !== null;
    var build = window.ourMoneyBuild;
    var container = window.navigator && window.navigator.serviceWorker;
    if (build === null || build === undefined || !container) {
      return Promise.resolve();
    }
    build = String(build);
    window.addEventListener('flutter-first-frame', function () {
      reportLoadedUrls(container);
      watchForUpdates(container);
    });
    return new Promise(function (resolve) {
      var settled = false;
      function start() {
        if (settled) return;
        settled = true;
        resolve();
      }
      var timer = setTimeout(
        start,
        requested ? INSTALL_TIMEOUT_MS : REGISTER_TIMEOUT_MS,
      );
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
          announceWhenReady(registration);
          // Too late: Flutter runs already, never switch builds under it.
          if (settled) return;
          clearTimeout(timer);
          function startUnlessReloading(reloading) {
            if (!reloading) start();
          }
          if (registration && registration.waiting && registration.active) {
            activateWaiting(container, registration, build, requested).then(
              startUnlessReloading,
            );
          } else if (
            requested &&
            registration &&
            registration.installing &&
            registration.active
          ) {
            // The reload asked for by S7 registered the new build: wait for
            // it to install, then switch to it.
            whenInstalled(registration.installing, INSTALL_TIMEOUT_MS)
              .then(function (installed) {
                if (!installed) return false;
                return activateWaiting(container, registration, build, true);
              })
              .then(startUnlessReloading, function () {
                start();
              });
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

  // S7 on web: reload into the newest build (see the top of this file).
  window.ourMoneyUpdate = function () {
    writeSession(UPDATE_KEY);
    window.location.reload();
  };

  var ready;
  try {
    ready = shellReady();
  } catch (_) {
    ready = Promise.resolve();
  }
  window.ourMoneyShellReady = ready;
})();
