const router = require('express').Router();
const crypto = require('crypto');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { OAuth2Client } = require('google-auth-library');
const db = require('../../config/db');

const google = new OAuth2Client();

const findUser = async (googleId) => {
  const { rows } = await db.query(
    'SELECT id, name, email, role, phone, is_active FROM users WHERE google_id = $1',
    [googleId]
  );
  return rows[0];
};

/** Signs in with a Google ID token, creating a student account the first time. */
router.post('/google', async (req, res) => {
  const idToken = req.body?.id_token;
  if (typeof idToken !== 'string' || !idToken) {
    return res.status(400).json({ message: 'id_token is required' });
  }
  const audience = process.env.GOOGLE_CLIENT_ID;
  if (!audience) {
    return res.status(503).json({ message: 'Google sign-in is not set up yet' });
  }

  let profile;
  try {
    profile = (await google.verifyIdToken({ idToken, audience })).getPayload();
  } catch (err) {
    console.error('Google sign-in rejected:', err.message);
    return res.status(400).json({ message: 'Google sign-in failed. Please try again.' });
  }
  if (!profile.email || !profile.email_verified) {
    return res.status(400).json({ message: 'Your Google email address is not verified' });
  }

  let user = await findUser(profile.sub);
  if (!user) {
    // A random password nobody knows; one can be set through password recovery.
    const passwordHash = await bcrypt.hash(crypto.randomBytes(32).toString('hex'), 10);
    const { rows } = await db.query(
      `INSERT INTO users (name, email, password_hash, role, google_id)
       VALUES ($1, lower($2), $3, 'student', $4)
       ON CONFLICT DO NOTHING
       RETURNING id, name, email, role, phone, is_active`,
      [profile.name || profile.email.split('@')[0], profile.email, passwordHash, profile.sub]
    );
    // Nothing inserted: a second tap got there first, or the email is taken.
    user = rows[0] ?? (await findUser(profile.sub));
  }
  if (!user) {
    // Not linked automatically: registering never proved who owns the email, so
    // whoever made that account could otherwise share it with its real owner.
    return res.status(409).json({
      message: 'This email already has a MealMate password. Sign in with your password instead.',
    });
  }
  if (user.is_active === false) {
    return res.status(403).json({
      message: 'This account has been deactivated. Contact a MealMate administrator.',
    });
  }

  const token = jwt.sign(
    { id: user.id, role: user.role },
    process.env.JWT_SECRET,
    { expiresIn: process.env.JWT_EXPIRES_IN || '7d' }
  );
  delete user.is_active;
  res.json({ token, user });
});

module.exports = router;
