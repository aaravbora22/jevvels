-- When each entry was added. The phone sends the time, so an entry made
-- offline keeps the right one. App version 1 sends none and gets the time of
-- its upload instead.
-- Adds to what is there: entries made before this keep an empty date. Setting
-- the default separately is what stops them all from getting today's.

alter table public.jewelry_items add column created_at timestamptz;
alter table public.jewelry_items alter column created_at set default now();

-- So the API accepts the new column right away
notify pgrst, 'reload schema';
