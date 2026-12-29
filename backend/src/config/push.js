/**
 * Sends phone alerts through Firebase Cloud Messaging. Needs
 * FIREBASE_SERVICE_ACCOUNT, the service account key as one line of JSON.
 */
const { JWT } = require('google-auth-library');
const db = require('./db');

let account;
function firebase() {
  if (!account) {
    const key = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT);
    account = {
      url: `https://fcm.googleapis.com/v1/projects/${key.project_id}/messages:send`,
      auth: new JWT({
        email: key.client_email,
        key: key.private_key,
        scopes: ['https://www.googleapis.com/auth/firebase.messaging'],
      }),
    };
  }
  return account;
}

async function sendTo(installationId, { type, title, body, order_id }) {
  const { url, auth } = firebase();
  const { token } = await auth.getAccessToken();
  const res = await fetch(url, {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      message: {
        fid: installationId,
        notification: { title, body },
        data: { type, order_id: order_id ?? '' },
        android: { priority: 'HIGH' },
      },
    }),
    signal: AbortSignal.timeout(15_000),
  });
  if (res.ok) return;

  const error = await res.text();
  if (error.includes('UNREGISTERED')) {
    // The app was uninstalled or the user signed out on that phone.
    await db.query('DELETE FROM devices WHERE installation_id = $1', [installationId]);
    return;
  }
  throw new Error(`Push was not sent: ${res.status} ${error}`);
}

/**
 * Alerts every phone the user is signed in on. Never throws, so callers need
 * not wait for it. Call it after committing, so nobody hears of undone changes.
 */
async function pushToUser(userId, notification) {
  if (!process.env.FIREBASE_SERVICE_ACCOUNT) return;
  try {
    const { rows } = await db.query(
      'SELECT installation_id FROM devices WHERE user_id = $1',
      [userId]
    );
    const results = await Promise.allSettled(rows.map((r) => sendTo(r.installation_id, notification)));
    for (const r of results) if (r.status === 'rejected') console.error(r.reason);
  } catch (err) {
    console.error(err);
  }
}

module.exports = { pushToUser };
