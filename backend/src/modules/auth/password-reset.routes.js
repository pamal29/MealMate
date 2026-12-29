const router = require('express').Router();
const crypto = require('crypto');
const bcrypt = require('bcrypt');
const db = require('../../config/db');
const { mailConfigured, sendMail } = require('../../config/mail');

const CODE_MINUTES = 15;
const MAX_ATTEMPTS = 5;

// Keyed, so a leaked table can't be used to work out the short codes.
const hashCode = (code) =>
  crypto.createHmac('sha256', process.env.JWT_SECRET).update(code).digest('hex');

const cleanEmail = (email) => (typeof email === 'string' ? email.toLowerCase().trim() : '');

/** Emails a new code, unless there is no such active user or one was just sent. */
async function sendResetCode(email) {
  const code = String(crypto.randomInt(10 ** 8)).padStart(8, '0');
  const { rows } = await db.query(
    `INSERT INTO password_reset_codes (user_id, code_hash, expires_at)
     SELECT id, $2, now() + make_interval(mins => $3)
     FROM users
     WHERE email = $1 AND is_active IS NOT FALSE
     ON CONFLICT (user_id) DO UPDATE
       SET code_hash = excluded.code_hash, expires_at = excluded.expires_at,
           attempts = 0, created_at = now()
       WHERE password_reset_codes.created_at < now() - interval '1 minute'
     RETURNING user_id`,
    [email, hashCode(code), CODE_MINUTES]
  );
  if (rows.length === 0) return;

  await sendMail({
    to: email,
    subject: 'Your MealMate password reset code',
    text:
      `Your MealMate password reset code is ${code}. It expires in ${CODE_MINUTES} minutes.\n\n` +
      'If you did not ask to reset your password, you can ignore this email.',
  });
}

router.post('/forgot-password', (req, res) => {
  const email = cleanEmail(req.body?.email);
  if (!email) {
    return res.status(400).json({ message: 'Email is required' });
  }
  if (!mailConfigured()) {
    return res.status(503).json({ message: 'Password recovery is not set up yet' });
  }

  // Not awaited: the reply is the same, and just as fast, whether or not the
  // account exists, so this can't be used to find out who is registered.
  sendResetCode(email).catch((err) => console.error(err));
  res.json({ message: 'If that email is registered, a reset code is on its way' });
});

router.post('/reset-password', async (req, res) => {
  const { code, password } = req.body ?? {};
  const email = cleanEmail(req.body?.email);

  if (!email || typeof code !== 'string' || !code.trim()) {
    return res.status(400).json({ message: 'Email and code are required' });
  }
  if (typeof password !== 'string' || password.length < 6) {
    return res.status(400).json({ message: 'New password must be at least 6 characters' });
  }
  const invalid = () =>
    res.status(400).json({ message: 'That code is wrong or has expired. Request a new one.' });

  // Counts the attempt before checking it, so parallel guesses are limited too.
  const { rows } = await db.query(
    `UPDATE password_reset_codes c
     SET attempts = c.attempts + 1
     FROM users u
     WHERE u.id = c.user_id AND u.email = $1
       AND c.expires_at > now() AND c.attempts < $2
     RETURNING c.user_id, c.code_hash`,
    [email, MAX_ATTEMPTS]
  );
  const codeHash = hashCode(code.trim());
  if (
    rows.length === 0 ||
    !crypto.timingSafeEqual(Buffer.from(rows[0].code_hash), Buffer.from(codeHash))
  ) {
    return invalid();
  }

  // Deleting the code and changing the password together makes it single use.
  const changed = await db.query(
    `WITH used AS (
       DELETE FROM password_reset_codes
       WHERE user_id = $1 AND code_hash = $2
       RETURNING user_id
     )
     UPDATE users SET password_hash = $3
     FROM used
     WHERE users.id = used.user_id
     RETURNING users.id`,
    [rows[0].user_id, codeHash, await bcrypt.hash(password, 10)]
  );
  if (changed.rows.length === 0) return invalid();

  res.json({ message: 'Password changed. You can sign in now.' });
});

module.exports = router;
