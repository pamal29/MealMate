# Orders and notifications

## Order statuses

An order has one of three statuses, stored in `orders.status`.

| Status | Meaning | Who sets it |
|---|---|---|
| `pending` | Waiting for the shop to answer | Set when the student orders |
| `accepted` | The shop accepted it and gave a pickup time | Shop owner |
| `cancelled` | The shop rejected it, or the student cancelled it | Shop owner or student |

Only a pending order can change. Once it is accepted or cancelled, it is final.
The app shows an accepted order to the student as "Confirmed".

## Order flow

1. The student sends an order to one open, approved shop. The backend works out
   the total from its own prices.
2. The shop owner accepts it with a preparation time from 5 to 180 minutes, or
   rejects it. The pickup time is the current time plus those minutes.
3. The student is notified and collects the food, paying in cash.

The student can cancel while the order is still pending. In the app, accepted
orders move to Previous after the pickup day.

From the pickup time on, the student can rate the order from 1 to 5 stars, and
change that later. The shop's rating is the average of its order ratings.

## Notifications

| Event | Who is told | Type | In the app | Phone alert |
|---|---|---|---|---|
| New order | Shop owner | `new_order` | Bell and message on the dashboard | Yes |
| Order accepted | Student | `order_accepted` | Yes | Yes |
| Order rejected | Student | `order_rejected` | Yes | Yes |

Student notifications are saved in the `notifications` table in the same
transaction as the status change, so one is never saved without the other. The
phone alert is sent afterwards, and a failed alert never affects the order.

Phone alerts use Firebase Cloud Messaging and only work on Android. They stay
off until `FIREBASE_SERVICE_ACCOUNT` is set on the backend and
`google-services.json` is in `mobile/android/app/`. Neither file goes in Git.

## Endpoints

| Method and path | Who | Purpose |
|---|---|---|
| `POST /api/orders` | Student | Place an order |
| `GET /api/orders/mine` | Student | Own orders |
| `PATCH /api/orders/:id/cancel` | Student | Cancel a pending order |
| `PATCH /api/orders/:id/rating` | Student | Send `rating`, 1 to 5, after the pickup time |
| `GET /api/orders/shop` | Shop owner | The shop's orders, optionally `?status=` |
| `PATCH /api/orders/:id/status` | Shop owner | Send `accepted` (with `estimated_minutes`) or `cancelled` |
| `GET /api/notifications` | Signed in | Own notifications |
| `PATCH /api/notifications/:id/read` | Signed in | Mark one as read |
| `POST /api/notifications/devices` | Signed in | Register a phone for alerts |
