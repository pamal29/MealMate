const express = require('express');
const db = require('../../config/db');
const { requireAuth, requireRole } = require('../../middleware/auth');

const router = express.Router();

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

router.use(requireAuth, requireRole('admin'));

router.get('/users', async (req, res) => {
  try {
    const { role } = req.query;
    const allowed = ['student', 'shop_owner', 'admin'];
    if (role !== undefined && !allowed.includes(role)) {
      return res.status(400).json({ message: 'Invalid role filter' });
    }

    const result = await db.query(
      `SELECT id, name, email, role, is_active, created_at
       FROM users
       WHERE ($1::text IS NULL OR role::text = $1)
       ORDER BY created_at DESC
       LIMIT 100`,
      [role ?? null]
    );

    res.json({ users: result.rows });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

router.patch('/users/:id/status', async (req, res) => {
  const { id } = req.params;
  const { is_active } = req.body;

  if (!UUID_RE.test(id)) {
    return res.status(400).json({ message: 'Invalid user ID' });
  }
  if (typeof is_active !== 'boolean') {
    return res.status(400).json({ message: 'is_active must be true or false' });
  }
  // An admin who deactivates themselves would lock everyone out of this page.
  if (id === req.user.id) {
    return res.status(400).json({ message: 'You cannot change your own account status' });
  }

  try {
    const result = await db.query(
      `UPDATE users
       SET is_active = $1
       WHERE id = $2
       RETURNING id, name, email, role, is_active, created_at`,
      [is_active, id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ message: 'User not found' });
    }

    res.json({ user: result.rows[0] });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

router.get('/shops', async (req, res) => {
  try {
    const result = await db.query(
      `SELECT s.id, s.name, s.category, s.location, s.is_open, s.approval_status,
              u.name AS owner_name, u.email AS owner_email,
              (SELECT count(*)::int FROM orders o WHERE o.shop_id = s.id) AS order_count
       FROM shops s
       LEFT JOIN users u ON u.id = s.owner_id
       ORDER BY (s.approval_status = 'pending') DESC, s.name ASC`
    );

    res.json({ shops: result.rows });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

// Approved shops are shown to students; pending and rejected ones are hidden.
router.patch('/shops/:id/approval', async (req, res) => {
  const { id } = req.params;
  const status = req.body?.status;

  if (!UUID_RE.test(id)) {
    return res.status(400).json({ message: 'Invalid shop ID' });
  }
  if (!['approved', 'rejected'].includes(status)) {
    return res.status(400).json({ message: 'status must be approved or rejected' });
  }

  const { rows } = await db.query(
    `UPDATE shops
     SET approval_status = $1
     WHERE id = $2
     RETURNING id, name, approval_status`,
    [status, id]
  );
  if (rows.length === 0) {
    return res.status(404).json({ message: 'Shop not found' });
  }
  res.json({ shop: rows[0] });
});

router.get('/orders', async (req, res) => {
  try {
    const { status } = req.query;
    const allowed = ['pending', 'accepted', 'preparing', 'ready', 'collected', 'cancelled'];
    if (status !== undefined && !allowed.includes(status)) {
      return res.status(400).json({ message: 'Invalid status filter' });
    }

    const result = await db.query(
      `SELECT o.id, o.status, o.total, o.pickup_time, o.created_at,
              s.name AS shop_name, u.name AS student_name
       FROM orders o
       JOIN shops s ON s.id = o.shop_id
       JOIN users u ON u.id = o.student_id
       WHERE ($1::text IS NULL OR o.status::text = $1)
       ORDER BY o.created_at DESC
       LIMIT 100`,
      [status ?? null]
    );

    res.json({ orders: result.rows });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

module.exports = router;
