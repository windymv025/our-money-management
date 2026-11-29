{{flutter_js}}
{{flutter_build_config}}

// Story 1.9: Flutter starts once sw_client.js knows which build runs (it may
// switch to a newer build and reload first). No service worker settings are
// passed, so Flutter's own service worker is never registered; sw.js caches
// the app shell instead. CanvasKit comes from this origin, so sw.js can
// cache it.
(window.ourMoneyShellReady || Promise.resolve()).then(function () {
  _flutter.loader.load({
    config: {
      canvasKitBaseUrl: 'canvaskit/',
    },
  });
});
