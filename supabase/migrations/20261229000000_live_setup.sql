-- The live Jevvels server setup, copied on 2026-12-29 (read-only lookup).
-- This is how the live server ALREADY is. Never run it there: it is for
-- building a new, empty project, such as a test database.
--
-- It holds no user data and no keys. See ../README.md for the steps that
-- are not in this file.

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists http with schema public;
create extension if not exists pg_net with schema public;

-- Tables

create table public.bill_images (
  id uuid default gen_random_uuid() not null,
  path text not null,
  constraint bill_images_pkey PRIMARY KEY (id)
);

create table public.item_images (
  id uuid default gen_random_uuid() not null,
  path text not null,
  constraint item_images_pkey PRIMARY KEY (id)
);

create table public.categories (
  id uuid default gen_random_uuid() not null,
  name text not null,
  constraint categories_pkey PRIMARY KEY (id)
);

create table public.shops (
  id uuid default gen_random_uuid() not null,
  name text not null,
  constraint shops_pkey PRIMARY KEY (id)
);

create table public.jewelry_items (
  id text not null,
  user_id text not null,
  category_id uuid,
  shop_id uuid,
  total_weight real,
  bill_images_id uuid,
  item_images_id uuid,
  notes text,
  constraint jewelry_items_pkey PRIMARY KEY (id),
  constraint jewelry_items_bill_images_id_fkey FOREIGN KEY (bill_images_id) REFERENCES bill_images(id),
  constraint jewelry_items_category_id_fkey FOREIGN KEY (category_id) REFERENCES categories(id),
  constraint jewelry_items_item_images_id_fkey FOREIGN KEY (item_images_id) REFERENCES item_images(id),
  constraint jewelry_items_shop_id_fkey FOREIGN KEY (shop_id) REFERENCES shops(id)
);

create table public.metals (
  id text not null,
  jewelry_item_id text,
  type text not null,
  weight real not null,
  karat integer,
  purity integer,
  user_id text not null,
  constraint metals_pkey PRIMARY KEY (id)
);

create table public.metals_cache (
  fetched_at date not null,
  metal text not null,
  price_in_inr double precision not null,
  constraint metals_cache_pkey PRIMARY KEY (fetched_at, metal)
);

create table public.pricing_details (
  id text not null,
  jewelry_item_id text,
  total_price real,
  making_cost real,
  precious_metals_rate real,
  constraint pricing_details_pkey PRIMARY KEY (id),
  constraint pricing_details_jewelry_item_id_fkey FOREIGN KEY (jewelry_item_id) REFERENCES jewelry_items(id)
);

-- Who may use the tables. The rules below then limit which rows they see.

revoke all on public.bill_images from anon, authenticated, service_role;
grant all on public.bill_images to anon;
grant all on public.bill_images to authenticated;
grant all on public.bill_images to service_role;
revoke all on public.item_images from anon, authenticated, service_role;
grant all on public.item_images to anon;
grant all on public.item_images to authenticated;
grant all on public.item_images to service_role;
revoke all on public.categories from anon, authenticated, service_role;
grant all on public.categories to anon;
grant all on public.categories to authenticated;
grant all on public.categories to service_role;
revoke all on public.shops from anon, authenticated, service_role;
grant all on public.shops to anon;
grant all on public.shops to authenticated;
grant all on public.shops to service_role;
revoke all on public.jewelry_items from anon, authenticated, service_role;
grant all on public.jewelry_items to anon;
grant all on public.jewelry_items to authenticated;
grant all on public.jewelry_items to service_role;
revoke all on public.metals from anon, authenticated, service_role;
grant all on public.metals to anon;
grant all on public.metals to authenticated;
grant all on public.metals to service_role;
revoke all on public.metals_cache from anon, authenticated, service_role;
grant select, references, trigger, maintain on public.metals_cache to anon;
grant select, references, trigger, maintain on public.metals_cache to authenticated;
grant all on public.metals_cache to service_role;
revoke all on public.pricing_details from anon, authenticated, service_role;
grant all on public.pricing_details to anon;
grant all on public.pricing_details to authenticated;
grant all on public.pricing_details to service_role;

alter table public.bill_images enable row level security;
alter table public.item_images enable row level security;
alter table public.categories enable row level security;
alter table public.shops enable row level security;
alter table public.jewelry_items enable row level security;
alter table public.metals enable row level security;
alter table public.metals_cache enable row level security;
alter table public.pricing_details enable row level security;

create policy "Public read" on public.bill_images
  for select to public
  using (true);

create policy "User write" on public.bill_images
  for all to public
  using ((auth.role() = 'authenticated'::text));

create policy "Public read" on public.categories
  for select to public
  using (true);

create policy "User write" on public.categories
  for all to public
  using ((auth.role() = 'authenticated'::text));

create policy "Public read" on public.item_images
  for select to public
  using (true);

create policy "User write" on public.item_images
  for all to public
  using ((auth.role() = 'authenticated'::text));

create policy "User can delete own items" on public.jewelry_items
  for delete to public
  using ((user_id = (auth.uid())::text));

create policy "User can insert own items" on public.jewelry_items
  for insert to public
  with check ((user_id = (auth.uid())::text));

create policy "User can read own items" on public.jewelry_items
  for select to public
  using ((user_id = (auth.uid())::text));

create policy "User can update own items" on public.jewelry_items
  for update to public
  using ((user_id = (auth.uid())::text));

create policy "metal_delete" on public.metals
  for delete to public
  using ((user_id = (auth.uid())::text));

create policy "metal_insert" on public.metals
  for insert to public
  with check ((user_id = (auth.uid())::text));

create policy "metal_select" on public.metals
  for select to public
  using ((user_id = (auth.uid())::text));

create policy "Anyone can read metal prices" on public.metals_cache
  for select to anon, authenticated
  using (true);

create policy "User can delete own pricing details" on public.pricing_details
  for delete to public
  using ((EXISTS ( SELECT 1
   FROM jewelry_items ji
  WHERE ((ji.id = pricing_details.jewelry_item_id) AND (ji.user_id = (auth.uid())::text)))));

create policy "User can insert own pricing details" on public.pricing_details
  for insert to public
  with check ((EXISTS ( SELECT 1
   FROM jewelry_items ji
  WHERE ((ji.id = pricing_details.jewelry_item_id) AND (ji.user_id = (auth.uid())::text)))));

create policy "User can read own pricing details" on public.pricing_details
  for select to public
  using ((EXISTS ( SELECT 1
   FROM jewelry_items ji
  WHERE ((ji.id = pricing_details.jewelry_item_id) AND (ji.user_id = (auth.uid())::text)))));

create policy "User can update own pricing details" on public.pricing_details
  for update to public
  using ((EXISTS ( SELECT 1
   FROM jewelry_items ji
  WHERE ((ji.id = pricing_details.jewelry_item_id) AND (ji.user_id = (auth.uid())::text)))));

create policy "Public read" on public.shops
  for select to public
  using (true);

create policy "User write" on public.shops
  for all to public
  using ((auth.role() = 'authenticated'::text));

-- Photos: a private bucket where everyone reaches only their own files.

insert into storage.buckets (id, name, public)
values ('images', 'images', false);

create policy "Allow user read access to own files" on storage.objects
  for select to authenticated
  using (((bucket_id = 'images'::text) AND (owner = auth.uid())));

create policy "Allow user to delete their own files" on storage.objects
  for delete to authenticated
  using (((bucket_id = 'images'::text) AND (owner = auth.uid())));

create policy "Allow user to update their own files" on storage.objects
  for update to authenticated
  using (((bucket_id = 'images'::text) AND (owner = auth.uid())))
  with check (((bucket_id = 'images'::text) AND (owner = auth.uid())));

create policy "Allow user to upload their own files" on storage.objects
  for insert to authenticated
  with check (((bucket_id = 'images'::text) AND (owner = auth.uid())));

-- Functions

CREATE OR REPLACE FUNCTION public.delete_current_user()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  -- auth user id as TEXT (matches jewelry_items.user_id)
  v_user_id         text := auth.uid()::text;

  -- storage file paths (relative to bucket "images")
  v_bill_paths      text[];
  v_item_paths      text[];

  -- your actual Supabase bucket name
  v_bucket_name     text := 'images';
begin
  if v_user_id is null then
    raise exception 'Not authenticated';
  end if;

  -- 1) Collect image paths BEFORE deleting items
  select
    array_remove(array_agg(b.path), null),
    array_remove(array_agg(i.path), null)
  into v_bill_paths, v_item_paths
  from jewelry_items j
  left join bill_images b on b.id = j.bill_images_id
  left join item_images i on i.id = j.item_images_id
  where j.user_id = v_user_id;

  -- 2) Delete children (metals, pricing_details) that depend on jewelry_items

  delete from metals
  where jewelry_item_id in (
    select id from jewelry_items where user_id = v_user_id
  );

  delete from pricing_details
  where jewelry_item_id in (
    select id from jewelry_items where user_id = v_user_id
  );

  -- 3) Delete jewelry_items themselves

  delete from jewelry_items
  where user_id = v_user_id;

  -- 4) Delete DB rows in bill_images / item_images

  if v_bill_paths is not null then
    delete from bill_images
    where path = any (v_bill_paths);
  end if;

  if v_item_paths is not null then
    delete from item_images
    where path = any (v_item_paths);
  end if;

end;
$function$;

-- The live function has the real metals.dev key where it says
-- METALS_DEV_API_KEY. Put a key in on the server, never in this file.
CREATE OR REPLACE FUNCTION public.fetch_and_cache_metals()
 RETURNS void
 LANGUAGE plpgsql
AS $function$declare
  resp   record;
  metals jsonb;
  m      text;
  p      numeric;
begin
  -- Delete all previous records before inserting today's data
  delete from public.metals_cache where fetched_at < current_date;

  resp := http_get(
    'https://api.metals.dev/v1/latest?api_key=METALS_DEV_API_KEY&currency=INR&unit=g'
  );

  if resp.status = 200 then
    metals := (resp.content::jsonb)->'metals';

    for m, p in
      select key, (value::text)::numeric
      from jsonb_each(metals)
    loop
      insert into public.metals_cache(fetched_at, metal, price_in_inr)
      values (current_date, m, p)
      on conflict (fetched_at, metal)
      do update set price_in_inr = excluded.price_in_inr;
    end loop;
  else
    raise warning 'Metals API fetch failed: HTTP %', resp.status;
  end if;
end;$function$;

-- Gets new metal prices every night at 00:00 UTC.
select cron.schedule('fetch_metals_daily', '0 0 * * *', 'SELECT public.fetch_and_cache_metals()');

-- What PowerSync listens to. The live one covers every table.
create publication powersync for all tables;
