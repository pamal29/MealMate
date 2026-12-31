-- Brings an existing MealMate database up to date with schema.sql.
-- Safe to run more than once. New databases only need schema.sql.

-- Profile pictures
alter table users add column if not exists profile_picture text;

-- Password recovery
create table if not exists password_reset_codes (
  user_id    uuid primary key references users (id) on delete cascade,
  code_hash  text not null,
  attempts   integer not null default 0,
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);
alter table password_reset_codes enable row level security;

-- Google sign-in
alter table users add column if not exists google_id text unique;

-- Shop approval: shops that already exist are approved, new ones start pending
alter table shops add column if not exists approval_status text not null
  default 'approved' check (approval_status in ('pending', 'approved', 'rejected'));
alter table shops alter column approval_status set default 'pending';

-- Push notifications
create table if not exists devices (
  installation_id text primary key,
  user_id         uuid not null references users (id) on delete cascade,
  updated_at      timestamptz not null default now()
);
create index if not exists devices_user_id_idx on devices (user_id);
alter table devices enable row level security;

-- Menu categories: items that already exist go under Other
alter table menu_items add column if not exists category text not null
  default 'Other' check (category in ('Rice & Curry', 'Short Eats', 'Beverages', 'Other'));

-- Order statuses are pending, accepted and cancelled; the later steps were removed
update orders set status = 'accepted'
  where status::text in ('preparing', 'ready', 'collected');

-- Shop and food photos
alter table shops add column if not exists photo_url text;
alter table menu_items add column if not exists photo_url text;

-- Deleted menu items are hidden but kept, because past orders refer to them
alter table menu_items add column if not exists is_deleted boolean not null default false;

-- Ratings that students give an order after pickup
alter table orders add column if not exists rating smallint check (rating between 1 and 5);

-- Favourite shops
create table if not exists favourites (
  user_id uuid not null references users (id) on delete cascade,
  shop_id uuid not null references shops (id) on delete cascade,
  primary key (user_id, shop_id)
);
alter table favourites enable row level security;
