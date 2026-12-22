-- Inventory lots persist in ingredients + ingredient_batch.
-- Extra UI fields live on ingredients so BOM can keep using name/unit.

alter table public.ingredients
  add column if not exists pack_label text,
  add column if not exists sku text,
  add column if not exists category text,
  add column if not exists par_level numeric not null default 20,
  add column if not exists updated_at timestamptz not null default now();

alter table public.ingredient_batch
  add column if not exists updated_at timestamptz not null default now();

alter table public.ingredient_batch
  drop constraint if exists ingredient_batch_unit_cost_check;

alter table public.ingredient_batch
  add constraint ingredient_batch_unit_cost_check
  check (unit_cost is null or unit_cost >= 0);

create unique index if not exists ingredient_batch_lot_expiry_key
  on public.ingredient_batch (ingredient_id, lot_number, expiry_date);

create table if not exists public.received_invoice_numbers (
  invoice_number text primary key,
  received_at timestamptz not null default now(),
  received_by uuid references public.profiles (user_id)
);

alter table public.received_invoice_numbers enable row level security;

create or replace function public.can_manage_inventory()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.current_role_name() in ('inventory_staff', 'production_supervisor');
$$;

drop policy if exists "inventory write ingredients" on public.ingredients;
create policy "inventory write ingredients"
  on public.ingredients
  for all
  to authenticated
  using (public.can_manage_inventory())
  with check (public.can_manage_inventory());

drop policy if exists "inventory write ingredient_batch" on public.ingredient_batch;
create policy "inventory write ingredient_batch"
  on public.ingredient_batch
  for all
  to authenticated
  using (public.can_manage_inventory())
  with check (public.can_manage_inventory());

drop policy if exists "auth read received invoices" on public.received_invoice_numbers;
create policy "auth read received invoices"
  on public.received_invoice_numbers
  for select
  to authenticated
  using (auth.uid() is not null);

drop policy if exists "inventory write received invoices" on public.received_invoice_numbers;
create policy "inventory write received invoices"
  on public.received_invoice_numbers
  for insert
  to authenticated
  with check (public.can_manage_inventory());

grant select, insert, update, delete on public.ingredients to authenticated;
grant select, insert, update, delete on public.ingredient_batch to authenticated;
grant select, insert on public.received_invoice_numbers to authenticated;
grant execute on function public.can_manage_inventory() to authenticated;

-- Brand-new empty inventory. Dummy lots are referenced by sample production rows.
delete from public.production_consumption
where ing_batch_id in (select ing_batch_id from public.ingredient_batch);

delete from public.production_ingredients
where ing_batch_id in (select ing_batch_id from public.ingredient_batch)
   or ingredient_id in (select ingredient_id from public.ingredients);

delete from public.ingredient_batch;
delete from public.ingredients;
delete from public.received_invoice_numbers;
