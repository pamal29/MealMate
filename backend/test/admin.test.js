const { test } = require('node:test');
const assert = require('node:assert/strict');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');

// Exercise the real admin and login routes without a live database.
process.env.JWT_SECRET = 'test-only-secret-never-use-in-production';
const ADMIN_ID = '33333333-3333-4333-8333-333333333333';
const USER_ID = '44444444-4444-4444-8444-444444444444';
const SHOP_ID = '66666666-6666-4666-8666-666666666666';
const student = {
  id: USER_ID, name: 'Nimal', email: 'nimal@example.com', role: 'student',
  is_active: true, created_at: '2026-12-01T08:00:00.000Z',
};
const queries = [];
let loginRow = null;
let tokenUserActive = true;
const dbPath = require.resolve('../src/config/db');
require.cache[dbPath] = { id: dbPath, filename: dbPath, loaded: true, exports: {
  query: async (sql, values) => {
    queries.push({ sql, values });
    if (/update users/i.test(sql)) {
      return { rows: values[1] === USER_ID ? [{ ...student, is_active: values[0] }] : [] };
    }
    if (/select is_active from users/i.test(sql)) return { rows: [{ is_active: tokenUserActive }] };
    if (/from users where email/i.test(sql)) return { rows: loginRow ? [loginRow] : [] };
    if (/from users/i.test(sql)) return { rows: [student] };
    if (/update shops/i.test(sql)) {
      return { rows: values[1] === SHOP_ID ? [{ id: SHOP_ID, approval_status: values[0] }] : [] };
    }
    if (/from shops/i.test(sql)) return { rows: [{ id: 's1', name: 'Shan Food Cabin', order_count: 3 }] };
    if (/from orders/i.test(sql)) return { rows: [{ id: 'o1', status: 'pending', shop_name: 'Shan Food Cabin' }] };
    return { rows: [] };
  },
}};
const app = require('../src/app');

const bearer = (role, id = ADMIN_ID) =>
  `Bearer ${jwt.sign({ id, role }, process.env.JWT_SECRET)}`;

async function withServer(run) {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  try {
    await run(`http://127.0.0.1:${server.address().port}/api`);
  } finally { await new Promise(resolve => server.close(resolve)); }
}

const patchStatus = (base, id, body, role = 'admin') =>
  fetch(`${base}/admin/users/${id}/status`, {
    method: 'PATCH',
    headers: { Authorization: bearer(role), 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });

test('only admins can use the admin routes', () => withServer(async (base) => {
  assert.equal((await fetch(`${base}/admin/users`)).status, 401);
  for (const role of ['student', 'shop_owner']) {
    const res = await fetch(`${base}/admin/users`, { headers: { Authorization: bearer(role) } });
    assert.equal(res.status, 403);
  }
  const res = await fetch(`${base}/admin/users`, { headers: { Authorization: bearer('admin') } });
  assert.equal(res.status, 200);
  assert.equal((await res.json()).users[0].email, 'nimal@example.com');
}));

test('admins can list shops and filter orders', () => withServer(async (base) => {
  const auth = { headers: { Authorization: bearer('admin') } };
  const shops = await fetch(`${base}/admin/shops`, auth);
  assert.equal(shops.status, 200);
  assert.equal((await shops.json()).shops[0].order_count, 3);

  queries.length = 0;
  const orders = await fetch(`${base}/admin/orders?status=pending`, auth);
  assert.equal(orders.status, 200);
  assert.equal((await orders.json()).orders[0].shop_name, 'Shan Food Cabin');
  assert.deepEqual(queries.find(q => /from orders/i.test(q.sql)).values, ['pending']);

  assert.equal((await fetch(`${base}/admin/orders?status=unknown`, auth)).status, 400);
}));

test('admins can deactivate and reactivate a user', () => withServer(async (base) => {
  const off = await patchStatus(base, USER_ID, { is_active: false });
  assert.equal(off.status, 200);
  assert.equal((await off.json()).user.is_active, false);

  const on = await patchStatus(base, USER_ID, { is_active: true });
  assert.equal((await on.json()).user.is_active, true);
}));

test('only admins can approve or reject a shop', () => withServer(async (base) => {
  const decide = async (id, status, role = 'admin') => {
    const res = await fetch(`${base}/admin/shops/${id}/approval`, {
      method: 'PATCH',
      headers: { Authorization: bearer(role), 'Content-Type': 'application/json' },
      body: JSON.stringify({ status }),
    });
    return { status: res.status, ...(await res.json()) };
  };
  for (const status of ['approved', 'rejected']) {
    const res = await decide(SHOP_ID, status);
    assert.equal(res.status, 200);
    assert.equal(res.shop.approval_status, status);
  }
  assert.equal((await decide(SHOP_ID, 'pending')).status, 400);
  assert.equal((await decide('not-a-uuid', 'approved')).status, 400);
  assert.equal((await decide(USER_ID, 'approved')).status, 404);
  assert.equal((await decide(SHOP_ID, 'approved', 'shop_owner')).status, 403);
}));

test('account status changes are validated', () => withServer(async (base) => {
  assert.equal((await patchStatus(base, 'not-a-uuid', { is_active: false })).status, 400);
  assert.equal((await patchStatus(base, USER_ID, { is_active: 'no' })).status, 400);
  assert.equal((await patchStatus(base, ADMIN_ID, { is_active: false })).status, 400);
  const missing = '55555555-5555-4555-8555-555555555555';
  assert.equal((await patchStatus(base, missing, { is_active: false })).status, 404);
  assert.equal((await patchStatus(base, USER_ID, { is_active: false }, 'student')).status, 403);
}));

test('a deactivated user is refused even with a valid token', () => withServer(async (base) => {
  const profile = () => fetch(`${base}/auth/me`, { headers: { Authorization: bearer('student', USER_ID) } });
  assert.equal((await profile()).status, 200);
  tokenUserActive = false;
  try {
    const blocked = await profile();
    assert.equal(blocked.status, 401);
    assert.match((await blocked.json()).message, /deactivated/);
  } finally { tokenUserActive = true; }
}));

test('deactivated users cannot sign in', () => withServer(async (base) => {
  const password_hash = await bcrypt.hash('secret123', 4);
  const login = () => fetch(`${base}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: 'nimal@example.com', password: 'secret123' }),
  });

  loginRow = { ...student, password_hash, phone: null, is_active: false };
  const blocked = await login();
  assert.equal(blocked.status, 403);
  assert.match((await blocked.json()).message, /deactivated/);

  loginRow = { ...student, password_hash, phone: null, is_active: true };
  const allowed = await login();
  assert.equal(allowed.status, 200);
  const body = await allowed.json();
  assert.ok(body.token);
  assert.equal(body.user.is_active, undefined);
}));
