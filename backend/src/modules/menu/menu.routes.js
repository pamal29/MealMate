const router = require('express').Router();
const db = require('../../config/db');
const { requireAuth, requireRole } = require('../../middleware/auth');
const { photosConfigured, readPhoto, storePhoto, removePhoto } = require('../../config/photos');

router.use(requireAuth, requireRole('shop_owner')); 

// Also listed in db/schema.sql and in the app's category_chips.dart.
const CATEGORIES = ['Rice & Curry', 'Short Eats', 'Beverages', 'Other'];
const badCategory = (category) => category !== undefined && !CATEGORIES.includes(category);

async function getMyShopId(userId){
  const result = await db.query(
    'select id from shops where owner_id = $1',[userId]
  )
  return result.rows.length ? result.rows[0].id : null;
}

router.post('/', async (req, res) => {
  const { name, description, price, category } = req.body;

  if(!name || price === undefined){
    return res.status(400).json({ message: 'name and price are required' });
  }

  const priceNum = Number(price);
  if (Number.isNaN(priceNum) || priceNum < 0) {
    return res.status(400).json({ message: 'Price must be a number, 0 or more' });
  }
  if (badCategory(category)) {
    return res.status(400).json({ message: 'Invalid category' });
  }

  const shopId = await getMyShopId(req.user.id);
  if(!shopId){
    return res.status(400).json({ message: 'You must own a shop to add items' });
  }

  const result = await db.query(
    `insert into menu_items (shop_id, name, description, price, category) 
    values ($1, $2, $3, $4, $5) 
    returning *`,
    [shopId, name.trim(), description? description.trim() : null, priceNum, category ?? 'Other']
  );
  res.status(201).json(result.rows[0]);
});


router.get('/mine', async (req, res) => {
  const shopId = await getMyShopId(req.user.id);
  if (!shopId) {
    return res.status(404).json({ message: 'Create your shop first' });
  }

  const result = await db.query(
    'select * from menu_items where shop_id = $1 and not is_deleted order by created_at desc',
    [shopId]
  );
  res.json(result.rows);
});

// UUID check, so a bad :id gives 400 instead of a database error
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

//edit menu item
router.put('/:id', async (req, res) => {
  const {id} = req.params;
  const {name, description, price, is_available, category} = req.body;

  if (!UUID_RE.test(id)) {
    return res.status(400).json({ message: 'Invalid item ID format' });
  }

  if(is_available !== undefined && typeof is_available !== 'boolean'){
    return res.status(400).json({ message: 'is_available must be a boolean' });
  }

  if (badCategory(category)) {
    return res.status(400).json({ message: 'Invalid category' });
  }

  let priceNum = null;
  if (price !== undefined) {
    priceNum = Number(price);
    if (Number.isNaN(priceNum) || priceNum < 0) {
      return res.status(400).json({ message: 'Price must be a number, 0 or more' });
    }
  }

  const result = await db.query(
    ` update menu_items 
      set name = coalesce($1, name),
          description = coalesce($2, description),
          price = coalesce($3, price),
          is_available = coalesce($4, is_available),
          category = coalesce($7, category)
      where id = $5
        and not is_deleted
        and shop_id = (select id from shops where owner_id = $6)
      returning *`,
    [
      name ? name.trim() : null,
      description ? description.trim() : null,
      priceNum,
      is_available ?? null,
      id,
      req.user.id,
      category ?? null
    ]
  );

  if(result.rows.length === 0 ){
    return res.status(404).json({ message: 'Item not found' });
  }
  res.json(result.rows[0]);
});

router.delete('/:id', async (req, res) => {
  const {id} = req.params;

  if (!UUID_RE.test(id)) {
    return res.status(400).json({ message: 'Invalid item ID format' });
  }

  const result = await db.query(
    // Kept in the table, because past orders still show the item.
    `update menu_items
     set is_deleted = true, is_available = false
     where id = $1
       and not is_deleted
       and shop_id = (select id from shops where owner_id = $2)
     returning id`,
     [id, req.user.id]
  );

  if  (result.rows.length === 0) {
    return res.status(404).json({ message: 'Item not found' });
  }
  res.json({ message: 'Item deleted successfully' });
});

// Adds or replaces the item's photo
router.put('/:id/photo', readPhoto('photo', 5), async (req, res) => {
  const { id } = req.params;
  if (!UUID_RE.test(id)) {
    return res.status(400).json({ message: 'Invalid item ID format' });
  }
  if (!req.file) return res.status(400).json({ message: 'A photo is required' });
  if (!photosConfigured()) {
    return res.status(503).json({ message: 'Photo uploads are not set up yet' });
  }

  const found = await db.query(
    `select photo_url from menu_items
     where id = $1
       and not is_deleted
       and shop_id = (select id from shops where owner_id = $2)`,
    [id, req.user.id]
  );
  if (found.rows.length === 0) {
    return res.status(404).json({ message: 'Item not found' });
  }

  const url = await storePhoto(`menu/${id}`, req.file);
  const result = await db.query(
    'update menu_items set photo_url = $1 where id = $2 returning *',
    [url, id]
  );
  removePhoto(found.rows[0].photo_url);
  res.json(result.rows[0]);
});


module.exports = router;