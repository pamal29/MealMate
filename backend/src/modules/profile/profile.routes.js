const router = require('express').Router();
const bcrypt = require('bcrypt');
const db = require('../../config/db');
const { requireAuth, requireRole } = require('../../middleware/auth');
const { readPhoto, storePhoto, removePhoto } = require('../../config/photos');

router.get('/', requireAuth, requireRole('student'), async (req, res) => {
  try {
    const { rows } = await db.query(
      'SELECT id, name, email, role, phone, profile_picture FROM users WHERE id = $1',
      [req.user.id]
    );
    if (!rows[0]) return res.status(404).json({ message: 'User not found' });
    res.json({ user: rows[0] });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

router.patch('/', requireAuth, requireRole('student'), readPhoto('profile_picture', 2), async (req, res) => {
  const fail = (status, message) => res.status(status).json({ message });

  try {
    const { name, email, phone, current_password, new_password } = req.body;

    const { rows } = await db.query(
      'SELECT id, email, password_hash, profile_picture FROM users WHERE id = $1',
      [req.user.id]
    );
    const user = rows[0];
    if (!user) return fail(404, 'User not found');

    const sets = [];
    const values = [];
    const add = (col, val) => {
      values.push(val);
      sets.push(`${col} = $${values.length}`);
    };

    // name (username)
    if (name !== undefined) {
      if (typeof name !== 'string' || !name.trim()) return fail(400, 'Name cannot be empty');
      add('name', name.trim());
    }

    // email
    let newEmail;
    if (email !== undefined) {
      newEmail = typeof email === 'string' ? email.toLowerCase().trim() : '';
      if (!/^\S+@\S+\.\S+$/.test(newEmail)) return fail(400, 'Invalid email address');
      if (newEmail !== user.email) add('email', newEmail);
    }

    // phone 
    if (phone !== undefined) {
      const p = typeof phone === 'string' ? phone.trim() : '';
      if (p && !/^\+?[0-9\s-]{7,15}$/.test(p)) return fail(400, 'Invalid mobile number');
      add('phone', p || null);
    }

    // password
    if (new_password !== undefined) {
      if (typeof new_password !== 'string' || new_password.length < 6) {
        return fail(400, 'New password must be at least 6 characters');
      }
    }

    
    const emailChanging = newEmail !== undefined && newEmail !== user.email;
    if (emailChanging || new_password !== undefined) {
      if (typeof current_password !== 'string' || !current_password) {
        return fail(400, 'Current password is required to change email or password');
      }
      const ok = await bcrypt.compare(current_password, user.password_hash);
      if (!ok) return fail(401, 'Current password is incorrect');
    }
    if (new_password !== undefined) {
      add('password_hash', await bcrypt.hash(new_password, 10));
    }

    // profile picture
    let photoUrl;
    if (req.file) {
      try {
        photoUrl = await storePhoto(req.user.id, req.file);
      } catch (err) {
        console.error(err);
        return fail(500, 'Could not upload image');
      }
      add('profile_picture', photoUrl);
    }

    if (sets.length === 0) return fail(400, 'Nothing to update');

    values.push(req.user.id);
    let result;
    try {
      result = await db.query(
        `UPDATE users SET ${sets.join(', ')} WHERE id = $${values.length}
        RETURNING id, name, email, role, phone, profile_picture`,
        values
      );
    } catch (e) {
      await removePhoto(photoUrl);
      throw e; 
    }

    // delete the previous picture
    if (photoUrl) removePhoto(user.profile_picture);

    res.json({ user: result.rows[0] });
  } catch (err) {
    if (err.code === '23505') return fail(409, 'Email already registered');
    console.error(err);
    fail(500, 'Server error');
  }
});

module.exports = router;