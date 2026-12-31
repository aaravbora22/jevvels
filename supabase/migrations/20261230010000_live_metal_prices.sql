-- Live metal prices in US dollars per gram. The server asks gold-api.com every
-- 30 seconds, and every phone reads the answer from here.
-- Adds to what is there: nothing existing is changed.

create table public.live_metal_prices (
  metal text not null,
  at timestamptz not null,
  price_per_gram double precision not null check (price_per_gram > 0),
  primary key (metal, at)
);
create index live_metal_prices_at on public.live_metal_prices (at);

alter table public.live_metal_prices enable row level security;
revoke all on public.live_metal_prices from anon, authenticated;
grant select on public.live_metal_prices to anon, authenticated;
create policy "Anyone can read live metal prices" on public.live_metal_prices
  for select to anon, authenticated
  using (true);

create function public.save_live_metal_prices() returns void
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
      if resp.status <> 200
          or resp.content::jsonb->>'currency' is distinct from 'USD' then
        raise exception 'HTTP %', resp.status;
      end if;
      -- now() is the same for all four metals
      insert into live_metal_prices (metal, at, price_per_gram)
      values (m.metal, now(),
              (resp.content::jsonb->>'price')::numeric / m.grams);
    exception when others then
      raise warning 'No live price for %: %', m.metal, sqlerrm;
    end;
  end loop;

  -- Keeps an hour before the newest price, so a failure never empties the table
  delete from live_metal_prices p
  where p.at < (select max(n.at) from live_metal_prices n
                where n.metal = p.metal) - interval '1 hour';
end;
$$;

-- Only the job may run it, not people using the app.
revoke execute on function public.save_live_metal_prices()
  from public, anon, authenticated;

select cron.schedule('save_live_metal_prices', '30 seconds',
  'SELECT public.save_live_metal_prices()');

-- The job writes a log line every time it runs. Keep one day of them.
select cron.schedule('clean_live_metal_prices_log', '15 0 * * *', $$
  delete from cron.job_run_details
  where end_time < now() - interval '1 day'
    and jobid in (select jobid from cron.job
                  where jobname = 'save_live_metal_prices')
$$);
