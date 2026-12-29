const { test } = require('node:test');
const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');
const { JWT } = require('google-auth-library');

process.env.JWT_SECRET = 'test-only-secret-never-use-in-production';
const ID = '66666666-6666-4666-8666-666666666666';
JWT.prototype.getAccessToken = async () => ({ token: 'google-access' });

// Two phones for the student, one for the shop owner.
let devices;
const committed = [];
const query = async (sql, values) => {
  if (sql === 'COMMIT') committed.push(true);
  if (/insert into devices/i.test(sql)) devices.set(values[0], values[1]);
  if (/delete from devices/i.test(sql)) devices.delete(values[0]);
  if (/from devices where user_id/i.test(sql)) {
    return { rows: [...devices].filter(([, user]) => user === values[0]).map(([installation_id]) => ({ installation_id })) };
  }
  // Before the shops rule, because this query looks up the owner's shop too.
  if (/update orders/i.test(sql)) return { rows: [{ id: ID, student_id: 'student-1', status: values[0] }] };
  if (/from shops/i.test(sql)) return { rows: [{ id: ID, is_open: true, owner_id: 'owner-1' }] };
  if (/from menu_items/i.test(sql)) return { rows: [{ id: ID, price: '180.00' }] };
  if (/insert into orders/i.test(sql)) return { rows: [{ id: ID, status: 'pending' }] };
  if (/insert into notifications/i.test(sql)) {
    return { rows: [{ user_id: values[0], order_id: values[1], type: values[2], title: values[3], body: values[4] }] };
  }
  return { rows: [] };
};
const dbPath = require.resolve('../src/config/db');
require.cache[dbPath] = { id: dbPath, filename: dbPath, loaded: true, exports: {
  query, connect: async () => ({ query, release() {} }),
}};
const app = require('../src/app');

test('push notifications', async (t) => {
  // Stand in for Firebase; everything else goes to the real server.
  const realFetch = globalThis.fetch;
  let pushes = [];
  let reply = () => new Response('{}');
  t.mock.method(globalThis, 'fetch', async (url, options) => {
    if (!String(url).startsWith('https://fcm.googleapis.com/')) return realFetch(url, options);
    pushes.push({ url, committed: committed.length, auth: options.headers.Authorization, ...JSON.parse(options.body).message });
    return reply(pushes.at(-1));
  });
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const call = async (method, path, body, id, role) => {
    pushes = [];
    committed.length = 0;
    const res = await fetch(`http://127.0.0.1:${server.address().port}/api${path}`, {
      method,
      headers: {
        'Content-Type': 'application/json',
        ...(id && { Authorization: `Bearer ${jwt.sign({ id, role }, process.env.JWT_SECRET)}` }),
      },
      body: JSON.stringify(body),
    });
    await new Promise(resolve => setTimeout(resolve, 20));
    return res.status;
  };
  const move = (status) => call('PATCH', `/orders/${ID}/status`, { status }, 'owner-1', 'shop_owner');
  t.beforeEach(() => {
    devices = new Map([['phone-a', 'student-1'], ['phone-b', 'student-1'], ['shop-phone', 'owner-1']]);
    reply = () => new Response('{}');
    process.env.FIREBASE_SERVICE_ACCOUNT = JSON.stringify({ project_id: 'mealmate', client_email: 'x', private_key: 'x' });
  });

  try {
    await t.test('a phone belongs to whoever signed in on it last', async () => {
      assert.equal(await call('POST', '/notifications/devices', { installation_id: 'phone-a' }), 401);
      assert.equal(await call('POST', '/notifications/devices', { installation_id: '' }, 'student-2', 'student'), 400);
      assert.equal(await call('POST', '/notifications/devices', { installation_id: 'phone-a' }, 'student-2', 'student'), 201);
      assert.equal(devices.get('phone-a'), 'student-2');
    });

    await t.test('students are alerted on every phone, once the change is saved', async () => {
      assert.equal(await move('ready'), 200);
      assert.deepEqual(pushes.map(p => p.fid), ['phone-a', 'phone-b']);
      assert.equal(pushes[0].url, 'https://fcm.googleapis.com/v1/projects/mealmate/messages:send');
      assert.equal(pushes[0].auth, 'Bearer google-access');
      assert.equal(pushes[0].notification.title, 'Order ready');
      assert.deepEqual(pushes[0].data, { type: 'order_ready', order_id: ID });
      assert.equal(pushes[0].committed, 1);
      assert.equal(await move('collected'), 200);
      assert.equal(pushes.length, 0);
    });

    await t.test('owners are alerted about new orders', async () => {
      const order = { shop_id: ID, items: [{ menu_item_id: ID, quantity: 2 }] };
      assert.equal(await call('POST', '/orders', order, 'student-1', 'student'), 201);
      assert.deepEqual(pushes.map(p => p.fid), ['shop-phone']);
      assert.match(pushes[0].notification.body, /LKR 360\.00/);
      assert.equal(pushes[0].committed, 1);
    });

    await t.test('forgets phones that are gone, and survives other failures', async () => {
      const log = t.mock.method(console, 'error', () => {});
      reply = (p) => (p.fid === 'phone-a'
        ? new Response('{"error":{"details":[{"errorCode":"UNREGISTERED"}]}}', { status: 404 })
        : new Response('down', { status: 503 }));
      assert.equal(await move('ready'), 200);
      assert.deepEqual([...devices.keys()], ['phone-b', 'shop-phone']);
      assert.equal(log.mock.callCount(), 1);
    });

    await t.test('does nothing until Firebase is set up', async () => {
      delete process.env.FIREBASE_SERVICE_ACCOUNT;
      assert.equal(await move('ready'), 200);
      assert.equal(pushes.length, 0);
    });
  } finally { await new Promise(resolve => server.close(resolve)); }
});
