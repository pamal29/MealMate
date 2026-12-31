const { test } = require('node:test');
const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');

// Exercise the real shop and menu routes without a live database.
process.env.JWT_SECRET = 'test-only-secret-never-use-in-production';
const SHOP_ID = '11111111-1111-4111-8111-111111111111';
const ITEM_ID = '22222222-2222-4222-8222-222222222222';
const shop = { id: SHOP_ID, name: 'Shan Food Cabin', category: 'Rice', location: 'Y junction', rating: 4.5, is_open: true };
const queries = [];
const dbPath = require.resolve('../src/config/db');
require.cache[dbPath] = { id: dbPath, filename: dbPath, loaded: true, exports: {
  query: async (sql, values) => {
    queries.push({ sql, values });
    if (/set photo_url/i.test(sql)) return { rows: [{ id: values[1], photo_url: values[0] }] };
    if (/set is_deleted/i.test(sql)) return { rows: [{ id: values[0] }] };
    if (/select photo_url from menu_items/i.test(sql)) return { rows: values[0] === ITEM_ID ? [{ photo_url: 'https://supabase.test/avatars/old.png' }] : [] };
    if (/update menu_items/i.test(sql)) return { rows: [{ id: values[4], is_available: values[3] }] };
    if (/from menu_items/i.test(sql)) return { rows: [] };
    if (/set rating = \$1/i.test(sql)) return { rows: values[1] === ITEM_ID ? [{ id: values[1], shop_id: SHOP_ID, rating: values[0] }] : [] };
    if (/from favourites/i.test(sql)) return { rows: [{ shop_id: SHOP_ID }] };
    if (/from shops/i.test(sql)) return { rows: [shop] };
    return { rows: [] };
  },
}};

process.env.SUPABASE_URL = 'https://supabase.test';
process.env.SUPABASE_SERVICE_ROLE_KEY = 'test-key';
const uploads = [];
const removed = [];
const supabasePath = require.resolve('@supabase/supabase-js');
require.cache[supabasePath] = { id: supabasePath, filename: supabasePath, loaded: true, exports: {
  createClient: () => ({ storage: { from: (bucket) => ({
    upload: async (path) => { uploads.push(path); return { error: null }; },
    getPublicUrl: (path) => ({ data: { publicUrl: `https://supabase.test/${bucket}/${path}` } }),
    remove: async (paths) => { removed.push(...paths); return { error: null }; },
  }) } }),
}};
const app = require('../src/app');

const bearer = (role) =>
  `Bearer ${jwt.sign({ id: 'user-1', role }, process.env.JWT_SECRET)}`;

async function withServer(run) {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  try {
    await run(`http://127.0.0.1:${server.address().port}/api`);
  } finally { await new Promise(resolve => server.close(resolve)); }
}

test('students can browse shops without logging in', () => withServer(async (base) => {
  const list = await fetch(`${base}/shops`);
  assert.equal(list.status, 200);
  assert.equal((await list.json())[0].name, 'Shan Food Cabin');

  const details = await fetch(`${base}/shops/${SHOP_ID}`);
  assert.equal(details.status, 200);
  assert.equal((await details.json()).shop.id, SHOP_ID);

  assert.equal((await fetch(`${base}/shops/not-a-uuid`)).status, 400);
}));

test('students only see approved shops', () => withServer(async (base) => {
  queries.length = 0;
  await fetch(`${base}/shops`);
  await fetch(`${base}/shops/${SHOP_ID}`);
  const shopQueries = queries.filter(q => /from shops/i.test(q.sql));
  assert.equal(shopQueries.length, 2);
  for (const { sql } of shopQueries) assert.match(sql, /approval_status = 'approved'/);
}));

test('owners can load their own shop from /shops/mine', () => withServer(async (base) => {
  const mine = await fetch(`${base}/shops/mine`, { headers: { Authorization: bearer('shop_owner') } });
  assert.equal(mine.status, 200);
  assert.equal((await mine.json()).id, SHOP_ID);

  assert.equal((await fetch(`${base}/shops/mine`)).status, 401);
  const asStudent = await fetch(`${base}/shops/mine`, { headers: { Authorization: bearer('student') } });
  assert.equal(asStudent.status, 403);
}));

test('owners can edit a menu item without wiping other fields', () => withServer(async (base) => {
  queries.length = 0;
  const res = await fetch(`${base}/menu/${ITEM_ID}`, {
    method: 'PUT',
    headers: { Authorization: bearer('shop_owner'), 'Content-Type': 'application/json' },
    body: JSON.stringify({ is_available: false }),
  });
  assert.equal(res.status, 200);

  const { sql, values } = queries.find(q => /update menu_items/i.test(q.sql));
  assert.match(sql, /name = coalesce\(\$1, name\)/);
  assert.match(sql, /price = coalesce\(\$3, price\)/);
  assert.match(sql, /shop_id = \(select id from shops where owner_id = \$6\)/);
  assert.deepEqual(values, [null, null, null, false, ITEM_ID, 'user-1', null]);
}));

test('menu items have one of the known categories', () => withServer(async (base) => {
  const send = (method, path, body) => fetch(`${base}/menu${path}`, {
    method,
    headers: { Authorization: bearer('shop_owner'), 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  const added = async (body) => {
    queries.length = 0;
    assert.equal((await send('POST', '', { name: 'Tea', price: 50, ...body })).status, 201);
    return queries.find(q => /insert into menu_items/i.test(q.sql)).values[4];
  };
  assert.equal(await added({ category: 'Beverages' }), 'Beverages');
  assert.equal(await added({}), 'Other');

  queries.length = 0;
  assert.equal((await send('PUT', `/${ITEM_ID}`, { category: 'Short Eats' })).status, 200);
  assert.equal(queries.find(q => /update menu_items/i.test(q.sql)).values[6], 'Short Eats');

  assert.equal((await send('POST', '', { name: 'Tea', price: 50, category: 'Tea' })).status, 400);
  assert.equal((await send('PUT', `/${ITEM_ID}`, { category: null })).status, 400);
}));

test('owners can delete a menu item', () => withServer(async (base) => {
  const res = await fetch(`${base}/menu/${ITEM_ID}`, {
    method: 'DELETE',
    headers: { Authorization: bearer('shop_owner') },
  });
  assert.equal(res.status, 200);
  assert.equal((await res.json()).message, 'Item deleted successfully');
}));

test('owners can add photos to their shop and menu items', () => withServer(async (base) => {
  const send = (path, { role = 'shop_owner', type = 'image/png' } = {}) => {
    const body = new FormData();
    if (type) body.append('photo', new Blob(['image'], { type }), 'photo');
    return fetch(`${base}${path}`, { method: 'PUT', headers: { Authorization: bearer(role) }, body });
  };

  const item = await send(`/menu/${ITEM_ID}/photo`);
  assert.equal(item.status, 200);
  assert.match(uploads[0], new RegExp(`^menu/${ITEM_ID}/\\d+\\.png$`));
  assert.equal((await item.json()).photo_url, `https://supabase.test/avatars/${uploads[0]}`);
  // The photo it replaces is deleted.
  assert.deepEqual(removed, ['old.png']);

  assert.equal((await send('/shops/mine/photo')).status, 200);
  assert.match(uploads[1], new RegExp(`^shops/${SHOP_ID}/`));

  assert.equal((await send(`/menu/${SHOP_ID}/photo`)).status, 404);
  assert.equal((await send('/shops/mine/photo', { type: 'text/plain' })).status, 400);
  assert.equal((await send('/shops/mine/photo', { type: null })).status, 400);
  assert.equal((await send('/shops/mine/photo', { role: 'student' })).status, 403);
  assert.equal(uploads.length, 2);
}));

test('students can rate collected orders and keep favourite shops', () => withServer(async (base) => {
  const send = (method, path, { role = 'student', body } = {}) => fetch(`${base}${path}`, {
    method,
    headers: { Authorization: bearer(role), 'Content-Type': 'application/json' },
    body: body && JSON.stringify(body),
  });
  const rate = (rating, id = ITEM_ID, role) =>
    send('PATCH', `/orders/${id}/rating`, { role, body: { rating } });

  queries.length = 0;
  const rated = await rate(4);
  assert.equal(rated.status, 200);
  assert.deepEqual(await rated.json(), { order: { id: ITEM_ID, rating: 4 } });
  assert.match(queries.find(q => /set rating = \$1/i.test(q.sql)).sql, /'accepted'[\s\S]*pickup_time <= now/);
  assert.ok(queries.some(q => /update shops/i.test(q.sql) && q.values[0] === SHOP_ID));
  for (const bad of [0, 6, 2.5, '4', undefined]) assert.equal((await rate(bad)).status, 400);
  assert.equal((await rate(4, SHOP_ID)).status, 404);
  assert.equal((await rate(4, ITEM_ID, 'shop_owner')).status, 403);

  assert.deepEqual(await (await send('GET', '/favourites')).json(), { shop_ids: [SHOP_ID] });
  assert.equal((await send('PUT', `/favourites/${SHOP_ID}`)).status, 200);
  assert.equal((await send('DELETE', `/favourites/${SHOP_ID}`)).status, 200);
  assert.equal((await send('PUT', '/favourites/nope')).status, 400);
  assert.equal((await send('GET', '/favourites', { role: 'shop_owner' })).status, 403);
}));
