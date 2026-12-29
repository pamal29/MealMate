const { test } = require('node:test');
const assert = require('node:assert/strict');
const bcrypt = require('bcrypt');

process.env.JWT_SECRET = 'test-only-secret-never-use-in-production';
const user = { id: 'u1', email: 'student@example.com', password_hash: 'old' };
let reset = null;
const stub = (path, exports) => {
  const id = require.resolve(path);
  require.cache[id] = { id, filename: id, loaded: true, exports };
};
stub('../src/config/db', { query: async (sql, values) => {
  if (/INSERT INTO password_reset_codes/.test(sql)) {
    if (values[0] !== user.email || reset) return { rows: [] };
    reset = { code_hash: values[1], attempts: 0 };
    return { rows: [{ user_id: user.id }] };
  }
  if (/SET attempts/.test(sql)) {
    if (!reset || values[0] !== user.email || reset.attempts >= values[1]) return { rows: [] };
    reset.attempts++;
    return { rows: [{ user_id: user.id, code_hash: reset.code_hash }] };
  }
  if (/DELETE FROM password_reset_codes/.test(sql)) {
    if (reset?.code_hash !== values[1]) return { rows: [] };
    reset = null;
    user.password_hash = values[2];
    return { rows: [{ id: user.id }] };
  }
  throw new Error(`Unexpected query: ${sql}`);
} });
let mailReady = true;
const mails = [];
stub('../src/config/mail', {
  mailConfigured: () => mailReady,
  sendMail: async (mail) => { mails.push(mail); },
});
const app = require('../src/app');

test('password recovery', async (t) => {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const post = async (path, body) => {
    const res = await fetch(`http://127.0.0.1:${server.address().port}/api/auth/${path}`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body),
    });
    return { status: res.status, ...(await res.json()) };
  };
  const requestCode = async () => {
    reset = null;
    mails.length = 0;
    await post('forgot-password', { email: ' Student@Example.com ' });
    await new Promise(resolve => setImmediate(resolve));
    return mails[0].text.match(/\b\d{8}\b/)[0];
  };
  const resetWith = (code, password = 'new-secret') =>
    post('reset-password', { email: user.email, code, password });
  const wrong = (code) => (code === '00000000' ? '11111111' : '00000000');

  try {
    await t.test('replies the same for unknown emails, without sending mail', async () => {
      const unknown = await post('forgot-password', { email: 'nobody@example.com' });
      await new Promise(resolve => setImmediate(resolve));
      assert.equal(mails.length, 0);
      assert.deepEqual(await post('forgot-password', { email: user.email }), unknown);
      assert.equal(unknown.status, 200);
    });

    await t.test('a code changes the password once', async () => {
      const code = await requestCode();
      assert.equal(mails[0].to, user.email);
      assert.notEqual(reset.code_hash, code);
      assert.equal((await resetWith(code, 'short')).status, 400);
      assert.equal((await resetWith(wrong(code))).status, 400);
      assert.equal((await resetWith(code)).status, 200);
      assert.ok(await bcrypt.compare('new-secret', user.password_hash));
      assert.equal((await resetWith(code)).status, 400);
    });

    await t.test('five wrong guesses lock the code', async () => {
      const code = await requestCode();
      for (let i = 0; i < 5; i++) assert.equal((await resetWith(wrong(code))).status, 400);
      assert.equal((await resetWith(code)).status, 400);
    });

    await t.test('says so when email is not set up', async () => {
      mailReady = false;
      assert.equal((await post('forgot-password', { email: user.email })).status, 503);
    });
  } finally { await new Promise(resolve => server.close(resolve)); }
});
