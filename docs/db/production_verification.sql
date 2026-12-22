-- ===========================================================================
-- EyeFlow - FR-03 Production Verification : database objects
-- ---------------------------------------------------------------------------
-- Run this once in the Supabase SQL editor (project > SQL Editor > New query).
-- It is idempotent: every statement is CREATE ... IF NOT EXISTS / OR REPLACE,
-- so it is safe to re-run after edits.
--
-- Assumes the tables already used by the app exist:
--   profiles(user_id, full_name, email, role)
--   products(product_id, product_name, ...)
--   ingredients(ingredient_id, name, unit_of_measure, ...)
--   bom_recipe(product_id, ingredient_id, stage_name, qty_required_per_unit)
--
-- Entity names follow SRS v2.0 Table 3.18 (Data dictionary).
-- Traceability: FR-02, FR-03, FR-04, BR-01, BR-02, BR-06, NFR-01, NFR-05.
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. Tables
-- ---------------------------------------------------------------------------

-- INGREDIENT_BATCH (FR-04). Created here because verification has to commit or
-- reverse movements against it; extend it freely when FR-04 is implemented.
create table if not exists public.ingredient_batch (
  ing_batch_id      uuid primary key default gen_random_uuid(),
  ingredient_id     uuid not null,
  supplier_name     text,
  lot_number        text,
  qty_received      numeric(12,3) not null check (qty_received > 0),
  qty_remaining     numeric(12,3) not null check (qty_remaining >= 0), -- BR-02 / NFR-01
  unit_cost         numeric(12,2) not null check (unit_cost >= 0),
  expiry_date       date,
  storage_location  text,
  received_date     timestamptz not null default now(),
  constraint ingredient_batch_ingredient_id_fkey
    foreign key (ingredient_id) references public.ingredients (ingredient_id),
  constraint ingredient_batch_lot_unique
    unique (ingredient_id, supplier_name, lot_number)
);

-- PRODUCTION_LOG (FR-02 writes it as 'Pending', FR-03 moves it on).
create table if not exists public.production_log (
  prod_log_id       uuid primary key default gen_random_uuid(),
  product_id        uuid not null,
  batch_code        text not null,
  stage_name        text not null,
  qty_produced      numeric(12,3) not null check (qty_produced > 0),
  qty_wasted        numeric(12,3) not null default 0 check (qty_wasted >= 0),
  wastage_reason    text,
  status            text not null default 'Pending'
                      check (status in ('Pending', 'Verified', 'Rejected')),
  logged_by         uuid not null,
  logged_at         timestamptz not null default now(),
  verified_by       uuid,
  verified_at       timestamptz,
  rejection_reason  text,
  constraint production_log_product_id_fkey
    foreign key (product_id) references public.products (product_id),
  constraint production_log_logged_by_fkey
    foreign key (logged_by) references public.profiles (user_id),
  constraint production_log_verified_by_fkey
    foreign key (verified_by) references public.profiles (user_id),
  -- a decision always carries who made it and when
  constraint production_log_decision_complete check (
    (status = 'Pending'  and verified_by is null and verified_at is null)
    or (status = 'Verified' and verified_by is not null and verified_at is not null)
    or (status = 'Rejected' and verified_by is not null and verified_at is not null
        and coalesce(btrim(rejection_reason), '') <> '')   -- FR-03 exception flow
  )
);

-- Ingredient batches consumed by one production entry (FR-02 input,
-- shown to the verifier in FR-03, reversed on rejection).
create table if not exists public.production_consumption (
  consumption_id    uuid primary key default gen_random_uuid(),
  prod_log_id       uuid not null,
  ing_batch_id      uuid not null,
  qty_consumed      numeric(12,3) not null check (qty_consumed >= 0),
  qty_wasted        numeric(12,3) not null default 0 check (qty_wasted >= 0),
  constraint production_consumption_prod_log_fkey
    foreign key (prod_log_id) references public.production_log (prod_log_id)
    on delete cascade,
  constraint production_consumption_ing_batch_fkey
    foreign key (ing_batch_id) references public.ingredient_batch (ing_batch_id)
);

-- PRODUCT_BATCH - finished goods, created only on approval (BR-01).
create table if not exists public.product_batch (
  prod_batch_id     uuid primary key default gen_random_uuid(),
  prod_log_id       uuid not null unique,
  batch_code        text not null,
  qty               numeric(12,3) not null check (qty > 0),
  expiry_date       date,
  storage_location  text,
  dispatch_status   text not null default 'In Stock'
                      check (dispatch_status in
                        ('In Stock', 'Dispatched', 'In Transit', 'Delivered')),
  customer_name     text,
  created_at        timestamptz not null default now(),
  constraint product_batch_prod_log_fkey
    foreign key (prod_log_id) references public.production_log (prod_log_id)
);

-- STOCK_MOVEMENT_AUDIT - append-only movement history (NFR-05, BR-06).
-- 'Reversal' is added to the SRS Table 3.18 movement list because FR-03
-- rejection must undo provisional movements without deleting history (BR-06).
-- Raise this as a change request under SRS Section 4.4 when the SRS is updated.
create table if not exists public.stock_movement_audit (
  movement_id       uuid primary key default gen_random_uuid(),
  item_type         text not null check (item_type in ('Ingredient', 'Product')),
  batch_id          uuid not null,
  movement_type     text not null check (movement_type in
                      ('Receive', 'Issue', 'Consume', 'Waste', 'Dispatch', 'Reversal')),
  qty_delta         numeric(12,3) not null,
  prod_log_id       uuid,
  user_id           uuid not null,
  note              text,
  created_at        timestamptz not null default now(),
  constraint stock_movement_audit_user_fkey
    foreign key (user_id) references public.profiles (user_id)
);

-- ---------------------------------------------------------------------------
-- 2. Indexes - the verification queue is read most often (NFR-06)
-- ---------------------------------------------------------------------------
create index if not exists production_log_status_logged_at_idx
  on public.production_log (status, logged_at desc);
create index if not exists production_log_logged_by_idx
  on public.production_log (logged_by);
create index if not exists production_consumption_prod_log_idx
  on public.production_consumption (prod_log_id);
create index if not exists stock_movement_audit_batch_idx
  on public.stock_movement_audit (batch_id, created_at desc);

-- ---------------------------------------------------------------------------
-- 3. Helper - the caller's role, read from profiles
-- ---------------------------------------------------------------------------
create or replace function public.current_user_role()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select p.role from public.profiles p where p.user_id = auth.uid();
$$;

-- ---------------------------------------------------------------------------
-- 4. Row Level Security (FR-01 AC-02, BR-07)
-- ---------------------------------------------------------------------------
alter table public.production_log        enable row level security;
alter table public.production_consumption enable row level security;
alter table public.ingredient_batch      enable row level security;
alter table public.product_batch         enable row level security;
alter table public.stock_movement_audit  enable row level security;

-- Read: the supervisor who logged it, verification staff and management.
drop policy if exists production_log_select on public.production_log;
create policy production_log_select on public.production_log
  for select to authenticated
  using (
    logged_by = auth.uid()
    or public.current_user_role() in ('verification_staff', 'management')
  );

-- Insert: the supervisor records their own entries as 'Pending' (FR-02, BR-01).
drop policy if exists production_log_insert on public.production_log;
create policy production_log_insert on public.production_log
  for insert to authenticated
  with check (logged_by = auth.uid() and status = 'Pending');

-- No direct UPDATE policy on purpose: approval and rejection run through the
-- two SECURITY DEFINER functions below, so the status change, the inventory
-- movements and the audit rows always commit together.

drop policy if exists production_consumption_select on public.production_consumption;
create policy production_consumption_select on public.production_consumption
  for select to authenticated
  using (
    exists (
      select 1 from public.production_log l
      where l.prod_log_id = production_consumption.prod_log_id
        and (l.logged_by = auth.uid()
             or public.current_user_role() in ('verification_staff', 'management'))
    )
  );

drop policy if exists production_consumption_insert on public.production_consumption;
create policy production_consumption_insert on public.production_consumption
  for insert to authenticated
  with check (
    exists (
      select 1 from public.production_log l
      where l.prod_log_id = production_consumption.prod_log_id
        and l.logged_by = auth.uid()
        and l.status = 'Pending'
    )
  );

drop policy if exists ingredient_batch_select on public.ingredient_batch;
create policy ingredient_batch_select on public.ingredient_batch
  for select to authenticated using (true);

drop policy if exists product_batch_select on public.product_batch;
create policy product_batch_select on public.product_batch
  for select to authenticated using (true);

drop policy if exists stock_movement_audit_select on public.stock_movement_audit;
create policy stock_movement_audit_select on public.stock_movement_audit
  for select to authenticated using (true);

-- BR-06: audit rows are never edited or deleted by a client, and are written
-- only by the functions below.
revoke insert, update, delete on public.stock_movement_audit from authenticated;
revoke update, delete on public.production_log from authenticated;
revoke update, delete on public.product_batch from authenticated;

-- ---------------------------------------------------------------------------
-- 4b. Read model for the verification queue (UI-06)
-- ---------------------------------------------------------------------------
-- The queue has to show the name of the supervisor who submitted each record,
-- but public.profiles only lets a user read their own row ("own profile read").
-- Rather than widening that policy on a PDPA-sensitive table, this view exposes
-- full_name alone and applies the same access rule as the production_log
-- policy in its own WHERE clause.
--
-- The view deliberately runs with the privileges of its owner (the PostgreSQL
-- default, security_invoker = off), which is what lets it read the one column
-- it needs from profiles. Do not switch security_invoker on: the WHERE clause
-- below is the access control, and turning it on would empty the name columns
-- again. Supabase's database linter flags this as a "security definer view" -
-- that warning is expected here and the gate is the WHERE clause.
create or replace view public.verification_queue as
select
  l.prod_log_id,
  l.batch_code,
  l.stage_name,
  l.qty_produced,
  l.qty_wasted,
  l.wastage_reason,
  l.status,
  l.logged_at,
  l.verified_at,
  l.rejection_reason,
  jsonb_build_object('product_name', p.product_name) as products,
  case when lp.user_id is null then null
       else jsonb_build_object('full_name', lp.full_name) end as logged_by_user,
  case when vp.user_id is null then null
       else jsonb_build_object('full_name', vp.full_name) end as verified_by_user,
  coalesce(
    (
      select jsonb_agg(
               jsonb_build_object(
                 'qty_consumed', c.qty_consumed,
                 'qty_wasted',   c.qty_wasted,
                 'ingredient_batch', jsonb_build_object(
                   'lot_number',       b.lot_number,
                   'expiry_date',      b.expiry_date,
                   'storage_location', b.storage_location,
                   'ingredients', jsonb_build_object(
                     'name',            i.name,
                     'unit_of_measure', i.unit_of_measure
                   )
                 )
               )
               order by i.name
             )
      from public.production_consumption c
      join public.ingredient_batch b on b.ing_batch_id = c.ing_batch_id
      join public.ingredients      i on i.ingredient_id = b.ingredient_id
      where c.prod_log_id = l.prod_log_id
    ),
    '[]'::jsonb
  ) as production_consumption
from public.production_log l
join public.products p on p.product_id = l.product_id
left join public.profiles lp on lp.user_id = l.logged_by
left join public.profiles vp on vp.user_id = l.verified_by
where l.logged_by = auth.uid()                                   -- own records
   or public.current_user_role() in ('verification_staff', 'management');

revoke all on public.verification_queue from anon;
grant select on public.verification_queue to authenticated;

-- ---------------------------------------------------------------------------
-- 5. FR-03 AC-01 : approve a pending record
-- ---------------------------------------------------------------------------
-- Everything in one transaction: status -> 'Verified', finished goods committed
-- to PRODUCT_BATCH (BR-01), one audit row per consumption and wastage (NFR-05).
-- Error messages are the tokens the Flutter layer maps to SRS messages.
create or replace function public.verify_production_log(p_prod_log_id uuid)
returns public.production_log
language plpgsql
security definer
set search_path = public
as $$
declare
  v_log   public.production_log;
  v_role  text := public.current_user_role();
  v_row   record;
begin
  if v_role is distinct from 'verification_staff' then
    raise exception 'FORBIDDEN_ROLE';            -- FR-03 unauthorised role
  end if;

  -- Lock the row so two verifiers cannot action the same record (NFR-01).
  select * into v_log
  from public.production_log
  where prod_log_id = p_prod_log_id
  for update;

  if not found then
    raise exception 'RECORD_NOT_FOUND';
  end if;
  if v_log.status <> 'Pending' then
    raise exception 'ALREADY_ACTIONED';          -- FR-03 exception flow
  end if;

  update public.production_log
     set status      = 'Verified',
         verified_by = auth.uid(),
         verified_at = now()
   where prod_log_id = p_prod_log_id
  returning * into v_log;

  -- Commit the ingredient movements that were provisional until now.
  for v_row in
    select c.ing_batch_id, c.qty_consumed, c.qty_wasted
    from public.production_consumption c
    where c.prod_log_id = p_prod_log_id
  loop
    if v_row.qty_consumed > 0 then
      insert into public.stock_movement_audit
        (item_type, batch_id, movement_type, qty_delta, prod_log_id, user_id, note)
      values ('Ingredient', v_row.ing_batch_id, 'Consume', -v_row.qty_consumed,
              p_prod_log_id, auth.uid(), 'Verified production ' || v_log.batch_code);
    end if;
    if v_row.qty_wasted > 0 then
      insert into public.stock_movement_audit
        (item_type, batch_id, movement_type, qty_delta, prod_log_id, user_id, note)
      values ('Ingredient', v_row.ing_batch_id, 'Waste', -v_row.qty_wasted,
              p_prod_log_id, auth.uid(), 'Verified production ' || v_log.batch_code);
    end if;
  end loop;

  -- Commit the finished goods (BR-01). One product batch per production log.
  insert into public.product_batch (prod_log_id, batch_code, qty)
  values (p_prod_log_id, v_log.batch_code, v_log.qty_produced)
  on conflict (prod_log_id) do nothing;

  insert into public.stock_movement_audit
    (item_type, batch_id, movement_type, qty_delta, prod_log_id, user_id, note)
  select 'Product', b.prod_batch_id, 'Receive', v_log.qty_produced,
         p_prod_log_id, auth.uid(), 'Verified production ' || v_log.batch_code
  from public.product_batch b
  where b.prod_log_id = p_prod_log_id;

  return v_log;
end;
$$;

-- ---------------------------------------------------------------------------
-- 6. FR-03 AC-02 : reject a pending record
-- ---------------------------------------------------------------------------
-- Status -> 'Rejected' with the reason, provisional ingredient deductions put
-- back, and a 'Reversal' audit row for each one (BR-06: history is not deleted).
create or replace function public.reject_production_log(
  p_prod_log_id uuid,
  p_reason      text
)
returns public.production_log
language plpgsql
security definer
set search_path = public
as $$
declare
  v_log   public.production_log;
  v_role  text := public.current_user_role();
  v_row   record;
begin
  if v_role is distinct from 'verification_staff' then
    raise exception 'FORBIDDEN_ROLE';
  end if;
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'REASON_REQUIRED';           -- FR-03 exception flow
  end if;

  select * into v_log
  from public.production_log
  where prod_log_id = p_prod_log_id
  for update;

  if not found then
    raise exception 'RECORD_NOT_FOUND';
  end if;
  if v_log.status <> 'Pending' then
    raise exception 'ALREADY_ACTIONED';
  end if;

  update public.production_log
     set status           = 'Rejected',
         verified_by      = auth.uid(),
         verified_at      = now(),
         rejection_reason = btrim(p_reason)
   where prod_log_id = p_prod_log_id
  returning * into v_log;

  -- Put the provisional deductions back on the ingredient batches.
  for v_row in
    select c.ing_batch_id, (c.qty_consumed + c.qty_wasted) as qty_back
    from public.production_consumption c
    where c.prod_log_id = p_prod_log_id
  loop
    if v_row.qty_back > 0 then
      update public.ingredient_batch
         set qty_remaining = least(qty_received, qty_remaining + v_row.qty_back)
       where ing_batch_id = v_row.ing_batch_id;

      insert into public.stock_movement_audit
        (item_type, batch_id, movement_type, qty_delta, prod_log_id, user_id, note)
      values ('Ingredient', v_row.ing_batch_id, 'Reversal', v_row.qty_back,
              p_prod_log_id, auth.uid(),
              'Rejected production ' || v_log.batch_code || ': ' || v_log.rejection_reason);
    end if;
  end loop;

  return v_log;
end;
$$;

revoke all on function public.verify_production_log(uuid) from public;
revoke all on function public.reject_production_log(uuid, text) from public;
grant execute on function public.verify_production_log(uuid) to authenticated;
grant execute on function public.reject_production_log(uuid, text) to authenticated;

-- ===========================================================================
-- 7. Optional demo data for LOGTEST (run on a test project only).
--    Creates one pending record with two consumed ingredient batches, using
--    whichever product / supervisor / ingredients already exist.
-- ===========================================================================
-- do $$
-- declare
--   v_product    uuid;
--   v_supervisor uuid;
--   v_log        uuid;
--   v_ing        record;
--   v_batch      uuid;
-- begin
--   select product_id into v_product from public.products limit 1;
--   select user_id   into v_supervisor from public.profiles
--     where role = 'production_supervisor' limit 1;
--   if v_product is null or v_supervisor is null then
--     raise notice 'Need at least one product and one production_supervisor profile.';
--     return;
--   end if;
--
--   insert into public.production_log
--     (product_id, batch_code, stage_name, qty_produced, qty_wasted,
--      wastage_reason, logged_by)
--   values (v_product, 'PRD-2026-089', 'Baking', 120, 3, 'Burnt tray',
--           v_supervisor)
--   returning prod_log_id into v_log;
--
--   for v_ing in select ingredient_id from public.ingredients limit 2 loop
--     v_batch := null;
--     insert into public.ingredient_batch
--       (ingredient_id, supplier_name, lot_number, qty_received, qty_remaining,
--        unit_cost, expiry_date, storage_location)
--     values (v_ing.ingredient_id, 'Demo Supplier',
--             'LOT-' || substr(v_ing.ingredient_id::text, 1, 6),
--             100, 90, 4.50, current_date + 180, 'Store A')
--     on conflict on constraint ingredient_batch_lot_unique do nothing
--     returning ing_batch_id into v_batch;
--
--     if v_batch is not null then
--       insert into public.production_consumption
--         (prod_log_id, ing_batch_id, qty_consumed, qty_wasted)
--       values (v_log, v_batch, 10, 0.5);
--     end if;
--   end loop;
-- end $$;
