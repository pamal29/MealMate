# Database

PostgreSQL, hosted on Supabase. `backend/db/schema.sql` creates a new database
and `backend/db/updates.sql` brings an existing one up to date.

```mermaid
erDiagram
    users ||--o| shops : owns
    users ||--o{ orders : places
    users ||--o{ notifications : receives
    users ||--o{ devices : "signs in on"
    users ||--o| password_reset_codes : requests
    users ||--o{ favourites : keeps
    shops ||--o{ favourites : "is kept in"
    shops ||--o{ menu_items : sells
    shops ||--o{ orders : receives
    orders ||--|{ order_items : contains
    orders ||--o{ notifications : "is about"
    menu_items ||--o{ order_items : "ordered as"

    users {
        uuid id PK
        text name
        text email UK
        text password_hash
        text google_id UK
        text role "student, shop_owner or admin"
        text phone
        text profile_picture
        boolean is_active
    }
    shops {
        uuid id PK
        uuid owner_id FK "one shop per owner"
        text name
        text category
        text location
        numeric rating
        boolean is_open
        text approval_status "pending, approved or rejected"
        text photo_url
    }
    menu_items {
        uuid id PK
        uuid shop_id FK
        text name
        text description
        numeric price
        text category
        boolean is_available
        text photo_url
        boolean is_deleted
    }
    orders {
        uuid id PK
        uuid student_id FK
        uuid shop_id FK
        text status "pending, accepted or cancelled"
        numeric total
        text note
        integer estimated_minutes
        timestamptz pickup_time
        smallint rating "1 to 5, after pickup"
    }
    order_items {
        uuid id PK
        uuid order_id FK
        uuid menu_item_id FK
        integer quantity
        numeric unit_price
    }
    notifications {
        uuid id PK
        uuid user_id FK
        uuid order_id FK
        text type
        text title
        text body
        boolean is_read
    }
    devices {
        text installation_id PK
        uuid user_id FK
        timestamptz updated_at
    }
    favourites {
        uuid user_id PK, FK
        uuid shop_id PK, FK
    }
    password_reset_codes {
        uuid user_id PK, FK
        text code_hash
        integer attempts
        timestamptz expires_at
    }
```

Every table except `order_items`, `devices` and `favourites` also has `created_at`.

## Design notes

- `order_items.unit_price` keeps the price at the time of the order, so later
  price changes do not alter it.
- Deleted menu items are hidden with `is_deleted` and kept, because past orders
  refer to them.
- Passwords and reset codes are only stored as hashes.
- Row level security is on with no policies. This blocks Supabase's public API,
  and only the backend can read the tables.
- Photos are files in the public `avatars` storage bucket. The tables hold their
  addresses.
