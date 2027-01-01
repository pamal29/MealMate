const router = require('express').Router();
const db = require('../../config/db');
const { requireAuth, requireRole } = require('../../middleware/auth');

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

router.use(requireAuth, requireRole('student'));

router.param('shopId', (req, res, next, id) =>
  UUID_RE.test(id) ? next() : res.status(400).json({ message: 'Invalid shop ID format' }));

// The ids of the student's favourite shops
router.get('/', async (req, res) => {
  const { rows } = await db.query(
    'select shop_id from favourites where user_id = $1',
    [req.user.id]
  );
  res.json({ shop_ids: rows.map((row) => row.shop_id) });
});

router.put('/:shopId', async (req, res) => {
  const { shopId } = req.params;
  const shop = await db.query(
    "select id from shops where id = $1 and approval_status = 'approved'",
    [shopId]
  );
  if (shop.rows.length === 0) return res.status(404).json({ message: 'Shop not found' });

  await db.query(
    'insert into favourites (user_id, shop_id) values ($1, $2) on conflict do nothing',
    [req.user.id, shopId]
  );
  res.json({ message: 'Added to favourites' });
});

router.delete('/:shopId', async (req, res) => {
  await db.query(
    'delete from favourites where user_id = $1 and shop_id = $2',
    [req.user.id, req.params.shopId]
  );
  res.json({ message: 'Removed from favourites' });
});

module.exports = router;
