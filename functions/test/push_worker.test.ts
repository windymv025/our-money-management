// Tests of the Web Push side of the web reminder (Story 12.3): the FCM request
// `sendDueReminders` builds, and the worker `web/push/sw.js` that shows it and
// opens the expense form on tap. The worker is plain browser JavaScript, so it
// runs here in a `vm` sandbox with a stub of `self`.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, it } from 'node:test';
import vm from 'node:vm';

import { buildFcmMessage } from '../src/commands/send_due_reminders.ts';

const ORIGIN = 'https://app.test';
const WORKER = readFileSync(new URL('../../web/push/sw.js', import.meta.url), 'utf8');

interface Shown {
  readonly title: string;
  readonly options: { body?: string; tag?: string; data?: { announcement_id?: string; route?: unknown } };
}

interface Harness {
  readonly handlers: Map<string, (event: unknown) => void>;
  readonly shown: Shown[];
  readonly opened: string[];
  readonly navigated: string[];
}

/** Loads the worker with `windows` as the open windows (their URLs). */
function load(windows: { url: string; canNavigate: boolean }[] = []): Harness {
  const handlers = new Map<string, (event: unknown) => void>();
  const shown: Shown[] = [];
  const opened: string[] = [];
  const navigated: string[] = [];
  const clients = windows.map((window) => {
    const client = {
      url: window.url,
      navigate: (url: string) => {
        if (!window.canNavigate) return Promise.reject(new Error('not controlled'));
        navigated.push(url);
        return Promise.resolve(client);
      },
      focus: () => Promise.resolve(client),
    };
    return client;
  });
  const self = {
    location: { origin: ORIGIN },
    addEventListener: (type: string, handler: (event: unknown) => void) => handlers.set(type, handler),
    skipWaiting: () => {},
    registration: {
      showNotification: (title: string, options: Shown['options']) => {
        shown.push({ title, options });
        return Promise.resolve();
      },
    },
    clients: {
      claim: () => Promise.resolve(),
      matchAll: () => Promise.resolve(clients),
      openWindow: (url: string) => {
        opened.push(url);
        return Promise.resolve(null);
      },
    },
  };
  vm.runInNewContext(WORKER, { self, URL });
  return { handlers, shown, opened, navigated };
}

/** Fires [type] on the worker and waits for the work it hands to `waitUntil`. */
async function fire(harness: Harness, type: string, event: Record<string, unknown>): Promise<void> {
  const work: Promise<unknown>[] = [];
  const handler = harness.handlers.get(type);
  assert.ok(handler !== undefined, `the worker listens to ${type}`);
  handler({ ...event, waitUntil: (promise: Promise<unknown>) => work.push(promise) });
  await Promise.all(work);
}

const pushOf = (payload: unknown): Record<string, unknown> => ({
  data: { json: () => payload },
});

describe('the FCM request of a reminder', () => {
  it('is data only, so the push worker shows it, and has no amount or name field', () => {
    const message = buildFcmMessage({ token: 'tok', title: 'Time to record', body: 'Take a moment.' });
    assert.deepEqual(message, {
      token: 'tok',
      data: { title: 'Time to record', body: 'Take a moment.' },
      webpush: { headers: { TTL: '3600', Urgency: 'normal' } },
    });
    assert.equal('notification' in message, false);
  });
});

describe('web/push/sw.js', () => {
  it('shows the title and body of the data the server sent', async () => {
    const worker = load();
    await fire(worker, 'push', pushOf({ data: { title: 'Đến giờ ghi sổ', body: 'Ghi nhé' } }));
    assert.equal(worker.shown.length, 1);
    assert.equal(worker.shown[0]?.title, 'Đến giờ ghi sổ');
    assert.equal(worker.shown[0]?.options.body, 'Ghi nhé');
    assert.equal(worker.shown[0]?.options.tag, 'daily-reminder');
  });

  it('always shows a notification, with the fallback title when the message is unreadable', async () => {
    const unreadable = [
      { data: null },
      { data: { json: () => { throw new Error('not json'); } } },
      pushOf('text'),
      pushOf(null),
      pushOf({ data: { title: 7, body: [] } }),
    ];
    for (const event of unreadable) {
      const worker = load();
      await fire(worker, 'push', event);
      assert.equal(worker.shown.length, 1);
      assert.equal(worker.shown[0]?.title, 'OurMoney');
    }
  });

  it('cuts a very long text', async () => {
    const worker = load();
    await fire(worker, 'push', pushOf({ data: { title: 'x'.repeat(500), body: 'y'.repeat(500) } }));
    assert.equal(worker.shown[0]?.title.length, 200);
    assert.equal(worker.shown[0]?.options.body?.length, 200);
  });

  it('opens the expense form of the app when it is tapped and no window is open', async () => {
    const worker = load();
    await fire(worker, 'notificationclick', { notification: { close: () => {} } });
    assert.deepEqual(worker.opened, [`${ORIGIN}/transaction/new/expense?source=reminder`]);
  });

  it('takes an open window of the app to the expense form', async () => {
    const worker = load([{ url: `${ORIGIN}/home`, canNavigate: true }]);
    await fire(worker, 'notificationclick', { notification: { close: () => {} } });
    assert.deepEqual(worker.navigated, [`${ORIGIN}/transaction/new/expense?source=reminder`]);
    assert.deepEqual(worker.opened, []);
  });

  it('opens a new window when the open one cannot be navigated, and ignores other sites', async () => {
    const worker = load([
      { url: 'https://other.test/page', canNavigate: true },
      { url: `${ORIGIN}/home`, canNavigate: false },
    ]);
    await fire(worker, 'notificationclick', { notification: { close: () => {} } });
    assert.deepEqual(worker.navigated, []);
    assert.deepEqual(worker.opened, [`${ORIGIN}/transaction/new/expense?source=reminder`]);
  });

  it('never takes the place to open from the message', async () => {
    const worker = load();
    await fire(worker, 'notificationclick', {
      notification: { close: () => {}, data: { location: 'https://evil.test/' } },
    });
    assert.deepEqual(worker.opened, [`${ORIGIN}/transaction/new/expense?source=reminder`]);
  });
});

describe('web/push/sw.js announcements (Story 12.9)', () => {
  const click = async (worker: Harness, data: unknown): Promise<void> =>
    fire(worker, 'notificationclick', { notification: { close: () => {}, data } });

  it('shows an announcement composed in Firebase Console and keeps its id and route for the tap', async () => {
    const worker = load();
    await fire(
      worker,
      'push',
      pushOf({
        notification: { title: 'Tin mới', body: 'Có bản cập nhật' },
        data: { announcement_id: 'news_1', route: '/book' },
      }),
    );
    assert.equal(worker.shown.length, 1);
    assert.equal(worker.shown[0]?.title, 'Tin mới');
    assert.equal(worker.shown[0]?.options.body, 'Có bản cập nhật');
    assert.equal(worker.shown[0]?.options.tag, 'announcement-news_1');
    assert.equal(JSON.stringify(worker.shown[0]?.options.data), '{"announcement_id":"news_1","route":"/book"}');
  });

  it('opens an allowed route of the app on the same origin', async () => {
    for (const route of ['/home', '/book', '/reports', '/accounts']) {
      const worker = load();
      await click(worker, { announcement_id: 'a1', route });
      assert.deepEqual(worker.opened, [`${ORIGIN}${route}`]);
    }
  });

  it('opens Home for a missing route and for any route that is not allowed', async () => {
    const bad: unknown[] = [
      undefined,
      7,
      '',
      'book',
      '/x',
      '/book/extra',
      '/book?x=1',
      '/book?',
      '/home#frag',
      'https://evil.test/book',
      '//evil.test/book',
      '/\\evil.test',
      '/%62ook',
      '/transaction/new/expense',
      'javascript:alert(1)',
    ];
    for (const route of bad) {
      const worker = load();
      await click(worker, { announcement_id: 'a1', route });
      assert.deepEqual(worker.opened, [`${ORIGIN}/home`], `route ${String(route)}`);
    }
  });

  it('opens Home for /plan until the paid-plan screen exists, valid offering or not', async () => {
    for (const route of ['/plan', '/plan?offering=flash_1', '/plan?offering=a b', '/plan?other=1']) {
      const worker = load();
      await click(worker, { announcement_id: 'a1', route });
      assert.deepEqual(worker.opened, [`${ORIGIN}/home`], `route ${route}`);
    }
  });

  it('ignores an announcement id that is not [a-z0-9_-]{1,40}', async () => {
    for (const id of ['Sale', 'a b', '<b>', 'a'.repeat(41), '']) {
      const worker = load();
      await fire(worker, 'push', pushOf({ data: { title: 't', body: 'b', announcement_id: id, route: '/book' } }));
      assert.equal(worker.shown[0]?.options.tag, 'daily-reminder', `id ${id}`);
      assert.equal(worker.shown[0]?.options.data, undefined);
      await click(worker, { announcement_id: id, route: '/book' });
      assert.deepEqual(worker.opened, [`${ORIGIN}/transaction/new/expense?source=reminder`]);
    }
  });

  it('never lets a route move a reminder, which has no announcement id', async () => {
    const worker = load();
    await click(worker, { route: '/book' });
    assert.deepEqual(worker.opened, [`${ORIGIN}/transaction/new/expense?source=reminder`]);
  });
});
