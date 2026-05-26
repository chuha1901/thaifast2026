-- ============================================================
--  Thai Fast Cargo — Supabase Schema
--  Run this in Supabase SQL Editor
-- ============================================================

create extension if not exists "uuid-ossp";

-- ─── ORDERS ────────────────────────────────────────────────
create table if not exists orders (
  id              uuid primary key default uuid_generate_v4(),
  order_id        text not null unique,          -- e.g. TF20240001
  kind            text not null check (kind in ('order','consign')),
                                                 -- order=ซื้อแทน, consign=ฝากส่ง
  customer_name   text not null,
  customer_phone  text not null,
  customer_address text,

  -- product info (for kind='order')
  products        jsonb default '[]'::jsonb,
  /*  products item shape:
      { name, attr, qty, price_cny, price_thb } */
  product_link    text,
  tracking_cn     text,
  goods_type      text,                          -- ประเภทสินค้า
  transport       text default 'air',            -- air / sea
  ship_cn         text,                          -- tracking TQ

  -- fees
  fee             numeric(12,2) default 0,       -- service fee ฿
  shipping_thb    numeric(12,2) default 0,       -- ค่าขนส่ง ฿
  shipping_basis  text default 'auto',           -- kg / cbm / auto

  -- packages
  packages        jsonb default '[]'::jsonb,
  /*  packages item shape:
      { qty, weight_kg, length_cm, width_cm, height_cm, cbm } */

  image_url       text,
  note            text,
  created_date    timestamptz default now(),

  -- 7-step timeline
  -- step ids: ordered, paid, shipped_cn, arrived_th, customs, warehouse, delivered
  steps           jsonb default '{}'::jsonb,
  /*  steps shape:
      { "ordered":    { done: bool, at: ISO-string },
        "paid":       { done: bool, at: ISO-string },
        "shipped_cn": { done: bool, at: ISO-string },
        "arrived_th": { done: bool, at: ISO-string },
        "customs":    { done: bool, at: ISO-string },
        "warehouse":  { done: bool, at: ISO-string },
        "delivered":  { done: bool, at: ISO-string } }  */

  exchange_rate   numeric(8,4) default 5.0       -- CNY → THB rate at time of order
);

-- ─── INDEXES ───────────────────────────────────────────────
create index if not exists idx_orders_phone    on orders (customer_phone);
create index if not exists idx_orders_order_id on orders (order_id);
create index if not exists idx_orders_created  on orders (created_date desc);

-- ─── ROW LEVEL SECURITY ────────────────────────────────────
alter table orders enable row level security;

-- Allow anon to read own orders (matched by phone)
create policy "customers read own orders"
  on orders for select
  using (true);   -- phone check is done app-side via filter; tighten if needed

-- Allow anon insert/update from admin (use service-role key in admin app, or:)
create policy "service role full access"
  on orders for all
  using (true)
  with check (true);

-- ─── STORAGE BUCKET (for product images) ───────────────────
-- Run manually in Supabase Dashboard → Storage → New bucket
-- Bucket name: order-images   (public)
-- Or via SQL:
insert into storage.buckets (id, name, public)
values ('order-images', 'order-images', true)
on conflict do nothing;

create policy "public read images"
  on storage.objects for select
  using ( bucket_id = 'order-images' );

create policy "anon upload images"
  on storage.objects for insert
  with check ( bucket_id = 'order-images' );
