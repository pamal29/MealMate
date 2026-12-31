# API

All paths start with `/api`. Requests and replies use JSON, except photo
uploads. Where a login is needed, send `Authorization: Bearer <token>` with the
token from signing in. Errors look like `{ "message": "..." }`.

| Code | Meaning |
|---|---|
| 400 | Something in the request is missing or wrong |
| 401 | Not signed in, the login expired, or the account is deactivated |
| 403 | This role may not do that |
| 404 | Not found, or it belongs to someone else |
| 409 | Conflict, such as an email already registered or a closed shop |
| 503 | That feature has not been set up on the server |

## Accounts

| Method and path | Who | Body or purpose |
|---|---|---|
| `POST /auth/register` | Anyone | `name`, `email`, `password` (6 or more), optional `phone`, `role` (`student` or `shop_owner`) |
| `POST /auth/login` | Anyone | `email`, `password` |
| `POST /auth/google` | Anyone | `id_token` from Google; creates a student the first time |
| `GET /auth/me` | Signed in | The signed-in user |
| `POST /auth/forgot-password` | Anyone | `email`; sends an 8-digit code that lasts 15 minutes |
| `POST /auth/reset-password` | Anyone | `email`, `code`, `password` |
| `GET /profile` | Student | Own profile |
| `PATCH /profile` | Student | Form fields `name`, `email`, `phone`, `new_password`, `current_password` and image `profile_picture` (up to 2 MB) |

Registering and signing in reply with `{ token, user }`. Changing the email or
password needs `current_password`.

## Shops and menus

| Method and path | Who | Body or purpose |
|---|---|---|
| `GET /shops` | Anyone | Approved shops, open ones first |
| `GET /shops/:id` | Anyone | One approved shop with its available items |
| `POST /shops` | Shop owner | `name`, `category`, `location`; one shop each, waits for approval |
| `GET /shops/mine` | Shop owner | Own shop |
| `PUT /shops/mine` | Shop owner | Any of `name`, `category`, `location`, `is_open` |
| `PUT /shops/mine/photo` | Shop owner | Form with image `photo` (up to 5 MB) |
| `GET /menu/mine` | Shop owner | Own menu |
| `POST /menu` | Shop owner | `name`, `price`, optional `description`, `category` |
| `PUT /menu/:id` | Shop owner | Any of those fields, or `is_available` |
| `PUT /menu/:id/photo` | Shop owner | Form with image `photo` (up to 5 MB) |
| `DELETE /menu/:id` | Shop owner | Removes the item; past orders keep it |
| `GET /favourites` | Student | `{ shop_ids }` of favourite shops |
| `PUT /favourites/:shopId` | Student | Add a favourite |
| `DELETE /favourites/:shopId` | Student | Remove a favourite |

Item categories are `Rice & Curry`, `Short Eats`, `Beverages` and `Other`.
Images can be JPG, PNG or WebP.

## Orders and notifications

See [Orders and notifications](orders-and-notifications.md). A new order looks
like this; the server works out the prices:

```json
{
  "shop_id": "<shop id>",
  "items": [{ "menu_item_id": "<item id>", "quantity": 2 }],
  "note": "Less spicy please"
}
```

Quantities go from 1 to 20, and the optional note up to 200 characters.

## Administration

All of these need an administrator.

| Method and path | Body or purpose |
|---|---|
| `GET /admin/users` | Users, up to 100 |
| `PATCH /admin/users/:id/status` | `is_active`: true or false; not for your own account |
| `GET /admin/shops` | All shops with their approval status |
| `PATCH /admin/shops/:id/approval` | `status`: `approved` or `rejected` |
| `GET /admin/orders` | Orders, up to 100, optionally `?status=` |

`GET /health` (without `/api`) replies when the server is running.
