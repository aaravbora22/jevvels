-- Daily metal prices in US dollars per gram, from gold-api.com (free, no key).
-- Adds to what is there: metals_cache and its job stay for app version 1.

create table public.metal_prices_usd (
  day date not null,
  metal text not null,
  price_per_gram double precision not null check (price_per_gram > 0),
  primary key (day, metal)
);

alter table public.metal_prices_usd enable row level security;
revoke all on public.metal_prices_usd from anon, authenticated;
grant select on public.metal_prices_usd to anon, authenticated;
create policy "Anyone can read metal prices" on public.metal_prices_usd
  for select to anon, authenticated
  using (true);

-- Deletes nothing, so a failed night keeps every earlier price.
create function public.save_metal_prices_usd() returns void
language plpgsql
set search_path = public, extensions
as $$
declare
  m record;
  resp record;
begin
  for m in
    select * from (values
      ('gold', 'XAU', 31.1034768),
      ('silver', 'XAG', 31.1034768),
      ('platinum', 'XPT', 31.1034768),
      ('copper', 'HG', 453.59237) -- priced per pound
    ) as t(metal, symbol, grams)
  loop
    begin
      resp := http_get('https://api.gold-api.com/price/' || m.symbol);
      if resp.status <> 200 or resp.content::jsonb->>'currency' <> 'USD' then
        raise exception 'HTTP %', resp.status;
      end if;
      insert into metal_prices_usd (day, metal, price_per_gram)
      values (current_date, m.metal,
              (resp.content::jsonb->>'price')::numeric / m.grams)
      on conflict (day, metal)
      do update set price_per_gram = excluded.price_per_gram;
    exception when others then
      raise warning 'No price for %: %', m.metal, sqlerrm;
    end;
  end loop;
end;
$$;

-- Only the nightly job may run it, not people using the app.
revoke execute on function public.save_metal_prices_usd()
  from public, anon, authenticated;

-- Every night at 00:00 UTC, and once now.
select cron.schedule('save_metal_prices_usd', '0 0 * * *',
  'SELECT public.save_metal_prices_usd()');
select public.save_metal_prices_usd();
