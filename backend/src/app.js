const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const db = require('./config/db');
const { errorHandler } = require('./middleware/error');

const app = express();
const path = require('path');

app.use(helmet());
app.use(cors());
app.use(express.json());


app.use('/api/auth', require('./modules/auth/auth.routes')); 
app.use('/api/auth', require('./modules/auth/password-reset.routes'));
app.use('/api/auth', require('./modules/auth/google.routes'));
app.use('/api/shops', require('./modules/shops/shops.public.routes'));
app.use('/api/shops', require('./modules/shops/shops.routes'));
app.use('/api/menu', require('./modules/menu/menu.routes'));
app.use('/api/orders', require('./modules/orders/orders.routes'));
app.use('/api/favourites', require('./modules/favourites/favourites.routes'));
app.use('/api/notifications', require('./modules/notifications/notifications.routes'));
app.use('/api/admin', require('./modules/admin/admin.routes'));
app.use('/api/profile', require('./modules/profile/profile.routes'));

app.get('/health', (req, res) => {
  res.json({ status: 'ok', service: 'mealmate-api' });
});

app.get('/db-test', async (req, res) => {
  try {
    const { rows } = await db.query('select count(*) from users');
    res.json({ connected: true, users: rows[0].count });
  } catch (err) {
    console.error(err);
    res.status(500).json({ connected: false, error: err.message });
  }
});

app.use((req, res) => {
  res.status(404).json({ message: 'Not found' });
});

app.use(errorHandler);

module.exports = app;