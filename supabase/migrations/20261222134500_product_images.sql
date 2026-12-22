alter table public.ingredients
  add column if not exists image_path text;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'product-images',
  'product-images',
  true,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "product images public read" on storage.objects;
create policy "product images public read"
  on storage.objects
  for select
  to public
  using (bucket_id = 'product-images');

drop policy if exists "inventory upload product images" on storage.objects;
create policy "inventory upload product images"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'product-images'
    and public.can_manage_inventory()
  );

drop policy if exists "inventory update product images" on storage.objects;
create policy "inventory update product images"
  on storage.objects
  for update
  to authenticated
  using (
    bucket_id = 'product-images'
    and public.can_manage_inventory()
  )
  with check (
    bucket_id = 'product-images'
    and public.can_manage_inventory()
  );

drop policy if exists "inventory delete product images" on storage.objects;
create policy "inventory delete product images"
  on storage.objects
  for delete
  to authenticated
  using (
    bucket_id = 'product-images'
    and public.can_manage_inventory()
  );
