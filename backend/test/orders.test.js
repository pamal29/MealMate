const { test } = require('node:test');
const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');

// Exercise the real order status route against a fake order table.
process.env.JWT_SECRET = 'test-only-secret-never-use-in-production';
const ORDER_ID = '66666666-6666-4666-8666-666666666666';
const order = { id: ORDER_ID, student_id: 'student-1', total: '480.00', note: null };
let notifications = [];

const query = async (sql, values) => {
  if (/update orders/i.test(sql)) {
    const [status, pickup, minutes, id, previous, owner] = values;
    if (id !== ORDER_ID || order.status !== previous || owner !== 'owner-1') return { rows: [] };
    order.status = status;
    order.pickup_time = pickup ?? order.pickup_time;
    order.estimated_minutes = minutes ?? order.estimated_minutes;
    return { rows: [{ ...order }] };
  }
  if (/insert into notifications/i.test(sql)) {
    notifications.push({ userId: values[0], orderId: values[1], type: values[2] });
    return { rows: [{}] };
  }
  return { rows: [] };
};
const dbPath = require.resolve('../src/config/db');
require.cache[dbPath] = { id: dbPath, filename: dbPath, loaded: true, exports: {
  query,
  connect: async () => ({ query, release() {} }),
}};
const app = require('../src/app');

function reset(status) {
  Object.assign(order, { status, pickup_time: null, estimated_minutes: null });
  notifications = [];
}

async function withServer(run) {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}/api`;
  const move = (status, { id = 'owner-1', role = 'shop_owner', ...extra } = {}) =>
    fetch(`${base}/orders/${ORDER_ID}/status`, {
      method: 'PATCH',
      headers: {
        Authorization: `Bearer ${jwt.sign({ id, role }, process.env.JWT_SECRET)}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ status, ...extra }),
    });
  try {
    await run(move);
  } finally { await new Promise(resolve => server.close(resolve)); }
}

test('an order moves from pending to collected and tells the student', () => withServer(async (move) => {
  reset('pending');
  const accepted = await move('accepted', { estimated_minutes: 20 });
  assert.equal(accepted.status, 200);
  const pickup = (await accepted.json()).order.pickup_time;
  assert.ok(pickup);

  for (const status of ['preparing', 'ready', 'collected']) {
    const res = await move(status);
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.equal(body.order.status, status);
    // The promised pickup time survives the later steps.
    assert.equal(body.order.pickup_time, pickup);
    assert.equal(body.order.student_id, undefined);
  }

  assert.deepEqual(notifications.map(n => n.type), ['order_accepted', 'order_preparing', 'order_ready']);
  assert.ok(notifications.every(n => n.userId === 'student-1' && n.orderId === ORDER_ID));
}));

test('steps cannot be skipped, repeated or reversed', () => withServer(async (move) => {
  for (const [from, to] of [
    ['pending', 'preparing'], ['accepted', 'ready'], ['ready', 'ready'],
    ['ready', 'preparing'], ['preparing', 'cancelled'], ['collected', 'accepted'],
  ]) {
    reset(from);
    assert.equal((await move(to)).status, 404, `${from} -> ${to}`);
    assert.equal(order.status, from);
  }
  assert.deepEqual(notifications, []);
}));

test('unknown statuses and other users are refused', () => withServer(async (move) => {
  reset('accepted');
  for (const status of ['pending', 'done', 'toString', undefined]) {
    assert.equal((await move(status)).status, 400);
  }
  assert.equal((await move('preparing', { role: 'student' })).status, 403);
  assert.equal((await move('preparing', { id: 'owner-2' })).status, 404);
  assert.equal(order.status, 'accepted');
}));

test('rejecting a pending order still notifies the student', () => withServer(async (move) => {
  reset('pending');
  assert.equal((await move('cancelled')).status, 200);
  assert.deepEqual(notifications.map(n => n.type), ['order_rejected']);
}));
