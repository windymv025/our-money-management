// Cloudflare Worker in front of the web app (AD-18): it serves the Firebase
// sign-in helper pages from the app's own address.
//
// Firebase keeps those pages on `<project>.firebaseapp.com`, which some
// networks in Vietnam block by DNS, so Google sign-in failed there. The app's
// `authDomain` is its own address instead, and this Worker fetches the pages
// from Firebase:
// https://firebase.google.com/docs/auth/web/redirect-best-practices (option 3)
//
// `run_worker_first` in wrangler.jsonc and wrangler.prod.jsonc sends only the
// paths below here; every other request gets the static files without
// running this code.

/** The only paths fetched from Firebase. */
const PROXIED_PATHS = ['/__/auth/', '/__/firebase/'];

/** Request headers passed on. Cookies and credentials never are. */
const PASSED_HEADERS = ['accept', 'accept-language', 'content-type'];

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (!PROXIED_PATHS.some((path) => url.pathname.startsWith(path))) {
      return env.ASSETS.fetch(request);
    }
    if (!['GET', 'HEAD', 'POST'].includes(request.method)) {
      return new Response(null, { status: 405 });
    }

    // The host is fixed by the configuration, never by the request.
    const target = new URL(`https://${env.FIREBASE_AUTH_HOST}`);
    target.pathname = url.pathname;
    target.search = url.search;

    const headers = new Headers();
    for (const name of PASSED_HEADERS) {
      const value = request.headers.get(name);
      if (value !== null) headers.set(name, value);
    }
    const answer = await fetch(target, {
      method: request.method,
      headers,
      body: request.method === 'POST' ? await request.arrayBuffer() : undefined,
      redirect: 'manual',
    });
    const response = new Response(answer.body, answer);
    response.headers.delete('set-cookie');
    return response;
  },
};
