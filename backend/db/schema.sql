-- MealMate database schema (PostgreSQL 13+ / Supabase).
--
-- Creates every table the API uses, for setting up a new, empty database:
--   psql "$DATABASE_URL" -f backend/db/schema.sql
-- or paste it into the Supabase SQL editor.
--
-- Written from the queries in backend/src, so the original database may use
-- different column types (for example enums) for the same columns.

begin;

create table users (
  id              uuid primary key default gen_random_uuid(),
  name            text not null,
  -- The API always stores emails in lower case.
  email           text not null unique check (email = lower(email)),
  password_hash   text not null,
  -- Google's account ID, for users who signed up with Google.
  google_id       text unique,
  role            text not null default 'student'
                  check (role in ('student', 'shop_owner', 'admin')),
  phone           text,
  profile_picture text,
  is_active       boolean not null default true,
  created_at      timestamptz not null default now()
);

-- At most one password reset code per user; only its hash is stored.
create table password_reset_codes (
  user_id    uuid primary key references users (id) on delete cascade,
  code_hash  text not null,
  attempts   integer not null default 0,
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);

create table shops (
  id         uuid primary key default gen_random_uuid(),
  -- Unique because each owner has one shop.
  owner_id   uuid not null unique references users (id) on delete cascade,
  name       text not null,
  category   text not null,
  location   text not null,
  -- The average of its orders' ratings; 0 until there is one.
  rating     numeric(2, 1) not null default 0 check (rating between 0 and 5),
  is_open    boolean not null default true,
  -- Students only see approved shops; an admin decides.
  approval_status text not null default 'pending'
             check (approval_status in ('pending', 'approved', 'rejected')),
  photo_url  text,
  created_at timestamptz not null default now()
);

create table menu_items (
  id           uuid primary key default gen_random_uuid(),
  shop_id      uuid not null references shops (id) on delete cascade,
  name         text not null,
  description  text,
  price        numeric(10, 2) not null check (price >= 0),
  category     text not null default 'Other'
               check (category in ('Rice & Curry', 'Short Eats', 'Beverages', 'Other')),
  is_available boolean not null default true,
  photo_url    text,
  -- Deleted items are hidden but kept, because past orders refer to them.
  is_deleted   boolean not null default false,
  created_at   timestamptz not null default now()
);
create index menu_items_shop_id_idx on menu_items (shop_id);

create table orders (
  id                uuid primary key default gen_random_uuid(),
  student_id        uuid not null references users (id),
  shop_id           uuid not null references shops (id),
  -- A shop rejecting an order also stores 'cancelled'.
  status            text not null default 'pending'
                    check (status in ('pending', 'accepted', 'cancelled')),
  total             numeric(10, 2) not null check (total >= 0),
  note              text check (char_length(note) <= 200),
  estimated_minutes integer check (estimated_minutes between 5 and 180),
  pickup_time       timestamptz,
  -- The student's rating, given after pickup.
  rating            smallint check (rating between 1 and 5),
  created_at        timestamptz not null default now()
);
create index orders_student_id_idx on orders (student_id, created_at desc);
create index orders_shop_id_idx on orders (shop_id, created_at desc);

create table order_items (
  id           uuid primary key default gen_random_uuid(),
  order_id     uuid not null references orders (id) on delete cascade,
  menu_item_id uuid not null references menu_items (id),
  quantity     integer not null check (quantity between 1 and 20),
  -- The price when the order was placed, so later price changes don't alter it.
  unit_price   numeric(10, 2) not null check (unit_price >= 0),
  unique (order_id, menu_item_id)
);

create table notifications (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references users (id) on delete cascade,
  order_id   uuid references orders (id) on delete cascade,
  type       text not null,
  title      text not null,
  body       text not null,
  is_read    boolean not null default false,
  created_at timestamptz not null default now()
);
create index notifications_user_id_idx on notifications (user_id, created_at desc);

-- Phones that get push notifications, one row per signed-in phone.
create table devices (
  installation_id text primary key,
  user_id         uuid not null references users (id) on delete cascade,
  updated_at      timestamptz not null default now()
);
create index devices_user_id_idx on devices (user_id);

create table favourites (
  user_id uuid not null references users (id) on delete cascade,
  shop_id uuid not null references shops (id) on delete cascade,
  primary key (user_id, shop_id)
);

-- Supabase also serves tables over its own public API. Row level security with
-- no policies blocks that; the backend connects as the owner and is unaffected.
alter table users enable row level security;
alter table password_reset_codes enable row level security;
alter table shops enable row level security;
alter table menu_items enable row level security;
alter table orders enable row level security;
alter table order_items enable row level security;
alter table notifications enable row level security;
alter table devices enable row level security;
alter table favourites enable row level security;

commit;
