const { test } = require('node:test');
const assert = require('node:assert/strict');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');

// Exercise the real profile routes without a live database or Supabase.
process.env.JWT_SECRET = 'test-only-secret-never-use-in-production';
process.env.SUPABASE_URL = 'https://supabase.test';
process.env.SUPABASE_SERVICE_ROLE_KEY = 'test-key';

const user = {
  id: 'user-1',
  name: 'Student',
  email: 'student@example.com',
  phone: null,
  profile_picture: null,
  password_hash: bcrypt.hashSync('secret123', 4),
};
const updates = [];
const dbPath = require.resolve('../src/config/db');
require.cache[dbPath] = { id: dbPath, filename: dbPath, loaded: true, exports: {
  query: async (sql, values) => {
    if (/update users/i.test(sql)) updates.push({ sql, values });
    return { rows: [user] };
  },
}};

const uploads = [];
const supabasePath = require.resolve('@supabase/supabase-js');
require.cache[supabasePath] = { id: supabasePath, filename: supabasePath, loaded: true, exports: {
  createClient: () => ({ storage: { from: (bucket) => ({
    upload: async (path, body, options) => {
      uploads.push({ bucket, path, options });
      return { error: null };
    },
    getPublicUrl: (path) => ({ data: { publicUrl: `https://supabase.test/${bucket}/${path}` } }),
    remove: async () => ({ error: null }),
  }) } }),
}};
const app = require('../src/app');

async function patchProfile(fields, { role = 'student', file } = {}) {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const body = new FormData();
  for (const [key, value] of Object.entries(fields)) body.append(key, value);
  if (file) body.append('profile_picture', file, 'picture');
  const token = jwt.sign({ id: user.id, role }, process.env.JWT_SECRET);
  updates.length = 0;
  uploads.length = 0;
  try {
    const res = await fetch(`http://127.0.0.1:${server.address().port}/api/profile`, {
      method: 'PATCH', headers: { Authorization: `Bearer ${token}` }, body,
    });
    return { status: res.status, body: await res.json() };
  } finally { await new Promise(resolve => server.close(resolve)); }
}

test('students can change their name and phone', async () => {
  const res = await patchProfile({ name: ' New Name ', phone: '0771234567' });
  assert.equal(res.status, 200);
  assert.deepEqual(updates[0].values, ['New Name', '0771234567', user.id]);
});

test('changing email or password needs the current password', async () => {
  assert.equal((await patchProfile({ email: 'new@example.com' })).status, 400);
  assert.equal((await patchProfile({ new_password: 'newsecret', current_password: 'wrong' })).status, 401);
  assert.equal(updates.length, 0);

  const ok = await patchProfile({ new_password: 'newsecret', current_password: 'secret123' });
  assert.equal(ok.status, 200);
  assert.ok(await bcrypt.compare('newsecret', updates[0].values[0]));
});

test('a profile picture is stored and its URL saved', async () => {
  const res = await patchProfile({}, { file: new Blob(['image'], { type: 'image/png' }) });
  assert.equal(res.status, 200);
  assert.equal(uploads[0].bucket, 'avatars');
  assert.match(uploads[0].path, /^user-1\/\d+\.png$/);
  assert.equal(updates[0].values[0], `https://supabase.test/avatars/${uploads[0].path}`);
});

test('other file types and other roles are refused', async () => {
  const text = await patchProfile({}, { file: new Blob(['hello'], { type: 'text/plain' }) });
  assert.equal(text.status, 400);
  assert.equal((await patchProfile({ name: 'Owner' }, { role: 'shop_owner' })).status, 403);
  assert.equal(uploads.length, 0);
});
