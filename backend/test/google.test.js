const { test } = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const jwt = require('jsonwebtoken');
const { OAuth2Client } = require('google-auth-library');

process.env.JWT_SECRET = 'test-only-secret-never-use-in-production';
process.env.GOOGLE_CLIENT_ID = 'mealmate-client';

// Stand in for Google's signing key, so the real token checks still run.
const newKey = () => crypto.generateKeyPairSync('rsa', { modulusLength: 2048 });
const googleKey = newKey();
OAuth2Client.prototype.getFederatedSignonCertsAsync = async () => ({
  certs: { k1: googleKey.publicKey.export({ type: 'spki', format: 'pem' }) },
});
const idToken = (claims = {}, { key = googleKey, audience = 'mealmate-client' } = {}) => jwt.sign(
  { sub: 'g1', email: 'New@Example.com', email_verified: true, name: 'New Student', ...claims },
  key.privateKey,
  { algorithm: 'RS256', keyid: 'k1', audience, issuer: 'https://accounts.google.com', expiresIn: '1h' },
);

const users = [{ id: 'u1', email: 'taken@example.com', role: 'student', is_active: true }];
const dbPath = require.resolve('../src/config/db');
require.cache[dbPath] = { id: dbPath, filename: dbPath, loaded: true, exports: {
  query: async (sql, values) => {
    if (/INSERT INTO users/.test(sql)) {
      const email = values[1].toLowerCase();
      if (users.some(u => u.email === email)) return { rows: [] };
      const user = { id: `u${users.length + 1}`, name: values[0], email, role: 'student', google_id: values[3], is_active: true };
      users.push(user);
      return { rows: [{ ...user }] };
    }
    return { rows: users.filter(u => u.google_id === values[0]).map(u => ({ ...u })) };
  },
}};
const app = require('../src/app');

test('Google sign-in', async (t) => {
  t.mock.method(console, 'error', () => {});
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const signIn = async (token) => {
    const res = await fetch(`http://127.0.0.1:${server.address().port}/api/auth/google`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ id_token: token }),
    });
    return { status: res.status, ...(await res.json()) };
  };
  try {
    await t.test('creates a student once, then signs the same one in', async () => {
      const first = await signIn(idToken());
      assert.equal(first.status, 200);
      assert.equal(first.user.email, 'new@example.com');
      assert.equal(jwt.verify(first.token, process.env.JWT_SECRET).role, 'student');
      const again = await signIn(idToken({ email: 'renamed@example.com' }));
      assert.equal(again.user.id, first.user.id);
      assert.equal(users.length, 2);
    });

    await t.test('refuses tokens that are forged, for another app or unverified', async () => {
      assert.equal((await signIn(idToken({}, { key: newKey() }))).status, 400);
      assert.equal((await signIn(idToken({}, { audience: 'other-app' }))).status, 400);
      assert.equal((await signIn(idToken({ sub: 'g2', email_verified: false }))).status, 400);
      assert.equal((await signIn('nonsense')).status, 400);
      assert.equal((await signIn()).status, 400);
      assert.equal(users.length, 2);
    });

    await t.test('does not take over an account that uses a password', async () => {
      assert.equal((await signIn(idToken({ sub: 'g3', email: 'taken@example.com' }))).status, 409);
    });

    await t.test('refuses deactivated accounts', async () => {
      users[1].is_active = false;
      assert.equal((await signIn(idToken())).status, 403);
    });
  } finally { await new Promise(resolve => server.close(resolve)); }
});
