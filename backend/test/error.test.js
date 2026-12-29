const { test } = require('node:test');
const assert = require('node:assert/strict');

// A database that always fails, to see what clients are told about it.
const dbPath = require.resolve('../src/config/db');
require.cache[dbPath] = { id: dbPath, filename: dbPath, loaded: true, exports: {
  query: async () => { throw new Error('password=hunter2 connection refused'); },
}};
const app = require('../src/app');

async function withServer(run) {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  try {
    await run(`http://127.0.0.1:${server.address().port}/api`);
  } finally { await new Promise(resolve => server.close(resolve)); }
}

test('unexpected errors are logged but never shown to clients', (t) => withServer(async (base) => {
  const log = t.mock.method(console, 'error', () => {});
  const res = await fetch(`${base}/shops`);
  assert.equal(res.status, 500);
  assert.deepEqual(await res.json(), { message: 'Server error' });
  assert.match(log.mock.calls[0].arguments[0].message, /connection refused/);
}));

test('bad requests get a JSON 4xx reply', () => withServer(async (base) => {
  const post = (body) => fetch(`${base}/auth/login`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body,
  });
  const invalid = await post('{"email":');
  assert.equal(invalid.status, 400);
  assert.equal((await invalid.json()).message, 'Request body is not valid JSON');

  const huge = await post(JSON.stringify({ email: 'a'.repeat(200_000) }));
  assert.equal(huge.status, 413);
  assert.ok((await huge.json()).message);

  const missing = await fetch(`${base}/nothing-here`);
  assert.equal(missing.status, 404);
}));
