const router = require('express').Router();
const db = require('../../config/db');

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// How many orders the shop's rating is based on
const RATING_COUNT = `(select count(o.rating)::int from orders o
      where o.shop_id = shops.id) as rating_count`;

router.get('/', async (req, res) => {
  const result = await db.query(
    `select id, name, category, location, rating, is_open, photo_url, ${RATING_COUNT}
    from shops
    where approval_status = 'approved'
    order by is_open desc, name asc`
  );
  res.json(result.rows);
});

router.get('/:id', async (req, res, next) => {
  const {id} = req.params;

  // '/mine' belongs to the owner routes mounted after this router.
  if (id === 'mine') return next();

  if (!UUID_RE.test(id)) {
    return res.status(400).json({ message: 'Invalid shop ID format' });
  }

  const shop = await db.query(
    `select id, name, category, location, rating, is_open, photo_url, ${RATING_COUNT}
    from shops
    where id = $1 and approval_status = 'approved'`,
    [id]
  );

  if (shop.rows.length === 0) {
    return res.status(404).json({ message: 'Shop not found' });
  }

  const items = await db.query(
    `select id, name, description, price, category, photo_url
    from menu_items
    where shop_id = $1 and is_available = true
    order by name asc`,
    [id]
  );
  res.json({ shop: shop.rows[0], items: items.rows });
});

module.exports = router;